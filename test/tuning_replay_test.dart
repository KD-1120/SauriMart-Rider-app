import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:saurimart_rider/features/navigation/navigation_recordings.dart';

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

/// North 555 m, right turn, east 555 m (contract JSON as the service sends it).
final routeJson = {
  'id': 'r', 'engine': {'name': 'valhalla'}, 'distanceM': 1110, 'durationS': 120,
  'legs': [{'steps': [
    {'shape': _encode([[5.6, -0.2], [5.605, -0.2]]), 'maneuver': {'type': 'depart'}, 'durationS': 60},
    {'shape': _encode([[5.605, -0.2], [5.605, -0.195]]), 'maneuver': {'type': 'turn', 'modifier': 'right'}, 'durationS': 60},
    {'shape': _encode([[5.605, -0.195], [5.605, -0.195]]), 'maneuver': {'type': 'arrive'}, 'durationS': 0},
  ]}],
};

/// Rides the route at ~10 m/s with one fix a second; [wobble] adds a
/// sideways GPS error in metres on every other fix.
NavigationRecording ride({double wobble = 0}) {
  var now = DateTime.utc(2026, 12, 2, 8);
  final recorder = NavigationRecorder(clock: () => now)..addRoute(routeJson);
  final points = <NavigationPoint>[
    for (var i = 0; i <= 55; i++) NavigationPoint(5.6 + i * 0.0000909, -0.2),
    for (var i = 1; i <= 55; i++) NavigationPoint(5.605, -0.2 + i * 0.0000909),
  ];
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final offset = i.isOdd ? wobble / 111195 : 0.0;
    recorder.addFix(NavigationPoint(p.latitude, p.longitude + offset), accuracy: 8, speed: 10);
    now = now.add(const Duration(seconds: 1));
  }
  return readNavigationRecording(recorder.toJson());
}

void main() {
  test('a recording round-trips through the replay format', () {
    final recording = ride();
    expect(recording.samples.length, 111);
    expect(recording.samples[1].elapsedMs, 1000);
    expect(recording.routes.single.atMs, 0);
    expect(() => readNavigationRecording('{"schema":2}'), throwsFormatException);
  });

  test('replaying a clean ride: no reroutes, arrival, small advance lag', () async {
    final outcome = await replayRecording(ride(), const NavigationTuning());
    expect(outcome.reroutes, 0);
    expect(outcome.arrived, isTrue);
    expect(outcome.backwardSteps, 0);
    expect(outcome.advanceLagMeters, isNotEmpty);
    expect(outcome.p95LagMeters, lessThan(40));
  });

  test('the replay separates settings: a tight off-route limit trips on GPS noise', () async {
    final noisy = ride(wobble: 45);
    final tight = await replayRecording(noisy, const NavigationTuning(offRouteMeters: 20, offRouteFixes: 1, rerouteCooldown: Duration.zero, rerouteMinMovement: 0));
    final defaults = await replayRecording(noisy, const NavigationTuning());
    expect(tight.offRouteFixes, greaterThan(defaults.offRouteFixes));
    expect(tight.reroutes, greaterThan(0));
    expect(defaults.reroutes, 0);
    expect(defaultTuningGrid(), hasLength(36));
  });

  test('saves recordings and keeps only the newest', () async {
    final dir = await Directory.systemTemp.createTemp('nav_recordings');
    addTearDown(() => dir.delete(recursive: true));
    var now = DateTime.utc(2026, 12, 2, 8);
    final saved = <String>[];
    for (var i = 0; i < maxNavRecordings + 3; i++) {
      final recorder = NavigationRecorder(clock: () => now)..addRoute(routeJson);
      recorder.addFix(NavigationPoint(5.6, -0.2), accuracy: 5);
      now = now.add(const Duration(seconds: 1));
      recorder.addFix(NavigationPoint(5.601, -0.2), accuracy: 5);
      final file = await saveNavRecording(recorder, directory: () async => dir, clock: () => now);
      saved.add(file!.uri.pathSegments.last);
      now = now.add(const Duration(minutes: 1));
    }
    expect(saved.first, 'ride-20261202080001.json');
    final files = dir.listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toList()..sort();
    expect(files, saved.sublist(3), reason: 'the three oldest were removed');
    final newest = readNavigationRecording(File('${dir.path}/${files.last}').readAsStringSync());
    expect(newest.samples, hasLength(2));
  });

  test('an empty ride is not saved', () async {
    final dir = await Directory.systemTemp.createTemp('nav_recordings');
    addTearDown(() => dir.delete(recursive: true));
    expect(await saveNavRecording(NavigationRecorder(), directory: () async => dir), isNull);
  });
}
