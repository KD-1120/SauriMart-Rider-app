// Behaviour SauriMart Navigation shares with Google Navigation: lanes, the
// "Then" maneuver, the travelled split, starting at once, reporting arrival,
// and the turn-by-turn notification text.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:saurimart_rider/features/navigation/delivery_navigation.dart';
import 'package:saurimart_rider/features/navigation/navigation_map_provider.dart';
import 'package:saurimart_rider/features/notifications/guidance_live_activity.dart';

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

/// North 445 m, left (west) 220 m, right (north) 110 m, arrive.
Map<String, Object?> route({Object? lanes}) => {
      'id': 'r',
      'engine': {'name': 'valhalla'},
      'distanceM': 775,
      'durationS': 120,
      'legs': [
        {
          'steps': [
            {'shape': _encode([[5.556, -0.183], [5.558, -0.183], [5.560, -0.183]]), 'maneuver': {'type': 'depart'},
             'streetName': 'Oxford Street', 'banner': {'text': 'Turn left onto Cantonments Road'}, 'durationS': 60},
            {'shape': _encode([[5.560, -0.183], [5.560, -0.185]]), 'maneuver': {'type': 'turn', 'modifier': 'left'},
             'streetName': 'Cantonments Road', 'banner': {'text': 'Turn right onto Ring Road'}, 'durationS': 30,
             'lanes': lanes},
            {'shape': _encode([[5.560, -0.185], [5.561, -0.185]]), 'maneuver': {'type': 'turn', 'modifier': 'right'},
             'streetName': 'Ring Road', 'durationS': 30},
            {'shape': _encode([[5.561, -0.185], [5.561, -0.185]]), 'maneuver': {'type': 'arrive'}, 'durationS': 0},
          ],
        },
      ],
    };

class _Fixed implements NavigationRoutingProvider {
  _Fixed(this.raw);
  final Map<String, Object?> raw;
  @override
  Future<NavigationRoute> route(NavigationPoint origin, NavigationDestination destination, {NavigationCourse? course}) async =>
      parseDeliveryRoute(raw);
}

final _goal = NavigationDestination(point: NavigationPoint(5.561, -0.185), label: 'House 12');

void main() {
  group('lanes', () {
    test('are parsed left to right onto the maneuver they lead to', () {
      final parsed = parseDeliveryRoute(route(lanes: [
        {'indications': ['left'], 'valid': true, 'active': true},
        {'indications': ['straight', 'left'], 'valid': true},
        {'indications': ['right'], 'valid': false},
      ]));
      final lanes = parsed.maneuvers[1].lanes;
      expect(lanes.map((l) => l.indications), [['left'], ['straight', 'left'], ['right']]);
      expect(lanes.map((l) => l.valid), [true, true, false]);
      expect(lanes.map((l) => l.active), [true, false, false]);
      expect(parsed.maneuvers[0].lanes, isEmpty);
    });

    test('a malformed or useless set is dropped whole rather than shown wrong', () {
      for (final bad in [
        [{'indications': ['left'], 'valid': 'yes'}],
        [{'indications': [], 'valid': true}],
        [{'indications': ['sideways'], 'valid': true}],
        [{'indications': ['left'], 'valid': false}, {'indications': ['right'], 'valid': false}],
        List.generate(17, (_) => {'indications': ['straight'], 'valid': true}),
        'left',
      ]) {
        expect(parseDeliveryRoute(route(lanes: bad)).maneuvers[1].lanes, isEmpty, reason: '$bad');
      }
    });

    test('each lane shows the arrow for the maneuver when it can take it', () {
      const both = NavigationLane(indications: ['straight', 'left'], valid: true);
      const straightOnly = NavigationLane(indications: ['straight'], valid: false);
      expect(GuidanceLanes.arrowFor(both, 'left'), 'left');
      expect(GuidanceLanes.arrowFor(both, null), 'straight');
      expect(GuidanceLanes.arrowFor(straightOnly, 'left'), 'straight');
    });
  });

  test('progress carries the travelled split and the maneuver after next', () async {
    final navigator = SauriMartNavigator(routingProvider: _Fixed(route()));
    await navigator.preview(NavigationPoint(5.556, -0.183), _goal);
    navigator.startGuidance();
    await navigator.updateLocation(NavigationPoint(5.5585, -0.183), accuracyMeters: 5);
    final p = navigator.snapshot.progress!;
    expect(p.snappedSegment, 1, reason: 'between the 2nd and 3rd points');
    expect(p.maneuver.modifier, 'left');
    expect(p.following?.modifier, 'right');
    await navigator.dispose();
  });

  test('the scene splits the line at the rider', () {
    final line = [NavigationPoint(0, 0), NavigationPoint(0, 1), NavigationPoint(0, 2)];
    final scene = NavigationMapScene(route: line, splitSegment: 0, splitPoint: NavigationPoint(0, 0.5));
    expect(scene.travelled.map((p) => p.longitude), [0, 0.5]);
    expect(scene.remaining.map((p) => p.longitude), [0.5, 1, 2]);
    expect(NavigationMapScene(route: line).remaining, line, reason: 'no split before guidance');
  });

  group('guidance screen', () {
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (_) async => 1);
    });

    Future<StreamController<NavigationFix>> open(
      WidgetTester tester, {
      bool startImmediately = true,
      VoidCallback? onArrived,
      VoidCallback? onClose,
      required DateTime Function() clock,
    }) async {
      final fixes = StreamController<NavigationFix>.broadcast();
      addTearDown(fixes.close);
      await tester.pumpWidget(MaterialApp(
        home: SauriMartNavigationView(
          provider: _Fixed(route()),
          destination: _goal,
          fixes: fixes.stream,
          style: 'https://example.invalid/style.json',
          startImmediately: startImmediately,
          onArrived: onArrived,
          onClose: onClose,
          clock: clock,
          keepScreenOn: false,
          mapBuilder: (_, scene, _) => NavigationScenePreview(scene: scene),
        ),
      ));
      return fixes;
    }

    testWidgets('starts at once like Google, or previews first when asked', (tester) async {
      var now = DateTime(2026, 12, 4, 9);
      var fixes = await open(tester, clock: () => now);
      fixes.add((point: NavigationPoint(5.556, -0.183), accuracy: 5, speed: 6, heading: 0, timestamp: now));
      await tester.pump();
      await tester.pump();
      expect(find.text('Start navigation'), findsNothing);
      expect(find.byTooltip('Mute voice'), findsOneWidget, reason: 'guiding');

      await tester.pumpWidget(const SizedBox());
      fixes = await open(tester, clock: () => now, startImmediately: false);
      now = now.add(const Duration(seconds: 1));
      fixes.add((point: NavigationPoint(5.556, -0.183), accuracy: 5, speed: 6, heading: 0, timestamp: now));
      await tester.pump();
      await tester.pump();
      expect(find.text('Start navigation'), findsOneWidget);
      await tester.tap(find.text('Start navigation'));
      await tester.pump();
      expect(find.byTooltip('Mute voice'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('reports arrival once and End closes', (tester) async {
      var now = DateTime(2026, 12, 4, 9);
      var arrived = 0, closed = 0;
      final fixes = await open(tester, clock: () => now, onArrived: () => arrived++, onClose: () => closed++);
      for (final at in [[5.556, -0.183], [5.558, -0.183], [5.560, -0.183], [5.560, -0.1845], [5.560, -0.185],
          [5.5605, -0.185], [5.561, -0.185], [5.561, -0.185]]) {
        now = now.add(const Duration(seconds: 2));
        fixes.add((point: NavigationPoint(at[0], at[1]), accuracy: 5, speed: 5, heading: 0, timestamp: now));
        await tester.pump();
        await tester.pump();
      }
      expect(find.text('You have arrived'), findsOneWidget);
      expect(arrived, 1);
      await tester.tap(find.byTooltip('End navigation'));
      expect(closed, 1);
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('the ongoing notification names the next turn, and clears when lost', () {
    final parsed = parseDeliveryRoute(route());
    final guiding = NavigationSnapshot(
      state: NavigationState.guiding,
      route: parsed,
      progress: NavigationProgress(2, 400, const Duration(minutes: 3), parsed.maneuvers[1], 203, null),
    );
    final text = guidanceStepText(guiding, 'House 12')!;
    expect(text.title, '200 m · Turn left onto Cantonments Road');
    expect(text.body, 'Cantonments Road · 3 min to House 12');
    expect(text.chip, '200 m');
    expect(guidanceStepText(const NavigationSnapshot(state: NavigationState.rerouting), 'House 12')!.title,
        'Rerouting…');
    expect(guidanceStepText(const NavigationSnapshot(state: NavigationState.guiding), 'House 12'), isNull);
    expect(guidanceStepText(const NavigationSnapshot(state: NavigationState.arrived), 'House 12'), isNull);
  });

  test('Google Maps is the default map for SauriMart Navigation', () {
    expect(navigationMapProvider, NavigationMapProvider.google);
    expect(navigationMapBuilder, isNotNull, reason: 'the Google renderer, not the MapLibre default');
  });

  group('iOS Live Activity', () {
    final calls = <MethodCall>[];
    setUp(() {
      calls.clear();
      GuidanceLiveActivity.debugSupported = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('saurimart/live_activity'), (call) async {
        calls.add(call);
        return call.method == 'show' ? true : null;
      });
    });
    tearDown(() => GuidanceLiveActivity.debugSupported = null);

    test('shows the next turn with an arrival time and ends with guidance', () async {
      final parsed = parseDeliveryRoute(route());
      final text = guidanceStepText(
        NavigationSnapshot(
          state: NavigationState.guiding,
          route: parsed,
          progress: NavigationProgress(2, 400, const Duration(minutes: 3), parsed.maneuvers[1], 203, null),
        ),
        'House 12',
      );
      await showGuidanceStep(text, 'House 12', now: () => DateTime.utc(2026, 12, 4, 14));
      final show = calls.singleWhere((c) => c.method == 'show');
      expect(show.arguments, {
        'destination': 'House 12',
        'distance': '200 m',
        'instruction': 'Turn left onto Cantonments Road',
        'detail': 'Cantonments Road · 3 min to House 12',
        'maneuver': 'arrow.turn.up.left',
        'arrivalEpochMs': DateTime.utc(2026, 12, 4, 14, 3).millisecondsSinceEpoch,
        'rerouting': false,
      });

      await showGuidanceStep(guidanceStepText(const NavigationSnapshot(state: NavigationState.rerouting), 'House 12'),
          'House 12');
      expect(calls.last.arguments['rerouting'], isTrue);
      expect(calls.last.arguments.containsKey('arrivalEpochMs'), isFalse);

      await showGuidanceStep(null, 'House 12');
      expect(calls.last.method, 'end');
    });

    test('a missing native side never breaks guidance', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('saurimart/live_activity'), (_) async => throw PlatformException(code: 'x'));
      expect(
        await GuidanceLiveActivity.instance
            .show(destination: 'd', distance: '1 km', instruction: 'Go', detail: '', symbol: 'arrow.up'),
        isFalse,
      );
      await GuidanceLiveActivity.instance.end();
    });

    test('maneuvers map to SF Symbols', () {
      expect(maneuverSymbol('turn', 'left'), 'arrow.turn.up.left');
      expect(maneuverSymbol('turn', 'sharp right'), 'arrow.turn.up.right');
      expect(maneuverSymbol('turn', 'slight left'), 'arrow.up.left');
      expect(maneuverSymbol('turn', 'uturn'), 'arrow.uturn.down');
      expect(maneuverSymbol('roundabout', 'right'), 'arrow.triangle.turn.up.right.circle');
      expect(maneuverSymbol('arrive', null), 'flag.checkered');
      expect(maneuverSymbol('depart', null), 'arrow.up');
    });
  });
}
