import 'dart:async';
import 'dart:math' as math;

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;

import 'map_scene.dart';
import 'navigation.dart';

/// What a map tells the guidance screen.
class NavigationMapCallbacks {
  const NavigationMapCallbacks({required this.onUserGesture, required this.onUnavailable});

  /// The rider panned, zoomed or turned the map by hand.
  final VoidCallback onUserGesture;

  /// The map could not be shown (style or tiles failed).
  final VoidCallback onUnavailable;
}

/// Builds the map under the guidance chrome. The default draws on MapLibre;
/// tests and previews pass [NavigationScenePreview].
typedef NavigationMapBuilder = Widget Function(
  BuildContext context,
  NavigationMapScene scene,
  NavigationMapCallbacks callbacks,
);

/// Draws a [NavigationMapScene] on a MapLibre map: cased route with the
/// travelled part greyed, stop pins, a heading-aware rider marker with an
/// accuracy halo, and a camera that follows with the rider in the lower
/// third, shows the overview, or leaves the map where the rider put it.
class MapLibreSceneMap extends StatefulWidget {
  const MapLibreSceneMap({
    super.key,
    required this.style,
    required this.scene,
    required this.callbacks,
  });
  final String style;
  final NavigationMapScene scene;
  final NavigationMapCallbacks callbacks;

  @override
  State<MapLibreSceneMap> createState() => _MapLibreSceneMapState();
}

class _MapLibreSceneMapState extends State<MapLibreSceneMap> {
  MapLibreMapController? _map;
  bool _ready = false, _drawing = false, _pending = false;
  Line? _casing, _route, _travelled;
  Symbol? _puck;
  Circle? _halo;
  final _stops = <Symbol>[];
  final _images = <String>{};
  List<NavigationMapStop>? _drawnStops;
  NavigationCameraMode? _cameraMode;
  List<NavigationPoint>? _overviewRoute;
  EdgeInsets? _insets;
  Size _size = Size.zero;

  LatLng _ll(NavigationPoint p) => LatLng(p.latitude, p.longitude);

  @override
  void didUpdateWidget(MapLibreSceneMap old) {
    super.didUpdateWidget(old);
    if (!identical(old.scene, widget.scene)) unawaited(_sync());
  }

  Future<void> _image(String key, void Function(Canvas, Size) paint, Size size) async {
    if (_images.contains(key)) return;
    final bytes = await navigationMarkerPng(paint, size);
    await _map!.addImage(key, bytes, false, 3);
    _images.add(key);
  }

  Future<void> _stopImage(NavigationMapStop stop) => _image(
        stop.imageKey,
        (canvas, size) => paintNavigationPin(canvas, Offset(size.width / 2, size.height - 2), 34, stop),
        const Size(44, 46),
      );

  Future<void> _sync() async {
    if (!_ready || _map == null || !mounted) return;
    if (_drawing) {
      _pending = true;
      return;
    }
    _drawing = true;
    try {
      do {
        _pending = false;
        await _draw(widget.scene);
      } while (mounted && _pending);
    } catch (_) {
      if (mounted) widget.callbacks.onUnavailable();
    } finally {
      _drawing = false;
    }
  }

  Future<void> _line(Line? line, List<NavigationPoint> points, LineOptions style, void Function(Line?) keep) async {
    final map = _map!;
    if (points.length < 2) {
      if (line != null) await map.removeLine(line);
      keep(null);
      return;
    }
    final options = style.copyWith(LineOptions(geometry: points.map(_ll).toList()));
    if (line == null) {
      keep(await map.addLine(options));
    } else {
      await map.updateLine(line, options);
    }
  }

  Future<void> _draw(NavigationMapScene scene) async {
    final map = _map!;
    final colors = scene.night ? NavigationMapColors.night : NavigationMapColors.day;
    final hex = NavigationMapColors.hex;

    // Route: casing under the remaining line; travelled part grey. Lines
    // are drawn in creation order, so the travelled line goes first.
    await _line(_travelled, scene.travelled,
        LineOptions(lineColor: hex(colors.travelled), lineWidth: 8, lineJoin: 'round'), (l) => _travelled = l);
    await _line(_casing, scene.remaining,
        LineOptions(lineColor: hex(colors.routeCasing), lineWidth: 12, lineJoin: 'round'), (l) => _casing = l);
    await _line(_route, scene.remaining,
        LineOptions(lineColor: hex(colors.route), lineWidth: 8, lineJoin: 'round'), (l) => _route = l);

    // Stops, redrawn only when they change (a stop reached or a reroute).
    if (!_sameStops(_drawnStops, scene.stops)) {
      for (final s in _stops) {
        await map.removeSymbol(s);
      }
      _stops.clear();
      for (final stop in scene.stops) {
        await _stopImage(stop);
        _stops.add(await map.addSymbol(SymbolOptions(
          geometry: _ll(stop.point),
          iconImage: stop.imageKey,
          iconAnchor: 'bottom',
          zIndex: 1,
        )));
      }
      _drawnStops = scene.stops;
    }

    // Accuracy halo, sized in screen pixels for the current zoom.
    final puck = scene.puck;
    final accuracy = scene.puckAccuracyMeters;
    final mapZoom = map.cameraPosition?.zoom ?? scene.zoom;
    if (puck != null && accuracy != null && (scene.puckWeak || accuracy > 15)) {
      final mpp = 156543.03392 * math.cos(puck.latitude * math.pi / 180) / math.pow(2, mapZoom);
      final options = CircleOptions(
        geometry: _ll(puck),
        circleRadius: math.min(400, accuracy / mpp),
        circleColor: hex(colors.puck),
        circleOpacity: 0.18,
        circleStrokeColor: hex(colors.puck),
        circleStrokeOpacity: 0.35,
        circleStrokeWidth: 1,
      );
      _halo == null ? _halo = await map.addCircle(options) : await map.updateCircle(_halo!, options);
    } else if (_halo != null) {
      await map.removeCircle(_halo!);
      _halo = null;
    }

    // Rider marker. Icons rotate with the viewport, so the arrow turns by the
    // heading less the map's own bearing.
    if (puck != null) {
      final key = scene.puckWeak ? 'sauri-puck-weak' : (scene.night ? 'sauri-puck-night' : 'sauri-puck');
      await _image(
        key,
        (canvas, size) => paintNavigationPuck(canvas, size.center(Offset.zero), 15, 0,
            color: scene.puckWeak ? colors.puckWeak : colors.puck, weak: scene.puckWeak),
        const Size(40, 40),
      );
      final mapBearing = scene.camera == NavigationCameraMode.follow
          ? scene.cameraBearing
          : scene.camera == NavigationCameraMode.overview
              ? 0.0
              : map.cameraPosition?.bearing ?? 0;
      final options = SymbolOptions(
        geometry: _ll(puck),
        iconImage: key,
        iconRotate: (scene.puckBearing - mapBearing) % 360,
        zIndex: 2,
      );
      _puck == null ? _puck = await map.addSymbol(options) : await map.updateSymbol(_puck!, options);
    } else if (_puck != null) {
      await map.removeSymbol(_puck!);
      _puck = null;
    }

    await _camera(scene);
  }

  Future<void> _camera(NavigationMapScene scene) async {
    final map = _map!;
    final mode = scene.camera;
    final changed = mode != _cameraMode;
    _cameraMode = mode;
    switch (mode) {
      case NavigationCameraMode.free:
        return;
      case NavigationCameraMode.follow:
        final target = scene.puck ?? scene.cameraTarget;
        if (target == null) return;
        // Move the camera centre to the follow anchor (lower third; right of
        // the turn card in landscape) so the road ahead stays visible.
        final a = scene.followAnchor;
        final insets = EdgeInsets.only(
          top: math.max(0, _size.height * (a.dy * 2 - 1)),
          left: math.max(0, _size.width * (a.dx * 2 - 1)),
        );
        if (_insets != insets) {
          _insets = insets;
          await map.updateContentInsets(insets, false);
        }
        await map.animateCamera(
          CameraUpdate.newCameraPosition(CameraPosition(
            target: _ll(target),
            bearing: scene.cameraBearing,
            tilt: scene.tilt,
            zoom: scene.zoom,
          )),
          duration: changed ? const Duration(milliseconds: 700) : const Duration(milliseconds: 950),
        );
      case NavigationCameraMode.overview:
        final points = [...scene.remaining, ...scene.stops.map((s) => s.point), ?scene.puck];
        if (points.isEmpty) return;
        if (!changed && identical(_overviewRoute, scene.route)) return;
        _overviewRoute = scene.route;
        if (_insets != EdgeInsets.zero) {
          _insets = EdgeInsets.zero;
          await map.updateContentInsets(EdgeInsets.zero, false);
        }
        final lats = points.map((p) => p.latitude), lngs = points.map((p) => p.longitude);
        final pad = navigationOverviewPadding(_size);
        await map.animateCamera(CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(lats.reduce(math.min), lngs.reduce(math.min)),
            northeast: LatLng(lats.reduce(math.max), lngs.reduce(math.max)),
          ),
          left: pad.left,
          top: pad.top,
          right: pad.right,
          bottom: pad.bottom,
        ));
    }
  }

  static bool _sameStops(List<NavigationMapStop>? a, List<NavigationMapStop> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].imageKey != b[i].imageKey ||
          a[i].point.latitude != b[i].point.latitude ||
          a[i].point.longitude != b[i].point.longitude) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.scene.puck ?? widget.scene.cameraTarget ?? widget.scene.stops.firstOrNull?.point;
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size != _size) {
        _size = size;
        _insets = null;
        if (_ready) unawaited(_sync());
      }
      return MapLibreMap(
        styleString: widget.style,
        initialCameraPosition: CameraPosition(
          target: start == null ? const LatLng(5.6037, -0.187) : _ll(start),
          zoom: 15,
        ),
        compassEnabled: false,
        rotateGesturesEnabled: true,
        tiltGesturesEnabled: false,
        trackCameraPosition: true,
        myLocationEnabled: false,
        attributionButtonPosition: AttributionButtonPosition.bottomLeft,
        onMapCreated: (c) => _map = c,
        onStyleLoadedCallback: () async {
          final map = _map;
          if (map == null) return;
          _images.clear();
          _casing = _route = _travelled = null;
          _puck = null;
          _halo = null;
          _stops.clear();
          _drawnStops = null;
          _cameraMode = null;
          try {
            await map.setSymbolIconAllowOverlap(true);
            await map.setSymbolIconIgnorePlacement(true);
          } catch (_) {}
          _ready = true;
          await _sync();
        },
        onCameraMoveStarted: (reason) {
          if (reason == CameraMoveReason.gesture) widget.callbacks.onUserGesture();
        },
      );
    });
  }
}
