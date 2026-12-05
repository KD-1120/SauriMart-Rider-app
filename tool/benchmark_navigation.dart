import 'dart:io';

import 'package:saurimart_navigation/saurimart_navigation.dart';

// Measures CPU time for a synthetic route. It never sends a rider position.
class _FixedRoad implements NavigationRoutingProvider {
  _FixedRoad(this.road);
  final NavigationRoute road;
  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {NavigationCourse? course}
  ) async => road;
}

Future<void> main() async {
  final points = List.generate(
    5000,
    (i) => NavigationPoint(5.60 + i * 0.00001, -0.19),
  );
  final road = NavigationRoute(
    geometry: points,
    maneuvers: [
      for (var i = 0; i < points.length; i += 100)
        NavigationManeuver(instruction: 'Continue', geometryIndex: i),
    ],
    distanceMeters: 5559,
    duration: const Duration(minutes: 15),
    provider: 'benchmark',
    isNavigable: true,
  );
  final nav = SauriMartNavigator(routingProvider: _FixedRoad(road));
  await nav.preview(
    points.first,
    NavigationDestination(point: points.last, label: 'Benchmark endpoint'),
  );
  nav.startGuidance();
  final samples = <int>[];
  for (var i = 0; i < 1100; i++) {
    final watch = Stopwatch()..start();
    await nav.updateLocation(points[i * 4], accuracyMeters: 5);
    watch.stop();
    if (nav.snapshot.progress == null) {
      throw StateError('Invalid benchmark progress');
    }
    if (i >= 100) samples.add(watch.elapsedMicroseconds);
  }
  samples.sort();
  stdout.writeln(
    '5000 vertices, 100 warmup fixes, 1000 measured fixes: p50=${samples[499]} us, p95=${samples[949]} us',
  );
  await nav.dispose();
}
