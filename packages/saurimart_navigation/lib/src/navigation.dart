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

class NavigationManeuver {
  const NavigationManeuver({
    required this.instruction,
    required this.geometryIndex,
  });
  final String instruction;
  final int geometryIndex;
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
  }) : geometry = List.unmodifiable(geometry),
       maneuvers = List.unmodifiable(maneuvers) {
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
      if (maneuvers[i].geometryIndex < maneuvers[i - 1].geometryIndex)
        throw ArgumentError('Maneuvers must be ordered');
    }
  }
  final List<NavigationPoint> geometry;
  final List<NavigationManeuver> maneuvers;
  final double distanceMeters;
  final Duration duration;
  final String provider;
  final bool isNavigable;
}

abstract interface class NavigationRoutingProvider {
  Future<NavigationRoute> route(
    NavigationPoint origin,
    NavigationDestination destination,
  );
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

class NavigationSnapshot {
  const NavigationSnapshot({
    required this.state,
    this.route,
    this.destination,
    this.distanceToRouteMeters,
    this.error,
  });
  final NavigationState state;
  final NavigationRoute? route;
  final NavigationDestination? destination;
  final double? distanceToRouteMeters;
  final Object? error;
}

/// Manages a single active leg. The host remains responsible for location,
/// permissions, background execution, and confirming delivery actions.
class SauriMartNavigator {
  SauriMartNavigator({required NavigationRoutingProvider routingProvider})
    : _routing = routingProvider;
  final NavigationRoutingProvider _routing;
  final _updates = StreamController<NavigationSnapshot>.broadcast(sync: true);
  NavigationSnapshot _snapshot = const NavigationSnapshot(
    state: NavigationState.idle,
  );
  int _generation = 0;
  int _offRouteSamples = 0;
  bool _disposed = false;
  Stream<NavigationSnapshot> get updates => _updates.stream;
  NavigationSnapshot get snapshot => _snapshot;

  void _emit(NavigationSnapshot value) {
    if (_disposed) return;
    _snapshot = value;
    _updates.add(value);
  }

  Future<void> preview(
    NavigationPoint origin,
    NavigationDestination destination,
  ) async {
    if (_disposed) throw StateError('Navigator is disposed');
    final generation = ++_generation;
    _offRouteSamples = 0;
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
    bool reroute,
  ) async {
    try {
      final route = await _routing.route(origin, destination);
      if (_disposed || generation != _generation) return;
      if (!route.isNavigable)
        throw StateError('Routing provider returned a non-navigable estimate');
      _emit(
        NavigationSnapshot(
          state: reroute ? NavigationState.guiding : NavigationState.ready,
          route: route,
          destination: destination,
        ),
      );
    } catch (error) {
      if (!_disposed && generation == _generation) {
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
    if (_snapshot.state != NavigationState.ready)
      throw StateError('A route must be ready');
    _emit(
      NavigationSnapshot(
        state: NavigationState.guiding,
        route: _snapshot.route,
        destination: _snapshot.destination,
      ),
    );
  }

  /// Accepts accurate fixes only. Three consecutive off-route fixes trigger a
  /// reroute; arrival requires proximity and is reported without delivery updates.
  Future<void> updateLocation(
    NavigationPoint point, {
    required double accuracyMeters,
  }) async {
    if (_snapshot.state != NavigationState.guiding ||
        !accuracyMeters.isFinite ||
        accuracyMeters < 0 ||
        accuracyMeters > 50)
      return;
    final route = _snapshot.route!;
    final destination = _snapshot.destination!;
    if (_distance(point, destination.point) <= 25 && accuracyMeters <= 25) {
      _emit(
        NavigationSnapshot(
          state: NavigationState.arrived,
          route: route,
          destination: destination,
        ),
      );
      return;
    }
    final distance = _distanceToRoute(point, route.geometry);
    _offRouteSamples = distance > math.max(60, accuracyMeters * 2)
        ? _offRouteSamples + 1
        : 0;
    if (_offRouteSamples >= 3) {
      _offRouteSamples = 0;
      final generation = ++_generation;
      _emit(
        NavigationSnapshot(
          state: NavigationState.rerouting,
          route: route,
          destination: destination,
          distanceToRouteMeters: distance,
        ),
      );
      await _request(point, destination, generation, true);
    } else {
      _emit(
        NavigationSnapshot(
          state: NavigationState.guiding,
          route: route,
          destination: destination,
          distanceToRouteMeters: distance,
        ),
      );
    }
  }

  void stop() {
    if (_disposed) return;
    ++_generation;
    _offRouteSamples = 0;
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

double _distanceToRoute(NavigationPoint point, List<NavigationPoint> geometry) {
  // Local equirectangular projection, used only to detect nearby route segments.
  const scale = 111195.0;
  final longitudeScale = scale * math.cos(point.latitude * math.pi / 180);
  var nearest = double.infinity;
  for (var i = 0; i < geometry.length - 1; i++) {
    final a = geometry[i], b = geometry[i + 1];
    final ax = (a.longitude - point.longitude) * longitudeScale,
        ay = (a.latitude - point.latitude) * scale;
    final bx = (b.longitude - point.longitude) * longitudeScale,
        by = (b.latitude - point.latitude) * scale;
    final dx = bx - ax, dy = by - ay;
    final length = dx * dx + dy * dy;
    final t = length == 0
        ? 0.0
        : (-(ax * dx + ay * dy) / length).clamp(0.0, 1.0);
    nearest = math.min(
      nearest,
      math.sqrt(math.pow(ax + t * dx, 2) + math.pow(ay + t * dy, 2)),
    );
  }
  return nearest;
}
