import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';

import '../../shared/widgets/sauri_error_state.dart';
import '../../shared/widgets/sauri_error_kind.dart';

import '../../services/rider_services.dart';
import '../deliveries/rider_deliveries.dart';
import '../deliveries/rider_delivery_details.dart';
import '../deliveries/rider_delivery_offer.dart';
import '../earnings/rider_delivery_log.dart';
import '../earnings/rider_earnings.dart';
import '../reviews/rider_reviews.dart';
import '../referrals/rider_referrals.dart';
import '../support/rider_support_tickets.dart';
import '../identity/identity_verification_service.dart';
import '../onboarding/rider_launch.dart';
import '../auth/rider_sign_in.dart';
import '../vehicle/rider_vehicle.dart';
import 'rider_dashboard.dart';
import 'rider_home.dart';

Map<String, dynamic> _object(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
List<Map<String, dynamic>> _rows(dynamic value) =>
    (value as List).map(_object).toList();
String _text(dynamic value, [String fallback = 'Not available']) =>
    value == null || '$value'.trim().isEmpty ? fallback : '$value';
int _minor(dynamic value) {
  final number = value is num ? value : num.tryParse('$value');
  if (number == null || !number.isFinite) {
    throw const FormatException('Invalid monetary value');
  }
  return (number * 100).round();
}

DateTime _date(dynamic value) => DateTime.parse(value as String).toLocal();

class ServerOfferGateway implements DeliveryOfferGateway {
  ServerOfferGateway(this.session, this.refresh);
  final RiderSession session;
  final Future<void> Function() refresh;
  String _id(DeliveryRequest request) => Uri.encodeComponent(request.id!);

  @override
  Future<MatchUpdate> accept(DeliveryRequest request) async {
    final result = _object(
      await session.post('/rider/deliveries/${_id(request)}/accept', {}),
    );
    try {
      await refresh();
    } catch (_) {
      /* The accepted offer must not be retried. */
    }
    return MatchUpdate(
      status: result['accepted'] == true
          ? MatchStatus.processing
          : MatchStatus.assigned,
    );
  }

  @override
  Future<void> decline(
    DeliveryRequest request, {
    String? reason,
    String? note,
  }) async {
    final code = switch (reason) {
      'Too far' => 'TOO_FAR',
      'Not available right now' => 'ON_BREAK',
      'Vehicle issue' => 'VEHICLE_ISSUE',
      'Other' => 'OTHER',
      _ => null,
    };
    await session.post('/rider/deliveries/${_id(request)}/reject', {
      'reason': ?code,
      if (code == 'OTHER' && note != null) 'note': note,
    });
    try {
      await refresh();
    } catch (_) {
      /* The decline has already succeeded. */
    }
  }

  @override
  Stream<MatchUpdate> watchMatch(DeliveryRequest request) async* {
    while (true) {
      final status = _object(
        await session.get('/rider/deliveries/${_id(request)}/auction-status'),
      );
      final state = '${status['status']}';
      if (state == 'ASSIGNED' || state == 'ENDED') {
        // Auction status alone does not identify the winner: check our own deliveries.
        final mine = _object(await session.get('/rider/me/deliveries'));
        final assigned = _rows(mine['data'])
            .any((row) => row['id'] == request.id);
        await refresh();
        yield MatchUpdate(
          status: assigned ? MatchStatus.assigned : MatchStatus.unavailable,
        );
        return;
      }
      final expires = status['offer_expires_at'];
      yield MatchUpdate(
        status: MatchStatus.inRunning,
        ridersInterested: (status['bidder_count'] as num?)?.toInt(),
        endsAt: expires is num
            ? DateTime.fromMillisecondsSinceEpoch(expires.toInt())
            : null,
      );
      await Future<void>.delayed(const Duration(seconds: 5));
    }
  }
}

class ServerRiderHome extends StatefulWidget {
  const ServerRiderHome({super.key, this.initialVehicles = const []});
  final List<VehicleDetails> initialVehicles;
  @override
  State<ServerRiderHome> createState() => _ServerRiderHomeState();
}

class _ServerRiderHomeState extends State<ServerRiderHome> {
  final session = RiderSession.instance;
  late Future<RiderHomeData> _initial;
  RiderHomeData? _data;
  Timer? _timer;
  bool _refreshing = false;
  bool _initialLoading = true;
  bool _offline = false;
  bool _retryWhenOnline = false;
  Object? _initialError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  String? _refreshError;
  @override
  void initState() {
    super.initState();
    _initial = _loadInitial();
    _observeConnectivity();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_data != null) _refresh().catchError((_) {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  Future<RiderHomeData> _loadInitial() async {
    try {
      final result = await _load();
      _initialError = null;
      return result;
    } catch (error) {
      _initialError = error;
      rethrow;
    } finally {
      _initialLoading = false;
      if (_retryWhenOnline && !_offline && _initialError is SocketException) {
        _retryWhenOnline = false;
        scheduleMicrotask(() {
          if (mounted) _retryInitial();
        });
      } else {
        _retryWhenOnline = false;
      }
    }
  }

  void _retryInitial() {
    if (_initialLoading) return;
    setState(() {
      _initialLoading = true;
      _initial = _loadInitial();
    });
  }

  Future<void> _observeConnectivity() async {
    try {
      final connectivity = Connectivity();
      final initial = await connectivity.checkConnectivity();
      if (!mounted) return;
      setState(
        () => _offline =
            initial.isEmpty ||
            initial.every((item) => item == ConnectivityResult.none),
      );
      _connectivitySubscription = connectivity.onConnectivityChanged.listen((
        results,
      ) {
        if (!mounted) return;
        final wasOffline = _offline;
        final offline =
            results.isEmpty ||
            results.every((item) => item == ConnectivityResult.none);
        setState(() => _offline = offline);
        if (wasOffline &&
            !offline &&
            _data == null &&
            (_initialLoading || _initialError is SocketException)) {
          if (_initialLoading) {
            _retryWhenOnline = true;
          } else {
            _retryInitial();
          }
        }
      });
    } catch (_) {
      // Connectivity may be unavailable on desktop or in tests; retry remains available.
    }
  }

  Future<void> _endSession({bool signIn = false}) async {
    try {
      await RiderLocationWorker.instance.stop();
    } catch (_) {}
    try {
      await session.logout();
    } catch (_) {}
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(
          builder: (_) => signIn ? const RiderSignIn() : const RiderWelcome(),
        ),
        (_) => false,
      );
    }
  }

  Future<RiderHomeData> _load() async {
    final responses = await Future.wait([
      session.get('/rider/me'),
      session.get('/rider/wallet'),
      session.get('/rider/me/stats/weekly'),
      session.get('/rider/deliveries/available'),
      session.get('/rider/me/deliveries'),
      session.get('/rider/me/reviews'),
    ]);
    return RiderHomeData.fromResponses(responses);
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final data = await _load();
      if (mounted) {
        setState(() {
          _data = data;
          _refreshError = null;
        });
      }
    } catch (_) {
      if (!session.signedIn) {
        try {
          await RiderLocationWorker.instance.stop();
        } catch (_) {}
      }
      if (mounted) {
        setState(
          () => _refreshError =
              'Could not refresh account data. Check your connection.',
        );
      }
      rethrow;
    } finally {
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RiderHomeData>(
    future: _initial,
    builder: (context, snapshot) {
      if (_data == null &&
          snapshot.connectionState != ConnectionState.done &&
          _initialError == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (_data == null && _initialError != null) {
        final kind = classifySauriError(
          _initialError!,
          offline: _offline,
          sessionExpired: !session.signedIn,
        );
        return SauriErrorState(
          heading: kind.heading,
          description: kind.description,
          actionLabel: kind.action,
          icon: kind.icon,
          loading: _initialLoading,
          illustration:
              kind == SauriErrorKind.offline || kind == SauriErrorKind.account
              ? Image.asset(
                  'assets/brand/error-connection.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                )
              : null,
          onAction: kind == SauriErrorKind.sessionExpired
              ? () => _endSession(signIn: true)
              : _retryInitial,
          onSignOut: _endSession,
        );
      }
      final data = _data ??= snapshot.requireData;
      return Column(
        children: [
          if (_refreshError != null)
            Material(
              color: Colors.amber.shade100,
              child: SafeArea(
                bottom: false,
                child: ListTile(
                  title: Text(_refreshError!),
                  trailing: TextButton(
                    onPressed: () {
                      _refresh().catchError((_) {});
                    },
                    child: const Text('Retry'),
                  ),
                ),
              ),
            ),
          Expanded(
            child: RiderHome(
              initialVehicles: widget.initialVehicles,
              requests: data.requests,
              deliveries: data.deliveries,
              earnings: data.earnings,
              logEntries: data.log,
              profileName: data.name,
              profileEmail: data.email,
              profilePhone: data.phone,
              profileCountry: data.country,
              settingsAvailable: false,
              identityVerified: data.identityVerified,
              verificationStatus: data.verificationStatus,
              identityGateway: ServerIdentityGateway(session, data.country),
              reviews: data.reviews,
              deliveryOfferGateway: ServerOfferGateway(session, _refresh),
              onRefresh: _refresh,
              onDeliveryProgress: (item, action, pin) async {
                final path = action == 'pickup' && item.batchId != null
                    ? '/rider/deliveries/batch/${Uri.encodeComponent(item.batchId!)}/pickup'
                    : '/rider/deliveries/${Uri.encodeComponent(item.id)}/$action';
                await session.patch(path, {'pin': ?pin});
                try {
                  await _refresh();
                } catch (_) {
                  /* The transition already succeeded. */
                }
              },
              onReferralsTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      _ServerReferrals(currency: data.earnings.currency),
                ),
              ),
              onTicketsTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const _ServerTickets()),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class ServerIdentityGateway implements IdentitySubmissionGateway {
  ServerIdentityGateway(this.session, this.country, {this.client});
  final RiderSession session;
  final String country;
  final http.Client? client;

  Future<String> _upload(String field, Uint8List bytes) async {
    final String contentType;
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      contentType = 'image/jpeg';
    } else if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47) {
      contentType = 'image/png';
    } else if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      contentType = 'image/webp';
    } else {
      throw const FormatException('Unsupported identity image format');
    }
    final intent = _object(
      await session.post('/rider/kyc/upload-intent', {
        'field': field,
        'contentType': contentType,
      }),
    );
    final uri = Uri.parse(intent['uploadUrl'] as String);
    if (uri.scheme != 'https') {
      throw const FormatException('Invalid upload URL');
    }
    final uploadClient = client ?? http.Client();
    late http.Response response;
    try {
      response = await uploadClient
          .put(uri, headers: {'Content-Type': contentType}, body: bytes)
          .timeout(const Duration(seconds: 30));
    } finally {
      if (client == null) uploadClient.close();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RiderApiException('Could not upload the image.');
    }
    return intent['key'] as String;
  }

  @override
  Future<void> submitForReview(IdentityEvidence evidence) async {
    final chosenCountry = evidence.country == IdentityCountry.ghana
        ? 'GH'
        : 'NG';
    if (country.toUpperCase() != chosenCountry) {
      throw RiderApiException('Select the country registered on your account.');
    }
    if (evidence.country == IdentityCountry.ghana && evidence.back == null) {
      throw RiderApiException(
        'Photograph both sides of your identity document.',
      );
    }
    final front = await _upload('id_image', evidence.front);
    final back = evidence.back == null
        ? null
        : await _upload('id_image_back', evidence.back!);
    final selfie = await _upload('profile_photo', evidence.selfie);
    await session.patch('/rider/me', {
      'id_number': evidence.idNumber,
      'id_image_key': front,
      'id_image_back_key': ?back,
      'profile_photo_key': selfie,
      'id_ocr_verified': true,
      'liveness_passed': true,
    });
  }
}

class _ServerReferrals extends StatefulWidget {
  const _ServerReferrals({required this.currency});
  final String currency;
  @override
  State<_ServerReferrals> createState() => _ServerReferralsState();
}

class _ServerReferralsState extends State<_ServerReferrals> {
  late Future<List<dynamic>> _future;
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<dynamic>> _load() => Future.wait([
    RiderSession.instance.get('/rider/referral/summary'),
    RiderSession.instance.get('/rider/referral/entries'),
  ]);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: TextButton(
              onPressed: () => setState(() => _future = _load()),
              child: const Text('Could not load referrals. Retry'),
            ),
          ),
        );
      }
      final summary = _object(snapshot.requireData[0]);
      final entries = _rows(snapshot.requireData[1]);
      return RiderReferrals(
        currency: widget.currency,
        code: summary['referral_code'] as String?,
        successfulReferrals: (summary['active_referral_count'] as num).toInt(),
        totalEarned: (summary['total_earned'] as num).toStringAsFixed(2),
        referrals: entries
            .map(
              (row) => ReferralRecord(
                name: _text(row['referred_name']),
                status: _text(row['status']),
              ),
            )
            .toList(),
      );
    },
  );
}

class RiderHomeData {
  RiderHomeData({
    required this.name,
    required this.email,
    required this.phone,
    required this.country,
    required this.identityVerified,
    required this.verificationStatus,
    required this.requests,
    required this.deliveries,
    required this.earnings,
    required this.log,
    required this.reviews,
  });
  final String name, email, phone, country;
  final bool identityVerified;
  final String verificationStatus;
  final List<DeliveryRequest> requests;
  final List<DeliveryItem> deliveries;
  final EarningsData earnings;
  final List<DeliveryLogEntry> log;
  final List<RiderReview> reviews;
  factory RiderHomeData.fromResponses(List<dynamic> responses) {
    final me = _object(responses[0]);
    final wallet = _object(responses[1]);
    final currency = _text(wallet['currency']);
    if (currency == 'Not available') {
      throw const FormatException('Missing wallet currency');
    }
    final weekly = _object(responses[2])['earnings'] as List;
    final now = DateTime.now().toUtc();
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final daily = List.generate(
      weekly.length,
      (i) => DailyEarning(
        day:
            days[now.subtract(Duration(days: weekly.length - i - 1)).weekday -
                1],
        amountPesewas: _minor(weekly[i]),
      ),
    );
    final deliveries = _rows(_object(responses[4])['data']).map((row) {
      final status = _text(row['status']);
      final type = status == 'DELIVERED'
          ? DeliveryStatus.completed
          : (status == 'CANCELLED' || status == 'FAILED')
          ? DeliveryStatus.canceled
          : DeliveryStatus.active;
      final pickup = _text(row['pickup_address']);
      final dropoff = _text(row['delivery_address']);
      final id = _text(row['id']);
      return DeliveryItem(
        id: id,
        serverStatus: status,
        batchId: row['batch_id'] as String?,
        pickup: pickup,
        dropoff: dropoff,
        status: type,
        date: row['created_at']?.toString(),
        details: DeliveryDetails(
          status: status == 'DELIVERED'
              ? 'Delivery Completed'
              : status == 'CANCELLED' || status == 'FAILED'
              ? 'Delivery Canceled'
              : status.replaceAll('_', ' '),
          orderId: _text(row['order_number'], id),
          pickup: pickup,
          dropoff: dropoff,
        ),
      );
    }).toList();
    final requests = _rows(_object(responses[3])['data'])
        .map(
          (row) => DeliveryRequest(
            id: _text(row['id']),
            merchant: 'Delivery request',
            pickup: _text(row['pickup_address']),
            dropoff: _text(row['delivery_address']),
            pickupDistance: 'Unavailable',
            dropoffDistance: 'Unavailable',
            duration: 'Unavailable',
            distance: 'Unavailable',
            amount: '\u2014',
            icon: Icons.delivery_dining,
            currency: _text(row['quoted_currency'], currency),
            pickupLatitude: (row['pickup_latitude'] as num?)?.toDouble(),
            pickupLongitude: (row['pickup_longitude'] as num?)?.toDouble(),
            dropoffLatitude: (row['delivery_latitude'] as num?)?.toDouble(),
            dropoffLongitude: (row['delivery_longitude'] as num?)?.toDouble(),
          ),
        )
        .toList();
    final log = _rows(wallet['transactions']).map((row) {
      final debit = row['type'] == 'DEBIT';
      return DeliveryLogEntry(
        title: _text(
          row['description'],
          _text(row['reason'], 'Wallet transaction'),
        ),
        activity: row['delivery_id'] != null
            ? LogActivity.delivery
            : LogActivity.wallet,
        occurredAt: _date(row['created_at']),
        amountPesewas: _minor(row['amount']) * (debit ? -1 : 1),
      );
    }).toList();
    final reviews = _rows(_object(responses[5])['data'])
        .map(
          (row) => RiderReview(
            rating: (row['rating'] as num).toInt(),
            date: _date(row['created_at']),
            comment: row['comment'] as String?,
          ),
        )
        .toList();
    return RiderHomeData(
      name: _text(me['name'], ''),
      email: _text(me['email'], ''),
      phone: _text(me['phone'], ''),
      country: _text(me['country'], ''),
      identityVerified: me['kyc_status'] == 'APPROVED',
      verificationStatus: _text(me['kyc_status'], 'PENDING'),
      requests: requests,
      deliveries: deliveries,
      earnings: EarningsData(
        currency: currency,
        balancePesewas: _minor(wallet['available']),
        minimumWithdrawalPesewas: _minor(wallet['min_withdrawal']),
        hasPayoutMethod: me['payout_method_type'] != null && me['payout_method_verified'] == true,
        daily: daily,
        deliveries: (me['completed_deliveries'] as num?)?.toInt() ?? 0,
      ),
      log: log,
      reviews: reviews,
    );
  }
}

class _ServerTickets extends StatefulWidget {
  const _ServerTickets();
  @override
  State<_ServerTickets> createState() => _ServerTicketsState();
}

class _ServerTicketsState extends State<_ServerTickets> {
  late Future<List<SupportTicket>> _future;
  final _gateway = _TicketGateway();
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<SupportTicket>> _load() async {
    final rows = _rows(
      _object(await RiderSession.instance.get('/rider/tickets'))['data'],
    );
    return Future.wait(rows.map((row) => _gateway.detail(_text(row['id']))));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SupportTicket>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: TextButton(
              onPressed: () => setState(() => _future = _load()),
              child: const Text('Could not load support tickets. Retry'),
            ),
          ),
        );
      }
      return RiderSupportTickets(
        tickets: snapshot.requireData.toList(),
        gateway: _gateway,
      );
    },
  );
}

class _TicketGateway implements SupportTicketGateway {
  final _session = RiderSession.instance;
  SupportTicket _map(Map<String, dynamic> row, List<TicketMessage> messages) {
    final status = _text(row['status']);
    return SupportTicket(
      id: _text(row['id']),
      reference: '#${row['ticket_number']}',
      subject: _text(row['subject']),
      category: _text(row['category']).replaceAll('_', ' '),
      submittedAt: _date(row['created_at']),
      status: status == 'OPEN'
          ? TicketStatus.open
          : status == 'IN_PROGRESS'
          ? TicketStatus.inProgress
          : TicketStatus.resolved,
      messages: messages,
    );
  }

  Future<SupportTicket> detail(String id) async {
    final result = _object(
      await _session.get('/rider/tickets/${Uri.encodeComponent(id)}'),
    );
    final messages = _rows(result['messages'])
        .map(
          (row) => TicketMessage(
            message: _text(row['text'], ''),
            date: _date(row['sent_at']),
            fromSupport: row['sender_type'] != 'RIDER',
          ),
        )
        .toList();
    return _map(_object(result['ticket']), messages);
  }

  @override
  Future<SupportTicket> submit({
    required String subject,
    required String category,
    required String description,
  }) async {
    final serverCategory = switch (category) {
      'Earnings & Payouts' => 'PAYOUT_ISSUE',
      'Delivery' => 'DELIVERY_ISSUE',
      'App Bug' => 'APP_BUG',
      _ => 'OTHER',
    };
    final row = _object(
      await _session.post('/rider/tickets', {
        'subject': subject,
        'category': serverCategory,
        'message': description,
      }),
    );
    return _map(row, [
      TicketMessage(
        message: description,
        date: _date(row['created_at']),
        fromSupport: false,
      ),
    ]);
  }

  @override
  Future<SupportTicket> reply(SupportTicket ticket, String message) async {
    final row = _object(
      await _session.post(
        '/rider/tickets/${Uri.encodeComponent(ticket.id!)}/messages',
        {'message': message},
      ),
    );
    return SupportTicket(
      id: ticket.id,
      reference: ticket.reference,
      subject: ticket.subject,
      category: ticket.category,
      submittedAt: ticket.submittedAt,
      status: ticket.status,
      history: ticket.history,
      messages: [
        ...ticket.messages,
        TicketMessage(
          message: message,
          date: _date(row['sent_at']),
          fromSupport: false,
        ),
      ],
    );
  }
}
