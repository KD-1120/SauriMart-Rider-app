import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

import 'delivery_job.dart';

/// Speaks short rider cues. Tests use a recording fake.
abstract class RiderAnnouncer {
  Future<void> say(String text);
}

/// Text-to-speech announcer; failures (no engine, muted) are ignored.
class TtsAnnouncer implements RiderAnnouncer {
  TtsAnnouncer([FlutterTts? tts]) : _tts = tts ?? FlutterTts();
  final FlutterTts _tts;
  bool _ready = false;

  @override
  Future<void> say(String text) async {
    try {
      if (!_ready) {
        _ready = true;
        await _tts.setSpeechRate(0.5);
        await _tts.awaitSpeakCompletion(false);
      }
      await _tts.speak(text);
    } catch (_) {}
  }
}

/// How close the rider is to the current stop's target.
enum GeofenceZone { unknown, far, approaching, arrived }

/// Distance to the stop the rider is heading for, with one-time spoken cues.
///
/// Mirrors delivery-service's geofence (approaching at 1 km, arrived at
/// 100 m, ETA threshold) so the screen reacts instantly instead of waiting for
/// the server's push. The server still notifies customers and decides whether
/// actions are allowed; [withinActionRange] only mirrors its proximity rule.
class GeofenceMonitor extends ChangeNotifier {
  GeofenceMonitor({
    required Stream<Position> fixes,
    this._announcer,
    this.config = const DeliveryFlowConfig(),
    Position? initial,
  }) {
    if (initial != null) _onFix(initial);
    _subscription = fixes.listen(_onFix, onError: (_) {});
  }

  final RiderAnnouncer? _announcer;
  DeliveryFlowConfig config;
  StreamSubscription<Position>? _subscription;

  NavigationPoint? _target;
  String? _targetKey;
  bool _toCustomer = false;
  final _announced = <String>{};

  double? _distance;
  double _accuracy = 0;
  double? _speed;
  Position? _lastFix;

  /// Metres to the target, or null without a fix or target.
  double? get distanceMeters =>
      _lastFix != null && _isFresh(_lastFix!) ? _distance : null;

  GeofenceZone get zone {
    final d = distanceMeters;
    if (d == null) return GeofenceZone.unknown;
    if (d <= config.arrivalDistanceM) return GeofenceZone.arrived;
    if (d <= config.approachingDistanceM) return GeofenceZone.approaching;
    return GeofenceZone.far;
  }

  /// True when the server would accept an arrive/pickup/complete action, or
  /// when the position is unknown (the server then decides).
  bool get withinActionRange {
    final d = distanceMeters;
    return d == null || d <= config.allowedDistance(_accuracy);
  }

  /// Rough minutes to the target from current speed, for the "almost there" cue.
  double? get etaMinutes {
    final d = distanceMeters, v = _speed;
    if (d == null || v == null || v < 1.5) return null;
    return d / v / 60;
  }

  /// Points the monitor at a stop. Cues are keyed per stop and leg so each is
  /// spoken once, even across screen rebuilds.
  void track(DeliveryStop stop) {
    final toCustomer =
        stop.stage == DeliveryStage.toDropoff ||
        stop.stage == DeliveryStage.atDropoff;
    final target = toCustomer ? stop.dropoff : stop.pickup;
    final key = '${stop.id}:${toCustomer ? 'dropoff' : 'pickup'}';
    if (key == _targetKey && target == _target) return;
    _targetKey = key;
    _target = target;
    _toCustomer = toCustomer;
    final previous = _lastFix;
    if (previous != null && _isFresh(previous)) {
      _onFix(previous);
    } else {
      _distance = null;
      notifyListeners();
    }
  }

  bool _isFresh(Position fix) {
    final age = DateTime.now().difference(fix.timestamp);
    return age >= const Duration(seconds: -10) &&
        age <= const Duration(minutes: 2) &&
        fix.latitude.isFinite &&
        fix.latitude.abs() <= 90 &&
        fix.longitude.isFinite &&
        fix.longitude.abs() <= 180 &&
        fix.accuracy.isFinite &&
        fix.accuracy >= 0;
  }

  void _onFix(Position fix) {
    if (!_isFresh(fix)) return;
    _lastFix = fix;
    final target = _target;
    _accuracy = fix.accuracy.isFinite ? fix.accuracy : 0;
    _speed = fix.speed.isFinite && fix.speed >= 0 ? fix.speed : null;
    if (target == null) return;
    _distance = distanceBetween(
      fix.latitude,
      fix.longitude,
      target.latitude,
      target.longitude,
    );
    _announce();
    notifyListeners();
  }

  void _announce() {
    final key = _targetKey;
    if (key == null || _announcer == null) return;
    final place = _toCustomer ? 'drop-off' : 'pickup';
    void once(String cue, String text) {
      if (_announced.add('$key:$cue')) unawaited(_announcer.say(text));
    }

    switch (zone) {
      case GeofenceZone.arrived:
        once('arrived', 'You have arrived at the $place.');
      case GeofenceZone.approaching:
        once('approaching', 'You are approaching the $place.');
        final eta = etaMinutes;
        if (_toCustomer && eta != null && eta <= config.etaThresholdMins) {
          final minutes = max(1, eta.round());
          once(
            'eta',
            'About $minutes minute${minutes == 1 ? '' : 's'} to the customer.',
          );
        }
      default:
        break;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// A one-off spoken message outside the geofence cues (e.g. a cancellation).
  Future<void> announce(String text) async {
    try {
      await _announcer?.say(text);
    } catch (_) {
      // Speech is a courtesy; the screen shows the same thing.
    }
  }
}

/// Great-circle distance in metres.
double distanceBetween(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a =
      sin(dLat / 2) * sin(dLat / 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
  return 2 * r * atan2(sqrt(a), sqrt(1 - a));
}

/// "450 m", "1.2 km".
String formatDistance(double meters) => meters >= 1000
    ? '${(meters / 1000).toStringAsFixed(1)} km'
    : '${meters.round()} m';
