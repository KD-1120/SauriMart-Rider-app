// Behaviour adapted from Ferrostar 0.59.0 (BSD-3, © Stadia Maps; see
// packages/saurimart_navigation/THIRD_PARTY_NOTICES.md). The fixture is
// Ferrostar's valhalla_self_intersecting_osrm_response.json, unchanged.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

List<List<int>> _decode(String shape, int precision) {
  final factor = math.pow(10, precision).toInt();
  final out = <List<int>>[];
  var index = 0, lat = 0, lng = 0;
  int next() {
    var result = 0, shift = 0, byte = 0;
    do {
      byte = shape.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < shape.length) {
    lat += next();
    lng += next();
    out.add([lat, lng]);
  }
  return [for (final p in out) [p[0] * 100000 ~/ factor, p[1] * 100000 ~/ factor]];
}

String _encode5(List<List<int>> points) {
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
  for (final p in points) {
    value(p[0] - lat);
    value(p[1] - lng);
    lat = p[0];
    lng = p[1];
  }
  return buffer.toString();
}

/// Converts Valhalla's OSRM-format response (polyline6) into the
/// delivery-service NavRoute contract (polyline5) the app consumes.
Map<String, Object?> _toContract(Map<String, dynamic> osrm) {
  final route = osrm['routes'][0] as Map<String, dynamic>;
  final steps = (route['legs'][0]['steps'] as List).cast<Map<String, dynamic>>();
  return {
    'id': 'ferrostar-self-intersecting',
    'engine': {'name': 'valhalla'},
    'distanceM': route['distance'],
    'durationS': route['duration'],
    'legs': [
      {
        'steps': [
          for (final s in steps)
            {
              'shape': _encode5(_decode(s['geometry'] as String, 6)),
              'distanceM': s['distance'],
              'durationS': s['duration'],
              'streetName': s['name'],
              'maneuver': {'type': s['maneuver']['type'], 'modifier': s['maneuver']['modifier']},
              'voice': const [],
            },
        ],
      },
    ],
  };
}

double _metres(NavigationPoint a, NavigationPoint b) {
  const r = math.pi / 180;
  final x = (b.longitude - a.longitude) * r * math.cos((a.latitude + b.latitude) / 2 * r);
  final y = (b.latitude - a.latitude) * r;
  return 6371000 * math.sqrt(x * x + y * y);
}

/// Points every [spacing] metres along the route, like Ferrostar's simulator.
List<NavigationPoint> _ride(List<NavigationPoint> line, double spacing) {
  final out = <NavigationPoint>[line.first];
  for (var i = 1; i < line.length; i++) {
    final a = line[i - 1], b = line[i];
    final length = _metres(a, b);
    final count = (length / spacing).floor();
    for (var k = 1; k <= count; k++) {
      final t = k * spacing / length;
      out.add(NavigationPoint(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t));
    }
    out.add(b);
  }
  return out;
}

double _pointToSegment(NavigationPoint p, NavigationPoint a, NavigationPoint b) {
  final ax = 0.0, ay = 0.0;
  final scale = math.cos(p.latitude * math.pi / 180);
  final bx = (b.longitude - a.longitude) * scale, by = b.latitude - a.latitude;
  final px = (p.longitude - a.longitude) * scale, py = p.latitude - a.latitude;
  final len = bx * bx + by * by;
  final t = len == 0 ? 0.0 : ((px - ax) * bx + (py - ay) * by) / len;
  final c = t.clamp(0.0, 1.0);
  final dx = px - c * bx, dy = py - c * by;
  return math.sqrt(dx * dx + dy * dy) * 111195;
}

class _Fixed implements NavigationRoutingProvider {
  _Fixed(this.result);
  final NavigationRoute result;
  int calls = 0;
  @override
  Future<NavigationRoute> route(NavigationPoint origin, NavigationDestination destination, {NavigationCourse? course}) async {
    calls++;
    return result;
  }
}

void main() {
  late NavigationRoute route;

  setUpAll(() {
    final raw = jsonDecode(File('test/fixtures/valhalla_self_intersecting_osrm_response.json').readAsStringSync());
    route = parseDeliveryRoute(_toContract(raw as Map<String, dynamic>));
  });

  test('the fixture really crosses itself', () {
    // A later step passes within 10 m of an earlier step's line, more than
    // 100 m further along the route: a global nearest-point snap is ambiguous.
    final g = route.geometry, offsets = route.geometryOffsets;
    var crossings = 0;
    for (var i = 0; i < g.length; i++) {
      for (var j = 0; j + 1 < g.length; j++) {
        if (offsets[i] - offsets[j + 1] > 100 && _pointToSegment(g[i], g[j], g[j + 1]) < 10) crossings++;
      }
    }
    expect(crossings, greaterThan(0));
  });

  test('rides the self-intersecting route without rerouting or jumping', () async {
    final provider = _Fixed(route);
    final destination = NavigationDestination(point: route.geometry.last, label: 'End');
    final navigator = SauriMartNavigator(routingProvider: provider);
    await navigator.preview(route.geometry.first, destination);
    navigator.startGuidance();

    var lastManeuver = 0;
    var lastRemaining = double.infinity;
    for (final fix in _ride(route.geometry, 5)) {
      await navigator.updateLocation(fix, accuracyMeters: 5);
      final s = navigator.snapshot;
      if (s.state == NavigationState.arrived) break;
      expect(s.state, NavigationState.guiding);
      expect(s.deviation, NavigationDeviation.none);
      final p = s.progress!;
      final index = route.maneuvers.indexOf(p.maneuver);
      expect(index, greaterThanOrEqualTo(lastManeuver), reason: 'maneuvers only move forward');
      expect(p.remainingMeters, lessThanOrEqualTo(lastRemaining + 1), reason: 'remaining never rises');
      lastManeuver = index;
      lastRemaining = p.remainingMeters;
    }
    expect(navigator.snapshot.state, NavigationState.arrived);
    expect(lastManeuver, route.maneuvers.length - 1, reason: 'every step was advanced through');
    expect(provider.calls, 1);
    await navigator.dispose();
  });

  test('time remaining comes from step durations', () async {
    final navigator = SauriMartNavigator(routingProvider: _Fixed(route));
    await navigator.preview(route.geometry.first, NavigationDestination(point: route.geometry.last, label: 'End'));
    navigator.startGuidance();
    await navigator.updateLocation(route.geometry.first, accuracyMeters: 5);
    final total = route.maneuvers.fold(Duration.zero, (sum, m) => sum + m.stepDuration!);
    expect(navigator.snapshot.progress!.remainingDuration.inMilliseconds, closeTo(total.inMilliseconds, 1500));
    await navigator.dispose();
  });

  test('reroutes at most once per 5 s and only after moving 50 m', () async {
    final straight = NavigationRoute(
      geometry: [NavigationPoint(5.6, -0.2), NavigationPoint(5.61, -0.2)],
      maneuvers: const [NavigationManeuver(instruction: 'Continue', geometryIndex: 0)],
      distanceMeters: 1112,
      duration: const Duration(minutes: 3),
      provider: 'test',
      isNavigable: true,
    );
    final provider = _Fixed(straight);
    var now = DateTime(2026, 12, 2, 9);
    final navigator = SauriMartNavigator(routingProvider: provider, clock: () => now);
    await navigator.preview(straight.geometry.first, NavigationDestination(point: straight.geometry.last, label: 'End'));
    navigator.startGuidance();
    final lost = NavigationPoint(5.605, -0.203);
    for (var i = 0; i < 3; i++) {
      await navigator.updateLocation(lost, accuracyMeters: 5);
    }
    expect(provider.calls, 2);
    // Still lost on the new (same) route: no repeat while standing still.
    now = now.add(const Duration(seconds: 10));
    for (var i = 0; i < 3; i++) {
      await navigator.updateLocation(lost, accuracyMeters: 5);
    }
    expect(provider.calls, 2);
    // Cooldown has passed and the rider has moved 55 m: allowed.
    for (var i = 0; i < 3; i++) {
      await navigator.updateLocation(NavigationPoint(5.6055, -0.203), accuracyMeters: 5);
    }
    expect(provider.calls, 3);
    // Moved again immediately: the 5 s cooldown holds it back.
    for (var i = 0; i < 3; i++) {
      await navigator.updateLocation(NavigationPoint(5.6062, -0.203), accuracyMeters: 5);
    }
    expect(provider.calls, 3);
    await navigator.dispose();
  });

  test('a GPS jump onto a later step moves there without rerouting', () async {
    // Two steps: north 555 m, then east 555 m.
    final corner = NavigationPoint(5.605, -0.2);
    final multi = NavigationRoute(
      geometry: [NavigationPoint(5.6, -0.2), corner, NavigationPoint(5.605, -0.195)],
      maneuvers: const [
        NavigationManeuver(instruction: 'Head north', geometryIndex: 0),
        NavigationManeuver(instruction: 'Turn right', geometryIndex: 1, type: 'turn', modifier: 'right'),
        NavigationManeuver(instruction: 'Arrive', geometryIndex: 2, type: 'arrive'),
      ],
      distanceMeters: 1110,
      duration: const Duration(minutes: 3),
      provider: 'test',
      isNavigable: true,
    );
    final provider = _Fixed(multi);
    final navigator = SauriMartNavigator(routingProvider: provider);
    await navigator.preview(multi.geometry.first, NavigationDestination(point: multi.geometry.last, label: 'End'));
    navigator.startGuidance();
    await navigator.updateLocation(NavigationPoint(5.601, -0.2), accuracyMeters: 5);
    expect(navigator.snapshot.progress!.maneuver.instruction, 'Turn right');
    // Signal returns 300 m along the second step.
    await navigator.updateLocation(NavigationPoint(5.605, -0.1973), accuracyMeters: 5);
    final p = navigator.snapshot.progress!;
    expect(p.maneuver.instruction, 'Arrive');
    expect(p.distanceToManeuver, closeTo(255, 10));
    expect(navigator.snapshot.deviation, NavigationDeviation.none);
    expect(provider.calls, 1);
    await navigator.dispose();
  });
}
