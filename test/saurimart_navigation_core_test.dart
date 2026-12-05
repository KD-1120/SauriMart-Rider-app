import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:saurimart_navigation/saurimart_navigation.dart';

final start = NavigationPoint(5.6, -0.2);
final end = NavigationPoint(5.61, -0.2);
final destination = NavigationDestination(point: end, label: 'Pickup');

NavigationRoute testRoute({bool navigable = true}) => NavigationRoute(
  geometry: [start, end],
  maneuvers: [
    const NavigationManeuver(instruction: 'Continue', geometryIndex: 0),
  ],
  distanceMeters: 1112,
  duration: const Duration(minutes: 3),
  provider: 'test',
  isNavigable: navigable,
);

class Provider implements NavigationRoutingProvider {
  int calls = 0;
  bool navigable = true;
  Completer<NavigationRoute>? pending;
  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {NavigationCourse? course}
  ) {
    calls++;
    return pending?.future ?? Future.value(routeResult());
  }

  NavigationRoute routeResult() => testRoute(navigable: navigable);
}

class FixedProvider implements NavigationRoutingProvider {
  FixedProvider(this.result);
  final NavigationRoute result;
  int calls = 0;
  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {NavigationCourse? course}
  ) {
    calls++;
    return Future.value(result);
  }
}

void main() {
  test('rejects non-navigable routes', () async {
    final provider = Provider()..navigable = false;
    final navigator = SauriMartNavigator(routingProvider: provider);
    await navigator.preview(start, destination);
    expect(navigator.snapshot.state, NavigationState.error);
    expect(navigator.startGuidance, throwsStateError);
    await navigator.dispose();
  });

  test(
    'requires consecutive accurate off-route samples and reports arrival',
    () async {
      final provider = Provider();
      final navigator = SauriMartNavigator(routingProvider: provider);
      await navigator.preview(start, destination);
      navigator.startGuidance();
      final far = NavigationPoint(5.605, -0.202);
      await navigator.updateLocation(far, accuracyMeters: 10);
      await navigator.updateLocation(far, accuracyMeters: 100);
      await navigator.updateLocation(far, accuracyMeters: 10);
      expect(provider.calls, 1);
      await navigator.updateLocation(far, accuracyMeters: 10);
      expect(provider.calls, 2);
      expect(navigator.snapshot.state, NavigationState.guiding);
      await navigator.updateLocation(end, accuracyMeters: 10);
      expect(navigator.snapshot.state, NavigationState.arrived);
      await navigator.dispose();
    },
  );

  test('keeps progress on the return leg of an out-and-back route', () async {
    // North 333 m, U-turn, then south on the same road to 5.6005.
    final turn = NavigationPoint(5.603, -0.2);
    final finish = NavigationPoint(5.6005, -0.2);
    final provider = FixedProvider(
      NavigationRoute(
        geometry: [start, turn, finish],
        maneuvers: const [
          NavigationManeuver(instruction: 'Head north', geometryIndex: 0),
          NavigationManeuver(instruction: 'Make a U-turn', geometryIndex: 1),
          NavigationManeuver(instruction: 'Arrive', geometryIndex: 2),
        ],
        distanceMeters: 611,
        duration: const Duration(minutes: 2),
        provider: 'test',
        isNavigable: true,
      ),
    );
    final navigator = SauriMartNavigator(routingProvider: provider);
    await navigator.preview(
      start,
      NavigationDestination(point: finish, label: 'Drop-off'),
    );
    navigator.startGuidance();
    for (final lat in [5.6, 5.601, 5.602, 5.6029, 5.6025]) {
      await navigator.updateLocation(
        NavigationPoint(lat, -0.2),
        accuracyMeters: 5,
      );
    }
    final progress = navigator.snapshot.progress!;
    expect(progress.maneuver.instruction, 'Arrive');
    expect(progress.distanceToManeuver, closeTo(222, 5));
    // Moving south over a point the outbound leg also covers.
    await navigator.updateLocation(
      NavigationPoint(5.602, -0.2),
      accuracyMeters: 5,
    );
    expect(navigator.snapshot.progress!.maneuver.instruction, 'Arrive');
    expect(navigator.snapshot.progress!.distanceToManeuver, closeTo(167, 5));
    expect(provider.calls, 1);
    await navigator.dispose();
  });

  test('recovers progress after a GPS gap without rerouting', () async {
    final far = NavigationPoint(5.62, -0.2);
    final provider = FixedProvider(
      NavigationRoute(
        geometry: [start, far],
        maneuvers: const [
          NavigationManeuver(instruction: 'Continue', geometryIndex: 0),
        ],
        distanceMeters: 2224,
        duration: const Duration(minutes: 5),
        provider: 'test',
        isNavigable: true,
      ),
    );
    final navigator = SauriMartNavigator(routingProvider: provider);
    await navigator.preview(
      start,
      NavigationDestination(point: far, label: 'Drop-off'),
    );
    navigator.startGuidance();
    await navigator.updateLocation(start, accuracyMeters: 5);
    // 1 km later on the same step: progress follows at once.
    await navigator.updateLocation(
      NavigationPoint(5.609, -0.2),
      accuracyMeters: 5,
    );
    expect(navigator.snapshot.progress!.remainingMeters, closeTo(1223, 10));
    await navigator.updateLocation(
      NavigationPoint(5.6095, -0.2),
      accuracyMeters: 5,
    );
    expect(navigator.snapshot.progress!.remainingMeters, closeTo(1168, 10));
    expect(provider.calls, 1);
    await navigator.dispose();
  });

  test('a stopped session ignores a late route response', () async {
    final provider = Provider()..pending = Completer<NavigationRoute>();
    final navigator = SauriMartNavigator(routingProvider: provider);
    final request = navigator.preview(start, destination);
    navigator.stop();
    provider.pending!.complete(testRoute());
    await request;
    expect(navigator.snapshot.state, NavigationState.idle);
    await navigator.dispose();
  });
}
