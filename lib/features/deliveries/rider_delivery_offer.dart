import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_money.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../policies/rider_policy_gateway.dart';
import '../home/rider_dashboard.dart';
import '../../l10n/l10n.dart';

enum MatchStatus { processing, inRunning, assigned, unavailable, expired }

class MatchUpdate {
  const MatchUpdate({required this.status, this.endsAt, this.ridersInterested});
  final MatchStatus status;
  final DateTime? endsAt;
  final int? ridersInterested;
}

abstract class DeliveryOfferGateway {
  Future<MatchUpdate> accept(DeliveryRequest request);
  Stream<MatchUpdate> watchMatch(DeliveryRequest request);
  Future<void> decline(DeliveryRequest request, {String? reason, String? note});
}

enum DeliveryOfferResult { assigned, declined }

class RiderDeliveryOffer extends StatefulWidget {
  const RiderDeliveryOffer({
    super.key,
    required this.request,
    this.gateway,
    this.onAccepted,
    this.initialMatch,
    this.onMatchChanged,
    this.onPolicyRequired,
  });
  final DeliveryRequest request;
  final DeliveryOfferGateway? gateway;
  final VoidCallback? onAccepted;
  final MatchUpdate? initialMatch;
  final ValueChanged<MatchUpdate>? onMatchChanged;
  final Future<void> Function()? onPolicyRequired;
  @override
  State<RiderDeliveryOffer> createState() => _RiderDeliveryOfferState();
}

class _RiderDeliveryOfferState extends State<RiderDeliveryOffer> {
  MatchUpdate? _match;
  StreamSubscription<MatchUpdate>? _subscription;
  Timer? _timer;
  bool _busy = false, _decline = false;
  String? _reason, _error;
  final _note = TextEditingController();

  bool get _expired =>
      widget.request.expiresAt != null &&
      !DateTime.now().isBefore(widget.request.expiresAt!);
  @override
  void initState() {
    super.initState();
    _match = widget.initialMatch;
    if (_match != null &&
        (_match!.status == MatchStatus.processing ||
            _match!.status == MatchStatus.inRunning)) {
      _watch();
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          (widget.request.expiresAt != null || _match?.endsAt != null)) {
        setState(() {});
      }
    });
  }

  void _watch() {
    final gateway = widget.gateway;
    if (gateway == null) return;
    _subscription = gateway
        .watchMatch(widget.request)
        .listen(
          (update) {
            if (mounted) {
              setState(() {
                _match = update;
                _error = null;
              });
              widget.onMatchChanged?.call(update);
            }
          },
          onError: (_) {
            if (mounted) {
              setState(
                () => _error = 'Could not refresh the match. Please check your connection.',
              );
            }
          },
        );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    _note.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_busy || _expired) return;
    final gateway = widget.gateway;
    if (gateway == null) {
      setState(
        () => _error = 'Connecting to delivery requests is required to respond to this offer.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final update = await gateway.accept(widget.request);
      if (!mounted) return;
      setState(() => _match = update);
      widget.onMatchChanged?.call(update);
      if (update.status == MatchStatus.processing ||
          update.status == MatchStatus.inRunning ||
          update.status == MatchStatus.assigned) {
        widget.onAccepted?.call();
      }
      if (update.status == MatchStatus.processing ||
          update.status == MatchStatus.inRunning) {
        _watch();
      }
    } catch (error) {
      if (mounted) {
        if (isPolicyRequired(error) && widget.onPolicyRequired != null) {
          setState(
            () => _error =
                'Review the required policies before accepting this offer.',
          );
          await widget.onPolicyRequired!();
          return;
        }
        setState(
          () => _error = 'Could not send your response. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitDecline({bool withoutReason = false}) async {
    if (_busy || (!withoutReason && _reason == null)) return;
    final gateway = widget.gateway;
    if (gateway == null) {
      setState(
        () => _error = 'Connecting to delivery requests is required to decline this offer.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await gateway.decline(
        widget.request,
        reason: withoutReason ? null : _reason,
        note: withoutReason || _note.text.trim().isEmpty
            ? null
            : _note.text.trim(),
      );
      if (mounted) Navigator.pop(context, DeliveryOfferResult.declined);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not decline this offer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _remaining(DateTime end) {
    final seconds = end.difference(DateTime.now()).inSeconds.clamp(0, 864000);
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final status = _match?.status;
    final expired =
        status == MatchStatus.expired || (_match == null && _expired);
    // The request and the decline form carry the shared page header; the
    // result states (matching, assigned, ended) only need the back control.
    final (String, String)? heading = expired
        ? null
        : _decline
        ? ('Decline delivery', context.l10n.deliveryOfferWouldYouLikeToTell)
        : status == null
        ? (
            'New delivery request',
            context.l10n.deliveryOfferReviewTheDeliveryAndAccept,
          )
        : null;
    // While declining, Back returns to the request instead of leaving it.
    void back() {
      if (_decline && !_busy) {
        setState(() {
          _decline = false;
          _error = null;
        });
        return;
      }
      Navigator.maybePop(context);
    }

    return PopScope(
      canPop: !_decline,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: Scaffold(
        backgroundColor: riderSurface,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (heading != null)
                      RiderPageHeader(
                        title: heading.$1,
                        subtitle: heading.$2,
                        horizontalInset: 18,
                        onBack: back,
                      )
                    else
                      RiderHeaderControls(onBack: back, horizontalInset: 18),
                    const SizedBox(height: 22),
                    if (expired)
                      ..._ended()
                    else if (_decline)
                      ..._declineForm()
                    else if (status == null)
                      ..._offer()
                    else if (status == MatchStatus.processing)
                      ..._processing()
                    else if (status == MatchStatus.inRunning)
                      ..._running()
                    else if (status == MatchStatus.assigned)
                      ..._assigned()
                    else
                      ..._unavailable(),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: RiderInlineNotice(message: _error!),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _offer() => [
    if (widget.request.expiresAt != null) ...[
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFDEDEA),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.schedule, color: RiderColors.danger5),
            const SizedBox(width: 8),
            Text(
              context.l10n.deliveryOfferOfferExpiresIn,
              style: TextStyle(color: RiderColors.danger5),
            ),
            const SizedBox(width: 12),
            Text(
              _remaining(widget.request.expiresAt!),
              style: const TextStyle(
                fontFamily: 'Boing',
                color: RiderColors.danger5,
                fontSize: 20,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ],
    _RequestDetails(request: widget.request),
    const SizedBox(height: 18),
    _info(
      'Accepting enters you into the matching process. We’ll let you know if you’re selected.',
    ),
    const SizedBox(height: 24),
    Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _decline = true;
                      _error = null;
                    }),
              child: Text(context.l10n.deliveryOfferDecline),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _accept,
              child: Text(_busy ? 'Sending…' : 'Accept delivery'),
            ),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _declineForm() => [
    RadioGroup<String>(
      groupValue: _reason,
      onChanged: (value) => setState(() => _reason = value),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: riderBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            for (final reason in const [
              'Too far',
              'Not available right now',
              'Vehicle issue',
              'Other',
            ])
              RadioListTile<String>(
                value: reason,
                title: Text(reason),
                enabled: !_busy,
              ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 14),
    TextField(
      controller: _note,
      maxLength: 200,
      minLines: 3,
      maxLines: 5,
      enabled: !_busy,
      decoration: InputDecoration(
        hintText: context.l10n.deliveryOfferAddANoteOptional,
      ),
    ),
    const SizedBox(height: 16),
    Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _decline = false;
                      _error = null;
                    }),
              child: Text(context.l10n.deliveryOfferGoBack),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy || _reason == null ? null : _submitDecline,
              child: Text(context.l10n.deliveryOfferSubmitDecline),
            ),
          ),
        ),
      ],
    ),
    TextButton(
      onPressed: _busy ? null : () => _submitDecline(withoutReason: true),
      child: Text(context.l10n.deliveryOfferDeclineWithoutAReason),
    ),
  ];

  Widget _info(String text) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFEEF3F9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: Color(0xFF258191)),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );

  Widget _hero(Widget icon, String title, String subtitle) => Column(
    children: [
      const SizedBox(height: 12),
      SizedBox(height: 140, child: Center(child: icon)),
      const SizedBox(height: 20),
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Boing',
          fontSize: 25,
          color: riderInk,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: const TextStyle(color: RiderColors.inkSecondary),
      ),
    ],
  );

  List<Widget> _processing() => [
    _hero(
      Image.asset(
        'assets/brand/matching-hourglass.png',
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
      'Matching in progress',
      'We’re finalizing the delivery match. Please wait a moment.',
    ),
    const SizedBox(height: 28),
    const Center(child: CircularProgressIndicator()),
  ];
  List<Widget> _running() {
    final endsAt = _match!.endsAt;
    if (endsAt != null && !DateTime.now().isBefore(endsAt)) return _selecting();
    return _runningOpen();
  }

  /// Bidding has closed; the result follows within about a second.
  List<Widget> _selecting() => [
    _hero(
      const SizedBox(
        width: 64,
        height: 64,
        child: CircularProgressIndicator(strokeWidth: 5, color: riderAccent),
      ),
      'Selecting a rider…',
      'Bidding has closed. Your result is on its way.',
    ),
  ];

  List<Widget> _runningOpen() => [
    _hero(
      const Icon(Icons.delivery_dining, color: riderAccent, size: 90),
      'You’re in the running',
      'Your response has been received. We’re matching this delivery with a rider.',
    ),
    if (_match!.endsAt != null || _match!.ridersInterested != null) ...[
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: riderBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            if (_match!.endsAt != null)
              Expanded(
                child: Column(
                  children: [
                    Text(context.l10n.deliveryOfferMatchingEndsIn),
                    Text(
                      _remaining(_match!.endsAt!),
                      style: const TextStyle(
                        fontFamily: 'Boing',
                        color: riderAccent,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ),
            if (_match!.ridersInterested != null)
              Expanded(
                child: Column(
                  children: [
                    Text(context.l10n.deliveryOfferRidersInterested),
                    Text(
                      '${_match!.ridersInterested}',
                      style: const TextStyle(
                        fontFamily: 'Boing',
                        color: riderInk,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
    const SizedBox(height: 20),
    _info('Match updates will appear here as soon as they are available.'),
  ];
  List<Widget> _assigned() => [
    _hero(
      const Icon(Icons.check_circle, color: Color(0xFF29AA54), size: 95),
      'Delivery assigned to you',
      'You’ve been matched with this delivery. Head to the pickup location to get started.',
    ),
    const SizedBox(height: 24),
    _RequestDetails(request: widget.request),
    const SizedBox(height: 24),
    SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: () => Navigator.pop(context, DeliveryOfferResult.assigned),
        child: Text(context.l10n.deliveryOfferViewDelivery),
      ),
    ),
  ];
  List<Widget> _unavailable() => [
    _hero(
      const Icon(Icons.cancel_outlined, color: Color(0xFFC9362D), size: 90),
      'Delivery no longer available',
      'Another rider was matched with this delivery.',
    ),
    const SizedBox(height: 24),
    _info('Stay available to receive the next delivery request.'),
    const SizedBox(height: 28),
    SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.deliveryOfferBackToAvailableDeliveries),
      ),
    ),
  ];
  List<Widget> _ended() => [
    _hero(
      const Icon(Icons.event_busy_outlined, color: riderAccent, size: 90),
      'This offer has ended',
      'This delivery is no longer available to accept.',
    ),
    const SizedBox(height: 35),
    SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.deliveryOfferBackToAvailableDeliveries),
      ),
    ),
  ];
}

class _RequestDetails extends StatelessWidget {
  const _RequestDetails({required this.request});
  final DeliveryRequest request;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: RiderColors.accentSoft3,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(request.icon, color: riderAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.merchant,
                    style: const TextStyle(
                      fontFamily: 'Boing',
                      fontSize: 18,
                      color: riderInk,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    request.pickupDistance.isEmpty
                        ? 'Pickup: ${request.pickup}'
                        : context.l10n.deliveryOfferPickup(
                            request.pickup,
                            request.pickupDistance,
                          ),
                  ),
                  Text(
                    request.dropoffDistance.isEmpty
                        ? 'Drop-off: ${request.dropoff}'
                        : context.l10n.deliveryOfferDropOff(
                            request.dropoff,
                            request.dropoffDistance,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 24),
        Row(
          children: [
            if (request.duration.isNotEmpty) ...[
              const Icon(Icons.schedule, color: riderInk, size: 19),
              const SizedBox(width: 8),
              Text('~ ${request.duration}'),
              const SizedBox(width: 18),
            ],
            if (request.distance.isNotEmpty) ...[
              const Icon(Icons.route_outlined, color: riderInk, size: 19),
              const SizedBox(width: 8),
              Text(request.distance),
            ],
            const Spacer(),
            Text(
              request.amount == '—'
                  ? ''
                  : '${riderCurrencySymbol(request.currency)}${request.amount}',
              style: const TextStyle(fontFamily: 'Boing', color: riderInk),
            ),
          ],
        ),
      ],
    ),
  );
}
