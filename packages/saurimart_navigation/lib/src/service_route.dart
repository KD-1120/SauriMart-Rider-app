import 'navigation.dart';

typedef NavigationPost = Future<dynamic> Function(
  String path,
  Map<String, dynamic> body,
);

/// Uses the host's authenticated transport; no endpoint or credential is embedded.
class DeliveryRoutingProvider implements NavigationRoutingProvider {
  const DeliveryRoutingProvider(this.post) : assignment = null;
  const DeliveryRoutingProvider.assigned(
    this.post, {
    required String deliveryId,
    required bool pickup,
  }) : assignment = (id: deliveryId, pickup: pickup);
  final ({String id, bool pickup})? assignment;
  final NavigationPost post;

  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {
    NavigationCourse? course,
  }) async {
    if (assignment case final stop?) {
      final raw = await post('/rider/nav/v1/route', {
        'delivery_id': stop.id,
        'stop': stop.pickup ? 'pickup' : 'dropoff',
        'origin': {'lat': origin.latitude, 'lng': origin.longitude},
        ...courseFields(course),
      });
      return parseDeliveryRoute(raw);
    }
    final raw = await post('/rider/nav/route', {
      'origin': {'lat': origin.latitude, 'lng': origin.longitude},
      'destination': {
        'lat': destination.point.latitude,
        'lng': destination.point.longitude,
      },
      'vehicle_type': 'motorcycle',
      'alternates': 0,
      if (course != null) 'heading': course.headingDegrees,
    });
    return parseDeliveryRoute(raw);
  }
}

/// Multi-stop route through the remaining stops of the rider's active batch.
/// Stops are resolved by the service; this only reports which have been
/// passed, so a reroute never leads back to one.
class BatchRoutingProvider implements MultiStopRoutingProvider {
  const BatchRoutingProvider(this.post, {required this.batchId});
  final NavigationPost post;
  final String batchId;

  @override
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {
    NavigationCourse? course,
  }) => routeRemaining(origin, const [], course: course);

  @override
  Future<NavigationRoute> routeRemaining(
    NavigationPoint origin,
    List<String> reachedKeys, {
    NavigationCourse? course,
  }) async {
    final raw = await post('/rider/nav/v1/batch-route', {
      'batch_id': batchId,
      'origin': {'lat': origin.latitude, 'lng': origin.longitude},
      if (reachedKeys.isNotEmpty) 'reached': reachedKeys,
      ...courseFields(course),
    });
    final route = parseDeliveryRoute(raw);
    if (route.waypoints.isEmpty) throw const FormatException('Missing route stops');
    return route;
  }
}

/// Request fields for the rider's course: the service starts the route in
/// the direction of travel. Empty when the course isn't trusted.
Map<String, double> courseFields(NavigationCourse? course) => course == null
    ? const {}
    : {
        'heading': double.parse(course.headingDegrees.toStringAsFixed(1)),
        'speed_mps': double.parse(course.speedMps.toStringAsFixed(1)),
      };

List<NavigationPoint> decodePolyline5(String shape) {
  if (shape.isEmpty || shape.length > 2000000) {
    throw const FormatException('Invalid route geometry');
  }
  var offset = 0, lat = 0, lon = 0;
  int delta() {
    var value = 0;
    for (var shift = 0; shift <= 25 && offset < shape.length; shift += 5) {
      final digit = shape.codeUnitAt(offset++) - 63;
      if (digit < 0 || digit > 63) break;
      value |= (digit & 31) << shift;
      if (digit < 32) return value.isOdd ? ~(value >> 1) : value >> 1;
    }
    throw const FormatException('Invalid polyline5');
  }

  final points = <NavigationPoint>[];
  while (offset < shape.length) {
    lat += delta();
    lon += delta();
    points.add(NavigationPoint(lat / 1e5, lon / 1e5));
  }
  return points;
}

NavigationRoute parseDeliveryRoute(dynamic raw) {
  if (raw is! Map ||
      raw['engine'] is! Map ||
      raw['engine']['name'] != 'valhalla' ||
      raw['id'] is! String ||
      (raw['id'] as String).isEmpty ||
      raw['legs'] is! List) {
    throw const FormatException('Missing navigable route');
  }
  final geometry = <NavigationPoint>[], maneuvers = <NavigationManeuver>[];
  final waypoints = _parseWaypoints(raw['waypoints']);
  final legs = raw['legs'] as List;
  if (waypoints.isNotEmpty && waypoints.length != legs.length) {
    throw const FormatException('Route stops do not match its legs');
  }
  // Global segment index -> posted limit, from per-step annotation runs.
  final limits = <int, NavigationSpeedLimit>{};
  // A step's banner describes the maneuver at the END of that step (OSRM
  // convention; Ferrostar's VisualInstruction is "distance before the
  // upcoming maneuver"), so it labels the following step's maneuver.
  String? previousBanner;
  for (var legIndex = 0; legIndex < legs.length; legIndex++) {
    final leg = legs[legIndex];
    if (leg is! Map ||
        leg['steps'] is! List ||
        (leg['steps'] as List).isEmpty) {
      throw const FormatException('Missing route steps');
    }
    final steps = leg['steps'] as List;
    for (var stepIndex = 0; stepIndex < steps.length; stepIndex++) {
      final step = steps[stepIndex];
      if (step is! Map ||
          step['shape'] is! String ||
          step['maneuver'] is! Map) {
        throw const FormatException('Missing maneuver geometry');
      }
      final points = decodePolyline5(step['shape'] as String);
      if (geometry.isNotEmpty &&
          (geometry.last.latitude != points.first.latitude ||
              geometry.last.longitude != points.first.longitude)) {
        throw const FormatException('Disconnected route steps');
      }
      final index = geometry.isEmpty ? 0 : geometry.length - 1;
      geometry.addAll(geometry.isEmpty ? points : points.skip(1));
      final maneuver = step['maneuver'] as Map;
      String? text(Object? value) =>
          value is String && value.trim().isNotEmpty ? value.trim() : null;
      final type = text(maneuver['type']);
      final modifier = text(maneuver['modifier']);
      final street = text(step['streetName']);
      final banner = step['banner'] is Map ? text((step['banner'] as Map)['text']) : null;
      final words = previousBanner ??
          [type, modifier, street].whereType<String>().join(' ');
      previousBanner = banner;
      final segments = points.length - 1;
      NavigationSpeedLimit? firstLimit;
      for (final run in (step['speedLimits'] is List ? step['speedLimits'] as List : const [])) {
        final parsed = _speedLimitRun(run, segments);
        if (parsed == null) continue;
        firstLimit ??= parsed.limit;
        for (var s = parsed.from; s <= parsed.to; s++) {
          limits[index + s] = parsed.limit;
        }
      }
      final seconds = step['durationS'];
      final endsLeg = stepIndex == steps.length - 1 && waypoints.isNotEmpty;
      maneuvers.add(
        NavigationManeuver(
          instruction: words,
          stepDuration: seconds is num && seconds.isFinite && seconds >= 0
              ? Duration(milliseconds: (seconds * 1000).round())
              : null,
          type: type,
          modifier: modifier,
          streetName: street,
          speedLimit: firstLimit,
          stopLabel: endsLeg ? waypoints[legIndex].label : null,
          lanes: _parseLanes(step['lanes']),
          geometryIndex: index,
          voice: List.unmodifiable([
            for (final cue in (step['voice'] as List? ?? const []))
              if (cue is Map &&
                  cue['text'] is String &&
                  (cue['text'] as String).trim().isNotEmpty &&
                  cue['triggerM'] is num &&
                  (cue['triggerM'] as num).isFinite &&
                  cue['triggerM'] >= 0)
                NavigationVoiceCue(
                  cue['text'] as String,
                  (cue['triggerM'] as num).toDouble(),
                ),
          ]),
        ),
      );
    }
  }
  return NavigationRoute(
    geometry: geometry,
    maneuvers: maneuvers,
    distanceMeters: (raw['distanceM'] as num).toDouble(),
    duration: Duration(seconds: (raw['durationS'] as num).round()),
    provider: 'valhalla',
    isNavigable: true,
    id: raw['id'] as String,
    waypoints: waypoints,
    segmentSpeedLimits: limits.isEmpty
        ? const []
        : [for (var s = 0; s < geometry.length - 1; s++) limits[s]],
  );
}

List<NavigationWaypoint> _parseWaypoints(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List || raw.length > 20) throw const FormatException('Invalid route stops');
  return [
    for (final w in raw)
      if (w is Map &&
          w['key'] is String &&
          w['label'] is String &&
          w['lat'] is num &&
          w['lng'] is num)
        NavigationWaypoint(
          key: w['key'] as String,
          label: w['label'] as String,
          point: NavigationPoint((w['lat'] as num).toDouble(), (w['lng'] as num).toDouble()),
          kind: w['kind'] is String ? w['kind'] as String : null,
          deliveryId: w['deliveryId'] is String ? w['deliveryId'] as String : null,
        )
      else
        throw const FormatException('Invalid route stop'),
  ];
}

const _laneIndications = {
  'uturn', 'sharp left', 'left', 'slight left', 'straight', 'slight right', 'right', 'sharp right', 'none',
};

/// NavStep.lanes: lanes at the step's maneuver, left to right. Anything
/// malformed drops the whole set rather than show a wrong lane.
List<NavigationLane> _parseLanes(Object? raw) {
  if (raw is! List || raw.isEmpty || raw.length > 16) return const [];
  final lanes = <NavigationLane>[];
  for (final lane in raw) {
    if (lane is! Map || lane['indications'] is! List || lane['valid'] is! bool) return const [];
    final indications = [
      for (final i in lane['indications'] as List)
        if (i is String && _laneIndications.contains(i)) i,
    ];
    if (indications.isEmpty) return const [];
    lanes.add(NavigationLane(indications: indications, valid: lane['valid'] as bool, active: lane['active'] == true));
  }
  // A lane set where no lane is usable says nothing useful.
  return lanes.any((l) => l.valid) ? List.unmodifiable(lanes) : const [];
}

/// One NavSpeedLimitRun. "No limit" runs are dropped: the badge shows only
/// a posted number, and a missing badge already reads as "no limit shown".
({int from, int to, NavigationSpeedLimit limit})? _speedLimitRun(Object? run, int segments) {
  if (run is! Map || run['from'] is! int || run['to'] is! int) return null;
  final from = run['from'] as int, to = run['to'] as int;
  if (from < 0 || to < from || to >= segments) return null;
  final speed = run['speed'], unit = run['unit'];
  if (speed is! int || speed <= 0 || speed >= 200 || (unit != 'km/h' && unit != 'mph')) return null;
  return (from: from, to: to, limit: NavigationSpeedLimit(speed, unit as String));
}
