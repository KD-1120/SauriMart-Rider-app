import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

/// SauriMart Navigation on Google Maps: the same scene the MapLibre map and
/// the code-drawn previews draw, rendered with the Google Maps SDK the app
/// already ships (same key and app restrictions as Google Navigation, vector
/// tiles, Google's own dark scheme at night). Mobile dynamic maps carry no
/// per-load charge, unlike the Map Tiles API a MapLibre style would need.
///
/// The route comes from SauriMart's routing engine; showing it on a Google
/// map is allowed. The Google logo must stay visible, so the map padding
/// keeps it clear of the trip bar.
Widget googleNavigationMap(BuildContext context, NavigationMapScene scene, NavigationMapCallbacks callbacks) =>
    GoogleSceneMap(scene: scene, callbacks: callbacks);

/// Height of the bottom chrome (trip bar and speed row) the logo must clear.
const _bottomChrome = 168.0;

class GoogleSceneMap extends StatefulWidget {
  const GoogleSceneMap({super.key, required this.scene, required this.callbacks});
  final NavigationMapScene scene;
  final NavigationMapCallbacks callbacks;

  @override
  State<GoogleSceneMap> createState() => _GoogleSceneMapState();
}

class _GoogleSceneMapState extends State<GoogleSceneMap> {
  GoogleMapViewController? _map;
  bool _drawing = false, _pending = false;
  Polyline? _travelled, _casing, _route;
  Marker? _puck;
  Circle? _halo;
  final _stops = <Marker>[];
  List<NavigationMapStop>? _drawnStops;
  NavigationCameraMode? _cameraMode;
  List<NavigationPoint>? _overviewRoute;
  EdgeInsets? _padding;
  bool? _night;
  Size _size = Size.zero;
  double _safeBottom = 0;
  static final _images = <String, Future<ImageDescriptor>>{};

  LatLng _ll(NavigationPoint p) => LatLng(latitude: p.latitude, longitude: p.longitude);

  @override
  void didUpdateWidget(GoogleSceneMap old) {
    super.didUpdateWidget(old);
    if (!identical(old.scene, widget.scene)) unawaited(_sync());
  }

  Future<void> _created(GoogleMapViewController controller) async {
    _map = controller;
    await _sync();
  }

  Future<void> _sync() async {
    if (_map == null || !mounted) return;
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
    } catch (error) {
      debugPrint('[SauriMart Navigation] Google map update failed: $error');
      if (mounted) widget.callbacks.onUnavailable();
    } finally {
      _drawing = false;
    }
  }

  Future<ImageDescriptor> _image(String key, void Function(Canvas, Size) paint, Size size) =>
      _images[key] ??= () async {
        const ratio = 3.0;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(ratio);
        paint(canvas, size);
        final image = await recorder.endRecording().toImage(
              (size.width * ratio).ceil(),
              (size.height * ratio).ceil(),
            );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return registerBitmapImage(bitmap: bytes!, imagePixelRatio: ratio, width: size.width, height: size.height);
      }();

  Future<Polyline?> _line(Polyline? line, List<NavigationPoint> points, Color color, double width, double z) async {
    final map = _map!;
    if (points.length < 2) {
      if (line != null) await map.removePolylines([line]);
      return null;
    }
    final options = PolylineOptions(
      points: points.map(_ll).toList(),
      strokeColor: color,
      strokeWidth: width,
      strokeJointType: StrokeJointType.round,
      zIndex: z,
    );
    if (line == null) return (await map.addPolylines([options])).firstOrNull;
    return (await map.updatePolylines([line.copyWith(options: options)])).firstOrNull ?? line;
  }

  Future<void> _draw(NavigationMapScene scene) async {
    final map = _map!;
    final colors = scene.night ? NavigationMapColors.night : NavigationMapColors.day;
    if (_night != scene.night) {
      _night = scene.night;
      await map.setMapColorScheme(scene.night ? MapColorScheme.dark : MapColorScheme.light);
    }

    _travelled = await _line(_travelled, scene.travelled, colors.travelled, 8, 1);
    _casing = await _line(_casing, scene.remaining, colors.routeCasing, 12, 2);
    _route = await _line(_route, scene.remaining, colors.route, 8, 3);

    if (!_sameStops(_drawnStops, scene.stops)) {
      if (_stops.isNotEmpty) await map.removeMarkers(_stops);
      _stops.clear();
      final options = [
        for (final stop in scene.stops)
          MarkerOptions(
            position: _ll(stop.point),
            icon: await _image(
              stop.imageKey,
              (canvas, size) => paintNavigationPin(canvas, Offset(size.width / 2, size.height - 2), 34, stop),
              const Size(44, 46),
            ),
            anchor: const MarkerAnchor(u: 0.5, v: 1),
            zIndex: 4,
          ),
      ];
      _stops.addAll((await map.addMarkers(options)).whereType<Marker>());
      _drawnStops = scene.stops;
    }

    final puck = scene.puck;
    final accuracy = scene.puckAccuracyMeters;
    if (puck != null && accuracy != null && (scene.puckWeak || accuracy > 15)) {
      final options = CircleOptions(
        position: _ll(puck),
        radius: accuracy,
        fillColor: colors.puck.withValues(alpha: 0.18),
        strokeColor: colors.puck.withValues(alpha: 0.35),
        strokeWidth: 1,
        zIndex: 4,
      );
      _halo = _halo == null
          ? (await map.addCircles([options])).firstOrNull
          : (await map.updateCircles([_halo!.copyWith(options: options)])).firstOrNull ?? _halo;
    } else if (_halo != null) {
      await map.removeCircles([_halo!]);
      _halo = null;
    }

    if (puck != null) {
      final key = scene.puckWeak ? 'puck-weak' : (scene.night ? 'puck-night' : 'puck');
      // Flat markers turn with the ground, so rotation is the heading from
      // north whatever the camera bearing.
      final options = MarkerOptions(
        position: _ll(puck),
        icon: await _image(
          key,
          (canvas, size) => paintNavigationPuck(canvas, size.center(Offset.zero), 18, 0,
              color: scene.puckWeak ? colors.puckWeak : colors.puck, weak: scene.puckWeak),
          const Size(46, 46),
        ),
        anchor: const MarkerAnchor(u: 0.5, v: 0.5),
        flat: true,
        rotation: scene.puckBearing % 360,
        zIndex: 5,
      );
      _puck = _puck == null
          ? (await map.addMarkers([options])).firstOrNull
          : (await map.updateMarkers([_puck!.copyWith(options: options)])).firstOrNull ?? _puck;
    } else if (_puck != null) {
      await map.removeMarkers([_puck!]);
      _puck = null;
    }

    await _camera(scene);
  }

  Future<void> _setPadding(EdgeInsets padding) async {
    if (_padding == padding) return;
    _padding = padding;
    await _map!.setPadding(padding);
  }

  Future<void> _camera(NavigationMapScene scene) async {
    final map = _map!;
    final changed = scene.camera != _cameraMode;
    _cameraMode = scene.camera;
    switch (scene.camera) {
      case NavigationCameraMode.free:
        return;
      case NavigationCameraMode.follow:
        final target = scene.puck ?? scene.cameraTarget;
        if (target == null) return;
        // The visible area's centre is the follow anchor, and the bottom
        // padding keeps the Google logo above the trip bar.
        final a = scene.followAnchor;
        final landscape = _size.width > _size.height * 1.2;
        final bottom = landscape ? _safeBottom : _bottomChrome + _safeBottom;
        await _setPadding(EdgeInsets.only(
          top: math.max(0, _size.height * (a.dy * 2 - 1) + bottom),
          bottom: bottom,
          left: math.max(0, _size.width * (a.dx * 2 - 1)),
        ));
        await map.animateCamera(
          CameraUpdate.newCameraPosition(CameraPosition(
            target: _ll(target),
            bearing: scene.cameraBearing,
            tilt: scene.tilt,
            zoom: scene.zoom,
          )),
          duration: Duration(milliseconds: changed ? 700 : 950),
        );
      case NavigationCameraMode.overview:
        final points = [...scene.remaining, ...scene.stops.map((s) => s.point), ?scene.puck];
        if (points.isEmpty) return;
        if (!changed && identical(_overviewRoute, scene.route)) return;
        _overviewRoute = scene.route;
        await _setPadding(navigationOverviewPadding(_size));
        if (points.length == 1) {
          await map.animateCamera(CameraUpdate.newLatLngZoom(_ll(points.first), 16));
          return;
        }
        final lats = points.map((p) => p.latitude), lngs = points.map((p) => p.longitude);
        await map.animateCamera(CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(latitude: lats.reduce(math.min), longitude: lngs.reduce(math.min)),
            northeast: LatLng(latitude: lats.reduce(math.max), longitude: lngs.reduce(math.max)),
          ),
          padding: 24,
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
    _safeBottom = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size != _size) {
        _size = size;
        _padding = null;
        _overviewRoute = null;
        if (_map != null) scheduleMicrotask(_sync);
      }
      return GoogleMapsMapView(
        initialCameraPosition: CameraPosition(
          target: start == null ? const LatLng(latitude: 5.6037, longitude: -0.187) : _ll(start),
          zoom: 15,
        ),
        initialCompassEnabled: false,
        initialMapToolbarEnabled: false,
        initialZoomControlsEnabled: false,
        initialTiltGesturesEnabled: false,
        initialMapColorScheme: widget.scene.night ? MapColorScheme.dark : MapColorScheme.light,
        onViewCreated: _created,
        onCameraMoveStarted: (_, gesture) {
          if (gesture) widget.callbacks.onUserGesture();
        },
      );
    });
  }
}
