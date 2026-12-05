// Visual states of SauriMart Navigation, rendered from code.
//
// Drives the real guidance screen (engine, voice, chrome) through a scripted
// ride in Osu, Accra, with the code-drawn map in place of MapLibre tiles, and
// compares each state with a golden image under test/goldens/navigation/.
// Regenerate after a deliberate visual change:
//   flutter test --update-goldens test/navigation_visual_states_test.dart
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:saurimart_rider/shared/app_theme.dart';

// ── A synthetic route: north on Oxford Street, left onto Cantonments Road,
// right onto Ring Road East, right onto Danquah Close. ────────────────────

const _a = [5.5560, -0.1830], _b = [5.5600, -0.1830], _c = [5.5600, -0.1870];
const _d = [5.5611, -0.1870], _e = [5.5611, -0.1845];

List<List<double>> _line(List<double> from, List<double> to, int parts) => [
      for (var i = 0; i <= parts; i++)
        [from[0] + (to[0] - from[0]) * i / parts, from[1] + (to[1] - from[1]) * i / parts],
    ];

String _encode(List<List<double>> latLngs) {
  final buffer = StringBuffer();
  void value(int v) {
    var x = v < 0 ? ~(v << 1) : v << 1;
    while (x >= 0x20) {
      buffer.writeCharCode((0x20 | (x & 0x1f)) + 63);
      x >>= 5;
    }
    buffer.writeCharCode(x + 63);
  }

  var lat = 0, lng = 0;
  for (final p in latLngs) {
    final a = (p[0] * 1e5).round(), b = (p[1] * 1e5).round();
    value(a - lat);
    value(b - lng);
    lat = a;
    lng = b;
  }
  return buffer.toString();
}

Map<String, Object?> _step(
  List<List<double>> pts,
  String type, {
  String? modifier,
  String? street,
  String? banner,
  int? limit,
  int seconds = 30,
  List<Map<String, Object?>>? lanes,
}) =>
    {
      'shape': _encode(pts),
      'maneuver': {'type': type, 'modifier': ?modifier},
      'streetName': ?street,
      'banner': ?(banner == null ? null : {'text': banner}),
      'durationS': seconds,
      'speedLimits': [
        if (limit != null) {'from': 0, 'to': pts.length - 2, 'speed': limit, 'unit': 'km/h'},
      ],
      'lanes': ?lanes,
    };

final _rightLanes = [
  {'indications': ['left'], 'valid': false},
  {'indications': ['straight'], 'valid': false},
  {'indications': ['straight', 'right'], 'valid': true},
  {'indications': ['right'], 'valid': true, 'active': true},
];

Map<String, Object?> singleStopRoute() => {
      'id': 'visual-route',
      'engine': {'name': 'valhalla'},
      'distanceM': 1287,
      'durationS': 190,
      'legs': [
        {
          'steps': [
            _step(_line(_a, _b, 8), 'depart',
                street: 'Oxford Street', banner: 'Turn left onto Cantonments Road', limit: 50, seconds: 60),
            _step(_line(_b, _c, 8), 'turn',
                modifier: 'left', street: 'Cantonments Road', banner: 'Turn right onto Ring Road East', limit: 50,
                seconds: 60),
            _step(_line(_c, _d, 2), 'turn',
                modifier: 'right',
                street: 'Ring Road East',
                banner: 'Turn right onto Danquah Close',
                limit: 80,
                seconds: 20,
                lanes: _rightLanes),
            _step(_line(_d, _e, 5), 'turn',
                modifier: 'right', street: 'Danquah Close', banner: 'Arrive at House 12, Osu', limit: 30, seconds: 50),
            _step([_e, _e], 'arrive', seconds: 0),
          ],
        },
      ],
    };

/// Pickup at B, drop-off 1 at D, drop-off 2 at E.
Map<String, Object?> batchRoute() => {
      'id': 'visual-batch',
      'engine': {'name': 'valhalla'},
      'distanceM': 1287,
      'durationS': 190,
      'waypoints': [
        {'key': 'pickup', 'kind': 'pickup', 'deliveryId': 'a', 'label': 'Pickup · Osu Market', 'lat': _b[0], 'lng': _b[1]},
        {'key': 'dropoff:a', 'kind': 'dropoff', 'deliveryId': 'a', 'label': 'Drop-off 1 of 2', 'lat': _d[0], 'lng': _d[1]},
        {'key': 'dropoff:b', 'kind': 'dropoff', 'deliveryId': 'b', 'label': 'Drop-off 2 of 2', 'lat': _e[0], 'lng': _e[1]},
      ],
      'legs': [
        {
          'steps': [
            _step(_line(_a, _b, 8), 'depart', street: 'Oxford Street', limit: 50, seconds: 60),
            _step([_b, _b], 'arrive', seconds: 0),
          ],
        },
        {
          'steps': [
            _step(_line(_b, _c, 8), 'turn',
                modifier: 'left', street: 'Cantonments Road', banner: 'Turn right onto Ring Road East', limit: 50,
                seconds: 60),
            _step(_line(_c, _d, 2), 'turn', modifier: 'right', street: 'Ring Road East', limit: 80, seconds: 20),
            _step([_d, _d], 'arrive', seconds: 0),
          ],
        },
        {
          'steps': [
            _step(_line(_d, _e, 5), 'turn', modifier: 'right', street: 'Danquah Close', limit: 30, seconds: 50),
            _step([_e, _e], 'arrive', seconds: 0),
          ],
        },
      ],
    };

class _Provider implements MultiStopRoutingProvider {
  _Provider(this.answer);

  /// Called per request: 0 for the first route, 1 for the first reroute…
  final FutureOr<Map<String, Object?>> Function(int call) answer;
  int calls = 0;

  @override
  Future<NavigationRoute> route(NavigationPoint origin, NavigationDestination destination, {NavigationCourse? course}) async =>
      parseDeliveryRoute(await answer(calls++));

  @override
  Future<NavigationRoute> routeRemaining(NavigationPoint origin, List<String> reachedKeys, {NavigationCourse? course}) =>
      route(origin, NavigationDestination(point: origin, label: ''));
}

// ── Harness ─────────────────────────────────────────────────────────────

final _destination = NavigationDestination(point: NavigationPoint(_e[0], _e[1]), label: 'House 12, Osu');

double _meters(List<double> a, List<double> b) {
  const r = math.pi / 180;
  final dLat = (b[0] - a[0]) * r, dLon = (b[1] - a[1]) * r;
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(a[0] * r) * math.cos(b[0] * r) * math.pow(math.sin(dLon / 2), 2);
  return 12742000 * math.asin(math.sqrt(h));
}

double _bearing(List<double> a, List<double> b) {
  const r = math.pi / 180;
  final y = math.sin((b[1] - a[1]) * r) * math.cos(b[0] * r);
  final x = math.cos(a[0] * r) * math.sin(b[0] * r) - math.sin(a[0] * r) * math.cos(b[0] * r) * math.cos((b[1] - a[1]) * r);
  return (math.atan2(y, x) / r + 360) % 360;
}

/// Points every [step] metres along A→B→C→D→E, with the heading at each.
List<({List<double> at, double heading})> _ride({required double from, required double to, double step = 20}) {
  final path = [_a, _b, _c, _d, _e];
  final out = <({List<double> at, double heading})>[];
  var travelled = 0.0;
  for (var i = 0; i + 1 < path.length; i++) {
    final length = _meters(path[i], path[i + 1]);
    final heading = _bearing(path[i], path[i + 1]);
    for (var d = 0.0; d < length; d += 1) {
      final along = travelled + d;
      if (along >= from && along <= to && (out.isEmpty || along - from >= out.length * step)) {
        final t = d / length;
        out.add((
          at: [path[i][0] + (path[i + 1][0] - path[i][0]) * t, path[i][1] + (path[i + 1][1] - path[i][1]) * t],
          heading: heading,
        ));
      }
    }
    travelled += length;
  }
  return out;
}

class _Harness {
  _Harness(this.tester);
  final WidgetTester tester;
  final fixes = StreamController<NavigationFix>.broadcast();
  var now = DateTime(2026, 12, 4, 14, 30);
  NavigationMapCallbacks? callbacks;

  Future<void> open(
    NavigationRoutingProvider provider, {
    bool startImmediately = true,
    bool night = false,
    VoidCallback? onOpenMapsApp,
    NavigationDestination? destination,
  }) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: riderTheme,
      home: SauriMartNavigationView(
        provider: provider,
        destination: destination ?? _destination,
        fixes: fixes.stream,
        style: 'https://example.invalid/style.json',
        startImmediately: startImmediately,
        night: night,
        clock: () => now,
        onOpenMapsApp: onOpenMapsApp,
        routeRetryDelays: const [],
        mapBuilder: (context, scene, callbacks) {
          this.callbacks = callbacks;
          return NavigationScenePreview(scene: scene);
        },
      ),
    ));
  }

  Future<void> fix(List<double> at, {double accuracy = 5, double speed = 8, double heading = 0}) async {
    now = now.add(const Duration(seconds: 1));
    fixes.add((point: NavigationPoint(at[0], at[1]), accuracy: accuracy, speed: speed, heading: heading, timestamp: now));
    await tester.pump();
    await tester.pump();
  }

  Future<void> ride({required double from, required double to, double speed = 8}) async {
    for (final p in _ride(from: from, to: to)) {
      await fix(p.at, speed: speed, heading: p.heading);
    }
  }

  Future<void> close() async {
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    await fixes.close();
  }
}

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  Future<void> family(String name, List<String> paths) async {
    final loader = FontLoader(name);
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }

  await family('Poppins', ['assets/fonts/Poppins-Regular.ttf', 'assets/fonts/Poppins-Medium.ttf']);
  await family('Boing', ['Boing/Boing-Bold.ttf']);
  if (root != null) {
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    await family('MaterialIcons', ['$fonts/materialicons-regular.otf']);
    await family('Roboto', [for (final w in ['regular', 'medium', 'bold', 'black']) '$fonts/roboto-$w.ttf']);
  }
}

Future<void> _snap(String name) => expectLater(
      find.byType(SauriMartNavigationView),
      matchesGoldenFile('goldens/navigation/$name.png'),
    );

void main() {
  setUpAll(_loadFonts);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (_) async => 1);
  });

  Future<_Harness> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 2.5, 892 * 2.5);
    tester.view.devicePixelRatio = 2.5;
    tester.view.padding = const FakeViewPadding(top: 24 * 2.5, bottom: 16 * 2.5);
    addTearDown(tester.view.reset);
    // Real shadows rather than the test outline; restored in close().
    debugDisableShadows = false;
    return _Harness(tester);
  }

  testWidgets('01 calculating the route', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => Completer<Map<String, Object?>>().future));
    await h.fix(_a, heading: 0);
    await _snap('01_calculating');
    expect(find.text('Calculating route…'), findsOneWidget);
    await h.close();
  });

  testWidgets('02 guiding: starts at once, follows the rider', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 160);
    expect(find.text('Oxford Street'), findsOneWidget, reason: 'road pill');
    expect(find.text('Start navigation'), findsNothing, reason: 'starts immediately like Google');
    await _snap('02_guiding');
    await h.close();
  });

  testWidgets('03 lanes, "Then", limit and speeding', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 820, speed: 17);
    expect(find.byType(GuidanceLanes), findsOneWidget);
    expect(find.text('Then'), findsOneWidget);
    expect(find.bySemanticsLabel('Speed 61 km/h, over the limit'), findsOneWidget);
    await _snap('03_lanes_then_speeding');
    await h.close();
  });

  testWidgets('04 approaching the destination', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 1200, speed: 6);
    await _snap('04_approaching');
    await h.close();
  });

  testWidgets('05 arrived', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 1287, speed: 4);
    await h.fix(_e, speed: 0);
    expect(find.text('You have arrived'), findsOneWidget);
    await _snap('05_arrived');
    await h.close();
  });

  testWidgets('06 rerouting after leaving the route', (tester) async {
    final h = await phone(tester);
    final pending = Completer<Map<String, Object?>>();
    await h.open(_Provider((call) => call == 0 ? singleStopRoute() : pending.future));
    await h.ride(from: 0, to: 300);
    // Off east of Oxford Street, heading north-east.
    for (final lat in [5.5590, 5.5594, 5.5598]) {
      await h.fix([lat, -0.1815], heading: 30);
    }
    expect(find.text('Rerouting…'), findsOneWidget);
    await _snap('06_rerouting');
    await h.close();
  });

  testWidgets('16 reroute failed, still guiding', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((call) => call == 0 ? singleStopRoute() : throw StateError('offline')));
    await h.ride(from: 0, to: 300);
    for (final lat in [5.5590, 5.5594, 5.5598]) {
      await h.fix([lat, -0.1815], heading: 30);
    }
    expect(find.text('No new route yet'), findsOneWidget);
    expect(find.text('Keep going, retrying…'), findsOneWidget);
    await _snap('16_reroute_failed');
    await h.close();
  });

  testWidgets('07 weak GPS', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 300);
    await h.fix([5.5588, -0.1829], accuracy: 70, heading: 0);
    expect(find.text('Searching for GPS'), findsOneWidget);
    expect(find.text('Weak GPS'), findsOneWidget);
    await _snap('07_weak_gps');
    await h.close();
  });

  testWidgets('08 paused by the remote switch', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => throw const NavigationDisabledException()), onOpenMapsApp: () {});
    await h.fix(_a);
    expect(find.text('Navigation paused'), findsOneWidget);
    await _snap('08_paused');
    await h.close();
  });

  testWidgets('09 route unavailable', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => throw StateError('offline')), onOpenMapsApp: () {});
    await h.fix(_a);
    expect(find.text('Retry'), findsOneWidget);
    await _snap('09_route_error');
    await h.close();
  });

  testWidgets('10 night', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()), night: true);
    await h.ride(from: 0, to: 820, speed: 12);
    await _snap('10_night');
    await h.close();
  });

  testWidgets('11 route overview while guiding', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 300);
    await tester.tap(find.byTooltip('Route overview'));
    await tester.pump();
    await _snap('11_overview');
    await h.close();
  });

  testWidgets('12 map moved by hand shows Re-centre', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 300);
    h.callbacks!.onUserGesture();
    await tester.pump();
    expect(find.text('Re-centre'), findsOneWidget);
    await _snap('12_recentre');
    await tester.tap(find.text('Re-centre'));
    await tester.pump();
    expect(find.text('Re-centre'), findsNothing);
    await h.close();
  });

  testWidgets('13 batch: preview of every stop', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => batchRoute()), startImmediately: false);
    await h.fix(_a);
    expect(find.text('Start navigation'), findsOneWidget);
    await _snap('13_batch_preview');
    await h.close();
  });

  testWidgets('14 batch: pickup passed, heading to drop-off 1', (tester) async {
    final h = await phone(tester);
    await h.open(_Provider((_) => batchRoute()));
    await h.ride(from: 0, to: 930, speed: 9);
    expect(find.text('Drop-off 1 of 2'), findsOneWidget);
    await _snap('14_batch_next_stop');
    await h.close();
  });

  testWidgets('15 landscape', (tester) async {
    final h = await phone(tester);
    tester.view.physicalSize = const Size(892 * 2.5, 412 * 2.5);
    tester.view.padding = const FakeViewPadding(left: 24 * 2.5);
    await h.open(_Provider((_) => singleStopRoute()));
    await h.ride(from: 0, to: 820, speed: 12);
    await _snap('15_landscape');
    await h.close();
  });
}
