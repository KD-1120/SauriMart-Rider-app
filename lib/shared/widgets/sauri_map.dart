import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../../l10n/l10n.dart';

/// What a pin on the map stands for; decides its colour and glyph.
enum SauriPinKind { pickup, dropoff, offer, rider }

/// A point drawn on a [SauriMap].
@immutable
class SauriMapPin {
  const SauriMapPin({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.kind,
    this.title,
  });
  final String id;
  final double latitude, longitude;
  final SauriPinKind kind;
  final String? title;

  @override
  bool operator ==(Object other) =>
      other is SauriMapPin &&
      other.id == id &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.kind == kind &&
      other.title == title;

  @override
  int get hashCode => Object.hash(id, latitude, longitude, kind, title);
}

/// Production map: Google Maps via `google_navigation_flutter`'s map view
/// (the same SDK and API key as in-app navigation).
///
/// Shows pins, an optional route line and the rider's own location, and fits
/// the camera to the pins whenever they change. Tests and desktop builds set
/// [SauriMap.debugBuilder], because platform views cannot render there.
class SauriMap extends StatefulWidget {
  const SauriMap({
    super.key,
    this.pins = const [],
    this.route = const [],
    this.showMyLocation = true,
    this.padding = EdgeInsets.zero,
    this.onPinTap,
  });

  final List<SauriMapPin> pins;

  /// Route points as (latitude, longitude).
  final List<(double, double)> route;
  final bool showMyLocation;

  /// Space covered by overlays (bottom sheet, header), kept clear when fitting.
  final EdgeInsets padding;
  final ValueChanged<String>? onPinTap;

  /// Replaces the platform map (tests, Windows previews).
  static Widget Function(BuildContext context, SauriMap map)? debugBuilder;

  static bool get _platformSupported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  State<SauriMap> createState() => _SauriMapState();
}

class _SauriMapState extends State<SauriMap> {
  GoogleMapViewController? _controller;
  final _markerIds = <String, String>{}; // native marker id -> pin id
  static final _icons = <SauriPinKind, Future<ImageDescriptor>>{};

  @override
  void didUpdateWidget(covariant SauriMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.pins, widget.pins) || !listEquals(oldWidget.route, widget.route)) {
      unawaited(_sync(fit: true));
    }
  }

  Future<void> _onCreated(GoogleMapViewController controller) async {
    _controller = controller;
    try {
      await controller.setMyLocationEnabled(widget.showMyLocation);
    } catch (_) {
      // Location permission missing: the map still shows the pins.
    }
    await _sync(fit: true);
  }

  Future<void> _sync({required bool fit}) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.clearMarkers();
      await controller.clearPolylines();
      final options = <MarkerOptions>[];
      for (final pin in widget.pins) {
        options.add(
          MarkerOptions(
            position: LatLng(latitude: pin.latitude, longitude: pin.longitude),
            icon: await (_icons[pin.kind] ??= _pinIcon(pin.kind)),
            infoWindow: pin.title == null ? InfoWindow.noInfo : InfoWindow(title: pin.title),
            consumeTapEvents: widget.onPinTap != null,
            zIndex: pin.kind == SauriPinKind.rider ? 2 : 1,
          ),
        );
      }
      final markers = await controller.addMarkers(options);
      _markerIds.clear();
      for (var i = 0; i < markers.length && i < widget.pins.length; i++) {
        final marker = markers[i];
        if (marker != null) _markerIds[marker.markerId] = widget.pins[i].id;
      }
      if (widget.route.length >= 2) {
        await controller.addPolylines([
          PolylineOptions(
            points: [for (final (lat, lng) in widget.route) LatLng(latitude: lat, longitude: lng)],
            strokeColor: riderInk,
            strokeWidth: 8,
          ),
        ]);
      }
      if (fit) await _fit(controller);
    } catch (error) {
      debugPrint('[SauriMap] Could not update the map: $error');
    }
  }

  Future<void> _fit(GoogleMapViewController controller) async {
    final points = [
      for (final pin in widget.pins) (pin.latitude, pin.longitude),
      ...widget.route,
    ];
    if (points.isEmpty) return;
    if (points.length == 1) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(latitude: points.first.$1, longitude: points.first.$2), 15),
      );
      return;
    }
    var south = points.first.$1, north = south, west = points.first.$2, east = west;
    for (final (lat, lng) in points) {
      south = math.min(south, lat);
      north = math.max(north, lat);
      west = math.min(west, lng);
      east = math.max(east, lng);
    }
    final pad = widget.padding;
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(latitude: south, longitude: west),
          northeast: LatLng(latitude: north, longitude: east),
        ),
        padding: 56 + math.max(pad.top, pad.bottom) / 2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final override = SauriMap.debugBuilder;
    if (override != null) return override(context, widget);
    if (!SauriMap._platformSupported) {
      return ColoredBox(
        color: Color(0xFFE8EEF4),
        child: Center(child: Text(context.l10n.sauriMapMapAvailableOnAndroidAnd)),
      );
    }
    final first = widget.pins.isNotEmpty ? widget.pins.first : null;
    return GoogleMapsMapView(
      initialCameraPosition: CameraPosition(
        target: first == null
            ? const LatLng(latitude: 5.6037, longitude: -0.187) // Accra
            : LatLng(latitude: first.latitude, longitude: first.longitude),
        zoom: 13,
      ),
      initialPadding: widget.padding,
      initialMapToolbarEnabled: false,
      initialZoomControlsEnabled: false,
      onViewCreated: _onCreated,
      onMarkerClicked: widget.onPinTap == null
          ? null
          : (markerId) {
              final pin = _markerIds[markerId];
              if (pin != null) widget.onPinTap!(pin);
            },
    );
  }
}

/// Round pin with a glyph, drawn once per kind and registered with the SDK.
Future<ImageDescriptor> _pinIcon(SauriPinKind kind) async {
  final (color, glyph) = switch (kind) {
    SauriPinKind.pickup => (riderAccent, Icons.storefront_rounded),
    SauriPinKind.dropoff => (riderInk, Icons.home_rounded),
    SauriPinKind.offer => (riderAccent, Icons.delivery_dining_rounded),
    SauriPinKind.rider => (const Color(0xFF145B83), Icons.two_wheeler_rounded),
  };
  const size = 96.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final center = const Offset(size / 2, size / 2 - 8);
  canvas.drawCircle(center.translate(0, 3), 34, Paint()..color = const Color(0x33000000));
  canvas.drawCircle(center, 34, Paint()..color = Colors.white);
  canvas.drawCircle(center, 29, Paint()..color = color);
  final tail = Path()
    ..moveTo(size / 2 - 10, size / 2 + 20)
    ..lineTo(size / 2, size - 4)
    ..lineTo(size / 2 + 10, size / 2 + 20)
    ..close();
  canvas.drawPath(tail, Paint()..color = color);
  final text = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(glyph.codePoint),
      style: TextStyle(fontSize: 34, fontFamily: glyph.fontFamily, package: glyph.fontPackage, color: Colors.white),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return registerBitmapImage(bitmap: bytes!, imagePixelRatio: 2, width: size / 2, height: size / 2);
}
