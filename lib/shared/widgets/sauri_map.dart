import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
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

  // Diagnostic information is available on demand from the map.
  final _builtAt = DateTime.now();
  Duration? _createdAfter;
  int _idleEvents = 0;
  DateTime? _lastIdle;
  Size? _size;
  final _errors = <String>[];

  void _recordError(String error) {
    _errors.add('${DateTime.now().toIso8601String().substring(11, 19)} $error');
    if (_errors.length > 6) _errors.removeAt(0);
  }

  /// Everything the panel shows, as plain lines a rider can copy and send.
  Future<List<String>> _diagnostics() async {
    final lines = <String>[
      'Map view: ${_createdAfter == null ? 'NOT created after ${DateTime.now().difference(_builtAt).inSeconds}s' : 'created after ${_createdAfter!.inMilliseconds} ms'}',
      'On-screen size: ${_size == null ? 'unknown' : '${_size!.width.round()} x ${_size!.height.round()}'}',
      'Camera idle events: $_idleEvents${_lastIdle == null ? '' : ' (last ${DateTime.now().difference(_lastIdle!).inSeconds}s ago)'}',
      'Pins: ${widget.pins.length}, route points: ${widget.route.length}',
    ];
    final controller = _controller;
    if (controller != null) {
      Future<void> ask(String label, Future<Object?> Function() query) async {
        try {
          lines.add('$label: ${await query().timeout(const Duration(seconds: 3))}');
        } catch (error) {
          lines.add('$label: ERROR $error');
        }
      }

      await ask('Camera', () async {
        final c = await controller.getCameraPosition();
        return 'zoom ${c.zoom.toStringAsFixed(1)}';
      });
      await ask('Map type', () async => (await controller.getMapType()).name);
      await ask('Markers on map', () async => (await controller.getMarkers()).length);
      await ask('Lines on map', () async => (await controller.getPolylines()).length);
      await ask('Padding', () async => '${await controller.getPadding()}');
    }
    try {
      final info = await const MethodChannel('saurimart/map_diagnostics')
          .invokeMapMethod<String, Object?>('info')
          .timeout(const Duration(seconds: 3));
      info?.forEach((key, value) => lines.add('$key: $value'));
    } catch (error) {
      lines.add('Native info: ERROR $error');
    }
    // A plain Google MapView outside Flutter: ready here but not above means
    // the Flutter embedding is at fault; not ready means the Maps SDK itself.
    try {
      final probe = await const MethodChannel('saurimart/map_diagnostics')
          .invokeMethod<String>('probe')
          .timeout(const Duration(seconds: 25));
      lines.add('Native test map: $probe');
    } catch (error) {
      lines.add('Native test map: ERROR $error');
    }
    try {
      final log = await const MethodChannel('saurimart/map_diagnostics')
          .invokeListMethod<String>('log')
          .timeout(const Duration(seconds: 10));
      lines.add('Android log (maps, views, errors; last ${log?.length ?? 0} lines):');
      lines.addAll((log ?? const []).map((l) => '  $l'));
    } catch (error) {
      lines.add('Android log: ERROR $error');
    }
    lines.add('GOOGLE_NAVIGATION_ENABLED: ${const bool.fromEnvironment('GOOGLE_NAVIGATION_ENABLED', defaultValue: true)}');
    lines.add('Errors: ${_errors.isEmpty ? 'none' : ''}');
    lines.addAll(_errors.map((e) => '  $e'));
    return lines;
  }

  @override
  void didUpdateWidget(covariant SauriMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.pins, widget.pins) || !listEquals(oldWidget.route, widget.route)) {
      unawaited(_sync(fit: true));
    }
  }

  Future<void> _onCreated(GoogleMapViewController controller) async {
    _controller = controller;
    _createdAfter = DateTime.now().difference(_builtAt);
    await _syncMyLocation();
    await _sync(fit: true);
  }

  bool _myLocationOn = false;

  /// Turns on the rider's location dot only once location permission is
  /// granted: the SDK throws a SecurityException otherwise. Re-checked when
  /// the app resumes, since the rider may grant it in a system dialog or in
  /// Settings while the map is open.
  Future<void> _syncMyLocation() async {
    final controller = _controller;
    if (controller == null || !widget.showMyLocation || _myLocationOn) return;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) return;
      await controller.setMyLocationEnabled(true);
      _myLocationOn = true;
    } catch (error) {
      _recordError('my location: $error');
    }
  }

  late final _lifecycle = AppLifecycleListener(onResume: () => unawaited(_syncMyLocation()));

  @override
  void initState() {
    super.initState();
    _lifecycle; // start listening
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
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
            icon: await _iconFor(pin.kind),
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
        // The map follows the phone's dark mode, so the route is a bright core
        // over a contrasting casing that reads on light and dark tiles alike.
        final dark = _dark;
        final points = [for (final (lat, lng) in widget.route) LatLng(latitude: lat, longitude: lng)];
        await controller.addPolylines([
          PolylineOptions(
            points: points,
            strokeColor: dark ? const Color(0xFF0A1520) : Colors.white,
            strokeWidth: 13,
            zIndex: 1,
          ),
          PolylineOptions(
            points: points,
            strokeColor: dark ? const Color(0xFFFF8A33) : riderAccent,
            strokeWidth: 7,
            zIndex: 2,
          ),
        ]);
      }
      if (fit) await _fit(controller);
    } catch (error) {
      debugPrint('[SauriMap] Could not update the map: $error');
      _recordError('update: $error');
    }
  }

  bool _dark = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    if (dark != _dark) {
      _dark = dark;
      unawaited(_sync(fit: false));
    }
  }

  /// The pin's drawn icon, or the SDK's default marker if drawing failed.
  Future<ImageDescriptor> _iconFor(SauriPinKind kind) async {
    try {
      return await (_icons[kind] ??= _pinIcon(kind));
    } catch (error) {
      _icons.remove(kind);
      _recordError('pin icon: $error');
      return ImageDescriptor.defaultImage;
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
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(latitude: south, longitude: west),
          northeast: LatLng(latitude: north, longitude: east),
        ),
        // initialPadding already keeps the sheet and header clear; padding
        // the bounds by half the sheet too left no room on a phone-width map,
        // so the SDK rejected the fit and the route ran off-screen.
        padding: 48,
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
    final map = GoogleMapsMapView(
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
      onCameraIdle: _mapDiagnosticsEnabled
          ? (_) {
              _idleEvents++;
              _lastIdle = DateTime.now();
            }
          : null,
      onMarkerClicked: widget.onPinTap == null
          ? null
          : (markerId) {
              final pin = _markerIds[markerId];
              if (pin != null) widget.onPinTap!(pin);
            },
    );
    if (!_mapDiagnosticsEnabled) return map;
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return Stack(
          fit: StackFit.expand,
          children: [map, _MapDiagnosticsPanel(report: _diagnostics)],
        );
      },
    );
  }
}

/// Disable with --dart-define=MAP_DIAGNOSTICS=false when no longer needed.
const _mapDiagnosticsEnabled = bool.fromEnvironment('MAP_DIAGNOSTICS', defaultValue: true);

/// A small "Map debug" chip that expands into a copyable report.
class _MapDiagnosticsPanel extends StatefulWidget {
  const _MapDiagnosticsPanel({required this.report});
  final Future<List<String>> Function() report;
  @override
  State<_MapDiagnosticsPanel> createState() => _MapDiagnosticsPanelState();
}

class _MapDiagnosticsPanelState extends State<_MapDiagnosticsPanel> {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 68, 12, 0),
          child: FilledButton.tonalIcon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => _MapDiagnosticsDialog(report: widget.report),
            ),
            icon: const Icon(Icons.bug_report_outlined, size: 16),
            label: const Text('Map diagnostics'),
          ),
        ),
      ),
    );
  }
}

class _MapDiagnosticsDialog extends StatefulWidget {
  const _MapDiagnosticsDialog({required this.report});
  final Future<List<String>> Function() report;

  @override
  State<_MapDiagnosticsDialog> createState() => _MapDiagnosticsDialogState();
}

class _MapDiagnosticsDialogState extends State<_MapDiagnosticsDialog> {
  List<String>? _lines;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _lines = null);
    final lines = await widget.report();
    if (mounted) setState(() => _lines = lines);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Map diagnostics'),
    content: SingleChildScrollView(child: SelectableText(
      _lines?.join('\n') ?? 'Collecting map information…',
      style: const TextStyle(fontSize: 12, height: 1.4, fontFamily: 'monospace'),
    )),
    actions: [
      TextButton(onPressed: _lines == null ? null : _refresh, child: const Text('Refresh')),
      TextButton(onPressed: _lines == null ? null : () async {
        await Clipboard.setData(ClipboardData(text: _lines!.join('\n')));
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Map diagnostics copied')));
      }, child: const Text('Copy')),
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
    ],
  );
}

/// Round pin with a glyph, drawn once per kind and registered with the SDK.
Future<ImageDescriptor> _pinIcon(SauriPinKind kind) async {
  final (color, glyph) = switch (kind) {
    SauriPinKind.pickup => (riderAccent, Icons.storefront_rounded),
    SauriPinKind.dropoff => (riderInk, Icons.home_rounded),
    SauriPinKind.offer => (riderAccent, Icons.delivery_dining_rounded),
    SauriPinKind.rider => (RiderColors.blue, Icons.two_wheeler_rounded),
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
