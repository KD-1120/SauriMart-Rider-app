import 'dart:async';

import 'package:saurimart_navigation/saurimart_navigation.dart';

import '../../services/rider_services.dart';
import 'navigation_remote_config.dart';

/// Guidance sessions and live progress for delivery-service
/// (`/rider/nav/session`, `/rider/nav/progress`, `/rider/nav/session/end`).
///
/// Fire-and-forget: every failure is swallowed, and progress is skipped until
/// the server has issued a session id. Telemetry must never affect guidance.
class NavigationTelemetry {
  NavigationTelemetry({
    required this.deliveryId,
    required this.engine,
    required bool pickup,
    RiderPost? post,
    DateTime Function()? clock,
    this.progressInterval = const Duration(seconds: 10),
  })  : stage = pickup ? 'to_pickup' : 'to_dropoff',
        _post = post ?? RiderSession.instance.post,
        _clock = clock ?? DateTime.now;

  final String deliveryId;

  /// SAURIMART, GOOGLE or EXTERNAL, as the server names them.
  final String engine;
  final String stage;
  final Duration progressInterval;
  final RiderPost _post;
  final DateTime Function() _clock;

  Future<String?>? _session;
  String? _sessionId;
  bool _ended = false;
  int _sequence = 0;
  int rerouteCount = 0;
  int rerouteFailures = 0;
  NavigationState? _lastState;
  int _lastFailures = 0;
  String? _lastKey;
  DateTime? _lastSentAt;

  /// Opens the session once. Safe to call repeatedly.
  Future<void> start({double? routeDistanceMeters}) {
    return _session ??= () async {
      try {
        final raw = await _post('/rider/nav/session', {
          'engine': engine,
          'delivery_id': deliveryId,
          if (routeDistanceMeters != null && routeDistanceMeters.isFinite && routeDistanceMeters >= 0)
            'route_distance_m': routeDistanceMeters.round(),
        });
        final id = raw is Map ? raw['session_id'] : null;
        return _sessionId = id is String && id.isNotEmpty ? id : null;
      } catch (_) {
        return null;
      }
    }();
  }

  /// Feeds a SauriMart Navigation update. Starts the session on the first
  /// route, counts reroutes, and posts progress on a step, phase or route
  /// change, otherwise at most every [progressInterval].
  void update(NavigationSnapshot s, {double? accuracyMeters}) {
    if (_ended) return;
    final route = s.route;
    if (s.state == NavigationState.rerouting && _lastState != NavigationState.rerouting) rerouteCount++;
    if (s.rerouteFailures > _lastFailures) rerouteFailures += s.rerouteFailures - _lastFailures;
    _lastFailures = s.rerouteFailures;
    _lastState = s.state;
    final phase = switch (s.state) {
      NavigationState.guiding => 'navigating',
      NavigationState.rerouting => 'rerouting',
      NavigationState.arrived => 'arrived',
      _ => null,
    };
    if (route == null || phase == null) return;
    unawaited(start(routeDistanceMeters: route.distanceMeters));
    final id = _sessionId;
    if (id == null) return;
    final p = s.progress;
    final step = p == null ? 0 : route.maneuvers.indexOf(p.maneuver).clamp(0, 1 << 30);
    final key = '$phase|$step|${identityHashCode(route)}';
    final now = _clock();
    final due = _lastSentAt == null || now.difference(_lastSentAt!) >= progressInterval;
    if (key == _lastKey && !due) return;
    _lastKey = key;
    _lastSentAt = now;
    final accuracy = accuracyMeters;
    unawaited(_send('/rider/nav/progress', {
      'session_id': id,
      'delivery_id': deliveryId,
      'route_id': route.id ?? 'unknown',
      'sequence': _sequence++,
      'stage': stage,
      'phase': phase,
      'gps': accuracy == null || accuracy <= 25 ? 'ok' : 'degraded',
      'step_index': step,
      'distance_to_step_m': _metres(p?.distanceToManeuver ?? 0),
      'remaining_m': _metres(p?.remainingMeters ?? (phase == 'arrived' ? 0 : route.distanceMeters)),
      'remaining_s': (p?.remainingDuration ?? (phase == 'arrived' ? Duration.zero : route.duration)).inSeconds.clamp(0, 86400),
      'off_route_m': _metres(s.distanceToRouteMeters ?? 0),
      if (p != null) 'instruction': _short(p.maneuver.instruction),
      if (p?.following != null) 'next_instruction': _short(p!.following!.instruction),
    }));
  }

  /// Closes the session: ARRIVED, ABANDONED or SWITCHED (with [switchedTo]).
  Future<void> end(String reason, {String? switchedTo}) async {
    if (_ended) return;
    _ended = true;
    final id = await (_session ?? Future<String?>.value());
    if (id == null) return;
    await _send('/rider/nav/session/end', {
      'session_id': id,
      'end_reason': reason,
      'switched_to': ?switchedTo,
      'reroute_count': rerouteCount,
      'reroute_failures': rerouteFailures,
    });
  }

  Future<void> _send(String path, Map<String, dynamic> body) async {
    try {
      await _post(path, body);
    } catch (_) {}
  }

  static double _metres(double value) =>
      value.isFinite ? double.parse(value.clamp(0, 1000000).toStringAsFixed(1)) : 0;

  static String _short(String text) => text.length <= 240 ? text : text.substring(0, 240);
}
