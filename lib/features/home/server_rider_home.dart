import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';

import '../../shared/widgets/sauri_error_state.dart';
import '../../shared/widgets/sauri_error_kind.dart';
import '../../shared/rider_money.dart';
import '../../shared/low_data_mode.dart';
import '../../shared/app_theme.dart';

import '../../services/rider_services.dart';
import '../../services/rider_app_config.dart';
import '../../services/server_clock.dart';
import '../deliveries/rider_deliveries.dart';
import '../deliveries/rider_delivery_details.dart';
import '../deliveries/rider_delivery_offer.dart';
import '../delivery_flow/active_delivery_screen.dart';
import '../delivery_flow/delivery_flow_gateway.dart';
import '../earnings/rider_delivery_log.dart';
import '../support/support_attachment_upload.dart';
import '../earnings/rider_earnings.dart';
import '../reviews/rider_reviews.dart';
import '../referrals/rider_referrals.dart';
import '../support/rider_support_tickets.dart';
import '../support/rider_support_chat.dart';
import '../settings/delete_account.dart';
import '../settings/rider_security.dart';
import '../settings/rider_two_factor.dart' show ServerTwoFactorGateway;
import '../maintenance/rider_maintenance.dart';
import '../identity/identity_verification_service.dart';
import '../identity/kyc_upload.dart';
import '../vehicle/vehicle_gateway.dart';
import '../identity/rider_identity_verification.dart';
import '../onboarding/rider_launch.dart';
import '../auth/rider_sign_in.dart';
import '../vehicle/rider_vehicle.dart';
import '../notifications/sauri_notification.dart';
import '../notifications/sauri_notification_hub.dart';
import '../notifications/sauri_notification_inbox.dart';
import '../notifications/sauri_push_service.dart';
import '../notifications/widgets/sauri_notification_permission.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../navigation/google_guidance_screen.dart' show riderVehicleType;
import 'rider_dashboard.dart';
import 'rider_home.dart';
import '../../l10n/l10n.dart';

Map<String, dynamic> _object(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
List<Map<String, dynamic>> _rows(dynamic value) =>
    (value as List).map(_object).toList();
String _text(dynamic value, [String fallback = 'Not available']) =>
    value == null || '$value'.trim().isEmpty ? fallback : '$value';

// FutureBuilder attaches on the next build; observe failures immediately so a
// synchronous session failure cannot escape before that listener is attached.
Future<T> _observed<T>(Future<T> future) {
  future.ignore();
  return future;
}

int _minor(dynamic value, [String field = 'amount']) {
  final number = value is num ? value : num.tryParse('$value');
  if (number == null || !number.isFinite) {
    throw FormatException('Invalid or missing $field');
  }
  return (number * 100).round();
}

DateTime _date(dynamic value) => DateTime.parse(value as String).toLocal();

/// "850 m" or "2.4 km"; empty when unknown, so screens can leave it out.
String distanceLabel(Object? meters, {bool approximate = false}) {
  final m = meters is num
      ? meters.toDouble()
      : double.tryParse('${meters ?? ''}');
  if (m == null || !m.isFinite || m < 0) return '';
  final text = m < 1000
      ? '${m.round()} m'
      : '${(m / 1000).toStringAsFixed(1)} km';
  return approximate ? '~$text' : text;
}

/// "9 min"; empty when unknown.
String minutesLabel(Object? seconds) {
  final s = seconds is num
      ? seconds.toDouble()
      : double.tryParse('${seconds ?? ''}');
  if (s == null || !s.isFinite || s <= 0) return '';
  return '${math.max(1, (s / 60).round())} min';
}

/// Straight-line distance in metres, used only when the trip was not routed.
double? _straightLineMeters(
  Object? lat1,
  Object? lng1,
  Object? lat2,
  Object? lng2,
) {
  if (lat1 is! num || lng1 is! num || lat2 is! num || lng2 is! num) return null;
  const earth = 6371000.0;
  double rad(num d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earth * math.asin(math.min(1, math.sqrt(a)));
}

/// A delivery request as the rider sees it, from a /rider/deliveries row.
/// Facts the service did not send are left empty rather than "Unavailable".
DeliveryRequest deliveryRequestFromRow(
  Map<String, dynamic> row,
  String currency,
) {
  final routed = distanceLabel(row['trip_distance_m']);
  final trip = routed.isNotEmpty
      ? routed
      : distanceLabel(
          _straightLineMeters(
            row['pickup_latitude'],
            row['pickup_longitude'],
            row['delivery_latitude'],
            row['delivery_longitude'],
          ),
          approximate: true,
        );
  final earning = row['rider_earning'];
  final amount = earning is num
      ? earning.toStringAsFixed(2)
      : double.tryParse('${earning ?? ''}')?.toStringAsFixed(2) ?? '\u2014';
  final merchant = '${row['merchant_name'] ?? ''}'.trim();
  return DeliveryRequest(
    id: _text(row['id']),
    merchant: merchant.isEmpty ? 'Delivery request' : merchant,
    pickup: _text(row['pickup_address']),
    dropoff: _text(row['delivery_address']),
    pickupDistance: distanceLabel(row['pickup_distance_m']),
    dropoffDistance: trip,
    duration: minutesLabel(row['trip_duration_s']),
    distance: trip,
    amount: amount,
    icon: Icons.delivery_dining,
    currency: _text(row['quoted_currency'], currency),
    pickupLatitude: (row['pickup_latitude'] as num?)?.toDouble(),
    pickupLongitude: (row['pickup_longitude'] as num?)?.toDouble(),
    dropoffLatitude: (row['delivery_latitude'] as num?)?.toDouble(),
    dropoffLongitude: (row['delivery_longitude'] as num?)?.toDouble(),
  );
}

class ServerOfferGateway implements DeliveryOfferGateway {
  ServerOfferGateway(this.session, this.refresh, {this.notifications});
  final RiderSession session;
  final Future<void> Function() refresh;

  /// Pushes received while the app is open. "Delivery assigned" or "match
  /// lost" for the delivery being watched ends the wait at once.
  final Stream<SauriNotification>? notifications;

  /// When to ask the server again: every 5 seconds while bidding is open, just
  /// after the window closes (the server decides about a second later), then
  /// every second until it has.
  static Duration nextMatchPoll(DateTime? endsAt, DateTime now) {
    const regular = Duration(seconds: 5);
    if (endsAt == null) return regular;
    final untilDecision =
        endsAt.difference(now) + const Duration(milliseconds: 1300);
    if (untilDecision <= Duration.zero) return const Duration(seconds: 1);
    return untilDecision < regular ? untilDecision : regular;
  }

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
    var wake = Completer<void>();
    final pushes = notifications?.listen((n) {
      if (n.data['delivery_id'] == request.id &&
          (n.kind == SauriNotificationKind.deliveryAssigned ||
              n.kind == SauriNotificationKind.matchLost) &&
          !wake.isCompleted) {
        wake.complete();
      }
    });
    try {
      while (true) {
        final status = _object(
          await session.get('/rider/deliveries/${_id(request)}/auction-status'),
        );
        final state = '${status['status']}';
        if (state == 'ASSIGNED' || state == 'ENDED') {
          var won = status['won'];
          if (won is! bool) {
            // Older services do not say who won: check our own deliveries.
            final mine = _object(await session.get('/rider/me/deliveries'));
            won = _rows(mine['data']).any((row) => row['id'] == request.id);
          }
          yield MatchUpdate(
            status: won == true
                ? MatchStatus.assigned
                : MatchStatus.unavailable,
          );
          // Show the result first; the home data catches up behind it.
          unawaited(refresh().catchError((Object _) {}));
          return;
        }
        final expires = status['offer_expires_at'];
        final endsAt = expires is num
            ? ServerClock.toDevice(
                DateTime.fromMillisecondsSinceEpoch(expires.toInt()),
              )
            : null;
        yield MatchUpdate(
          status: MatchStatus.inRunning,
          ridersInterested: (status['bidder_count'] as num?)?.toInt(),
          endsAt: endsAt,
        );
        await Future.any([
          Future<void>.delayed(nextMatchPoll(endsAt, DateTime.now())),
          wake.future,
        ]);
        if (wake.isCompleted) wake = Completer<void>();
      }
    } finally {
      await pushes?.cancel();
    }
  }
}

class ServerRiderHome extends StatefulWidget {
  const ServerRiderHome({
    super.key,
    this.initialVehicles = const [],
    this.session,
    this.notificationHub,
  });
  final List<VehicleDetails> initialVehicles;
  final RiderSession? session;
  final SauriNotificationHub? notificationHub;
  @override
  State<ServerRiderHome> createState() => _ServerRiderHomeState();
}

class _ServerRiderHomeState extends State<ServerRiderHome>
    with WidgetsBindingObserver {
  late final RiderSession session = widget.session ?? RiderSession.instance;

  /// Notifications run for the app's real session; tests that inject a
  /// session opt in by passing a hub.
  late final SauriNotificationHub? _hub =
      widget.notificationHub ??
      (widget.session == null ? SauriNotificationHub.instance : null);
  StreamSubscription<SauriNotification>? _notificationSubscription;
  String? _activeDeliveryKey;
  late Future<RiderHomeData> _initial;
  RiderHomeData? _data;
  Timer? _timer;
  Future<void>? _refreshing;
  bool _initialLoading = true;
  bool _offline = false;
  bool _retryWhenOnline = false;
  Object? _initialError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  String? _refreshError;
  RiderAppConfig _appConfig = const RiderAppConfig();
  StreamSubscription<void>? _maintenanceSubscription;
  bool _loadingAppConfig = false;
  bool _didAutoResumeDelivery = false;
  @override
  void initState() {
    super.initState();
    _initial = _observed(_loadInitial());
    unawaited(_refreshAppConfig());
    // A request refused for maintenance means the window has started.
    _maintenanceSubscription = RiderSession.maintenanceSignals.stream.listen(
      (_) => unawaited(_refreshAppConfig()),
    );
    _observeConnectivity();
    _timer = Timer.periodic(LowDataMode.poll(const Duration(seconds: 30)), (_) {
      unawaited(_refreshAppConfig());
      if (_data != null) _refresh().catchError((_) {});
    });
    final hub = _hub;
    if (hub != null) {
      WidgetsBinding.instance.addObserver(this);
      hub.inbox.attach(ServerNotificationGateway(session));
      unawaited(hub.connectPreferences(ServerPreferencesGateway(session)));
      unawaited(SauriPushService.instance.registerDevice(session));
      _notificationSubscription = hub.received.listen(_onNotification);
      _initial.then((data) {
        if (!mounted) return;
        _syncActiveDelivery(data);
        unawaited(_maybeAskNotificationPermission());
      }, onError: (_) {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !session.signedIn) return;
    unawaited(SauriPushService.instance.registerDevice(session));
    // Pushes may have arrived while the app was in the background. Offers the
    // system showed meanwhile stay in the tray after they end: clear them.
    final hub = _hub;
    if (hub == null) return;
    unawaited(
      hub.inbox
          .refresh()
          .catchError((_) {})
          .then(
            (_) => SauriPushService.instance.clearEndedOffers(hub.inbox.items),
          ),
    );
  }

  /// Refreshes the data a notification refers to, so an offer, assignment
  /// or payout is already on screen when the rider opens it.
  void _onNotification(SauriNotification notification) {
    const refreshKinds = {
      SauriNotificationKind.deliveryRequest,
      SauriNotificationKind.deliveryAssigned,
      SauriNotificationKind.deliveryQueued,
      SauriNotificationKind.matchLost,
      SauriNotificationKind.deliveryCancelled,
      SauriNotificationKind.deliveryUpdate,
      SauriNotificationKind.paymentReceived,
      SauriNotificationKind.payoutCompleted,
      SauriNotificationKind.payoutFailed,
      SauriNotificationKind.identityVerified,
      SauriNotificationKind.verificationUpdate,
      SauriNotificationKind.verificationAction,
      SauriNotificationKind.vehicleRejected,
    };
    if (_data != null && refreshKinds.contains(notification.kind)) {
      _refresh().catchError((_) {});
    }
  }

  static const _permissionAskedKey = 'sauri_notification_onboarding_seen';

  /// Shows the notification onboarding once, after the first successful load,
  /// while notifications are not yet allowed.
  Future<void> _maybeAskNotificationPermission() async {
    if (!SauriPushService.supported) return;
    final push = SauriPushService.instance;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_permissionAskedKey) == true) return;
      if (await push.permission() == SauriPushPermission.granted) return;
      if (!mounted) return;
      await prefs.setBool(_permissionAskedKey, true);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (context) => SauriNotificationPermissionOnboarding(
            onAllow: () async {
              await push.requestPermission();
              if (context.mounted) Navigator.of(context).pop();
            },
            onLater: () => Navigator.of(context).pop(),
          ),
        ),
      );
    } catch (_) {
      // Settings › Notifications remains available.
    }
  }

  /// Keeps the Android ongoing "active delivery" notification (a Live Update
  /// on Android 16+) in step with the rider's current delivery.
  void _syncActiveDelivery(RiderHomeData data) {
    if (_hub == null) return;
    DeliveryItem? active;
    for (final item in data.deliveries) {
      if (item.status == DeliveryStatus.active) {
        active = item;
        break;
      }
    }
    final status = active?.serverStatus?.toUpperCase();
    final key = active == null ? null : '${active.id}:$status';
    if (key == _activeDeliveryKey) return;
    _activeDeliveryKey = key;
    if (active == null) {
      unawaited(SauriPushService.instance.clearActiveDelivery());
      return;
    }
    final toDropoff = const {
      'PICKED_UP',
      'IN_TRANSIT',
      'OUT_FOR_DELIVERY',
      'ARRIVED_AT_CUSTOMER',
    }.contains(status);
    unawaited(
      SauriPushService.instance.showActiveDelivery(
        title: toDropoff ? 'Heading to drop-off' : 'Heading to pickup',
        body: toDropoff ? active.dropoff : active.pickup,
        chip: toDropoff ? 'Drop-off' : 'Pickup',
        progress: toDropoff ? 66 : 33,
      ),
    );
  }

  Future<void> _refreshAppConfig() async {
    if (_loadingAppConfig) return;
    _loadingAppConfig = true;
    try {
      final config = await RiderAppConfig.fromResponse(
        await session.get('/rider/app-config'),
      );
      if (config.supportEmail != null) {
        try {
          await session.saveSupportEmail(config.supportEmail!);
        } catch (_) {}
      }
      if (mounted) setState(() => _appConfig = config);
    } catch (_) {
      // Keep the last known settings when the service or platform is unavailable.
    } finally {
      _loadingAppConfig = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _maintenanceSubscription?.cancel();
    _connectivitySubscription?.cancel();
    _notificationSubscription?.cancel();
    if (_hub != null) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<RiderHomeData> _loadInitial() async {
    try {
      final result = await _load();
      _initialError = null;
      if (!result.deliveries.any(
        (item) => item.status == DeliveryStatus.active,
      )) {
        try {
          await session.clearDeliveryRecovery();
        } catch (_) {}
      }
      if (!_didAutoResumeDelivery) {
        _didAutoResumeDelivery = true;
        final active = result.deliveries.where(
          (item) => item.status == DeliveryStatus.active,
        );
        if (active.isNotEmpty) {
          final id = active.first.id;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
              unawaited(_openActiveDelivery(id));
            }
          });
        }
      }
      return result;
    } catch (error) {
      _initialError = error;
      if (!_didAutoResumeDelivery &&
          session.signedIn &&
          (error is SocketException ||
              error is TimeoutException ||
              error is http.ClientException ||
              (error is RiderApiException && (error.statusCode ?? 0) >= 500))) {
        final recovery = await ServerDeliveryFlowGateway(session).recovery();
        final id = recovery?.job.current?.id;
        if (id != null && mounted) {
          _didAutoResumeDelivery = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
              unawaited(_openActiveDelivery(id));
            }
          });
        }
      }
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

  Future<void> _openActiveDelivery(String deliveryId) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ActiveDeliveryScreen(
          deliveryId: deliveryId,
          gateway: ServerDeliveryFlowGateway(session),
        ),
      ),
    );
    if (mounted) await _refresh().catchError((_) {});
  }

  void _retryInitial() {
    if (_initialLoading) return;
    _initialLoading = true;
    final next = _observed(_loadInitial());
    setState(() {
      _initial = next;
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
      // Sends this device's push token so the server stops pushing to it.
      await session.logout();
    } catch (_) {}
    if (_hub != null) {
      _hub.reset();
      SauriPushService.instance.signedOut();
    }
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
      _homeGet('/rider/me'),
      _homeGet('/rider/wallet'),
      _homeGet('/rider/me/stats/weekly'),
      _homeGet('/rider/deliveries/available'),
      _homeGet('/rider/me/deliveries'),
      _homeGet('/rider/me/reviews'),
    ]);
    try {
      return RiderHomeData.fromResponses(responses);
    } catch (error) {
      if (error is FormatException &&
          error.message == 'Invalid or missing wallet balance' &&
          responses[1] is Map) {
        final wallet = responses[1] as Map;
        final available = wallet['available'];
        final state = !wallet.containsKey('available')
            ? 'absent'
            : available == null
            ? 'null'
            : available is num
            ? 'number'
            : available is String
            ? 'string'
            : 'other type';
        debugPrint(
          '[Rider home] Wallet contract: available=$state; balance field ${wallet.containsKey('balance') ? 'present' : 'absent'}.',
        );
      }
      if (error is FormatException &&
          const {
            'Missing wallet currency',
            'Invalid or missing weekly earnings',
            'Invalid or missing transaction amount',
            'Invalid or missing wallet balance',
            'Invalid or missing minimum withdrawal',
          }.contains(error.message)) {
        debugPrint(
          '[Rider home] Could not process account responses: ${error.message}.',
        );
      } else {
        debugPrint(
          '[Rider home] Could not process account responses (${error.runtimeType}).',
        );
      }
      rethrow;
    }
  }

  Future<dynamic> _homeGet(String path) async {
    try {
      return await session.get(path);
    } catch (error) {
      final detail = error is RiderApiException
          ? 'HTTP ${error.statusCode ?? 'unknown'}${error.requestId == null ? '' : ', reference ${error.requestId}'}'
          : '${error.runtimeType}';
      debugPrint('[Rider home] $path failed ($detail).');
      rethrow;
    }
  }

  Future<void> _refresh() {
    final existing = _refreshing;
    if (existing != null) return existing;
    final task = _performRefresh();
    _refreshing = task;
    return task.whenComplete(() {
      if (identical(_refreshing, task)) _refreshing = null;
    });
  }

  Future<void> _performRefresh() async {
    try {
      final data = await _load();
      if (!data.deliveries.any(
        (item) => item.status == DeliveryStatus.active,
      )) {
        try {
          await session.clearDeliveryRecovery();
        } catch (_) {}
      }
      await _refreshAppConfig();
      if (mounted) {
        setState(() {
          _data = data;
          _refreshError = null;
        });
        _syncActiveDelivery(data);
      }
    } catch (error) {
      final sessionExpired =
          !session.signedIn ||
          (error is RiderApiException && error.statusCode == 401);
      if (sessionExpired && RiderLocationWorker.instance.active) {
        try {
          await RiderLocationWorker.instance.stop();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          if (sessionExpired) {
            _data = null;
            _initialError = error;
            _initialLoading = false;
          } else {
            _refreshError = 'Could not refresh account data. Please try again.';
          }
        });
      }
      rethrow;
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
          description:
              _initialError is RiderApiException &&
                  (_initialError as RiderApiException).requestId != null
              ? '${kind.description}\nReference: ${(_initialError as RiderApiException).requestId}'
              : kind.description,
          actionLabel: kind.action,
          icon: kind.icon,
          timeoutDesign: kind == SauriErrorKind.timeout,
          showCornerPattern: kind == SauriErrorKind.sessionExpired,
          loading: _initialLoading,
          illustration: kind == SauriErrorKind.sessionExpired
              ? Image.asset(
                  'assets/brand/session-expired.webp',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                )
              : kind == SauriErrorKind.offline || kind == SauriErrorKind.account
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
      final maintenance = _appConfig.maintenance;
      final hasActiveDelivery = data.deliveries.any(
        (delivery) => delivery.status == DeliveryStatus.active,
      );
      if (maintenance != null && !hasActiveDelivery) {
        return RiderMaintenance(
          expectedEnd: maintenance.expectedEnd,
          message: maintenance.message,
          onRetry: () => unawaited(_refreshAppConfig()),
          onContactSupport: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) =>
                  RiderSupportChat(gateway: ServerSupportChatGateway(session)),
            ),
          ),
        );
      }
      return Column(
        children: [
          if (maintenance != null && hasActiveDelivery)
            Material(
              color: RiderColors.accentSoft,
              child: SafeArea(
                bottom: false,
                child: ListTile(
                  leading: const Icon(Icons.build_outlined, color: riderAccent),
                  title: Text(context.l10n.serverRiderHomeScheduledMaintenance),
                  subtitle: Text(
                    context
                        .l10n
                        .serverRiderHomeYourActiveDeliveryRemainsAvailable,
                  ),
                  trailing: TextButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => RiderSupportChat(
                          gateway: ServerSupportChatGateway(session),
                        ),
                      ),
                    ),
                    child: Text(context.l10n.serverRiderHomeSupport),
                  ),
                ),
              ),
            ),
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
                    child: Text(context.l10n.commonRetry),
                  ),
                ),
              ),
            ),
          Expanded(
            child: RiderHome(
              session: session,
              notificationHub: _hub,
              initialVehicles: widget.initialVehicles,
              requests: data.requests,
              deliveries: data.deliveries,
              earnings: data.earnings,
              logEntries: data.log,
              profileName: data.name,
              profileEmail: data.email,
              profilePhone: data.phone,
              profilePhotoUrl: data.profilePhotoUrl,
              profileCountry: data.country,
              appConfig: _appConfig,
              identityVerified: data.identityVerified,
              verificationStatus: data.verificationStatus,
              verifiedIdentityDetails: data.verifiedIdentityDetails,
              vehicleAdded: data.vehicleAdded,
              identityGateway: ServerIdentityGateway(session, data.country),
              vehicleGateway: ServerVehicleGateway(session),
              reviews: data.reviews,
              reviewTotal: data.reviewTotal,
              reviewAverage: data.reviewAverage,
              deliveryOfferGateway: ServerOfferGateway(
                session,
                _refresh,
                notifications: _hub?.received,
              ),
              onRefresh: _refresh,
              onDeleteAccountTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => RiderDeleteAccount(
                    gateway: ServerAccountDeletionGateway(session),
                    onDeleted: _endSession,
                  ),
                ),
              ),
              onSecurityTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => RiderSecurity(
                    changePassword: (current, replacement) async {
                      await session.post('/rider/auth/change-password', {
                        'current_password': current,
                        'new_password': replacement,
                      });
                    },
                    onPasswordChanged: () => _endSession(signIn: true),
                    twoFactor: ServerTwoFactorGateway(session),
                  ),
                ),
              ),
              loadDeliveryEarnings: (id) async {
                final result = _object(
                  await session.get(
                    '/rider/wallet/earnings/${Uri.encodeComponent(id)}',
                  ),
                );
                if (![
                  'CREDITED',
                  'CREDITED_UNVERIFIED',
                  'DIFFERENT',
                ].contains(result['credit_status'])) {
                  return null;
                }
                final amount = _minor(
                  result['credited_earnings'],
                  'delivery earnings',
                );
                final currency = _text(
                  result['currency'],
                  data.earnings.currency,
                );
                return DeliveryEarnings(
                  formatRiderMinor(amount, currency),
                  breakdown: deliveryEarningsBreakdown(result, currency),
                );
              },
              onContactSupport: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => RiderSupportChat(
                    gateway: ServerSupportChatGateway(session),
                  ),
                ),
              ),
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
              onOpenActiveDelivery: _openActiveDelivery,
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

  Future<String> _upload(String field, Uint8List bytes) =>
      uploadKycImage(session, field, bytes, client: client);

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
    _future = _observed(_load());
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
              onPressed: () {
                final next = _observed(_load());
                setState(() {
                  _future = next;
                });
              },
              child: Text(
                context.l10n.serverRiderHomeCouldNotLoadReferralsRetry,
              ),
            ),
          ),
        );
      }
      final summary = _object(snapshot.requireData[0]);
      final entries = _rows(snapshot.requireData[1]);
      return RiderReferrals(
        onRefresh: () async {
          final data = await _load();
          if (mounted) {
            setState(() {
              _future = Future.value(data);
            });
          }
        },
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
    this.reviewTotal,
    this.reviewAverage,
    this.verifiedIdentityDetails,
    this.profilePhotoUrl,
    this.vehicleAdded = false,
  });
  final String name, email, phone, country;
  final String? profilePhotoUrl;
  final bool identityVerified;
  final String verificationStatus;
  final List<DeliveryRequest> requests;
  final List<DeliveryItem> deliveries;
  final EarningsData earnings;
  final List<DeliveryLogEntry> log;
  final List<RiderReview> reviews;
  final int? reviewTotal;
  final double? reviewAverage;
  final VerifiedIdentityDetails? verifiedIdentityDetails;
  final bool vehicleAdded;
  factory RiderHomeData.fromResponses(List<dynamic> responses) {
    final me = _object(responses[0]);
    final wallet = _object(responses[1]);
    final currency = _text(wallet['currency']);
    if (currency == 'Not available') {
      throw const FormatException('Missing wallet currency');
    }
    final weeklyStats = _object(responses[2]);
    final weekly = weeklyStats['earnings'] as List;
    final dated = weeklyStats['days'];
    final now = DateTime.now().toUtc();
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final daily = List.generate(weekly.length, (i) {
      final row = dated is List && i < dated.length && dated[i] is Map
          ? dated[i] as Map
          : null;
      final date = row == null
          ? null
          : DateTime.tryParse('${row['date']}T00:00:00Z');
      final day = date ?? now.subtract(Duration(days: weekly.length - i - 1));
      return DailyEarning(
        day: days[day.weekday - 1],
        date: date,
        deliveries: row?['deliveries'] is num
            ? (row!['deliveries'] as num).toInt()
            : null,
        amountPesewas: _minor(row?['earnings'] ?? weekly[i], 'weekly earnings'),
      );
    });
    final transactionRows = _rows(wallet['transactions']);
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
      final orderItems = row['order_items'];
      final validItems = orderItems is List
          ? orderItems
                .whereType<Map>()
                .where(
                  (item) =>
                      item['name'] is String &&
                      (item['name'] as String).trim().isNotEmpty &&
                      item['quantity'] is int &&
                      (item['quantity'] as int) > 0,
                )
                .toList()
          : null;
      final itemLabels =
          validItems
              ?.map(
                (item) =>
                    '${item['quantity']} × ${(item['name'] as String).trim()}',
              )
              .toList() ??
          <String>[];
      final itemCount =
          validItems == null || validItems.length != (orderItems as List).length
          ? null
          : validItems.fold<int>(
              0,
              (sum, item) => sum + (item['quantity'] as int),
            );
      final credits = transactionRows
          .where(
            (transaction) =>
                transaction['delivery_id'] == id &&
                transaction['reason'] == 'DELIVERY_EARNINGS' &&
                transaction['type'] == 'CREDIT',
          )
          .toList();
      final amount = credits.isEmpty
          ? null
          : '${riderCurrencySymbol(currency)}${(credits.fold<int>(0, (sum, tx) => sum + _minor(tx['amount'], 'delivery earnings')) / 100).toStringAsFixed(2)}';
      return DeliveryItem(
        id: id,
        serverStatus: status,
        pickupPoint: deliveryPoint(
          row['pickup_latitude'],
          row['pickup_longitude'],
        ),
        dropoffPoint: deliveryPoint(
          row['delivery_latitude'],
          row['delivery_longitude'],
        ),
        batchId: row['batch_id'] as String?,
        pickup: pickup,
        dropoff: dropoff,
        status: type,
        amount: amount,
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
          earnings: amount,
          totalEarned: amount,
          itemCount: itemCount,
          items: itemLabels,
        ),
      );
    }).toList();
    final requests = _rows(_object(responses[3])['data'])
        .map((row) => deliveryRequestFromRow(row, currency))
        .toList();
    final log = transactionRows.map((row) {
      final debit = row['type'] == 'DEBIT';
      final matching = deliveries.where(
        (delivery) => delivery.id == row['delivery_id'],
      );
      final matchedDetails = matching.isEmpty ? null : matching.first.details;
      return DeliveryLogEntry(
        title: _text(
          row['description'],
          walletReasonLabel(row['reason'] as String?),
        ),
        activity: row['delivery_id'] != null
            ? LogActivity.delivery
            : LogActivity.wallet,
        occurredAt: _date(row['created_at']),
        amountPesewas:
            _minor(row['amount'], 'transaction amount') * (debit ? -1 : 1),
        transactionId: row['id'] as String?,
        withdrawalId: row['withdrawal_id'] as String?,
        reason: row['reason'] as String?,
        deliveryDetails:
            matchedDetails?.earnings == null &&
                row['reason'] == 'DELIVERY_EARNINGS' &&
                !debit
            ? matchedDetails?.withEarnings(
                '${riderCurrencySymbol(currency)}${(_minor(row['amount'], 'transaction amount') / 100).toStringAsFixed(2)}',
              )
            : matchedDetails,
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
    // Google navigation routes motorbikes as two-wheelers (google_guidance_screen.dart).
    riderVehicleType = me['vehicle_type'] is String
        ? me['vehicle_type'] as String
        : null;
    return RiderHomeData(
      name: _text(me['name'], ''),
      email: _text(me['email'], ''),
      phone: _text(me['phone'], ''),
      profilePhotoUrl: me['profile_photo_url'] as String?,
      country: _text(me['country'], ''),
      identityVerified: me['kyc_status'] == 'APPROVED',
      verificationStatus: _text(me['kyc_status'], 'PENDING'),
      vehicleAdded:
          (me['vehicle_type'] as String?)?.trim().isNotEmpty == true ||
          (me['vehicle_image'] as String?)?.trim().isNotEmpty == true,
      verifiedIdentityDetails: me['kyc_status'] == 'APPROVED'
          ? VerifiedIdentityDetails(
              documentType: _text(me['id_type']).replaceAll('_', ' '),
              idNumber: _text(me['id_number']),
              fullName: me['name'] as String?,
              submittedAt: DateTime.tryParse(_text(me['kyc_submitted_at'], '')),
              verifiedAt: DateTime.tryParse(_text(me['kyc_reviewed_at'], '')),
              frontUrl: me['id_image_url'] as String?,
              backUrl: me['id_image_back_url'] as String?,
            )
          : null,
      requests: requests,
      deliveries: deliveries,
      earnings: EarningsData(
        currency: currency,
        balancePesewas: wallet.containsKey('available')
            ? _minor(wallet['available'], 'wallet balance')
            : _minor(
                wallet['balance'],
                'wallet balance',
              ).clamp(0, 0x7fffffffffffffff),
        minimumWithdrawalPesewas: _minor(
          wallet['min_withdrawal'],
          'minimum withdrawal',
        ),
        hasPayoutMethod:
            me['payout_method_type'] != null &&
            me['payout_method_verified'] == true,
        daily: daily,
        availablePesewas: wallet['available'] == null
            ? null
            : _minor(wallet['available'], 'available balance'),
        waitingPesewas: wallet['waiting_for_customer'] == null
            ? null
            : _minor(wallet['waiting_for_customer'], 'waiting balance'),
        deliveries: daily.every((day) => day.deliveries != null)
            ? daily.fold<int>(0, (sum, day) => sum + day.deliveries!)
            : null,
      ),
      log: log,
      reviews: reviews,
      reviewTotal: (_object(responses[5])['total'] as num?)?.toInt(),
      reviewAverage: (_object(responses[5])['average'] as num?)?.toDouble(),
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
    _future = _observed(_load());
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
              onPressed: () {
                final next = _observed(_load());
                setState(() {
                  _future = next;
                });
              },
              child: Text(
                context.l10n.serverRiderHomeCouldNotLoadSupportTickets,
              ),
            ),
          ),
        );
      }
      return RiderSupportTickets(
        tickets: snapshot.requireData.toList(),
        gateway: _gateway,
        onRefresh: _load,
      );
    },
  );
}

class _TicketGateway implements SupportTicketAttachmentGateway {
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
  Future<SupportTicket> submitWithAttachment({
    required String subject,
    required String category,
    required String description,
    required SupportAttachment attachment,
  }) async {
    final key = await uploadSupportAttachment(_session, attachment);
    final ticket = await submit(
      subject: subject,
      category: category,
      description: description,
      attachmentKey: key,
      attachmentName: attachment.name,
    );
    return SupportTicket(
      id: ticket.id,
      reference: ticket.reference,
      subject: ticket.subject,
      category: ticket.category,
      submittedAt: ticket.submittedAt,
      status: ticket.status,
      messages: ticket.messages,
      attachment: attachment,
    );
  }

  @override
  Future<SupportTicket> submit({
    required String subject,
    required String category,
    required String description,
    String? attachmentKey,
    String? attachmentName,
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
        'attachment_key': ?attachmentKey,
        'attachment_name': ?attachmentName,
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
