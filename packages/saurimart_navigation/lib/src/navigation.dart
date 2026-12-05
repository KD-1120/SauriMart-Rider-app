import 'dart:async';
import 'dart:math' as math;

/// A geographic coordinate in degrees.
class NavigationPoint {
  NavigationPoint(this.latitude, this.longitude) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw ArgumentError('Invalid coordinates');
    }
  }
  final double latitude;
  final double longitude;
}

class NavigationDestination {
  const NavigationDestination({
    required this.point,
    required this.label,
    this.instructions,
  });
  final NavigationPoint point;
  final String label;
  final String? instructions;
}

class NavigationVoiceCue {
  const NavigationVoiceCue(this.text, this.triggerMeters);
  final String text;
  final double triggerMeters;
}

/// A posted speed limit. Only shown when the routing service supplies one.
class NavigationSpeedLimit {
  const NavigationSpeedLimit(this.value, this.unit);
  final int value;

  /// 'km/h' or 'mph'.
  final String unit;
}

/// One lane at a maneuver's intersection (OSRM `intersections[].lanes`).
class NavigationLane {
  const NavigationLane({required this.indications, required this.valid, this.active = false});

  /// Directions painted on the lane: `left`, `slight left`, `straight`,
  /// `slight right`, `right`, `sharp left`, `sharp right`, `uturn`, `none`.
  final List<String> indications;

  /// The lane can be used for this maneuver.
  final bool valid;

  /// The lane the route prefers, when the service says so.
  final bool active;
}

class NavigationManeuver {
  const NavigationManeuver({
    required this.instruction,
    required this.geometryIndex,
    this.voice = const [],
    this.type,
    this.modifier,
    this.streetName,
    this.speedLimit,
    this.stepDuration,
    this.stopLabel,
    this.lanes = const [],
  });

  /// Lanes at this maneuver's intersection, left to right; empty when unknown.
  final List<NavigationLane> lanes;

  /// Travel time of the step that starts at this maneuver, when the routing
  /// service supplies it. Used for time remaining.
  final Duration? stepDuration;

  /// For an arrival at a stop of a multi-stop route, the stop's label.
  final String? stopLabel;
  final String instruction;
  final int geometryIndex;
  final List<NavigationVoiceCue> voice;

  /// OSRM-style maneuver type, e.g. turn, depart, arrive, roundabout, fork.
  final String? type;

  /// OSRM-style modifier, e.g. left, slight right, sharp left, uturn.
  final String? modifier;
  final String? streetName;

  /// Limit on the road this maneuver leads onto.
  final NavigationSpeedLimit? speedLimit;
}

/// Thrown by a routing provider when the service has switched guidance off
/// (remote kill switch). The view pauses guidance instead of retrying.
class NavigationDisabledException implements Exception {
  const NavigationDisabledException();
  @override
  String toString() => 'SauriMart Navigation is paused';
}

/// A stop on a multi-stop route (after Ferrostar's Waypoint).
class NavigationWaypoint {
  const NavigationWaypoint({
    required this.key,
    required this.label,
    required this.point,
    this.kind,
    this.deliveryId,
  });

  /// Stable key returned to the routing service once the stop is passed.
  final String key;
  final String label;
  final NavigationPoint point;

  /// 'pickup' or 'dropoff' for delivery stops.
  final String? kind;
  final String? deliveryId;
}

/// When a stop of a multi-stop route counts as passed (Ferrostar's
/// WaypointAdvanceMode). Passed stops are left out of reroutes.
sealed class NavigationWaypointMode {
  const NavigationWaypointMode();
}

/// Passed once the rider is within [meters] of the next stop. Only the next
/// stop is checked. Requires the rider to actually come near every stop.
class WaypointWithinRange extends NavigationWaypointMode {
  const WaypointWithinRange([this.meters = 100]);
  final double meters;
}

/// Passed when the navigator moves onto a step whose line runs within
/// [meters] of the stop. Considers the route, not the rider's position, so it
/// recovers when step advance skips forward. Every remaining stop is checked,
/// so a later stop beside an earlier part of the route is dropped early.
class WaypointAlongAdvancingStep extends NavigationWaypointMode {
  const WaypointAlongAdvancingStep(this.meters);
  final double meters;
}

/// Providers whose routes have several stops. On reroute the navigator asks
/// for the stops not yet reached, as Ferrostar requests its remaining
/// waypoints, so a passed stop is never routed back to.
abstract interface class MultiStopRoutingProvider implements NavigationRoutingProvider {
  Future<NavigationRoute> routeRemaining(
    NavigationPoint origin,
    List<String> reachedKeys, {
    NavigationCourse? course,
  });
}

/// The rider's direction and speed at a fix. Sent with route requests so the
/// route starts in the direction the rider is already moving.
class NavigationCourse {
  const NavigationCourse(this.headingDegrees, this.speedMps);

  /// Degrees clockwise from north, in [0, 360).
  final double headingDegrees;
  final double speedMps;

  /// Below this speed a GPS heading is noise.
  static const minSpeedMps = 2.0;

  /// The course from a fix, or null when the heading can't be trusted.
  static NavigationCourse? fromFix({double? heading, double? speed}) {
    if (heading == null || speed == null || !heading.isFinite || !speed.isFinite) return null;
    if (heading < 0 || speed < minSpeedMps) return null;
    return NavigationCourse(heading % 360, speed);
  }
}

/// Providers must return road routes, never a straight-line estimate.
class NavigationRoute {
  NavigationRoute({
    required List<NavigationPoint> geometry,
    required List<NavigationManeuver> maneuvers,
    required this.distanceMeters,
    required this.duration,
    required this.provider,
    required this.isNavigable,
    List<NavigationWaypoint> waypoints = const [],
    List<NavigationSpeedLimit?> segmentSpeedLimits = const [],
    this.id,
  }) : geometry = List.unmodifiable(geometry),
       maneuvers = List.unmodifiable(maneuvers),
       waypoints = List.unmodifiable(waypoints),
       segmentSpeedLimits = List.unmodifiable(segmentSpeedLimits) {
    if (segmentSpeedLimits.isNotEmpty && segmentSpeedLimits.length != geometry.length - 1) {
      throw ArgumentError('Speed limits must cover every segment');
    }
    if (geometry.length < 2 ||
        !distanceMeters.isFinite ||
        distanceMeters <= 0 ||
        duration <= Duration.zero ||
        provider.trim().isEmpty ||
        maneuvers.isEmpty ||
        maneuvers.any(
          (m) =>
              m.instruction.trim().isEmpty ||
              m.geometryIndex < 0 ||
              m.geometryIndex >= geometry.length,
        )) {
      throw ArgumentError('Invalid navigation route');
    }
    for (var i = 1; i < maneuvers.length; i++) {
      if (maneuvers[i].geometryIndex < maneuvers[i - 1].geometryIndex) {
        throw ArgumentError('Maneuvers must be ordered');
      }
    }
  }
  late final List<double> geometryOffsets = List.unmodifiable(_offsets());
  Iterable<double> _offsets() sync* {
    var offset = 0.0;
    yield offset;
    for (var i = 1; i < geometry.length; i++) {
      offset += _distance(geometry[i - 1], geometry[i]);
      yield offset;
    }
  }

  final List<NavigationPoint> geometry;
  final List<NavigationManeuver> maneuvers;

  /// Stops in order; the last is the destination. Empty for one-stop routes.
  final List<NavigationWaypoint> waypoints;

  /// Posted limit per geometry segment (segment i joins point i and i+1),
  /// from per-point annotations; null where unknown. Empty when the service
  /// sent none.
  final List<NavigationSpeedLimit?> segmentSpeedLimits;

  /// The service's route id, for telemetry; null for local routes.
  final String? id;
  final double distanceMeters;
  final Duration duration;
  final String provider;
  final bool isNavigable;
}

abstract interface class NavigationRoutingProvider {
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination, {
    NavigationCourse? course,
  });
}

enum NavigationState {
  idle,
  routing,
  ready,
  guiding,
  rerouting,
  arrived,
  error,
  disposed,
}

/// Where the rider is relative to the route (after Ferrostar's RouteDeviation).
enum NavigationDeviation {
  /// Within the limit of the current step.
  none,

  /// Off the current step but on a later step: a shortcut or a GPS jump.
  offStepOnRoute,

  /// Not within the limit of any remaining step.
  offRoute,
}

class NavigationSnapshot {
  const NavigationSnapshot({
    required this.state,
    this.route,
    this.destination,
    this.distanceToRouteMeters,
    this.error,
    this.progress,
    this.deviation = NavigationDeviation.none,
    this.remainingWaypoints = const [],
    this.reachedWaypoints = const [],
    this.rerouteFailures = 0,
  });
  final NavigationDeviation deviation;

  /// Reroutes that have failed in a row while off the route. Guidance goes
  /// on along the old route and retries with backoff; 0 when healthy.
  final int rerouteFailures;

  /// Stops not yet passed, the destination last. Empty for one-stop routes.
  final List<NavigationWaypoint> remainingWaypoints;

  /// Stops passed in this update, in route order; empty otherwise. Within
  /// range passes at most one; along advancing step may pass several.
  final List<NavigationWaypoint> reachedWaypoints;

  /// The first stop passed in this update, if any.
  NavigationWaypoint? get reachedWaypoint =>
      reachedWaypoints.isEmpty ? null : reachedWaypoints.first;
  final NavigationState state;
  final NavigationRoute? route;
  final NavigationDestination? destination;
  final double? distanceToRouteMeters;
  final Object? error;
  final NavigationProgress? progress;
}

/// Manages a single active leg. The host remains responsible for location,
/// permissions, background execution, and confirming delivery actions.
class SauriMartNavigator {
  SauriMartNavigator({
    required NavigationRoutingProvider routingProvider,
    DateTime Function()? clock,
    this.waypointMode = const WaypointWithinRange(),
    this.tuning = const NavigationTuning(),
    this.previewRetryDelays = const [Duration(seconds: 2), Duration(seconds: 5)],
  }) : _routing = routingProvider,
       _clock = clock ?? DateTime.now;
  final NavigationRoutingProvider _routing;

  /// Waits before each automatic retry of a failed first route. A deliberate
  /// pause ([NavigationDisabledException]) is never retried.
  final List<Duration> previewRetryDelays;

  /// Waits after the 1st, 2nd, 3rd and later failed reroutes.
  static const rerouteBackoff = [
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 30),
  ];
  NavigationCourse? _course;
  int _rerouteFailures = 0;
  DateTime? _nextRerouteAt;
  DateTime? _slowSince;

  /// Ferrostar's demo default is within range, 100 m.
  final NavigationWaypointMode waypointMode;

  /// Step-advance, deviation and reroute thresholds.
  final NavigationTuning tuning;
  final DateTime Function() _clock;
  DateTime? _lastRerouteAt;
  NavigationPoint? _lastRerouteFrom;
  final _updates = StreamController<NavigationSnapshot>.broadcast(sync: true);
  NavigationSnapshot _snapshot = const NavigationSnapshot(
    state: NavigationState.idle,
  );
  int _generation = 0;
  int _offRouteSamples = 0;
  _StepTracker? _matcher;
  bool _disposed = false;

  /// Keys of stops passed within range, for reroutes (Ferrostar's
  /// WaypointAdvanceMode.WaypointWithinRange).
  final _reached = <String>[];

  List<NavigationWaypoint> _remaining(NavigationRoute route) =>
      route.waypoints.where((w) => !_reached.contains(w.key)).toList(growable: false);
  Stream<NavigationSnapshot> get updates => _updates.stream;
  NavigationSnapshot get snapshot => _snapshot;

  void _emit(NavigationSnapshot value) {
    if (_disposed) return;
    _snapshot = value;
    _updates.add(value);
  }

  Future<void> preview(
    NavigationPoint origin,
    NavigationDestination destination, {
    NavigationCourse? course,
  }) async {
    if (_disposed) throw StateError('Navigator is disposed');
    final generation = ++_generation;
    _offRouteSamples = 0;
    _reached.clear();
    _course = course;
    _rerouteFailures = 0;
    _nextRerouteAt = null;
    _slowSince = null;
    _emit(
      NavigationSnapshot(
        state: NavigationState.routing,
        destination: destination,
      ),
    );
    await _request(origin, destination, generation, false);
  }

  Future<void> _request(
    NavigationPoint origin,
    NavigationDestination destination,
    int generation,
    bool reroute, {
    int attempt = 0,
  }) async {
    try {
      final routing = _routing;
      final multiStop = reroute &&
          routing is MultiStopRoutingProvider &&
          (_snapshot.route?.waypoints.isNotEmpty ?? false);
      final route = multiStop
          ? await routing.routeRemaining(origin, List.unmodifiable(_reached), course: _course)
          : await routing.route(origin, destination, course: _course);
      if (_disposed || generation != _generation) return;
      if (!route.isNavigable) {
        throw StateError('Routing provider returned a non-navigable estimate');
      }
      if (reroute) {
        _rerouteFailures = 0;
        _nextRerouteAt = null;
      }
      // A multi-stop route ends at its last stop, wherever the caller started.
      final last = route.waypoints.isEmpty ? null : route.waypoints.last;
      final target = last == null
          ? destination
          : NavigationDestination(point: last.point, label: last.label);
      _emit(
        NavigationSnapshot(
          state: reroute ? NavigationState.guiding : NavigationState.ready,
          route: route,
          destination: target,
          remainingWaypoints: _remaining(route),
        ),
      );
    } catch (error) {
      if (_disposed || generation != _generation) return;
      final previous = _snapshot.route;
      if (reroute && previous != null && error is! NavigationDisabledException) {
        // Keep guiding along the old route; the next off-route fix after the
        // backoff tries again.
        _rerouteFailures++;
        final wait = rerouteBackoff[math.min(_rerouteFailures, rerouteBackoff.length) - 1];
        _nextRerouteAt = _clock().add(wait);
        _emit(
          NavigationSnapshot(
            state: NavigationState.guiding,
            route: previous,
            destination: _snapshot.destination ?? destination,
            distanceToRouteMeters: _snapshot.distanceToRouteMeters,
            deviation: NavigationDeviation.offRoute,
            remainingWaypoints: _snapshot.remainingWaypoints,
            error: error,
            rerouteFailures: _rerouteFailures,
          ),
        );
        return;
      }
      if (!reroute && error is! NavigationDisabledException && attempt < previewRetryDelays.length) {
        await Future<void>.delayed(previewRetryDelays[attempt]);
        if (_disposed || generation != _generation) return;
        return _request(origin, destination, generation, false, attempt: attempt + 1);
      }
      {
        _emit(
          NavigationSnapshot(
            state: NavigationState.error,
            destination: destination,
            error: error,
          ),
        );
      }
    }
  }

  void startGuidance() {
    if (_snapshot.state != NavigationState.ready) {
      throw StateError('A route must be ready');
    }
    _emit(
      NavigationSnapshot(
        state: NavigationState.guiding,
        route: _snapshot.route,
        destination: _snapshot.destination,
        remainingWaypoints: _snapshot.remainingWaypoints,
      ),
    );
  }

  /// Accepts accurate fixes only. Progress follows the current step
  /// (Ferrostar's model). Three consecutive completely-off-route fixes trigger
  /// a reroute, at most once per 5 s and only after moving 50 m from the last
  /// reroute origin. After a failed reroute the next try waits for the
  /// backoff but not for movement. Arrival requires proximity (see
  /// [NavigationTuning]) and is reported without delivery updates.
  ///
  /// [heading] and [speed] (m/s) are the fix's course; a trusted one is sent
  /// with reroutes and lets a rider who stops beside the destination arrive.
  Future<void> updateLocation(
    NavigationPoint point, {
    required double accuracyMeters,
    double? heading,
    double? speed,
  }) async {
    if (_snapshot.state != NavigationState.guiding ||
        !accuracyMeters.isFinite ||
        accuracyMeters < 0 ||
        accuracyMeters > 50) {
      return;
    }
    _course = NavigationCourse.fromFix(heading: heading, speed: speed);
    final route = _snapshot.route!;
    final destination = _snapshot.destination!;
    final threshold = math.max(tuning.offRouteMeters, accuracyMeters * 2);
    final tracker = identical(_matcher?.route, route)
        ? _matcher!
        : (_matcher = _StepTracker(route, tuning));
    final result = tracker.update(point, accuracyMeters, threshold);
    final progress = result.progress;
    // Ferrostar's WaypointAdvanceChecker. The destination is never removed.
    final pending = _remaining(route);
    final reached = <NavigationWaypoint>[];
    switch (waypointMode) {
      case WaypointWithinRange(:final meters):
        // Only the next stop, against the rider's position.
        if (pending.length > 1 && _distance(point, pending.first.point) < meters) {
          reached.add(pending.first);
        }
      case WaypointAlongAdvancingStep(:final meters):
        // Every remaining stop, against the line of each step just entered.
        for (final step in result.enteredSteps) {
          for (final w in pending.take(pending.length - 1)) {
            if (!reached.contains(w) && tracker.distanceToStep(w.point, step) <= meters) {
              reached.add(w);
            }
          }
        }
    }
    _reached.addAll(reached.map((w) => w.key));
    final remaining = pending.where((w) => !reached.contains(w)).toList(growable: false);
    final toDestination = _distance(point, destination.point);
    final now = _clock();
    final slow = speed != null && speed.isFinite && speed >= 0 && speed < tuning.dwellSpeedMps;
    if (slow && toDestination <= tuning.dwellMeters && accuracyMeters <= tuning.arrivalMaxAccuracy) {
      _slowSince ??= now;
    } else {
      _slowSince = null;
    }
    final slowSince = _slowSince;
    final accurate = accuracyMeters <= tuning.arrivalMaxAccuracy;
    final arrived = accurate &&
        (
            // Close to the stop along the route.
            (progress.remainingMeters <= tuning.arrivalRemainingMeters &&
                toDestination <= tuning.arrivalMeters) ||
            // Stopped or walking beside it (parked across the road, in a
            // compound the road doesn't reach).
            (slowSince != null && now.difference(slowSince) >= tuning.dwellDuration) ||
            // Past the end of the route without having come close to it.
            (tracker.onLastStep &&
                progress.remainingMeters <= 2 &&
                toDestination <= tuning.passedStopMeters));
    if (arrived) {
      _emit(
        NavigationSnapshot(
          state: NavigationState.arrived,
          route: route,
          destination: destination,
          remainingWaypoints: remaining,
          reachedWaypoints: reached,
        ),
      );
      return;
    }
    final distance = progress.crossTrackMeters;
    _offRouteSamples = result.deviation == NavigationDeviation.offRoute
        ? _offRouteSamples + 1
        : 0;
    if (result.deviation == NavigationDeviation.none) {
      // Back on the route: the old one is good again.
      _rerouteFailures = 0;
      _nextRerouteAt = null;
    }
    final lastAt = _lastRerouteAt, lastFrom = _lastRerouteFrom, retryAt = _nextRerouteAt;
    final cooledDown = lastAt == null || now.difference(lastAt) >= tuning.rerouteCooldown;
    // A retry after a failure needn't wait for movement: the rider may be
    // stopped, waiting for a route.
    final moved = _rerouteFailures > 0 ||
        lastFrom == null ||
        _distance(point, lastFrom) >= tuning.rerouteMinMovement;
    final backedOff = retryAt == null || !now.isBefore(retryAt);
    if (_offRouteSamples >= tuning.offRouteFixes && cooledDown && moved && backedOff) {
      _offRouteSamples = 0;
      _lastRerouteAt = now;
      _lastRerouteFrom = point;
      final generation = ++_generation;
      _emit(
        NavigationSnapshot(
          state: NavigationState.rerouting,
          route: route,
          destination: destination,
          distanceToRouteMeters: distance,
          deviation: result.deviation,
          remainingWaypoints: remaining,
          reachedWaypoints: reached,
          rerouteFailures: _rerouteFailures,
        ),
      );
      await _request(point, destination, generation, true);
    } else {
      _emit(
        NavigationSnapshot(
          state: NavigationState.guiding,
          // Like Ferrostar, no countdown or cue from a phantom snap while lost.
          progress: result.deviation == NavigationDeviation.offRoute ? null : progress,
          route: route,
          destination: destination,
          distanceToRouteMeters: distance,
          deviation: result.deviation,
          remainingWaypoints: remaining,
          reachedWaypoints: reached,
          rerouteFailures: _rerouteFailures,
        ),
      );
    }
  }

  void stop() {
    if (_disposed) return;
    ++_generation;
    _offRouteSamples = 0;
    _reached.clear();
    _matcher = null;
    _lastRerouteAt = null;
    _lastRerouteFrom = null;
    _course = null;
    _rerouteFailures = 0;
    _nextRerouteAt = null;
    _slowSince = null;
    _emit(const NavigationSnapshot(state: NavigationState.idle));
  }

  Future<void> dispose() async {
    if (_disposed) return;
    ++_generation;
    _disposed = true;
    _snapshot = const NavigationSnapshot(state: NavigationState.disposed);
    await _updates.close();
  }
}

/// Guidance thresholds. Defaults are Ferrostar 0.59.0's demo configuration
/// (a bicycle profile); tune them for motorcycles by replaying recorded
/// rides with tool/replay_tuning.dart before changing them.
class NavigationTuning {
  const NavigationTuning({
    this.offRouteMeters = 50,
    this.entryMeters = 30,
    this.exitMeters = 5,
    this.advanceMaxAccuracy = 32,
    this.offRouteFixes = 3,
    this.rerouteCooldown = const Duration(seconds: 5),
    this.rerouteMinMovement = 50,
    this.cueToleranceMeters = 5,
    this.minMovementMeters = 8,
    this.arrivalMeters = 40,
    this.arrivalRemainingMeters = 60,
    this.arrivalMaxAccuracy = 35,
    this.dwellMeters = 60,
    this.dwellSpeedMps = 2,
    this.dwellDuration = const Duration(seconds: 10),
    this.passedStopMeters = 60,
  });

  /// RouteDeviationTracking.StaticThreshold max deviation; the limit used is
  /// at least twice the fix's accuracy.
  final double offRouteMeters;

  /// stepAdvanceDistanceEntryAndExit: latch within this distance of the end.
  final double entryMeters;

  /// ...then advance once this far off the step.
  final double exitMeters;

  /// Fixes less accurate than this never advance a step.
  final double advanceMaxAccuracy;

  /// Consecutive completely-off-route fixes before a reroute (SauriMart;
  /// Ferrostar reroutes on the first).
  final int offRouteFixes;

  /// FerrostarCore minimumTimeBeforeRecalculation.
  final Duration rerouteCooldown;

  /// FerrostarCore minimumMovementBeforeRecalculation.
  final double rerouteMinMovement;

  /// RouteStep.get_current_spoken_instruction tolerance.
  final double cueToleranceMeters;

  /// SauriMart: movement before a direction of travel is trusted (U-turns).
  final double minMovementMeters;

  /// SauriMart arrival: within this distance of the stop...
  final double arrivalMeters;

  /// ...with at most this much of the route left.
  final double arrivalRemainingMeters;

  /// Fixes less accurate than this never arrive.
  final double arrivalMaxAccuracy;

  /// Also arrived after [dwellDuration] below [dwellSpeedMps] within
  /// [dwellMeters] of the stop.
  final double dwellMeters;
  final double dwellSpeedMps;
  final Duration dwellDuration;

  /// Also arrived when past the end of the route within this distance.
  final double passedStopMeters;

  NavigationTuning copyWith({
    double? offRouteMeters,
    double? entryMeters,
    double? exitMeters,
    double? advanceMaxAccuracy,
    int? offRouteFixes,
    Duration? rerouteCooldown,
    double? rerouteMinMovement,
    double? cueToleranceMeters,
    double? minMovementMeters,
    double? arrivalMeters,
    double? arrivalRemainingMeters,
    double? arrivalMaxAccuracy,
    double? dwellMeters,
    double? dwellSpeedMps,
    Duration? dwellDuration,
    double? passedStopMeters,
  }) => NavigationTuning(
    offRouteMeters: offRouteMeters ?? this.offRouteMeters,
    entryMeters: entryMeters ?? this.entryMeters,
    exitMeters: exitMeters ?? this.exitMeters,
    advanceMaxAccuracy: advanceMaxAccuracy ?? this.advanceMaxAccuracy,
    offRouteFixes: offRouteFixes ?? this.offRouteFixes,
    rerouteCooldown: rerouteCooldown ?? this.rerouteCooldown,
    rerouteMinMovement: rerouteMinMovement ?? this.rerouteMinMovement,
    cueToleranceMeters: cueToleranceMeters ?? this.cueToleranceMeters,
    minMovementMeters: minMovementMeters ?? this.minMovementMeters,
    arrivalMeters: arrivalMeters ?? this.arrivalMeters,
    arrivalRemainingMeters: arrivalRemainingMeters ?? this.arrivalRemainingMeters,
    arrivalMaxAccuracy: arrivalMaxAccuracy ?? this.arrivalMaxAccuracy,
    dwellMeters: dwellMeters ?? this.dwellMeters,
    dwellSpeedMps: dwellSpeedMps ?? this.dwellSpeedMps,
    dwellDuration: dwellDuration ?? this.dwellDuration,
    passedStopMeters: passedStopMeters ?? this.passedStopMeters,
  );

  @override
  String toString() =>
      'offRoute=${offRouteMeters}m entry=${entryMeters}m exit=${exitMeters}m '
      'accuracy<=${advanceMaxAccuracy}m fixes=$offRouteFixes '
      'arrive=${arrivalMeters}m dwell=${dwellDuration.inSeconds}s';
}

double _distance(NavigationPoint a, NavigationPoint b) {
  const radians = math.pi / 180;
  final dLat = (b.latitude - a.latitude) * radians;
  final dLon = (b.longitude - a.longitude) * radians;
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.latitude * radians) *
          math.cos(b.latitude * radians) *
          math.pow(math.sin(dLon / 2), 2);
  return 12742000 * math.asin(math.sqrt(h.clamp(0, 1)));
}

class NavigationProgress {
  const NavigationProgress(
    this.crossTrackMeters,
    this.remainingMeters,
    this.remainingDuration,
    this.maneuver,
    this.distanceToManeuver,
    this.voiceCue, {
    this.current,
    this.snappedPoint,
    this.routeBearing,
    this.speedLimit,
    this.snappedSegment,
    this.following,
  });
  final double crossTrackMeters, remainingMeters, distanceToManeuver;
  final Duration remainingDuration;

  /// Route segment under [snappedPoint] (segment i joins points i and i+1).
  /// Splits the route line into travelled and remaining parts.
  final int? snappedSegment;

  /// The maneuver after [maneuver], for a "Then …" preview; null at the end.
  final NavigationManeuver? following;

  /// The fix moved onto the current step's line (Ferrostar's
  /// snapped_user_location). Steadier than the raw fix for the rider marker.
  final NavigationPoint? snappedPoint;

  /// Bearing of the route segment under [snappedPoint], degrees clockwise
  /// from north (Ferrostar's CourseFiltering.SnapToRoute). Steadier than the
  /// GPS heading for the camera, especially at low speed.
  final double? routeBearing;

  /// Posted limit on the segment under [snappedPoint], when annotated.
  final NavigationSpeedLimit? speedLimit;

  /// The next maneuver the rider must make.
  final NavigationManeuver maneuver;

  /// The step the rider is on now; its street is the current road.
  final NavigationManeuver? current;
  final NavigationVoiceCue? voiceCue;
}

/// The nearest point of a step's line to a fix.
class _Snap {
  const _Snap(this.distance, this.along, this.segment, this.point);

  /// Metres from the fix to the line.
  final double distance;

  /// Metres from the route start to the snapped point.
  final double along;

  /// Route segment index the point lies on (segment i joins points i, i+1).
  final int segment;
  final NavigationPoint point;
}

/// Initial great-circle bearing from [a] to [b], degrees in [0, 360).
double _bearing(NavigationPoint a, NavigationPoint b) {
  const r = math.pi / 180;
  final phi1 = a.latitude * r, phi2 = b.latitude * r;
  final dLambda = (b.longitude - a.longitude) * r;
  final y = math.sin(dLambda) * math.cos(phi2);
  final x = math.cos(phi1) * math.sin(phi2) - math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
  return (math.atan2(y, x) / r + 360) % 360;
}

/// Step-based progress, deviation and step advance, adapted from Ferrostar
/// 0.59.0 (navigation_controller, deviation_detection, step_advance; BSD-3,
/// see THIRD_PARTY_NOTICES.md). Step i runs from maneuver i to maneuver i+1.
///
/// Two SauriMart extensions, both absent from Ferrostar:
/// * A U-turn exit. On an out-and-back over the same road the rider never
///   leaves the current step's line, so after the entry latch the step also
///   advances once movement runs against the current step's last segment and
///   along the next step's first segment.
/// * Off the current step but on a later one, the tracker jumps to that step
///   instead of treating it as a deviation that needs a new route.
class _StepTracker {
  _StepTracker(this.route, this.tuning) : _lastStep = _finalStep(route);
  final NavigationTuning tuning;

  final NavigationRoute route;

  /// Last step a rider can be on. A zero-length final "arrive" step is
  /// excluded; arrival is decided by the navigator.
  final int _lastStep;
  int _step = 0;
  bool _reachedEnd = false;
  NavigationPoint? _latchedAt;

  static int _finalStep(NavigationRoute route) {
    var last = route.maneuvers.length - 1;
    if (last > 0 && route.maneuvers[last].geometryIndex >= route.geometry.length - 1) last--;
    return math.max(0, last);
  }

  /// No later step has length: the rider is on the final stretch.
  bool get onLastStep => _nextRealStep() == null;

  int _start(int step) => route.maneuvers[step].geometryIndex;
  int _end(int step) => step + 1 < route.maneuvers.length
      ? route.maneuvers[step + 1].geometryIndex
      : route.geometry.length - 1;

  _Snap _snap(NavigationPoint point, int step) {
    final geometry = route.geometry;
    final offsets = route.geometryOffsets;
    final from = _start(step), to = _end(step);
    if (to <= from) {
      return _Snap(_distance(point, geometry[from]), offsets[from], math.min(from, geometry.length - 2), geometry[from]);
    }
    // Local equirectangular projection around the fix.
    const scale = 111195.0;
    final longitudeScale = scale * math.cos(point.latitude * math.pi / 180);
    var best = double.infinity, along = offsets[from], segment = from, bestT = 0.0;
    for (var i = from; i < to; i++) {
      final a = geometry[i], b = geometry[i + 1];
      final ax = (a.longitude - point.longitude) * longitudeScale,
          ay = (a.latitude - point.latitude) * scale;
      final bx = (b.longitude - point.longitude) * longitudeScale,
          by = (b.latitude - point.latitude) * scale;
      final dx = bx - ax, dy = by - ay;
      final length = dx * dx + dy * dy;
      final t = length == 0 ? 0.0 : (-(ax * dx + ay * dy) / length).clamp(0.0, 1.0);
      final distance = math.sqrt(math.pow(ax + t * dx, 2) + math.pow(ay + t * dy, 2));
      // Ties keep the first segment, as Ferrostar does.
      if (distance < best) {
        best = distance;
        along = offsets[i] + t * (offsets[i + 1] - offsets[i]);
        segment = i;
        bestT = t;
      }
    }
    final a = geometry[segment], b = geometry[segment + 1];
    final snapped = NavigationPoint(
      a.latitude + (b.latitude - a.latitude) * bestT,
      a.longitude + (b.longitude - a.longitude) * bestT,
    );
    return _Snap(best, along, segment, snapped);
  }

  /// Deviation from the current step, then from later steps only.
  ({NavigationDeviation kind, int? futureStep}) _deviation(NavigationPoint point, double threshold, _Snap current) {
    if (current.distance <= threshold) return (kind: NavigationDeviation.none, futureStep: null);
    for (var s = _step + 1; s <= _lastStep; s++) {
      if (_snap(point, s).distance <= threshold) {
        return (kind: NavigationDeviation.offStepOnRoute, futureStep: s);
      }
    }
    return (kind: NavigationDeviation.offRoute, futureStep: null);
  }

  ({double x, double y}) _vector(NavigationPoint from, NavigationPoint to) {
    const scale = 111195.0;
    return (
      x: (to.longitude - from.longitude) * scale * math.cos(from.latitude * math.pi / 180),
      y: (to.latitude - from.latitude) * scale,
    );
  }

  /// The next step with length; zero-length steps (an intermediate stop's
  /// "arrive") are passed over.
  int? _nextRealStep() {
    final offsets = route.geometryOffsets;
    for (var s = _step + 1; s <= _lastStep; s++) {
      if (offsets[_end(s)] - offsets[_start(s)] > 0.5) return s;
    }
    return null;
  }

  /// U-turn exit (SauriMart extension). Returns the step to advance to.
  int? _turnedOntoNext(NavigationPoint point, double threshold) {
    final latched = _latchedAt;
    final target = _nextRealStep();
    if (latched == null || target == null) return null;
    if (_distance(latched, point) < tuning.minMovementMeters) return null;
    final g = route.geometry;
    final end = _end(_step);
    // Last non-degenerate segment into the step end, first one out of it.
    var i = end;
    while (i > 0 && _distance(g[i - 1], g[i]) <= 0.5) {
      i--;
    }
    var o = math.max(end, _start(target));
    while (o + 1 < g.length && _distance(g[o], g[o + 1]) <= 0.5) {
      o++;
    }
    if (i < 1 || o + 1 >= g.length) return null;
    final motion = _vector(latched, point);
    final incoming = _vector(g[i - 1], g[i]);
    final outgoing = _vector(g[o], g[o + 1]);
    final against = motion.x * incoming.x + motion.y * incoming.y < 0;
    final along = motion.x * outgoing.x + motion.y * outgoing.y > 0;
    return against && along && _snap(point, target).distance <= threshold ? target : null;
  }

  /// Steps entered during the current update, in order. A jump records every
  /// step it passes over, as Ferrostar's one-step-at-a-time speed run would
  /// emit a step-advance event for each.
  final _entered = <int>[];

  void _advanceTo(int step) {
    for (var s = _step + 1; s <= step; s++) {
      _entered.add(s);
    }
    _step = step;
    _reachedEnd = false;
    _latchedAt = null;
  }

  ({NavigationProgress progress, NavigationDeviation deviation, List<int> enteredSteps}) update(
    NavigationPoint point,
    double accuracy,
    double threshold,
  ) {
    _entered.clear();
    // One fix may pass several steps (Ferrostar's "speed run").
    for (var guard = 0; guard < route.maneuvers.length && _step < _lastStep; guard++) {
      if (accuracy > tuning.advanceMaxAccuracy) break;
      if (!_reachedEnd) {
        if (_distance(point, route.geometry[_end(_step)]) <= tuning.entryMeters) {
          _reachedEnd = true;
          _latchedAt = point;
        }
        break;
      }
      final current = _snap(point, _step);
      final exited = current.distance >= tuning.exitMeters &&
          _deviation(point, threshold, current).kind != NavigationDeviation.offRoute;
      if (exited) {
        _advanceTo(_step + 1);
        continue;
      }
      final turned = _turnedOntoNext(point, threshold);
      if (turned != null) {
        _advanceTo(turned);
        continue;
      }
      break;
    }
    var snap = _snap(point, _step);
    var deviation = _deviation(point, threshold, snap);
    final future = deviation.futureStep;
    if (deviation.kind == NavigationDeviation.offStepOnRoute && future != null) {
      _advanceTo(future);
      snap = _snap(point, _step);
      deviation = (kind: NavigationDeviation.none, futureStep: null);
    }
    return (
      progress: _progress(snap),
      deviation: deviation.kind,
      enteredSteps: List<int>.unmodifiable(_entered),
    );
  }

  /// Metres from [point] to the line of [step].
  double distanceToStep(NavigationPoint point, int step) => _snap(point, step).distance;

  NavigationProgress _progress(_Snap snap) {
    final offsets = route.geometryOffsets;
    final maneuvers = route.maneuvers;
    final current = maneuvers[_step];
    final next = _step + 1 < maneuvers.length ? maneuvers[_step + 1] : current;
    final stepEnd = offsets[_end(_step)];
    final toManeuver = math.max(0.0, stepEnd - snap.along);
    final total = offsets.last;
    final fraction = total == 0 ? 0.0 : (1 - snap.along / total).clamp(0.0, 1.0);

    // Time remaining from step durations when every step has one (Ferrostar's
    // calculate_trip_progress); otherwise the route duration pro rata.
    var remaining = route.duration * fraction;
    if (maneuvers.every((m) => m.stepDuration != null)) {
      final stepLength = stepEnd - offsets[_start(_step)];
      final share = stepLength <= 0 ? 0.0 : (toManeuver / stepLength).clamp(0.0, 1.0);
      remaining = current.stepDuration! * share;
      for (var s = _step + 1; s < maneuvers.length; s++) {
        remaining += maneuvers[s].stepDuration!;
      }
    }

    // A step's cues announce the maneuver at its end; speak the latest one
    // passed, within Ferrostar's 5 m tolerance.
    NavigationVoiceCue? cue;
    for (final candidate in current.voice) {
      if (toManeuver - candidate.triggerMeters <= tuning.cueToleranceMeters &&
          (cue == null || candidate.triggerMeters < cue.triggerMeters)) {
        cue = candidate;
      }
    }
    // Ferrostar's apply_snapped_course: the bearing to the next point along
    // the line. Zero-length segments (duplicated vertices) look further on.
    final g = route.geometry;
    double? bearing;
    for (var i = snap.segment; i + 1 < g.length; i++) {
      if (_distance(g[i], g[i + 1]) > 0.5) {
        bearing = _bearing(g[i], g[i + 1]);
        break;
      }
    }
    final limits = route.segmentSpeedLimits;
    return NavigationProgress(
      snap.distance,
      route.distanceMeters * fraction,
      remaining,
      next,
      toManeuver,
      cue,
      current: current,
      snappedPoint: snap.point,
      routeBearing: bearing,
      speedLimit: snap.segment < limits.length ? limits[snap.segment] : null,
      snappedSegment: snap.segment,
      following: _step + 2 < maneuvers.length ? maneuvers[_step + 2] : null,
    );
  }
}
