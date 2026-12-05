import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide NavigationDestination;

import 'navigation.dart';

/// How the camera behaves.
enum NavigationCameraMode {
  /// Behind the rider, turned with the road, rider in the lower third.
  follow,

  /// The whole remaining route, north up.
  overview,

  /// The rider moved the map; the camera stays where they left it.
  free,
}

/// A stop drawn on the map.
class NavigationMapStop {
  const NavigationMapStop({
    required this.point,
    required this.label,
    this.kind,
    this.number,
    this.reached = false,
  });
  final NavigationPoint point;
  final String label;

  /// 'pickup' or 'dropoff'; null for a plain destination.
  final String? kind;

  /// Drop-off number on a multi-stop route.
  final int? number;

  /// Already passed; drawn muted.
  final bool reached;

  /// Identifies the marker image this stop needs.
  String get imageKey => reached
      ? 'sauri-stop-reached'
      : kind == 'pickup'
          ? 'sauri-stop-pickup'
          : number != null
              ? 'sauri-stop-$number'
              : 'sauri-stop-destination';
}

/// Everything the map shows at one moment. Map renderers draw this and
/// nothing else, so the code-drawn preview and the device map agree.
class NavigationMapScene {
  const NavigationMapScene({
    this.route = const [],
    this.splitSegment,
    this.splitPoint,
    this.stops = const [],
    this.puck,
    this.puckBearing = 0,
    this.puckAccuracyMeters,
    this.puckWeak = false,
    this.camera = NavigationCameraMode.overview,
    this.cameraTarget,
    this.cameraBearing = 0,
    this.zoom = 16,
    this.tilt = 0,
    this.night = false,
    this.followAnchor = const Offset(0.5, navigationFollowAnchor),
  });

  /// Route line, empty before a route exists.
  final List<NavigationPoint> route;

  /// The rider's snapped position on the route: the line before it is
  /// travelled (muted), after it remaining.
  final int? splitSegment;
  final NavigationPoint? splitPoint;
  final List<NavigationMapStop> stops;

  /// The rider marker, absent until there is a location.
  final NavigationPoint? puck;

  /// Direction the marker points, degrees clockwise from north.
  final double puckBearing;
  final double? puckAccuracyMeters;

  /// No usable GPS: the marker is drawn grey with its accuracy halo.
  final bool puckWeak;
  final NavigationCameraMode camera;

  /// Where the camera looks when there is no rider marker.
  final NavigationPoint? cameraTarget;

  /// Map rotation in follow mode, degrees clockwise from north.
  final double cameraBearing;
  final double zoom;

  /// Camera pitch in degrees (follow mode).
  final double tilt;
  final bool night;

  /// Where the rider sits on screen while following, as fractions of the
  /// width and height.
  final Offset followAnchor;

  bool get _split =>
      route.length >= 2 && splitSegment != null && splitPoint != null && splitSegment! < route.length - 1;

  List<NavigationPoint> get travelled =>
      _split ? [...route.take(splitSegment! + 1), splitPoint!] : const [];

  List<NavigationPoint> get remaining {
    if (route.length < 2) return const [];
    return _split ? [splitPoint!, ...route.skip(splitSegment! + 1)] : route;
  }
}

/// Map colours, day and night. The route is SauriMart blue with a dark
/// casing and the travelled part grey, as riders know from other apps.
class NavigationMapColors {
  const NavigationMapColors._({
    required this.land,
    required this.street,
    required this.streetEdge,
    required this.majorStreet,
    required this.park,
    required this.water,
    required this.routeCasing,
    required this.route,
    required this.travelled,
    required this.puck,
    required this.puckWeak,
    required this.halo,
  });
  final Color land, street, streetEdge, majorStreet, park, water;
  final Color routeCasing, route, travelled, puck, puckWeak, halo;

  static const day = NavigationMapColors._(
    land: Color(0xFFF1EEE8),
    street: Color(0xFFFFFFFF),
    streetEdge: Color(0xFFDAD5CC),
    majorStreet: Color(0xFFFBE7B2),
    park: Color(0xFFCFE6C5),
    water: Color(0xFFAFD3EE),
    routeCasing: Color(0xFF0B4C7D),
    route: Color(0xFF1C82D6),
    travelled: Color(0xFFA5AFBA),
    puck: Color(0xFF116EB2),
    puckWeak: Color(0xFF8C96A1),
    halo: Color(0x33116EB2),
  );
  static const night = NavigationMapColors._(
    land: Color(0xFF17202A),
    street: Color(0xFF2B3947),
    streetEdge: Color(0xFF111820),
    majorStreet: Color(0xFF41505F),
    park: Color(0xFF1C3024),
    water: Color(0xFF0E2A40),
    routeCasing: Color(0xFF082D4C),
    route: Color(0xFF4FA3E0),
    travelled: Color(0xFF4D5A68),
    puck: Color(0xFF4FA3E0),
    puckWeak: Color(0xFF6B7682),
    halo: Color(0x334FA3E0),
  );

  static String hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// Fraction of the screen height where the rider sits while following.
const navigationFollowAnchor = 0.68;

/// Room the overview leaves for the guidance chrome: the turn card above and
/// the trip bar below, or the card panel on the left in landscape.
EdgeInsets navigationOverviewPadding(Size size) => size.width > size.height * 1.2
    ? const EdgeInsets.fromLTRB(440, 40, 96, 110)
    : const EdgeInsets.fromLTRB(56, 300, 96, 230);

// ── Projection ───────────────────────────────────────────────────────────

const _tile = 256.0;

Offset _world(NavigationPoint p, double zoom) {
  final size = _tile * math.pow(2, zoom);
  final x = (p.longitude + 180) / 360 * size;
  final s = math.sin(p.latitude * math.pi / 180).clamp(-0.9999, 0.9999);
  final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * size;
  return Offset(x, y);
}

/// Web-mercator screen projection of a scene.
class NavigationProjection {
  NavigationProjection._(this.size, this.zoom, this.worldCenter, this.anchor, this.bearing, this.latitude);

  /// Builds the projection the camera mode implies for [size].
  factory NavigationProjection.of(NavigationMapScene scene, Size size) {
    final target = scene.puck ?? scene.cameraTarget;
    if (scene.camera != NavigationCameraMode.overview && target != null) {
      final follow = scene.camera == NavigationCameraMode.follow;
      return NavigationProjection._(
        size,
        scene.zoom,
        _world(target, scene.zoom),
        follow
            ? Offset(size.width * scene.followAnchor.dx, size.height * scene.followAnchor.dy)
            : size.center(Offset.zero),
        follow ? scene.cameraBearing : 0,
        target.latitude,
      );
    }
    final points = [...scene.remaining, ...scene.stops.map((s) => s.point), ?scene.puck];
    if (points.isEmpty) {
      final at = target ?? NavigationPoint(5.6037, -0.187);
      return NavigationProjection._(size, scene.zoom, _world(at, scene.zoom), size.center(Offset.zero), 0, at.latitude);
    }
    final pad = navigationOverviewPadding(size);
    final area = Size(math.max(40, size.width - pad.horizontal), math.max(40, size.height - pad.vertical));
    final world = [for (final p in points) _world(p, 0)];
    final xs = world.map((o) => o.dx), ys = world.map((o) => o.dy);
    final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    final spanX = math.max(maxX - minX, 1e-9), spanY = math.max(maxY - minY, 1e-9);
    final zoom = (math.log(math.min(area.width / spanX, area.height / spanY)) / math.ln2).clamp(3.0, 17.5).toDouble();
    final scale = math.pow(2, zoom).toDouble();
    final mid = Offset((minX + maxX) / 2 * scale, (minY + maxY) / 2 * scale);
    final latitude = points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length;
    return NavigationProjection._(
        size, zoom, mid, Offset(pad.left + area.width / 2, pad.top + area.height / 2), 0, latitude);
  }

  final Size size;
  final double zoom;

  /// Camera centre in world pixels at [zoom].
  final Offset worldCenter;

  /// Where the camera centre sits on screen.
  final Offset anchor;
  final double bearing;

  /// Latitude at the centre, for ground scale.
  final double latitude;

  double get metersPerPixel => 156543.03392 * math.cos(latitude * math.pi / 180) / math.pow(2, zoom);

  /// Screen position of [p]: offset from the camera centre, turned by the
  /// camera bearing, placed at the anchor.
  Offset toScreen(NavigationPoint p) => anchor + _rotate(_world(p, zoom) - worldCenter, -bearing);
}

Offset _rotate(Offset d, double degrees) {
  final r = degrees * math.pi / 180;
  return Offset(d.dx * math.cos(r) - d.dy * math.sin(r), d.dx * math.sin(r) + d.dy * math.cos(r));
}

// ── Markers (also rendered to images for the device map) ─────────────────

/// Rider marker: white-rimmed disc with a direction arrow, grey when the
/// location is unreliable.
void paintNavigationPuck(Canvas canvas, Offset c, double radius, double rotationDeg,
    {required Color color, bool weak = false}) {
  canvas.drawCircle(
    c + const Offset(0, 1.5),
    radius + 1,
    Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
  );
  canvas.drawCircle(c, radius, Paint()..color = Colors.white);
  canvas.drawCircle(c, radius * 0.8, Paint()..color = color);
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(rotationDeg * math.pi / 180);
  final r = radius * 0.6;
  final arrow = Path()
    ..moveTo(0, -r)
    ..lineTo(r * 0.8, r * 0.75)
    ..lineTo(0, r * 0.3)
    ..lineTo(-r * 0.8, r * 0.75)
    ..close();
  canvas.drawPath(arrow, Paint()..color = weak ? const Color(0xFFE3E7EB) : Colors.white);
  canvas.restore();
}

/// Map pin with its tip at [tip]: pickup (orange, shop), numbered drop-off
/// or destination (navy flag). Reached stops are grey with a tick.
void paintNavigationPin(Canvas canvas, Offset tip, double size, NavigationMapStop stop) {
  final color = stop.reached
      ? const Color(0xFF9AA4AE)
      : stop.kind == 'pickup'
          ? const Color(0xFFED681A)
          : const Color(0xFF102641);
  final r = size * 0.5;
  final head = tip - Offset(0, size * 1.05);
  final body = Path()
    ..moveTo(tip.dx, tip.dy)
    ..quadraticBezierTo(tip.dx - r * 0.95, head.dy + r * 0.95, head.dx - r, head.dy)
    ..arcToPoint(Offset(head.dx + r, head.dy), radius: Radius.circular(r))
    ..quadraticBezierTo(tip.dx + r * 0.95, head.dy + r * 0.95, tip.dx, tip.dy)
    ..close();
  canvas.drawPath(
    body.shift(const Offset(0, 2)),
    Paint()
      ..color = const Color(0x44000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
  );
  canvas.drawPath(body, Paint()..color = color);
  canvas.drawPath(
    body,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.08,
  );
  IconData? icon;
  if (stop.reached) {
    icon = Icons.check;
  } else if (stop.kind == 'pickup') {
    icon = Icons.storefront;
  } else if (stop.number == null) {
    icon = Icons.flag;
  }
  final painter = TextPainter(
    text: TextSpan(
      text: icon == null ? '${stop.number}' : String.fromCharCode(icon.codePoint),
      style: TextStyle(
        color: Colors.white,
        fontSize: size * (icon == null ? 0.52 : 0.58),
        fontWeight: icon == null ? FontWeight.w800 : FontWeight.normal,
        fontFamily: icon?.fontFamily ?? 'Roboto',
        package: icon?.fontPackage,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, head - Offset(painter.width / 2, painter.height / 2));
}

/// PNG bytes of a marker drawn by [paint], for the device map's `addImage`.
Future<Uint8List> navigationMarkerPng(void Function(Canvas canvas, Size size) paint, Size size,
    {double pixelRatio = 3}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  paint(canvas, size);
  final image = await recorder.endRecording().toImage(
        (size.width * pixelRatio).ceil(),
        (size.height * pixelRatio).ceil(),
      );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

// ── Code-drawn map ───────────────────────────────────────────────────────

/// Draws a [NavigationMapScene] without map tiles: generated streets, the
/// route, stops and the rider marker. For previews and visual tests; the
/// device map draws the same scene over real tiles.
class NavigationScenePainter extends CustomPainter {
  NavigationScenePainter(this.scene);
  final NavigationMapScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = scene.night ? NavigationMapColors.night : NavigationMapColors.day;
    final projection = NavigationProjection.of(scene, size);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.land);

    // The ground is pitched like a tilted camera; pins and the rider marker
    // stand upright on top of it.
    final tilt = scene.camera == NavigationCameraMode.follow && scene.tilt > 0
        ? (Matrix4.translationValues(projection.anchor.dx, projection.anchor.dy, 0)
          ..multiply(Matrix4.identity()..setEntry(3, 2, 0.0012))
          ..multiply(Matrix4.rotationX(-scene.tilt * 0.8 * math.pi / 180))
          ..multiply(Matrix4.translationValues(-projection.anchor.dx, -projection.anchor.dy, 0)))
        : null;
    Offset place(NavigationPoint p) {
      final o = projection.toScreen(p);
      return tilt == null ? o : MatrixUtils.transformPoint(tilt, o);
    }

    canvas.save();
    if (tilt != null) {
      canvas.transform(tilt.storage);
      // Nothing behind the camera: below the screen the projection folds.
      canvas.clipRect(Rect.fromLTRB(-size.width * 2, -size.height * 3, size.width * 3, size.height + 40));
    }
    _streets(canvas, size, projection, colors);

    Path line(List<NavigationPoint> points) {
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final o = projection.toScreen(points[i]);
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      return path;
    }

    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (scene.route.length >= 2) {
      // The road under the route, then the travelled and remaining parts.
      canvas.drawPath(line(scene.route), stroke(colors.streetEdge, 18));
      canvas.drawPath(line(scene.route), stroke(colors.street, 15));
      final travelled = scene.travelled;
      if (travelled.length >= 2) canvas.drawPath(line(travelled), stroke(colors.travelled, 8));
      canvas.drawPath(line(scene.remaining), stroke(colors.routeCasing, 12));
      canvas.drawPath(line(scene.remaining), stroke(colors.route, 8));
    }

    // The accuracy halo lies on the ground.
    final puck = scene.puck;
    final accuracy = scene.puckAccuracyMeters;
    if (puck != null && accuracy != null && (scene.puckWeak || accuracy > 15)) {
      final at = projection.toScreen(puck);
      final radius = math.min(size.shortestSide, accuracy / projection.metersPerPixel);
      canvas.drawCircle(at, radius, Paint()..color = colors.halo);
      canvas.drawCircle(
        at,
        radius,
        Paint()
          ..color = colors.halo.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    canvas.restore();

    for (final stop in scene.stops) {
      paintNavigationPin(canvas, place(stop.point), 34, stop);
    }

    if (puck != null) {
      paintNavigationPuck(canvas, place(puck), 18, scene.puckBearing - projection.bearing,
          color: scene.puckWeak ? colors.puckWeak : colors.puck, weak: scene.puckWeak);
    }
  }

  /// A street grid fixed to the ground, so the map pans, scales and turns
  /// with the camera like a real one.
  void _streets(Canvas canvas, Size size, NavigationProjection projection, NavigationMapColors colors) {
    final spacing = 120 / projection.metersPerPixel; // a block every ~120 m
    if (spacing < 8) return;
    final reach = size.longestSide * 2.6;
    final origin = projection.worldCenter;
    canvas.save();
    canvas.translate(projection.anchor.dx, projection.anchor.dy);
    canvas.rotate(-projection.bearing * math.pi / 180);
    final steps = (reach / spacing).ceil();
    final cellX0 = (origin.dx / spacing).floor() - steps;
    final cellY0 = (origin.dy / spacing).floor() - steps;
    double sx(int cell) => cell * spacing - origin.dx;
    double sy(int cell) => cell * spacing - origin.dy;

    // A park or a pond in a few blocks, picked from the block index.
    for (var cy = cellY0; cy < cellY0 + steps * 2; cy++) {
      for (var cx = cellX0; cx < cellX0 + steps * 2; cx++) {
        final pick = ((cx * 73856093) ^ (cy * 19349663)).abs() % 19;
        if (pick == 0 || pick == 7) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(sx(cx) + 7, sy(cy) + 7, spacing - 14, spacing - 14),
              const Radius.circular(8),
            ),
            Paint()..color = pick == 0 ? colors.park : colors.water,
          );
        }
      }
    }
    final width = math.max(4.0, spacing * 0.09);
    Paint road(Color color, double w) => Paint()
      ..color = color
      ..strokeWidth = w;
    for (var cx = cellX0; cx < cellX0 + steps * 2; cx++) {
      final w = (cx % 4 == 0 ? 1.7 : 1) * width;
      canvas.drawLine(Offset(sx(cx), -reach), Offset(sx(cx), reach), road(colors.streetEdge, w + 2));
      canvas.drawLine(
          Offset(sx(cx), -reach), Offset(sx(cx), reach), road(cx % 4 == 0 ? colors.majorStreet : colors.street, w));
    }
    for (var cy = cellY0; cy < cellY0 + steps * 2; cy++) {
      final w = (cy % 5 == 0 ? 1.7 : 1) * width;
      canvas.drawLine(Offset(-reach, sy(cy)), Offset(reach, sy(cy)), road(colors.streetEdge, w + 2));
      canvas.drawLine(
          Offset(-reach, sy(cy)), Offset(reach, sy(cy)), road(cy % 5 == 0 ? colors.majorStreet : colors.street, w));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(NavigationScenePainter old) => !identical(old.scene, scene);
}

/// A code-drawn map filling its parent.
class NavigationScenePreview extends StatelessWidget {
  const NavigationScenePreview({super.key, required this.scene});
  final NavigationMapScene scene;

  @override
  Widget build(BuildContext context) =>
      ClipRect(child: CustomPaint(painter: NavigationScenePainter(scene), size: Size.infinite));
}
