import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'saurimart_navigation.dart';
import 'src/guidance_ui.dart';

export 'src/guidance_ui.dart';
export 'src/licenses.dart';

typedef NavigationFix = ({
  NavigationPoint point,
  double accuracy,
  double speed,
  double heading,
  DateTime timestamp,
});

class SauriMartNavigationView extends StatefulWidget {
  const SauriMartNavigationView({
    super.key,
    required this.provider,
    required this.destination,
    required this.fixes,
    required this.style,
    this.initialFix,
    this.onSessionChanged,
    this.onOpenMapsApp,
  });
  final NavigationRoutingProvider provider;
  final NavigationDestination destination;
  final Stream<NavigationFix> fixes;
  final NavigationFix? initialFix;
  final ValueChanged<NavigationSnapshot>? onSessionChanged;
  final VoidCallback? onOpenMapsApp;
  final String style;
  @override
  State<SauriMartNavigationView> createState() => _GuidanceViewState();
}

class _GuidanceViewState extends State<SauriMartNavigationView> {
  late final navigator = SauriMartNavigator(routingProvider: widget.provider);
  final voice = FlutterTts();
  late final StreamSubscription<NavigationFix> fixes;
  late final StreamSubscription<NavigationSnapshot> changes;
  Timer? deadline;
  NavigationFix? fix;
  MapLibreMapController? map;
  Circle? rider;
  NavigationRoute? drawn;
  NavigationManeuver? spoken;
  final announced = <NavigationVoiceCue>{};
  bool muted = false,
      follow = true,
      ready = false,
      weak = true,
      drawing = false,
      pending = false;
  String? mapError;
  double bearing = 0;

  /// Rider's zoom adjustment, kept while the camera follows.
  double zoomOffset = 0;

  bool get paused =>
      navigator.snapshot.state == NavigationState.error &&
      navigator.snapshot.error is NavigationDisabledException;
  @override
  void initState() {
    super.initState();
    changes = navigator.updates.listen(_changed);
    fixes = widget.fixes.listen(
      _location,
      onError: (_) => _lost(),
      onDone: _lost,
    );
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
    final age = DateTime.now().difference(next.timestamp);
    if (fix != null && !next.timestamp.isAfter(fix!.timestamp)) return;
    if (age > const Duration(seconds: 30) ||
        age.isNegative ||
        !next.accuracy.isFinite ||
        next.accuracy < 0 ||
        next.accuracy > 50) {
      _lost();
      return;
    }
    fix = next;
    if (next.speed >= 1.5 && next.heading >= 0 && next.heading < 360) {
      bearing = next.heading;
    }
    deadline?.cancel();
    deadline = Timer(const Duration(seconds: 30), _lost);
    setState(() => weak = false);
    if (navigator.snapshot.state == NavigationState.idle) {
      unawaited(navigator.preview(next.point, widget.destination));
    } else {
      unawaited(
        navigator.updateLocation(next.point, accuracyMeters: next.accuracy),
      );
    }
    _render();
  }

  void _changed(NavigationSnapshot value) {
    if (!mounted) return;
    widget.onSessionChanged?.call(value);
    setState(() {});
    if (value.state == NavigationState.rerouting) {
      spoken = null;
      announced.clear();
      unawaited(_silence());
    }
    if (value.state == NavigationState.arrived) {
      unawaited(_say('You have arrived'));
    }
    final stops = value.reachedWaypoints;
    if (stops.isNotEmpty && !weak) {
      unawaited(_say('Approaching ${stops.map((s) => s.label).join(', then ')}'));
    }
    if (value.state == NavigationState.error) {
      unawaited(_silence());
      if (value.error is NavigationDisabledException) {
        // Remote kill switch: stop guiding, no retries, offer the maps app.
        unawaited(_say('SauriMart Navigation is paused. Use your maps app.'));
      }
    }
    final progress = value.progress;
    if (value.state == NavigationState.guiding && progress == null) {
      unawaited(_silence());
    }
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
    _render();
  }

  LatLng _point(NavigationPoint p) => LatLng(p.latitude, p.longitude);
  Future<void> _overview() async {
    final shape = navigator.snapshot.route?.geometry;
    if (shape == null || shape.isEmpty) return;
    final bounds = LatLngBounds(
      southwest: LatLng(
        shape.map((v) => v.latitude).reduce(math.min),
        shape.map((v) => v.longitude).reduce(math.min),
      ),
      northeast: LatLng(
        shape.map((v) => v.latitude).reduce(math.max),
        shape.map((v) => v.longitude).reduce(math.max),
      ),
    );
    await map?.animateCamera(
      CameraUpdate.newLatLngBounds(
        bounds,
        left: 50,
        top: 100,
        right: 50,
        bottom: 140,
      ),
    );
  }

  Future<void> _render() async {
    if (!ready || map == null || !mounted) return;
    if (drawing) {
      pending = true;
      return;
    }
    drawing = true;
    try {
      do {
        pending = false;
        final controller = map!,
            snapshot = navigator.snapshot,
            route = snapshot.route;
        if (route != null && route != drawn) {
          await controller.clearLines();
          if (!mounted) return;
          await controller.addLine(
            LineOptions(
              geometry: route.geometry.map(_point).toList(),
              lineColor: '#ED681A',
              lineWidth: 7,
            ),
          );
          if (!mounted) return;
          if (drawn == null) {
            // Every stop of a multi-stop route, else the single destination.
            final stops = route.waypoints.isEmpty
                ? [widget.destination.point]
                : [for (final w in route.waypoints) w.point];
            for (final stop in stops) {
              await controller.addCircle(
                CircleOptions(
                  geometry: _point(stop),
                  circleColor: '#102641',
                  circleRadius: 9,
                  circleStrokeColor: '#FFFFFF',
                  circleStrokeWidth: 3,
                ),
              );
              if (!mounted) return;
            }
          }
          drawn = route;
          if (snapshot.state == NavigationState.ready && mounted) {
            await _overview();
          }
        }
        final current = fix;
        if (current != null && mounted) {
          // On route, show the fix snapped to the line and turn the camera
          // with the road (Ferrostar's SnapToRoute course filtering); off
          // route, fall back to the raw fix and GPS heading.
          final progress = snapshot.progress;
          final onRoute = snapshot.state == NavigationState.guiding &&
              snapshot.deviation == NavigationDeviation.none &&
              progress?.snappedPoint != null;
          final shown = onRoute ? progress!.snappedPoint! : current.point;
          final heading = onRoute && progress!.routeBearing != null ? progress.routeBearing! : bearing;
          final options = CircleOptions(
            geometry: _point(shown),
            circleColor: '#116EB2',
            circleRadius: 8,
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 3,
          );
          if (rider == null) {
            rider = await controller.addCircle(options);
          } else {
            await controller.updateCircle(rider!, options);
          }
          if (follow && snapshot.state == NavigationState.guiding && mounted) {
            await controller.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: _point(shown),
                  bearing: heading,
                  tilt: current.speed > 8 ? 50 : 36,
                  zoom: (current.speed > 8 ? 16 : 17) + zoomOffset,
                ),
              ),
            );
          }
        }
      } while (mounted && pending);
    } catch (_) {
      if (mounted) setState(() => mapError = 'Map unavailable');
    } finally {
      drawing = false;
    }
  }

  @override
  void dispose() {
    deadline?.cancel();
    unawaited(fixes.cancel());
    unawaited(changes.cancel());
    unawaited(navigator.dispose());
    unawaited(_silence());
    super.dispose();
  }

  ({IconData icon, String title, String? subtitle}) _card(NavigationSnapshot s) {
    final p = s.progress;
    final label = widget.destination.label;
    if (mapError != null) {
      return (icon: Icons.map_outlined, title: 'Map unavailable', subtitle: 'Use your maps app for this trip.');
    }
    if (paused) {
      return (icon: Icons.pause_circle_outline, title: 'Navigation paused', subtitle: 'Use your maps app for this trip.');
    }
    if (weak && s.state != NavigationState.arrived) {
      return (icon: Icons.gps_not_fixed, title: 'Searching for GPS', subtitle: 'Finding an accurate location');
    }
    return switch (s.state) {
      NavigationState.ready => (icon: Icons.route, title: 'Route preview', subtitle: label),
      NavigationState.arrived => (icon: Icons.sports_score, title: 'Arrived', subtitle: label),
      NavigationState.rerouting => (icon: Icons.alt_route, title: 'Finding a new route', subtitle: null),
      NavigationState.error => (icon: Icons.error_outline, title: 'Route unavailable', subtitle: 'Check your connection and try again.'),
      NavigationState.guiding when p != null => (
        icon: maneuverIcon(p.maneuver.type, p.maneuver.modifier),
        title: formatGuidanceDistance(p.distanceToManeuver),
        subtitle: p.maneuver.stopLabel ?? p.maneuver.streetName ?? p.maneuver.instruction,
      ),
      NavigationState.guiding => (icon: Icons.my_location, title: 'Checking route position', subtitle: null),
      _ => (icon: Icons.route, title: 'Calculating route', subtitle: label),
    };
  }

  void _zoom(double delta) {
    zoomOffset = (zoomOffset + delta).clamp(-4.0, 3.0);
    if (follow && navigator.snapshot.state == NavigationState.guiding) {
      _render();
    } else {
      unawaited(map?.animateCamera(delta > 0 ? CameraUpdate.zoomIn() : CameraUpdate.zoomOut()));
    }
  }

  void _retry() {
    final current = fix;
    if (current != null) unawaited(navigator.preview(current.point, widget.destination));
  }

  @override
  Widget build(BuildContext context) {
    final s = navigator.snapshot, p = s.progress;
    final card = _card(s);
    final guiding = s.state == NavigationState.guiding;
    final showMetrics = !weak && !paused && (s.state == NavigationState.ready || p != null);
    final duration = showMetrics ? (p?.remainingDuration ?? s.route?.duration) : null;
    final distance = showMetrics ? (p?.remainingMeters ?? s.route?.distanceMeters) : null;
    final road = guiding && !weak ? p?.current?.streetName : null;
    final limit = guiding && !weak ? p?.speedLimit : null;
    final mapsApp = widget.onOpenMapsApp;
    final canRetry = s.state == NavigationState.error && !paused && !weak && fix != null;
    final offerMapsApp = mapsApp != null && (paused || mapError != null || s.state == NavigationState.error);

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

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: MapLibreMap(
              styleString: widget.style,
              initialCameraPosition: CameraPosition(
                target: _point(widget.destination.point),
                zoom: 15,
              ),
              compassEnabled: false,
              onMapCreated: (c) => map = c,
              onStyleLoadedCallback: () {
                ready = true;
                _render();
              },
              onCameraMoveStarted: (reason) {
                if (reason == CameraMoveReason.gesture) follow = false;
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: GuidanceInstructionCard(
                        icon: card.icon,
                        title: card.title,
                        subtitle: card.subtitle,
                        action: cardAction,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (limit != null) GuidanceSpeedLimit(limit: limit),
                        const Spacer(),
                        Column(
                          children: [
                            if (guiding)
                              GuidanceControl(
                                icon: muted ? Icons.volume_off : Icons.volume_up,
                                tooltip: muted ? 'Unmute voice' : 'Mute voice',
                                onPressed: () {
                                  setState(() => muted = !muted);
                                  if (muted) unawaited(_silence());
                                },
                              ),
                            const Spacer(),
                            GuidanceZoom(onZoomIn: () => _zoom(1), onZoomOut: () => _zoom(-1)),
                            if (guiding) ...[
                              const SizedBox(height: 12),
                              GuidanceControl(
                                icon: follow ? Icons.route : Icons.navigation,
                                tooltip: follow ? 'Route overview' : 'Recenter',
                                onPressed: () {
                                  setState(() => follow = !follow);
                                  unawaited(follow ? _render() : _overview());
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (road != null) ...[
                    const SizedBox(height: 12),
                    Center(child: GuidanceRoadPill(name: road)),
                  ],
                  if (guiding || s.state == NavigationState.ready) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: GuidanceAccuracyChip(accuracyMeters: fix?.accuracy, weak: weak),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (s.state == NavigationState.ready && !weak && mapError == null) ...[
                    SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: navigator.startGuidance,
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
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Return to delivery', style: TextStyle(fontSize: 18)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  GuidanceTripBar(
                    remaining: duration,
                    distanceMeters: distance,
                    onClose: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
