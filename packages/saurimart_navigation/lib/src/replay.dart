import 'dart:convert';

import 'navigation.dart';

/// Relative sample times keep a recorded trace independent of the device clock.
class ReplaySample {
  const ReplaySample(
    this.elapsedMs,
    this.point,
    this.accuracy,
    this.speed,
    this.heading,
  );
  final int elapsedMs;
  final NavigationPoint point;
  final double accuracy, speed, heading;
}

List<ReplaySample> readNavigationTrace(String json) {
  if (json.length > 2000000) throw const FormatException('Trace is too large');
  final rows = jsonDecode(json);
  if (rows is! List || rows.length < 2 || rows.length > 20000) {
    throw const FormatException('Expected 2–20000 samples');
  }
  final samples = <ReplaySample>[];
  for (final row in rows) {
    if (row is! Map) throw const FormatException('Invalid sample');
    double number(String key, {double? fallback}) {
      final value = row[key] ?? fallback;
      if (value is! num || !value.isFinite) {
        throw FormatException('Invalid $key');
      }
      return value.toDouble();
    }

    final ms = row['ms'];
    if (ms is! int ||
        (samples.isEmpty ? ms != 0 : ms <= samples.last.elapsedMs)) {
      throw const FormatException('Times must start at zero and increase');
    }
    final accuracy = number('accuracyM'),
        speed = number('speedMps', fallback: 0),
        heading = number('heading', fallback: -1);
    if (accuracy < 0 || speed < 0 || heading < -1 || heading >= 360) {
      throw const FormatException('Invalid fix metadata');
    }
    samples.add(
      ReplaySample(
        ms,
        NavigationPoint(number('lat'), number('lng')),
        accuracy,
        speed,
        heading,
      ),
    );
  }
  return List.unmodifiable(samples);
}

/// A guided ride for tuning: the fixes at full rate and every route the
/// service returned (the first, then each reroute), with relative times.
/// Holds no rider, delivery or device identifiers.
class NavigationRecording {
  const NavigationRecording(this.samples, this.routes);
  final List<ReplaySample> samples;

  /// (elapsed ms, raw route response), in order.
  final List<({int atMs, Object? route})> routes;
}

/// Collects a [NavigationRecording] during guidance.
class NavigationRecorder {
  NavigationRecorder({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final DateTime Function() _clock;
  DateTime? _start;
  final _rows = <Map<String, Object>>[];
  final _routes = <Map<String, Object?>>[];

  int _elapsed() {
    final now = _clock();
    return now.difference(_start ??= now).inMilliseconds;
  }

  void addFix(NavigationPoint point, {required double accuracy, double speed = 0, double heading = -1}) {
    if (_rows.length >= 20000 || !accuracy.isFinite || accuracy < 0) return;
    final ms = _elapsed();
    // readNavigationTrace requires strictly increasing times.
    if (_rows.isNotEmpty && ms <= (_rows.last['ms'] as int)) return;
    _rows.add({
      'ms': ms,
      'lat': point.latitude,
      'lng': point.longitude,
      'accuracyM': accuracy,
      'speedMps': speed.isFinite && speed >= 0 ? speed : 0,
      'heading': heading.isFinite && heading >= 0 && heading < 360 ? heading : -1,
    });
  }

  void addRoute(Object? raw) {
    if (_routes.length < 50) _routes.add({'atMs': _elapsed(), 'route': raw});
  }

  bool get isEmpty => _rows.length < 2 || _routes.isEmpty;

  String toJson() => jsonEncode({'schema': 1, 'trace': _rows, 'routes': _routes});
}

NavigationRecording readNavigationRecording(String json) {
  if (json.length > 20000000) throw const FormatException('Recording is too large');
  final doc = jsonDecode(json);
  if (doc is! Map || doc['schema'] != 1 || doc['trace'] is! List || doc['routes'] is! List) {
    throw const FormatException('Not a navigation recording');
  }
  final samples = readNavigationTrace(jsonEncode(doc['trace']));
  final routes = <({int atMs, Object? route})>[];
  for (final r in doc['routes'] as List) {
    if (r is! Map || r['atMs'] is! int) throw const FormatException('Invalid recorded route');
    routes.add((atMs: r['atMs'] as int, route: r['route']));
  }
  if (routes.isEmpty) throw const FormatException('Recording has no route');
  return NavigationRecording(samples, List.unmodifiable(routes));
}
