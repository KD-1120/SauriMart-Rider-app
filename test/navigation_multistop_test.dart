// Waypoint advance, snapped course and per-point annotations, after
// Ferrostar 0.59.0 (BSD-3, © Stadia Maps; see
// packages/saurimart_navigation/THIRD_PARTY_NOTICES.md).
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

String _encode(List<List<double>> latLngs) {
  final buffer = StringBuffer();
  void value(int v) {
    var x = v < 0 ? ~(v << 1) : v << 1;
    while (x >= 0x20) {
      buffer.writeCharCode((0x20 | (x & 0x1f)) + 63);
      x >>= 5;
    }
    buffer.writeCharCode(x + 63);
  }

  var lat = 0, lng = 0;
  for (final p in latLngs) {
    final a = (p[0] * 1e5).round(), b = (p[1] * 1e5).round();
    value(a - lat);
    value(b - lng);
    lat = a;
    lng = b;
  }
  return buffer.toString();
}

Map<String, Object?> _step(List<List<double>> pts, String type, {List<Object?> limits = const [], String? street}) => {
  'shape': _encode(pts),
  'maneuver': {'type': type},
  'streetName': ?street,
  'durationS': 30,
  'speedLimits': limits,
};

/// Two legs along a north-running road: origin -> pickup (5.605) -> drop-off
/// (5.610), which then doubles back south to drop-off 2 (5.607).
Map<String, Object?> batchPayload({List<String> keys = const ['pickup', 'dropoff:a', 'dropoff:b']}) {
  const lng = -0.2;
  final all = {
    'pickup': {'key': 'pickup', 'kind': 'pickup', 'deliveryId': 'a', 'label': 'Pickup', 'lat': 5.605, 'lng': lng},
    'dropoff:a': {'key': 'dropoff:a', 'kind': 'dropoff', 'deliveryId': 'a', 'label': 'Drop-off 1 of 2', 'lat': 5.610, 'lng': lng},
    'dropoff:b': {'key': 'dropoff:b', 'kind': 'dropoff', 'deliveryId': 'b', 'label': 'Drop-off 2 of 2', 'lat': 5.607, 'lng': lng},
  };
  final legs = {
    'pickup': [
      _step([[5.6, lng], [5.602, lng], [5.605, lng]], 'depart', street: 'Ring Road', limits: [
        {'from': 0, 'to': 0, 'speed': 50, 'unit': 'km/h'},
        {'from': 1, 'to': 1, 'none': true},
      ]),
      _step([[5.605, lng], [5.605, lng]], 'arrive'),
    ],
    'dropoff:a': [
      _step([[5.605, lng], [5.610, lng]], 'depart', street: 'Ring Road'),
      _step([[5.610, lng], [5.610, lng]], 'arrive'),
    ],
    'dropoff:b': [
      _step([[5.610, lng], [5.607, lng]], 'depart', street: 'Ring Road'),
      _step([[5.607, lng], [5.607, lng]], 'arrive'),
    ],
  };
  return {
    'id': 'batch-route',
    'engine': {'name': 'valhalla'},
    'distanceM': 1500,
    'durationS': 300,
    'waypoints': [for (final k in keys) all[k]],
    'legs': [for (final k in keys) {'steps': legs[k]}],
  };
}

void main() {
  test('parses stops, stop labels and per-segment speed limits', () {
    final route = parseDeliveryRoute(batchPayload());
    expect(route.waypoints.map((w) => w.key), ['pickup', 'dropoff:a', 'dropoff:b']);
    expect(route.maneuvers.where((m) => m.stopLabel != null).map((m) => m.stopLabel),
        ['Pickup', 'Drop-off 1 of 2', 'Drop-off 2 of 2']);
    expect(route.segmentSpeedLimits.length, route.geometry.length - 1);
    expect(route.segmentSpeedLimits[0]?.value, 50);
    expect(route.segmentSpeedLimits[1], isNull, reason: '"no limit" shows no badge');
    expect(route.segmentSpeedLimits.skip(2).every((l) => l == null), isTrue);
    expect(() => parseDeliveryRoute({...batchPayload(), 'waypoints': [batchPayload()['waypoints']! as List].first.sublist(0, 1)}),
        throwsFormatException);
  });

  test('batch provider posts reached stops and the navigator reroutes to the rest', () async {
    final bodies = <Map<String, dynamic>>[];
    final provider = BatchRoutingProvider((path, body) async {
      expect(path, '/rider/nav/v1/batch-route');
      bodies.add(body);
      final reached = (body['reached'] as List?)?.cast<String>() ?? const [];
      return batchPayload(keys: ['pickup', 'dropoff:a', 'dropoff:b'].where((k) => !reached.contains(k)).toList());
    }, batchId: 'batch-1');
    var now = DateTime(2026, 12, 2, 10);
    final navigator = SauriMartNavigator(routingProvider: provider, clock: () => now);
    await navigator.preview(NavigationPoint(5.6, -0.2), NavigationDestination(point: NavigationPoint(5.605, -0.2), label: 'All batch stops'));
    expect(bodies.single, {'batch_id': 'batch-1', 'origin': {'lat': 5.6, 'lng': -0.2}});
    expect(navigator.snapshot.destination!.label, 'Drop-off 2 of 2');
    navigator.startGuidance();

    await navigator.updateLocation(NavigationPoint(5.601, -0.2), accuracyMeters: 5);
    expect(navigator.snapshot.remainingWaypoints.length, 3);
    final p = navigator.snapshot.progress!;
    expect(p.speedLimit?.value, 50);
    expect(p.routeBearing, closeTo(0, 0.5), reason: 'the road runs north');
    expect(p.snappedPoint!.longitude, closeTo(-0.2, 1e-9));

    // Within 100 m of the pickup: it is passed.
    final reachedEvents = <String>[];
    final sub = navigator.updates.listen((s) {
      final w = s.reachedWaypoint;
      if (w != null) reachedEvents.add(w.key);
    });
    await navigator.updateLocation(NavigationPoint(5.6045, -0.2), accuracyMeters: 5);
    expect(reachedEvents, ['pickup']);
    expect(navigator.snapshot.remainingWaypoints.map((w) => w.key), ['dropoff:a', 'dropoff:b']);

    // Lost far to the east: three fixes reroute through the remaining stops only.
    for (var i = 0; i < 3; i++) {
      await navigator.updateLocation(NavigationPoint(5.606, -0.19), accuracyMeters: 5);
    }
    expect(bodies.last['reached'], ['pickup']);
    expect(navigator.snapshot.route!.waypoints.map((w) => w.key), ['dropoff:a', 'dropoff:b']);
    await sub.cancel();
    await navigator.dispose();
  });

  test('never drops the final stop and arrives only at it', () async {
    final provider = BatchRoutingProvider((path, body) async => batchPayload(keys: ['dropoff:a', 'dropoff:b']), batchId: 'b');
    final navigator = SauriMartNavigator(routingProvider: provider);
    await navigator.preview(NavigationPoint(5.605, -0.2), NavigationDestination(point: NavigationPoint(5.607, -0.2), label: 'x'));
    navigator.startGuidance();
    // Ride north to drop-off 1, U-turn, and back south to drop-off 2.
    for (final lat in [5.605, 5.6065, 5.608, 5.6095, 5.61, 5.6095, 5.609, 5.608, 5.6075]) {
      await navigator.updateLocation(NavigationPoint(lat, -0.2), accuracyMeters: 5);
      expect(navigator.snapshot.state, isNot(NavigationState.arrived), reason: 'not yet at $lat');
    }
    expect(navigator.snapshot.remainingWaypoints.map((w) => w.key), ['dropoff:b']);
    expect(navigator.snapshot.progress!.maneuver.stopLabel, 'Drop-off 2 of 2');
    expect(navigator.snapshot.progress!.routeBearing, closeTo(180, 0.5), reason: 'heading back south');
    await navigator.updateLocation(NavigationPoint(5.607, -0.2), accuracyMeters: 5);
    expect(navigator.snapshot.state, NavigationState.arrived);
    await navigator.dispose();
  });

  group('WaypointAlongAdvancingStep', () {
    Future<(SauriMartNavigator, List<List<String>>)> start(NavigationWaypointMode mode) async {
      final provider = BatchRoutingProvider((path, body) async => batchPayload(), batchId: 'b');
      final navigator = SauriMartNavigator(routingProvider: provider, waypointMode: mode);
      final events = <List<String>>[];
      navigator.updates.listen((s) {
        if (s.reachedWaypoints.isNotEmpty) events.add([for (final w in s.reachedWaypoints) w.key]);
      });
      await navigator.preview(NavigationPoint(5.6, -0.2), NavigationDestination(point: NavigationPoint(5.607, -0.2), label: 'x'));
      navigator.startGuidance();
      return (navigator, events);
    }

    test('passes stops on entering the step that leads to them (Ferrostar semantics)', () async {
      final (navigator, events) = await start(const WaypointAlongAdvancingStep(20));
      // Riding to the pickup on step 0: no step entered, nothing passed,
      // even right beside the pickup.
      for (final lat in [5.601, 5.603, 5.605]) {
        await navigator.updateLocation(NavigationPoint(lat, -0.2), accuracyMeters: 5);
      }
      expect(events, isEmpty);
      // Leaving the pickup: the pickup's arrive step and leg 2's depart step
      // are entered on one fix. Leg 2's line ends at drop-off 1, so drop-off 1
      // is passed now, 450 m before reaching it. Drop-off 2 also lies on that
      // line but is the destination, which is never removed.
      await navigator.updateLocation(NavigationPoint(5.6055, -0.2), accuracyMeters: 5);
      expect(events, [['pickup', 'dropoff:a']]);
      expect(navigator.snapshot.remainingWaypoints.map((w) => w.key), ['dropoff:b']);
      await navigator.dispose();
    });

    test('within range on the same ride passes only what the rider came near', () async {
      final (navigator, events) = await start(const WaypointWithinRange(100));
      for (final lat in [5.601, 5.603, 5.605, 5.6055]) {
        await navigator.updateLocation(NavigationPoint(lat, -0.2), accuracyMeters: 5);
      }
      expect(events, [['pickup']]);
      expect(navigator.snapshot.remainingWaypoints.map((w) => w.key), ['dropoff:a', 'dropoff:b']);
      await navigator.dispose();
    });

    test('a GPS jump over several steps still passes the stops along them', () async {
      final (navigator, events) = await start(const WaypointAlongAdvancingStep(20));
      await navigator.updateLocation(NavigationPoint(5.601, -0.2), accuracyMeters: 5);
      // Signal returns 350 m up the road, past the pickup: the tracker jumps
      // over the pickup's arrive step onto leg 2.
      await navigator.updateLocation(NavigationPoint(5.6085, -0.2), accuracyMeters: 5);
      expect(events.expand((e) => e), containsAll(['pickup', 'dropoff:a']));
      expect(navigator.snapshot.remainingWaypoints.map((w) => w.key), ['dropoff:b']);
      await navigator.dispose();
    });
  });
}
