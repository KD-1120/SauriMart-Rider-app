import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/rider_services.dart';
import '../../shared/app_theme.dart';
import '../../shared/low_data_mode.dart';
import '../../shared/widgets/sauri_map.dart';
import '../navigation/delivery_navigation.dart';
import '../navigation/google_guidance_screen.dart' show GuidanceResult;
import '../notifications/sauri_notification.dart';
import '../notifications/sauri_notification_hub.dart';
import '../safety/rider_safety.dart';
import 'customer_chat_screen.dart';
import 'customer_unreachable_screen.dart';
import 'delivery_code_screen.dart';
import 'delivery_flow_gateway.dart';
import 'delivery_flow_widgets.dart';
import 'delivery_issue_screen.dart';
import 'delivery_job.dart';
import 'delivery_outcome_screen.dart';
import 'geofence_monitor.dart';
import '../../l10n/l10n.dart';

/// The delivery the rider is on, from heading to pickup to handing over.
///
/// A Google map with the stop's pins sits behind a draggable sheet showing
/// the stage, distance, timers, contact actions and one primary action. State
/// always comes from the server (on open, every 15 s, on resume and on
/// relevant pushes), so the screen resumes correctly after a restart.
class ActiveDeliveryScreen extends StatefulWidget {
  const ActiveDeliveryScreen({
    super.key,
    required this.deliveryId,
    required this.gateway,
    this.fixes,
    this.announcer,
    this.notifications,
    this.launcher,
    this.safetyGateway,
  });
  final String deliveryId;

  /// SOS and trip sharing; defaults to the server.
  final SafetyGateway? safetyGateway;
  final DeliveryFlowGateway gateway;

  /// Location fixes for geofencing; defaults to the on-duty worker.
  final Stream<Position>? fixes;

  /// Spoken cues; defaults to text-to-speech.
  final RiderAnnouncer? announcer;

  /// Pushes that should refresh the screen; defaults to the notification hub.
  final Stream<SauriNotification>? notifications;

  /// Opens tel: links; injectable for tests.
  final Future<bool> Function(Uri uri)? launcher;

  @override
  State<ActiveDeliveryScreen> createState() => _ActiveDeliveryScreenState();
}

class _ActiveDeliveryScreenState extends State<ActiveDeliveryScreen> with WidgetsBindingObserver {
  DeliveryJob? _job;
  DeliveryFlowConfig _config = const DeliveryFlowConfig();
  String? _error;
  bool _loading = true, _busy = false, _finished = false;
  bool _unconfirmed = false;
  DateTime? _confirmedAt;
  String? _supportEmail;
  int _refreshSequence = 0;
  Timer? _poll, _tick;

  /// The sheet opens at [_sheetDefault] and can only be pulled down, to a
  /// summary showing the stage title and pay ([_collapsedPx], measured).
  static const _sheetDefault = 0.52;
  final _sheetController = DraggableScrollableController();
  final _sheetKey = GlobalKey();
  final _summaryKey = GlobalKey();
  double? _collapsedPx;
  double _collapsedFraction = 0.2;

  /// True while the sheet is pulled down to its summary; shows a quick
  /// Navigate button there instead of the full action row.
  bool _sheetCollapsed = false;

  void _onSheetMoved() {
    if (!_sheetController.isAttached) return;
    final collapsed = _sheetController.size < (_collapsedFraction + _sheetDefault) / 2;
    if (collapsed != _sheetCollapsed && mounted) setState(() => _sheetCollapsed = collapsed);
  }
  StreamSubscription<SauriNotification>? _pushes;
  late final GeofenceMonitor _geofence;
  final _checked = <String>{};

  /// Road route per stop (pickup → drop-off), loaded once; empty if unavailable.
  final _routes = <String, List<(double, double)>>{};

  Future<void> _loadRoute(DeliveryStop stop) async {
    if (_routes.containsKey(stop.id) || LowDataMode.on) return;
    _routes[stop.id] = const [];
    try {
      final route = await widget.gateway.route(stop);
      if (mounted && route.isNotEmpty) setState(() => _routes[stop.id] = route);
    } catch (_) {
      // The pins still show the trip; guidance computes its own route.
    }
  }

  /// A batch stop was handed over and another remains: celebrate it, then
  /// continue on this screen with the next stop.
  void _showStopDelivered(DeliveryStop done, DeliveryStop next) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (outcomeContext) => DeliveryOutcomeScreen(
            outcome: DeliveryOutcome.delivered,
            stop: done,
            nextStop: next,
            onNext: () => Navigator.of(outcomeContext).pop(),
            onDone: () {
              Navigator.of(outcomeContext).pop();
              if (mounted) Navigator.of(context).maybePop();
            },
          ),
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetMoved);
    WidgetsBinding.instance.addObserver(this);
    final worker = RiderLocationWorker.instance;
    _geofence = GeofenceMonitor(
      fixes: widget.fixes ?? worker.fixes,
      announcer: widget.announcer ?? TtsAnnouncer(),
      initial: widget.fixes == null ? worker.latestFix : null,
    )..addListener(_onGeofence);
    unawaited(_loadConfig());
    unawaited(_restoreAndRefresh());
    _poll = Timer.periodic(LowDataMode.poll(const Duration(seconds: 15)), (_) => unawaited(_refresh(silent: true)));
    // Pickup and customer wait timers tick every second.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final stage = _job?.current?.stage;
      if (mounted && (stage == DeliveryStage.atPickup || stage == DeliveryStage.atDropoff)) setState(() {});
    });
    Stream<SauriNotification>? pushes = widget.notifications;
    if (pushes == null) {
      try {
        pushes = SauriNotificationHub.instance.received;
      } catch (_) {}
    }
    _pushes = pushes?.listen((n) {
      final stops = _job?.stops.map((s) => s.id).toSet() ?? {widget.deliveryId};
      if (n.deliveryId == null || stops.contains(n.deliveryId)) unawaited(_refresh(silent: true));
    });
  }

  Future<void> _restoreAndRefresh() async {
    final gateway = widget.gateway;
    if (gateway is ServerDeliveryFlowGateway) {
      await _loadSupportContact(gateway);
      final cached = await gateway.recovery();
      if (mounted && cached != null && cached.job.stops.any((s) => s.id == widget.deliveryId)) {
        setState(() {
          _job = cached.job;
          _confirmedAt = cached.confirmedAt;
          _unconfirmed = true;
          _loading = false;
        });
      }
    }
    await _refresh();
  }

  Future<void> _loadSupportContact(ServerDeliveryFlowGateway gateway) async {
    final email = await gateway.session.readSupportEmail();
    if (mounted) setState(() => _supportEmail = email);
  }

  void _onGeofence() {
    if (mounted) setState(() {});
  }

  Future<void> _loadConfig() async {
    try {
      final config = await widget.gateway.config();
      if (!mounted) return;
      setState(() => _config = config);
      _geofence.config = config;
    } catch (_) {
      // Defaults mirror the server's.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh(silent: true));
  }

  Future<void> _refresh({bool silent = false}) async {
    // Screens closed by _finish return here afterwards; nothing more to load.
    if (_finished) return;
    if (silent && _busy) return;
    final gateway = widget.gateway;
    if (gateway is ServerDeliveryFlowGateway) unawaited(_loadSupportContact(gateway));
    final sequence = ++_refreshSequence;
    try {
      final job = await widget.gateway.loadJob(widget.deliveryId);
      if (!mounted || sequence != _refreshSequence) return;
      final previous = _job;
      setState(() {
        _job = job;
        _loading = false;
        _error = null;
        _unconfirmed = false;
        _confirmedAt = DateTime.now();
      });
      final current = job.current;
      if (current != null) {
        _geofence.track(current);
        unawaited(_loadRoute(current));
      }
      final before = previous?.current;
      if (before != null && current != null && before.id != current.id) {
        final done = job.stops.where((s) => s.id == before.id).firstOrNull;
        if (done?.stage == DeliveryStage.delivered) _showStopDelivered(done!, current);
      }
      _maybeFinish(previous, job);
    } catch (error) {
      if (!mounted || sequence != _refreshSequence) return;
      if (error is RiderApiException && error.statusCode == 401) {
        final gateway = widget.gateway;
        if (gateway is ServerDeliveryFlowGateway) {
          unawaited(gateway.session.clearDeliveryRecovery().catchError((_) {}));
        }
        setState(() {
          _job = null;
          _loading = false;
          _error = 'Your session has expired. Please sign in again.';
        });
        return;
      }
      if (error is RiderApiException && (error.statusCode == 403 || error.statusCode == 404)) {
        final gateway = widget.gateway;
        if (gateway is ServerDeliveryFlowGateway) {
          unawaited(gateway.session.clearDeliveryRecovery().catchError((_) {}));
        }
        setState(() {
          _loading = false;
          _error = 'This delivery is no longer available to you.';
        });
        _finish(DeliveryOutcome.reassigned, _job?.current);
        return;
      }
      if (_job != null) {
        setState(() => _unconfirmed = true);
      }
      if (!silent || _job == null) {
        setState(() {
          _loading = false;
          _error = 'Could not load this delivery. Please try again.';
        });
      }
    }
  }

  /// Moves to the outcome screen once the job has nothing left to do.
  void _maybeFinish(DeliveryJob? previous, DeliveryJob job) {
    if (job.current != null) return;
    final last = job.stops.isEmpty ? null : job.stops.last;
    if (last == null) return;
    final outcome = switch (last.stage) {
      DeliveryStage.delivered => DeliveryOutcome.delivered,
      DeliveryStage.failed => DeliveryOutcome.reported,
      _ => last.status == 'CANCELLED' ? DeliveryOutcome.cancelled : DeliveryOutcome.reassigned,
    };
    _finish(outcome, last);
  }

  void _finish(DeliveryOutcome outcome, DeliveryStop? stop) {
    if (_finished) return;
    _finished = true;
    _poll?.cancel();
    if (outcome == DeliveryOutcome.cancelled || outcome == DeliveryOutcome.reassigned) {
      // The rider may be driving with guidance open: say it, not just show it.
      unawaited(_geofence.announce(outcome == DeliveryOutcome.cancelled
          ? 'This delivery was cancelled.'
          : 'This delivery is no longer assigned to you.'));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final self = ModalRoute.of(context);
      // Whatever is open on top (turn-by-turn guidance, the code screen, chat,
      // the customer-unavailable screen) closes first. Otherwise the outcome
      // would replace that screen and leave this stale one underneath.
      if (self != null && !self.isCurrent) navigator.popUntil((route) => route == self);
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => DeliveryOutcomeScreen(
            outcome: outcome,
            stop: stop,
            onDone: () => Navigator.of(context).pop(),
          ),
        ),
      );
    });
  }

  Future<void> _act(Future<void> Function() action) async {
    if (_busy || _unconfirmed) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      await _refresh();
    } catch (error) {
      if (mounted) {
        setState(
          () {
            _error = error is DeliveryActionException ? error.message : 'Update not confirmed. Refreshing delivery status before another attempt.';
            if (error is! DeliveryActionException) _unconfirmed = true;
          },
        );
      }
      if (error is! DeliveryActionException || error.code == 'INVALID_STATE') await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _tick?.cancel();
    _pushes?.cancel();
    _sheetController.dispose();
    _geofence.removeListener(_onGeofence);
    _geofence.dispose();
    super.dispose();
  }

  // ── Actions ────────────────────────────────────────────────────────────

  Future<void> _navigate(DeliveryJob job, DeliveryStop stop) async {
    final toPickup = stop.stage == DeliveryStage.toPickup || stop.stage == DeliveryStage.atPickup;
    final point = toPickup ? stop.pickup : stop.dropoff;
    if (point == null) return;
    final result = await openDeliveryNavigation(
      context,
      NavigationDestination(point: point, label: toPickup ? stop.pickupAddress : stop.dropoffAddress),
      deliveryId: stop.id,
      pickup: toPickup,
      batchId: job.batchId,
    );
    if (!mounted || _finished) return;
    // Back from guidance: arrival may have happened meanwhile.
    unawaited(_refresh(silent: true));
    if (result == GuidanceResult.arrived) {
      setState(() => _error = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You’ve arrived. Slide to confirm at the ${toPickup ? 'pickup' : 'drop-off'}.')),
      );
    }
  }

  Future<void> _call(DeliveryStop stop, {required bool store}) async {
    final phone = store ? stop.pickupContactPhone : stop.customerPhone;
    if (phone == null || phone.isEmpty) return;
    final opened = await (widget.launcher ?? launchUrl)(Uri(scheme: 'tel', path: phone));
    if (!opened) {
      if (mounted) setState(() => _error = 'Could not open the phone app.');
      return;
    }
    if (!store) {
      try {
        await widget.gateway.recordContact(stop, 'call');
      } catch (_) {}
    }
  }

  Future<void> _openChat(DeliveryStop stop) => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => CustomerChatScreen(stop: stop, gateway: widget.gateway)),
  );

  Future<void> _reportIssue(DeliveryStop stop) async {
    final reported = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => DeliveryIssueScreen(stop: stop, gateway: widget.gateway)),
    );
    if (reported == true && mounted) await _refresh();
  }

  Future<void> _enterCode(DeliveryStop stop) async {
    final result = await Navigator.of(context).push<DeliveryCodeResult>(
      MaterialPageRoute(builder: (_) => DeliveryCodeScreen(stop: stop, gateway: widget.gateway)),
    );
    if (!mounted || _finished) return;
    if (result == DeliveryCodeResult.customerCannotGiveCode) {
      await _customerUnavailable(stop);
    } else {
      if (result == DeliveryCodeResult.unconfirmed) {
        setState(() => _unconfirmed = true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.activeDeliveryHandoverNotConfirmedCheckingDelivery)));
      }
      await _refresh();
    }
  }

  Future<void> _customerUnavailable(DeliveryStop stop) async {
    await Navigator.of(context).push<UnreachableResult>(
      MaterialPageRoute(builder: (_) => CustomerUnreachableScreen(stop: stop, gateway: widget.gateway)),
    );
    if (mounted) await _refresh();
  }

  // ── Layout ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final job = _job;
    final stop = job?.current;
    if (_loading || job == null || stop == null) {
      return Scaffold(
        backgroundColor: riderSurface,
        appBar: AppBar(backgroundColor: riderSurface, title: Text(context.l10n.activeDeliveryActiveDelivery)),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator(color: riderAccent)
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error ?? 'Delivery unavailable', textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      TextButton(onPressed: _refresh, child: Text(context.l10n.commonRetry)),
                    ],
                  ),
                ),
        ),
      );
    }
    final toPickupLeg = stop.stage == DeliveryStage.toPickup || stop.stage == DeliveryStage.atPickup;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: SauriMap(
              // Both ends of the trip are always pinned: the store and the drop-off(s).
              pins: [
                if (stop.pickup != null)
                  SauriMapPin(
                    id: 'pickup',
                    latitude: stop.pickup!.latitude,
                    longitude: stop.pickup!.longitude,
                    kind: SauriPinKind.pickup,
                    title: stop.pickupContactName ?? 'Pickup',
                  ),
                for (final s in job.stops)
                  if (s.active && s.dropoff != null && (!toPickupLeg || job.isBatch || s.id == stop.id))
                    SauriMapPin(
                      id: s.id,
                      latitude: s.dropoff!.latitude,
                      longitude: s.dropoff!.longitude,
                      kind: SauriPinKind.dropoff,
                      title: s.customerName,
                    ),
              ],
              // The trip's road route (pickup → drop-off) before guidance starts.
              route: _routes[stop.id] ?? const [],
              padding: EdgeInsets.only(bottom: MediaQuery.sizeOf(context).height * 0.45),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: context.l10n.commonBack,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back, color: riderInk),
                  ),
                  const Spacer(),
                  if (job.isBatch)
                    Chip(
                      backgroundColor: Colors.white,
                      label: Text(context.l10n.activeDeliveryStopOf(job.completedCount + 1, job.stops.length)),
                    ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: context.l10n.activeDeliverySafetyAndSos,
                    style: IconButton.styleFrom(backgroundColor: RiderColors.danger2),
                    onPressed: () => openRiderSafety(
                      context,
                      deliveryId: stop.id,
                      orderRef: stop.orderNumber,
                      gateway: widget.safetyGateway,
                    ),
                    icon: const Icon(Icons.shield_outlined, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: context.l10n.activeDeliveryCanTCompleteDelivery,
                    onPressed: _busy || _unconfirmed ? null : () => _reportIssue(stop),
                    icon: const Icon(Icons.report_gmailerrorred_rounded, color: riderInk),
                  ),
                ],
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              // The summary card floats above the system navigation bar with a
              // gap ([_collapsedGap]), so it never sits under the device controls.
              final summaryPx = (_collapsedPx ?? 120) + MediaQuery.viewPaddingOf(context).bottom + _collapsedGap;
              final collapsed = (summaryPx / height).clamp(0.1, _sheetDefault - 0.05);
              _collapsedFraction = collapsed;
              return DraggableScrollableSheet(
                controller: _sheetController,
                initialChildSize: _sheetDefault,
                minChildSize: collapsed,
                // The default position is also the highest: the sheet never covers the map further.
                maxChildSize: _sheetDefault,
                snap: true,
                builder: (context, controller) {
                  WidgetsBinding.instance.addPostFrameCallback((_) => _measureSummary(controller));
                  return _sheetSurface(controller, job, stop, collapsed);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  /// Measures where the stage title and pay end, so the collapsed sheet shows
  /// exactly that (the 12 px gap under the summary, not the content below).
  /// Only measured with the list scrolled to the top.
  void _measureSummary(ScrollController list) {
    if (!mounted || (list.hasClients && list.offset > 0)) return;
    final sheet = _sheetKey.currentContext?.findRenderObject() as RenderBox?;
    final summary = _summaryKey.currentContext?.findRenderObject() as RenderBox?;
    if (sheet == null || summary == null || !sheet.hasSize || !summary.hasSize) return;
    final bottom = summary.localToGlobal(Offset(0, summary.size.height), ancestor: sheet).dy + 14;
    if (_collapsedPx == null || (bottom - _collapsedPx!).abs() > 2) {
      setState(() => _collapsedPx = bottom);
    }
  }

  void _toggleSheet(double collapsed) {
    if (!_sheetController.isAttached) return;
    final open = _sheetController.size > (collapsed + _sheetDefault) / 2;
    _sheetController.animateTo(
      open ? collapsed : _sheetDefault,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// Space around the collapsed summary card: at its sides and between it and
  /// the system navigation bar.
  static const _collapsedGap = 12.0;

  Widget _sheetSurface(ScrollController controller, DeliveryJob job, DeliveryStop stop, double collapsed) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    // Collapsed: a floating card inside the safe area. Open: a bottom sheet
    // whose list ends above the system navigation bar.
    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: _sheetCollapsed
          ? EdgeInsets.fromLTRB(_collapsedGap, 0, _collapsedGap, bottomInset + _collapsedGap)
          : EdgeInsets.zero,
      // A Material surface (not a decorated box) so list tiles keep their ink.
      child: Material(
              key: _sheetKey,
              color: Colors.white,
              elevation: _sheetCollapsed ? 6 : 0,
              shadowColor: Colors.black26,
              borderRadius: _sheetCollapsed
                  ? BorderRadius.circular(24)
                  : const BorderRadius.vertical(top: Radius.circular(24)),
              clipBehavior: Clip.antiAlias,
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: Builder(builder: (context) {
                  final parts = _sheet(job, stop, onHandleTap: () => _toggleSheet(collapsed));
                  // One scrollable so dragging anywhere still resizes the sheet.
                  return CustomScrollView(
                    controller: controller,
                    slivers: [
                      PinnedHeaderSliver(
                        child: ColoredBox(
                          color: Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: parts.header,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(20, 0, 20, 28 + bottomInset),
                        sliver: SliverList(delegate: SliverChildListDelegate(parts.body)),
                      ),
                    ],
                  );
                }),
              ),
            ),
    );
  }

  /// The sheet in two parts: [header] stays pinned at the top (handle and the
  /// one-line summary, which is all the collapsed sheet shows); [body] scrolls.
  ({List<Widget> header, List<Widget> body}) _sheet(DeliveryJob job, DeliveryStop stop, {VoidCallback? onHandleTap}) {
    final stage = stop.stage;
    final toPickupLeg = stage == DeliveryStage.toPickup || stage == DeliveryStage.atPickup;
    final distance = _geofence.distanceMeters;
    final inRange = _geofence.withinActionRange;
    final allowed = _config.proximityRadiusM.round();
    final header = <Widget>[
      // Tap the handle to collapse or restore the sheet (dragging works too).
      Semantics(
        button: true,
        label: 'Collapse or expand delivery details',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onHandleTap,
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 14),
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: riderBorder, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        ),
      ),
      Row(
        key: _summaryKey,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stageTitle(stage),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Boing', fontSize: 21, color: riderInk),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      toPickupLeg ? Icons.storefront_outlined : Icons.local_shipping_outlined,
                      size: 17,
                      color: flowMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [
                          stop.label,
                          if (distance != null)
                            _geofence.zone == GeofenceZone.arrived
                                ? 'You’re here'
                                // Minutes while moving; distance when stopped.
                                : switch (_geofence.etaMinutes) {
                                    final eta? => '${math.max(1, eta.round())} min away',
                                    _ => '${formatDistance(distance)} away',
                                  },
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: flowMuted, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (stop.earningsText != null)
            Container(
              margin: const EdgeInsets.only(left: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: RiderColors.successSoft, borderRadius: BorderRadius.circular(20)),
              child: Text(
                stop.earningsText!,
                style: const TextStyle(color: RiderColors.success, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          // Collapsed, the sheet is a one-line summary: a chevron restores it.
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child: _sheetCollapsed
                ? IconButton(
                    onPressed: onHandleTap,
                    tooltip: 'Show delivery details',
                    icon: const Icon(Icons.keyboard_arrow_up_rounded, color: riderInk, size: 28),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      const SizedBox(height: 12),
    ];
    final body = <Widget>[
      if (_unconfirmed) ...[
        FlowNotice('Connection unavailable or update unconfirmed. Last confirmed: ${_confirmedAt?.toLocal().toString().substring(0, 16) ?? 'unknown'}. Reconnect and refresh before updating this delivery.'),
        TextButton(onPressed: _refresh, child: Text(context.l10n.activeDeliveryRefreshDelivery)),
        if (_supportEmail != null)
          TextButton.icon(
            onPressed: () async {
              final uri = Uri(scheme: 'mailto', path: _supportEmail, queryParameters: {'subject': 'Help with delivery ${stop.label}'});
              try {
                final opened = await (widget.launcher ?? launchUrl)(uri);
                if (!opened && mounted) setState(() => _error = 'Could not open email. Contact $_supportEmail when connected.');
              } catch (_) {
                if (mounted) setState(() => _error = 'Could not open email. Contact $_supportEmail when connected.');
              }
            },
            icon: const Icon(Icons.email_outlined), label: Text(context.l10n.commonContactSupport),
          )
        else Text(context.l10n.activeDeliverySupportEmailIsUnavailableReconnect),
        if (_supportEmail != null) Text(context.l10n.activeDeliveryYourEmailAppNeedsA),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 4),
      StageTimeline(stage: stage),
      const SizedBox(height: 14),
      _place(
        icon: toPickupLeg ? Icons.storefront_rounded : Icons.home_rounded,
        title: toPickupLeg ? (stop.pickupContactName ?? 'Pickup') : stop.customerName,
        address: toPickupLeg ? stop.pickupAddress : stop.dropoffAddress,
      ),
      if (stage == DeliveryStage.atPickup && stop.arrivedPickupAt != null)
        _timerRow(Icons.timer_outlined, 'Waiting at pickup', DateTime.now().difference(stop.arrivedPickupAt!)),
      if (stage == DeliveryStage.atDropoff && stop.arrivedDropoffAt != null)
        _customerWaitRow(stop),
      const SizedBox(height: 10),
      Row(
        children: [
          FlowAction(
            icon: Icons.navigation_rounded,
            label: context.l10n.activeDeliveryNavigate,
            highlight: stage == DeliveryStage.toPickup || stage == DeliveryStage.toDropoff,
            onTap: (toPickupLeg ? stop.pickup : stop.dropoff) == null ? null : () => _navigate(job, stop),
          ),
          FlowAction(
            icon: Icons.call_rounded,
            label: toPickupLeg ? 'Call store' : 'Call',
            onTap: (toPickupLeg ? stop.pickupContactPhone : stop.customerPhone)?.isNotEmpty == true
                ? () => _call(stop, store: toPickupLeg)
                : null,
          ),
          FlowAction(
            icon: Icons.chat_bubble_outline_rounded,
            label: context.l10n.activeDeliveryChat,
            onTap: toPickupLeg || _unconfirmed ? null : () => _openChat(stop),
          ),
          FlowAction(
            icon: Icons.copy_rounded,
            label: context.l10n.activeDeliveryOrder,
            onTap: stop.orderNumber == null
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: stop.orderNumber!));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.activeDeliveryOrderNumberCopied)));
                  },
          ),
        ],
      ),
      if (stage == DeliveryStage.atPickup && stop.items.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(context.l10n.activeDeliveryCheckTheOrder, style: TextStyle(fontFamily: 'Boing', fontSize: 16, color: riderInk)),
        for (var i = 0; i < stop.items.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            activeColor: riderAccent,
            value: _checked.contains('${stop.id}:$i'),
            onChanged: (v) => setState(() => v == true ? _checked.add('${stop.id}:$i') : _checked.remove('${stop.id}:$i')),
            title: Text('${stop.items[i].quantity} × ${stop.items[i].name}', style: const TextStyle(color: riderInk)),
          ),
      ],
      if (_error != null) ...[const SizedBox(height: 12), FlowNotice(_error!)],
      const SizedBox(height: 16),
      ..._primary(job, stop, inRange, allowed),
    ];
    return (header: header, body: body);
  }

  List<Widget> _primary(DeliveryJob job, DeliveryStop stop, bool inRange, int allowed) {
    if (_unconfirmed) return [const FlowNotice('Delivery actions are unavailable until the current status is confirmed.')];
    final farHint = 'Get within $allowed m to continue';
    switch (stop.stage) {
      case DeliveryStage.toPickup:
        return [
          SlideToConfirm(
            label: actionTitle(stop.stage),
            enabled: inRange,
            busy: _busy,
            hint: farHint,
            onConfirmed: () => _act(() => widget.gateway.arrivedAtPickup(stop)),
          ),
        ];
      case DeliveryStage.atPickup:
        final allChecked = stop.items.isEmpty ||
            List.generate(stop.items.length, (i) => '${stop.id}:$i').every(_checked.contains);
        return [
          SlideToConfirm(
            label: job.isBatch ? 'Confirm pickup (${job.stops.length} orders)' : actionTitle(stop.stage),
            enabled: allChecked && inRange,
            busy: _busy,
            hint: allChecked ? farHint : 'Tick every item to confirm pickup',
            onConfirmed: () => _act(() => widget.gateway.confirmPickup(job, stop)),
          ),
        ];
      case DeliveryStage.toDropoff:
        return [
          SlideToConfirm(
            label: actionTitle(stop.stage),
            enabled: inRange,
            busy: _busy,
            hint: farHint,
            onConfirmed: () => _act(() => widget.gateway.arrivedAtDropoff(stop)),
          ),
        ];
      case DeliveryStage.atDropoff:
        return [
          FilledButton.icon(
            onPressed: _busy ? null : () => _enterCode(stop),
            icon: const Icon(Icons.pin_outlined),
            label: Text(actionTitle(stop.stage)),
            style: FilledButton.styleFrom(
              backgroundColor: riderAccent,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _busy ? null : () => _customerUnavailable(stop),
            style: TextButton.styleFrom(foregroundColor: riderInk, minimumSize: const Size.fromHeight(46)),
            child: Text(context.l10n.activeDeliveryCustomerCanTGiveThe),
          ),
        ];
      default:
        return const [];
    }
  }

  Widget _place({required IconData icon, required String title, required String address}) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: riderSurface, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        Icon(icon, color: riderAccent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: riderInk, fontWeight: FontWeight.w500)),
              Text(address, style: const TextStyle(color: flowMuted, fontSize: 13)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _timerRow(IconData icon, String label, Duration value) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Icon(icon, size: 18, color: flowMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: flowMuted, fontSize: 13),
          ),
        ),
        const SizedBox(width: 8),
        Text(formatClock(value), style: const TextStyle(fontFamily: 'Boing', color: riderInk)),
      ],
    ),
  );

  Widget _customerWaitRow(DeliveryStop stop) {
    final until = stop.arrivedDropoffAt!.add(Duration(seconds: (_config.customerWaitMins * 60).round()));
    final left = until.difference(DateTime.now());
    return left.isNegative
        ? _timerRow(Icons.timer_off_outlined, 'Customer wait time is up', Duration.zero)
        : _timerRow(Icons.timer_outlined, 'Customer wait time left', left);
  }
}

String stageTitle(DeliveryStage stage) => switch (stage) {
  DeliveryStage.toPickup => 'Heading to pickup',
  DeliveryStage.atPickup => 'At pickup',
  DeliveryStage.toDropoff => 'Heading to customer',
  DeliveryStage.atDropoff => 'At drop-off',
  DeliveryStage.delivered => 'Delivery completed',
  DeliveryStage.failed => 'Delivery failed',
  DeliveryStage.interrupted => 'Delivery unavailable',
};

String actionTitle(DeliveryStage stage) => switch (stage) {
  DeliveryStage.toPickup => 'Arrived at pickup',
  DeliveryStage.atPickup => 'Confirm pickup',
  DeliveryStage.toDropoff => 'Arrived at drop-off',
  DeliveryStage.atDropoff => 'Enter delivery code',
  _ => 'Done',
};
