import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../packages/saurimart_navigation/lib/saurimart_navigation.dart';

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
    NavigationDestination destination,
  ) {
    calls++;
    return pending?.future ?? Future.value(routeResult());
  }

  NavigationRoute routeResult() => testRoute(navigable: navigable);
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
