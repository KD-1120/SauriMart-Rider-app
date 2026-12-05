import 'dart:math' as math;

import 'navigation.dart';
import 'replay.dart';
import 'service_route.dart';

/// What one recorded ride looked like under one [NavigationTuning].
class ReplayOutcome {
  ReplayOutcome({
    required this.tuning,
    required this.reroutes,
    required this.arrived,
    required this.offRouteFixes,
    required this.backwardSteps,
    required this.advanceLagMeters,
    required this.fixes,
  });
  final NavigationTuning tuning;

  /// Reroutes requested. On a ride that followed the route these are false.
  final int reroutes;
  final bool arrived;

  /// Fixes judged completely off route (guidance hidden).
  final int offRouteFixes;

  /// Times the next maneuver went back to an earlier one.
  final int backwardSteps;

  /// For each maneuver passed: metres between the rider and the maneuver
  /// point when guidance moved on. Large values mean late or early advance.
  final List<double> advanceLagMeters;
  final int fixes;

  double get p95LagMeters => _percentile(advanceLagMeters, 0.95);
  double get medianLagMeters => _percentile(advanceLagMeters, 0.5);
}

double _percentile(List<double> values, double p) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  return sorted[math.min(sorted.length - 1, (p * (sorted.length - 1)).round())];
}

class _RecordedRoutes implements NavigationRoutingProvider {
  _RecordedRoutes(this.routes);
  final List<NavigationRoute> routes;
  int calls = 0;
  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {
    NavigationCourse? course,
  }) async {
    // Preview gets the first route; each reroute the next recorded one, or
    // the last when the tuning reroutes more often than the ride did.
    final route = routes[math.min(calls, routes.length - 1)];
    calls++;
    return route;
  }
}

/// Replays [recording] through a fresh navigator with [tuning]. Time comes
/// from the recording, so cooldowns behave as they did on the road.
Future<ReplayOutcome> replayRecording(NavigationRecording recording, NavigationTuning tuning) async {
  final routes = [for (final r in recording.routes) parseDeliveryRoute(r.route)];
  final provider = _RecordedRoutes(routes);
  final start = DateTime.utc(2026);
  var now = start;
  final navigator = SauriMartNavigator(
    routingProvider: provider,
    clock: () => now,
    tuning: tuning,
    previewRetryDelays: const [],
  );
  final first = routes.first;
  final end = first.waypoints.isEmpty ? first.geometry.last : first.waypoints.last.point;
  await navigator.preview(recording.samples.first.point, NavigationDestination(point: end, label: 'End'));
  if (navigator.snapshot.state != NavigationState.ready) {
    throw StateError('Recorded route could not be previewed');
  }
  navigator.startGuidance();

  // Counted from the update stream: a fix that triggers a reroute ends in
  // "guiding" once the new route arrives, but its "rerouting" update carries
  // the deviation.
  var offRoute = 0, backward = 0;
  final watch = navigator.updates.listen((s) {
    if (s.deviation == NavigationDeviation.offRoute) offRoute++;
  });
  final lags = <double>[];
  NavigationManeuver? lastNext;
  NavigationRoute? lastRoute;
  for (final sample in recording.samples) {
    now = start.add(Duration(milliseconds: sample.elapsedMs));
    await navigator.updateLocation(
      sample.point,
      accuracyMeters: sample.accuracy,
      heading: sample.heading,
      speed: sample.speed,
    );
    final s = navigator.snapshot;
    if (s.state == NavigationState.arrived) break;
    final p = s.progress, route = s.route;
    if (p == null || route == null) continue;
    if (!identical(route, lastRoute)) {
      lastRoute = route;
      lastNext = p.maneuver;
      continue;
    }
    final previous = lastNext;
    if (previous != null && !identical(previous, p.maneuver)) {
      final before = route.maneuvers.indexOf(previous), after = route.maneuvers.indexOf(p.maneuver);
      if (after < before) {
        backward++;
      } else {
        lags.add(_metres(sample.point, route.geometry[previous.geometryIndex]));
      }
    }
    lastNext = p.maneuver;
  }
  final outcome = ReplayOutcome(
    tuning: tuning,
    reroutes: math.max(0, provider.calls - 1),
    arrived: navigator.snapshot.state == NavigationState.arrived,
    offRouteFixes: offRoute,
    backwardSteps: backward,
    advanceLagMeters: lags,
    fixes: recording.samples.length,
  );
  await watch.cancel();
  await navigator.dispose();
  return outcome;
}

double _metres(NavigationPoint a, NavigationPoint b) {
  const r = math.pi / 180;
  final x = (b.longitude - a.longitude) * r * math.cos((a.latitude + b.latitude) / 2 * r);
  final y = (b.latitude - a.latitude) * r;
  return 6371000 * math.sqrt(x * x + y * y);
}

/// Candidate settings around Ferrostar's defaults, for motorcycles.
List<NavigationTuning> defaultTuningGrid() => [
  for (final entry in [20.0, 30.0, 45.0])
    for (final exit in [5.0, 10.0])
      for (final offRoute in [40.0, 50.0, 70.0])
        for (final fixes in [2, 3])
          NavigationTuning(entryMeters: entry, exitMeters: exit, offRouteMeters: offRoute, offRouteFixes: fixes),
];
