import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'saurimart_navigation.dart';
import 'src/guidance_ui.dart';
import 'src/map_scene.dart';
import 'src/maplibre_scene_map.dart';

export 'src/guidance_ui.dart';
export 'src/licenses.dart';
export 'src/map_scene.dart';
export 'src/maplibre_scene_map.dart' show NavigationMapBuilder, NavigationMapCallbacks, MapLibreSceneMap;

typedef NavigationFix = ({
  NavigationPoint point,
  double accuracy,
  double speed,
  double heading,
  DateTime timestamp,
});

/// Turn-by-turn guidance screen: map, turn card with lanes and "Then",
/// speed and limit, voice, and trip bar.
///
/// With [startImmediately] guidance begins as soon as the route arrives, like
/// Google Navigation; otherwise a route preview with "Start navigation" is
/// shown first. On arrival [onArrived] is called once; without it the screen
/// shows "Return to delivery".
class SauriMartNavigationView extends StatefulWidget {
  const SauriMartNavigationView({
    super.key,
    required this.provider,
    required this.destination,
    required this.fixes,
    required this.style,
    this.nightStyle,
    this.initialFix,
    this.onSessionChanged,
    this.onOpenMapsApp,
    this.startImmediately = false,
    this.onArrived,
    this.onClose,
    this.mapBuilder,
    this.night,
    this.clock,
    this.keepScreenOn = true,
    this.routeRetryDelays = const [Duration(seconds: 2), Duration(seconds: 5)],
    this.onUseOtherNavigation,
    this.otherNavigationLabel = 'Continue in Google Navigation',
  });
  final NavigationRoutingProvider provider;
  final NavigationDestination destination;
  final Stream<NavigationFix> fixes;
  final NavigationFix? initialFix;
  final ValueChanged<NavigationSnapshot>? onSessionChanged;
  final VoidCallback? onOpenMapsApp;

  /// MapLibre style URL, and an optional dark style for night.
  final String style;
  final String? nightStyle;
  final bool startImmediately;
  final VoidCallback? onArrived;

  /// End navigation; defaults to closing the screen.
  final VoidCallback? onClose;

  /// Replaces the MapLibre map, for previews and tests.
  final NavigationMapBuilder? mapBuilder;

  /// Forces the day or night look; defaults to the system setting.
  final bool? night;

  /// For tests; defaults to the current time.
  final DateTime Function()? clock;

  /// Keeps the display on while guiding.
  final bool keepScreenOn;

  /// Waits before automatic retries of a failed first route.
  final List<Duration> routeRetryDelays;

  /// Offered, with the maps app, once [fallbackAfterFailures] reroutes in a
  /// row have failed. Null hides the option.
  final VoidCallback? onUseOtherNavigation;
  final String otherNavigationLabel;

  static const fallbackAfterFailures = 3;

  @override
  State<SauriMartNavigationView> createState() => _GuidanceViewState();
}

class _GuidanceViewState extends State<SauriMartNavigationView> {
  late final navigator = SauriMartNavigator(
    routingProvider: widget.provider,
    clock: widget.clock,
    previewRetryDelays: widget.routeRetryDelays,
  );
  int rerouteFailures = 0;
  bool fallbackOffered = false;
  final voice = FlutterTts();
  late final StreamSubscription<NavigationFix> fixes;
  late final StreamSubscription<NavigationSnapshot> changes;
  Timer? deadline;
  NavigationFix? fix;
  NavigationManeuver? spoken;
  final announced = <NavigationVoiceCue>{};
  bool muted = false, weak = true, started = false, arrivalReported = false;
  NavigationCameraMode? chosenCamera;
  String? mapError;
  double bearing = 0;

  /// Accuracy of the last fix refused as too poor, for the marker halo.
  double? weakAccuracy;

  /// Last progress on [lastProgressRoute], for the trip bar while off route.
  NavigationProgress? lastProgress;
  NavigationRoute? lastProgressRoute;

  /// Rider's zoom adjustment, kept while the camera follows.
  double zoomOffset = 0;

  DateTime now() => (widget.clock ?? DateTime.now)();

  bool get paused =>
      navigator.snapshot.state == NavigationState.error && navigator.snapshot.error is NavigationDisabledException;

  @override
  void initState() {
    super.initState();
    if (widget.keepScreenOn) unawaited(WakelockPlus.enable().catchError((_) {}));
    changes = navigator.updates.listen(_changed);
    fixes = widget.fixes.listen(_location, onError: (_) => _lost(), onDone: _lost);
    if (widget.initialFix case final first?) _location(first);
  }

  void _lost() {
    if (!mounted) return;
    setState(() => weak = true);
    unawaited(_silence());
  }

  Future<void> _silence() async {
    try {
      await voice.stop();
    } catch (_) {}
  }

  Future<void> _say(String words) async {
    if (muted) return;
    try {
      await voice.speak(words, focus: true);
    } catch (_) {
      if (mounted) setState(() => muted = true);
    }
  }

  void _location(NavigationFix next) {
    final age = now().difference(next.timestamp);
    if (fix != null && !next.timestamp.isAfter(fix!.timestamp)) return;
    if (age > const Duration(seconds: 30) ||
        age.isNegative ||
        !next.accuracy.isFinite ||
        next.accuracy < 0 ||
        next.accuracy > 50) {
      // Keep the last position for the grey marker, but stop guiding on it.
      if (next.accuracy.isFinite && next.accuracy >= 0) {
        fix ??= next;
        weakAccuracy = next.accuracy;
      }
      _lost();
      return;
    }
    fix = next;
    weakAccuracy = null;
    if (next.speed >= 1.5 && next.heading >= 0 && next.heading < 360) bearing = next.heading;
    deadline?.cancel();
    deadline = Timer(const Duration(seconds: 30), _lost);
    setState(() => weak = false);
    if (navigator.snapshot.state == NavigationState.idle) {
      unawaited(navigator.preview(
        next.point,
        widget.destination,
        course: NavigationCourse.fromFix(heading: next.heading, speed: next.speed),
      ));
    } else {
      unawaited(navigator.updateLocation(
        next.point,
        accuracyMeters: next.accuracy,
        heading: next.heading,
        speed: next.speed,
      ));
    }
  }

  void _changed(NavigationSnapshot value) {
    if (!mounted) return;
    widget.onSessionChanged?.call(value);
    setState(() {});
    if (value.state == NavigationState.ready && widget.startImmediately && !started) {
      // The navigator is still delivering this update; start on the next turn.
      scheduleMicrotask(() {
        if (mounted && navigator.snapshot.state == NavigationState.ready) _start();
      });
    }
    if (value.state == NavigationState.rerouting && value.rerouteFailures == 0) {
      spoken = null;
      announced.clear();
      unawaited(_silence());
      unawaited(_say('Rerouting'));
    }
    _rerouteFailed(value.rerouteFailures);
    if (value.state == NavigationState.arrived && !arrivalReported) {
      arrivalReported = true;
      unawaited(_say('You have arrived at ${widget.destination.label}'));
      widget.onArrived?.call();
    }
    final stops = value.reachedWaypoints;
    if (stops.isNotEmpty && !weak) {
      unawaited(_say('Approaching ${stops.map((s) => s.label).join(', then ')}'));
    }
    if (value.state == NavigationState.error) {
      unawaited(_silence());
      if (value.error is NavigationDisabledException) {
        unawaited(_say('SauriMart Navigation is paused. Use your maps app.'));
      }
    }
    final progress = value.progress;
    if (value.state == NavigationState.guiding && progress == null) unawaited(_silence());
    final cue = progress?.voiceCue;
    if (!weak && cue != null) {
      if (announced.add(cue)) unawaited(_say(cue.text));
      spoken = progress!.maneuver;
    } else if (!weak &&
        progress != null &&
        progress.maneuver != spoken &&
        progress.distanceToManeuver <= math.max(40, (fix?.speed ?? 0) * 8)) {
      spoken = progress.maneuver;
      unawaited(_say(progress.maneuver.instruction));
    }
  }

  /// A failed reroute keeps the old route: say so once, and after a few
  /// failures offer another way to get there.
  void _rerouteFailed(int failures) {
    final previous = rerouteFailures;
    rerouteFailures = failures;
    if (failures == 0) {
      fallbackOffered = false;
      return;
    }
    if (previous == 0) unawaited(_say("Couldn't find a new route. Keep going."));
    if (failures >= SauriMartNavigationView.fallbackAfterFailures && !fallbackOffered) {
      fallbackOffered = true;
      scheduleMicrotask(() {
        if (mounted) unawaited(_offerFallback());
      });
    }
  }

  Future<void> _offerFallback() async {
    final other = widget.onUseOtherNavigation, mapsApp = widget.onOpenMapsApp;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        key: const Key('guidance-fallback'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Route unavailable', style: Theme.of(sheet).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text("SauriMart can't find a new route right now. You can keep going on the old one or switch."),
              const SizedBox(height: 16),
              if (other != null)
                FilledButton(onPressed: () => Navigator.pop(sheet, 'other'), child: Text(widget.otherNavigationLabel)),
              if (mapsApp != null)
                OutlinedButton(onPressed: () => Navigator.pop(sheet, 'maps'), child: const Text('Open maps app')),
              TextButton(onPressed: () => Navigator.pop(sheet), child: const Text('Keep trying')),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'other') other?.call();
    if (choice == 'maps') mapsApp?.call();
  }

  void _start() {
    started = true;
    chosenCamera = null;
    navigator.startGuidance();
  }

  @override
  void dispose() {
    deadline?.cancel();
    unawaited(fixes.cancel());
    unawaited(changes.cancel());
    unawaited(navigator.dispose());
    unawaited(_silence());
    if (widget.keepScreenOn) unawaited(WakelockPlus.disable().catchError((_) {}));
    super.dispose();
  }

  // ── Scene ──────────────────────────────────────────────────────────────

  NavigationCameraMode get _cameraMode {
    final state = navigator.snapshot.state;
    final guiding = state == NavigationState.guiding || state == NavigationState.rerouting;
    if (!guiding) return chosenCamera == NavigationCameraMode.free ? NavigationCameraMode.free : NavigationCameraMode.overview;
    return chosenCamera ?? NavigationCameraMode.follow;
  }

  NavigationMapScene _scene(bool night, {required bool landscape}) {
    final s = navigator.snapshot, p = s.progress, route = s.route;
    final current = fix;
    final onRoute = s.state == NavigationState.guiding &&
        s.deviation == NavigationDeviation.none &&
        p?.snappedPoint != null &&
        !weak;
    final puck = onRoute ? p!.snappedPoint! : current?.point;
    final heading = onRoute && p!.routeBearing != null ? p.routeBearing! : bearing;
    final speed = current?.speed ?? 0;
    // On arrival the whole route is behind the rider.
    final arrived = s.state == NavigationState.arrived && route != null;

    final remainingKeys = {for (final w in s.remainingWaypoints) w.key};
    var dropoff = 0;
    final multiStop = route != null && route.waypoints.isNotEmpty;
    final dropoffs = multiStop ? route.waypoints.where((w) => w.kind != 'pickup').length : 0;
    final stops = multiStop
        ? [
            for (final w in route.waypoints)
              NavigationMapStop(
                point: w.point,
                label: w.label,
                kind: w.kind,
                number: w.kind == 'pickup' || dropoffs < 2 ? null : ++dropoff,
                // The engine passes a stop within 100 m; it still shows as the
                // goal until the rider is guided past it.
                reached: !remainingKeys.contains(w.key) && p?.maneuver.stopLabel != w.label,
              ),
          ]
        : [NavigationMapStop(point: widget.destination.point, label: widget.destination.label)];

    return NavigationMapScene(
      route: route?.geometry ?? const [],
      splitSegment: onRoute ? p!.snappedSegment : (arrived ? route.geometry.length - 2 : null),
      splitPoint: onRoute ? p!.snappedPoint : (arrived ? route.geometry.last : null),
      stops: stops,
      puck: puck,
      puckBearing: heading,
      puckAccuracyMeters: weak ? (weakAccuracy ?? current?.accuracy) : current?.accuracy,
      puckWeak: weak,
      camera: _cameraMode,
      cameraTarget: puck ?? widget.destination.point,
      cameraBearing: heading,
      // Closer in slow traffic and near a turn, further out at speed.
      zoom: ((speed > 12 ? 16.0 : speed > 6 ? 16.6 : 17.2) +
              (p != null && p.distanceToManeuver < 150 ? 0.6 : 0) +
              zoomOffset)
          .clamp(3.0, 20.0),
      tilt: speed > 6 ? 50 : 40,
      night: night,
      // Landscape keeps the left side for the turn card, like Google.
      followAnchor: landscape ? const Offset(0.74, 0.62) : const Offset(0.5, navigationFollowAnchor),
    );
  }

  // ── Chrome ─────────────────────────────────────────────────────────────

  ({IconData icon, String title, String? subtitle, bool filled}) _card(NavigationSnapshot s) {
    final p = s.progress;
    final label = widget.destination.label;
    if (mapError != null) {
      return (icon: Icons.map_outlined, title: 'Map unavailable', subtitle: 'Use your maps app for this trip.', filled: false);
    }
    if (paused) {
      return (icon: Icons.pause_circle_outline, title: 'Navigation paused', subtitle: 'Use your maps app for this trip.', filled: false);
    }
    if (weak && s.state != NavigationState.arrived) {
      return (icon: Icons.gps_not_fixed, title: 'Searching for GPS', subtitle: 'Finding an accurate location', filled: false);
    }
    return switch (s.state) {
      NavigationState.ready => (icon: Icons.route, title: 'Route preview', subtitle: label, filled: false),
      NavigationState.arrived => (icon: Icons.sports_score, title: 'You have arrived', subtitle: label, filled: true),
      NavigationState.rerouting => (
          icon: Icons.alt_route,
          title: 'Rerouting…',
          subtitle: s.rerouteFailures > 0 ? 'Trying again' : 'Finding a new route',
          filled: true,
        ),
      NavigationState.error => (icon: Icons.error_outline, title: 'Route unavailable', subtitle: 'Check your connection and try again.', filled: false),
      NavigationState.guiding when p != null => (
          icon: maneuverIcon(p.maneuver.type, p.maneuver.modifier),
          title: formatGuidanceDistance(p.distanceToManeuver),
          subtitle: p.maneuver.stopLabel ?? p.maneuver.streetName ?? p.maneuver.instruction,
          filled: true,
        ),
      NavigationState.guiding when s.rerouteFailures > 0 => (
          icon: Icons.wifi_off,
          title: 'No new route yet',
          subtitle: 'Keep going, retrying…',
          filled: true,
        ),
      // Off the route (or not on it yet): say how far it is, so the rider
      // knows which way to go instead of waiting on the app.
      NavigationState.guiding when s.deviation == NavigationDeviation.offRoute => (
          icon: Icons.my_location,
          title: 'Head to the route',
          subtitle: switch (s.distanceToRouteMeters) {
            final d? when d.isFinite => '${formatGuidanceDistance(d)} away · rerouting if you keep going',
            _ => 'Rerouting if you keep going',
          },
          filled: true,
        ),
      // Guidance has just started (or a new route arrived): the next fix places the rider.
      NavigationState.guiding => (icon: Icons.navigation, title: 'Starting guidance', subtitle: label, filled: true),
      _ => (icon: Icons.route, title: 'Calculating route…', subtitle: label, filled: false),
    };
  }

  /// "Then" when the maneuver after the next one follows closely.
  NavigationManeuver? _then(NavigationSnapshot s) {
    final p = s.progress, route = s.route;
    final next = p?.following;
    if (p == null || next == null || route == null || weak) return null;
    // Nothing comes "then" an arrival: the stop is the goal.
    if (p.maneuver.type == 'arrive' || p.maneuver.stopLabel != null) return null;
    final offsets = route.geometryOffsets;
    final gap = offsets[next.geometryIndex] - offsets[p.maneuver.geometryIndex];
    return gap <= 250 ? next : null;
  }

  void _zoom(double delta) {
    setState(() => zoomOffset = (zoomOffset + delta).clamp(-5.0, 3.0));
  }

  void _retry() {
    final current = fix;
    if (current != null) {
      unawaited(navigator.preview(
        current.point,
        widget.destination,
        course: NavigationCourse.fromFix(heading: current.heading, speed: current.speed),
      ));
    }
  }

  void _close() => widget.onClose != null ? widget.onClose!() : Navigator.maybePop(context);

  @override
  Widget build(BuildContext context) {
    final night = widget.night ?? MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final s = navigator.snapshot, p = s.progress;
    final card = _card(s);
    final guiding = s.state == NavigationState.guiding;
    if (p != null) {
      lastProgress = p;
      lastProgressRoute = s.route;
    }
    // Off the route there is no fresh progress; keep the last countdown on
    // this route (or the route's totals) rather than blank dashes.
    final known = p ?? (identical(lastProgressRoute, s.route) ? lastProgress : null);
    final showMetrics = !weak &&
        !paused &&
        (s.state == NavigationState.ready ||
            s.state == NavigationState.rerouting ||
            (s.state == NavigationState.guiding && s.route != null));
    final duration = showMetrics ? (known?.remainingDuration ?? s.route?.duration) : null;
    final distance = showMetrics ? (known?.remainingMeters ?? s.route?.distanceMeters) : null;
    final road = guiding && !weak ? p?.current?.streetName : null;
    final limit = guiding && !weak ? p?.speedLimit : null;
    final speed = guiding && !weak ? fix?.speed : null;
    final lanes = guiding && !weak && p != null && p.distanceToManeuver <= 500 ? p.maneuver.lanes : const <NavigationLane>[];
    final then = guiding ? _then(s) : null;
    final mapsApp = widget.onOpenMapsApp;
    final canRetry = s.state == NavigationState.error && !paused && !weak && fix != null;
    final offerMapsApp = mapsApp != null && (paused || mapError != null || s.state == NavigationState.error);
    final camera = _cameraMode;
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height * 1.2;
    final scene = _scene(night, landscape: landscape);
    final callbacks = NavigationMapCallbacks(
      onUserGesture: () {
        if (mounted && chosenCamera != NavigationCameraMode.free) setState(() => chosenCamera = NavigationCameraMode.free);
      },
      onUnavailable: () {
        if (mounted) setState(() => mapError = 'Map unavailable');
      },
    );

    final Widget? cardAction = offerMapsApp || canRetry
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (offerMapsApp)
                FilledButton.icon(
                  onPressed: mapsApp,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open maps app'),
                ),
              if (canRetry) OutlinedButton(onPressed: _retry, child: const Text('Retry')),
            ],
          )
        : null;

    final map = widget.mapBuilder?.call(context, scene, callbacks) ??
        MapLibreSceneMap(style: night ? (widget.nightStyle ?? widget.style) : widget.style, scene: scene, callbacks: callbacks);

    final turnCard = GuidanceInstructionCard(
      icon: card.icon,
      title: card.title,
      subtitle: card.subtitle,
      action: cardAction,
      filled: card.filled,
      lanes: lanes,
      laneModifier: p?.maneuver.modifier,
      thenIcon: then == null ? null : maneuverIcon(then.type, then.modifier),
      thenLabel: then?.streetName ?? then?.instruction,
    );

    final controls = LayoutBuilder(builder: (context, constraints) {
      final mute = guiding
          ? GuidanceControl(
              icon: muted ? Icons.volume_off : Icons.volume_up,
              tooltip: muted ? 'Unmute voice' : 'Mute voice',
              onPressed: () {
                setState(() => muted = !muted);
                if (muted) unawaited(_silence());
              },
            )
          : null;
      final lower = [
        GuidanceZoom(onZoomIn: () => _zoom(1), onZoomOut: () => _zoom(-1)),
        if (guiding) ...[
          const SizedBox(height: 12),
          GuidanceControl(
            icon: camera == NavigationCameraMode.overview ? Icons.navigation : Icons.route,
            tooltip: camera == NavigationCameraMode.overview ? 'Recenter' : 'Route overview',
            onPressed: () => setState(() =>
                chosenCamera = camera == NavigationCameraMode.overview ? null : NavigationCameraMode.overview),
          ),
        ],
      ];
      // Short screens: stack the controls and let them scroll.
      if (constraints.maxHeight < 290) {
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [?mute, if (mute != null) const SizedBox(height: 12), ...lower],
          ),
        );
      }
      return Column(children: [?mute, const Spacer(), ...lower]);
    });

    final freeMap = camera == NavigationCameraMode.free && guiding;
    final speedRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (freeMap)
          GuidanceRecenter(onPressed: () => setState(() => chosenCamera = null))
        else ...[
          if (limit != null) ...[GuidanceSpeedLimit(limit: limit), const SizedBox(width: 8)],
          if (speed != null && speed >= 0) GuidanceSpeedometer(metersPerSecond: speed, limit: limit),
        ],
      ],
    );
    final roadPill = road == null || freeMap ? null : GuidanceRoadPill(name: road);
    final accuracyChip = weak && s.state != NavigationState.arrived || (fix?.accuracy ?? 0) > 20
        ? GuidanceAccuracyChip(accuracyMeters: fix?.accuracy, weak: weak)
        : null;

    final actions = [
      if (s.state == NavigationState.ready && !weak && mapError == null && !widget.startImmediately) ...[
        SizedBox(
          height: 56,
          child: FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.navigation),
            label: const Text('Start navigation', style: TextStyle(fontSize: 18)),
          ),
        ),
        const SizedBox(height: 10),
      ],
      if (s.state == NavigationState.arrived) ...[
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: widget.onArrived ?? _close,
            child: const Text('Return to delivery', style: TextStyle(fontSize: 18)),
          ),
        ),
        const SizedBox(height: 10),
      ],
    ];
    final tripBar = GuidanceTripBar(remaining: duration, distanceMeters: distance, onClose: _close, now: now());

    // Portrait: card on top, controls on the right, trip bar below.
    // Landscape: card, speed and trip bar in a left panel; map on the right.
    final Widget chrome = landscape
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: math.min(400, size.width * 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: Align(alignment: Alignment.topLeft, child: SingleChildScrollView(child: turnCard))),
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerLeft, child: speedRow),
                    const SizedBox(height: 8),
                    ...actions,
                    tripBar,
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Expanded(child: Align(alignment: Alignment.topRight, child: controls)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: Center(child: roadPill)),
                        ?accuracyChip,
                      ],
                    ),
                  ],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: turnCard)),
              const SizedBox(height: 12),
              Expanded(child: Align(alignment: Alignment.topRight, child: controls)),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  speedRow,
                  const SizedBox(width: 8),
                  Expanded(child: roadPill == null ? const SizedBox.shrink() : Center(child: roadPill)),
                  ?accuracyChip,
                ],
              ),
              const SizedBox(height: 10),
              ...actions,
              tripBar,
            ],
          );

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(platformBrightness: night ? Brightness.dark : Brightness.light),
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: map),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 8, 12, landscape ? 8 : 12),
                child: chrome,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
