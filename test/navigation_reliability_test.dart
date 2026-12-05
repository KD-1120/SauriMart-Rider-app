// Reliability behaviour of SauriMart Navigation: guidance survives a failed
// reroute, the first route retries itself, the rider's course goes with
// route requests, and arrival tolerates real-world parking.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide NavigationDestination;
import 'package:saurimart_navigation/navigation_view.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:saurimart_rider/features/navigation/delivery_navigation.dart';
import 'package:saurimart_rider/features/navigation/navigation_telemetry.dart';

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

/// Straight north along -0.183 from 5.556 to 5.561 (about 556 m), arrive.
Map<String, Object?> _north() => {
      'id': 'r',
      'engine': {'name': 'valhalla'},
      'distanceM': 556,
      'durationS': 90,
      'legs': [
        {
          'steps': [
            {'shape': _encode([[5.556, -0.183], [5.5585, -0.183], [5.561, -0.183]]), 'maneuver': {'type': 'depart'},
             'streetName': 'Oxford Street', 'banner': {'text': 'Arrive'}, 'durationS': 90},
            {'shape': _encode([[5.561, -0.183], [5.561, -0.183]]), 'maneuver': {'type': 'arrive'}, 'durationS': 0},
          ],
        },
      ],
    };

/// Answers each request in turn: a map is a route, anything else is thrown.
class _Scripted implements NavigationRoutingProvider {
  _Scripted(this.answers);
  final List<Object> answers;
  final courses = <NavigationCourse?>[];
  int get calls => courses.length;

  @override
  Future<NavigationRoute> route(NavigationPoint origin, NavigationDestination destination, {NavigationCourse? course}) async {
    final answer = answers[courses.length < answers.length ? courses.length : answers.length - 1];
    courses.add(course);
    if (answer is Map<String, Object?>) return parseDeliveryRoute(answer);
    throw answer;
  }
}

final _end = NavigationDestination(point: NavigationPoint(5.561, -0.183), label: 'House 12');
final _east = NavigationPoint(5.558, -0.180); // ~330 m off the road

void main() {
  late DateTime now;
  setUp(() => now = DateTime.utc(2026, 12, 4, 12));

  Future<SauriMartNavigator> guiding(_Scripted provider, {NavigationDestination? to}) async {
    final navigator = SauriMartNavigator(
      routingProvider: provider,
      clock: () => now,
      previewRetryDelays: const [],
    );
    await navigator.preview(NavigationPoint(5.556, -0.183), to ?? _end);
    navigator.startGuidance();
    return navigator;
  }

  Future<void> at(SauriMartNavigator n, NavigationPoint p, {double accuracy = 5, double? speed, double? heading}) {
    now = now.add(const Duration(seconds: 1));
    return n.updateLocation(p, accuracyMeters: accuracy, speed: speed, heading: heading);
  }

  group('a failed reroute', () {
    test('keeps guiding on the old route, backs off, then takes the new one', () async {
      final provider = _Scripted([_north(), StateError('offline'), _north()]);
      final n = await guiding(provider);
      final original = n.snapshot.route;
      await at(n, NavigationPoint(5.557, -0.183));
      for (var i = 0; i < 3; i++) {
        await at(n, _east);
      }
      expect(provider.calls, 2, reason: 'first route, then one reroute');
      expect(n.snapshot.state, NavigationState.guiding);
      expect(n.snapshot.route, same(original));
      expect(n.snapshot.rerouteFailures, 1);

      // Within the 5 s backoff: no new request, however many off-route fixes.
      for (var i = 0; i < 3; i++) {
        await at(n, _east);
      }
      expect(provider.calls, 2);
      expect(n.snapshot.rerouteFailures, 1, reason: 'still shown while lost');

      // After it, the next off-route fix retries without needing to move.
      now = now.add(const Duration(seconds: 3));
      await at(n, _east);
      expect(provider.calls, 3);
      expect(n.snapshot.rerouteFailures, 0);
      expect(n.snapshot.route, isNot(same(original)));
      await n.dispose();
    });

    test('backs off longer after each failure', () async {
      final provider = _Scripted([_north(), StateError('offline')]);
      final n = await guiding(provider);
      await at(n, NavigationPoint(5.557, -0.183));
      final requestTimes = <DateTime>[];
      for (var i = 0; i < 60 && provider.calls < 4; i++) {
        final before = provider.calls;
        await at(n, _east);
        if (provider.calls > before) requestTimes.add(now);
      }
      expect(n.snapshot.rerouteFailures, 3);
      final gaps = [for (var i = 1; i < requestTimes.length; i++) requestTimes[i].difference(requestTimes[i - 1]).inSeconds];
      expect(gaps, [5, 10]);
      await n.dispose();
    });

    test('is forgotten once the rider is back on the route', () async {
      final provider = _Scripted([_north(), StateError('offline')]);
      final n = await guiding(provider);
      for (var i = 0; i < 3; i++) {
        await at(n, _east);
      }
      expect(n.snapshot.rerouteFailures, 1);
      await at(n, NavigationPoint(5.558, -0.183));
      expect(n.snapshot.rerouteFailures, 0);
      expect(n.snapshot.progress, isNotNull);
      await n.dispose();
    });

    test('a remote pause still stops guidance', () async {
      final provider = _Scripted([_north(), const NavigationDisabledException()]);
      final n = await guiding(provider);
      for (var i = 0; i < 3; i++) {
        await at(n, _east);
      }
      expect(n.snapshot.state, NavigationState.error);
      await n.dispose();
    });
  });

  group('the first route', () {
    Future<SauriMartNavigator> previewed(_Scripted provider) async {
      final n = SauriMartNavigator(
        routingProvider: provider,
        previewRetryDelays: const [Duration.zero, Duration.zero],
      );
      await n.preview(NavigationPoint(5.556, -0.183), _end);
      return n;
    }

    test('retries itself before showing an error', () async {
      final provider = _Scripted([StateError('a'), StateError('b'), _north()]);
      final n = await previewed(provider);
      expect(n.snapshot.state, NavigationState.ready);
      expect(provider.calls, 3);
      await n.dispose();
    });

    test('shows the error when every try fails', () async {
      final provider = _Scripted([StateError('offline')]);
      final n = await previewed(provider);
      expect(n.snapshot.state, NavigationState.error);
      expect(provider.calls, 3);
      await n.dispose();
    });

    test('is not retried when navigation is paused remotely', () async {
      final provider = _Scripted([const NavigationDisabledException()]);
      final n = await previewed(provider);
      expect(n.snapshot.state, NavigationState.error);
      expect(provider.calls, 1);
      await n.dispose();
    });
  });

  group('course', () {
    test('only a moving fix sets the heading sent with a reroute', () async {
      final provider = _Scripted([_north(), StateError('x'), _north()]);
      final n = SauriMartNavigator(routingProvider: provider, clock: () => now, previewRetryDelays: const []);
      await n.preview(NavigationPoint(5.556, -0.183), _end, course: const NavigationCourse(10, 6));
      expect(provider.courses.single?.headingDegrees, 10);
      n.startGuidance();
      for (var i = 0; i < 3; i++) {
        await at(n, _east, speed: 1, heading: 90);
      }
      expect(provider.courses[1], isNull, reason: 'too slow to trust the heading');
      now = now.add(const Duration(seconds: 10));
      for (var i = 0; i < 3; i++) {
        await at(n, _east, speed: 8, heading: 450);
      }
      expect(provider.courses[2]?.headingDegrees, 90);
      expect(provider.courses[2]?.speedMps, 8);
      await n.dispose();
    });

    test('is posted as heading and speed_mps', () async {
      final bodies = <Map<String, dynamic>>[];
      Future<dynamic> post(String path, Map<String, dynamic> body) async {
        bodies.add(body);
        return _north();
      }

      await DeliveryRoutingProvider.assigned(post, deliveryId: 'd1', pickup: false)
          .route(NavigationPoint(5.556, -0.183), _end, course: const NavigationCourse(123.456, 7.25));
      await DeliveryRoutingProvider.assigned(post, deliveryId: 'd1', pickup: false)
          .route(NavigationPoint(5.556, -0.183), _end);
      expect(bodies[0]['heading'], 123.5);
      expect(bodies[0]['speed_mps'], 7.3);
      expect(bodies[1].containsKey('heading'), isFalse);
      expect(bodies[1].containsKey('speed_mps'), isFalse);
      expect(NavigationCourse.fromFix(heading: -1, speed: 9), isNull, reason: 'unknown heading');
    });
  });

  group('arrival', () {
    test('within 40 m along the route', () async {
      final n = await guiding(_Scripted([_north()]));
      await at(n, NavigationPoint(5.5600, -0.183), accuracy: 10); // ~111 m
      expect(n.snapshot.state, NavigationState.guiding);
      await at(n, NavigationPoint(5.5607, -0.183), accuracy: 10); // ~33 m
      expect(n.snapshot.state, NavigationState.arrived);
      await n.dispose();
    });

    test('never from a poor fix', () async {
      final n = await guiding(_Scripted([_north()]));
      await at(n, NavigationPoint(5.5609, -0.183), accuracy: 40);
      expect(n.snapshot.state, NavigationState.guiding);
      await n.dispose();
    });

    test('after stopping beside a stop the road does not reach', () async {
      // The house is ~50 m east of the end of the road.
      final house = NavigationDestination(point: NavigationPoint(5.561, -0.18255), label: 'House 12');
      final n = await guiding(_Scripted([_north()]), to: house);
      final parked = NavigationPoint(5.5608, -0.183); // ~55 m from the house
      await at(n, parked, speed: 0.4);
      for (var i = 0; i < 9; i++) {
        await at(n, parked, speed: 0.4);
      }
      expect(n.snapshot.state, NavigationState.guiding, reason: '9 s is not yet a stop');
      await at(n, parked, speed: 0.4);
      expect(n.snapshot.state, NavigationState.arrived);
      await n.dispose();
    });

    test('passing the end of the route without coming within 40 m', () async {
      final n = await guiding(_Scripted([_north()]));
      await at(n, NavigationPoint(5.5605, -0.183), speed: 8);
      expect(n.snapshot.state, NavigationState.guiding);
      await at(n, NavigationPoint(5.5615, -0.183), speed: 8); // ~55 m past it
      expect(n.snapshot.state, NavigationState.arrived);
      await n.dispose();
    });

    test('not from 100 m past the end', () async {
      final n = await guiding(_Scripted([_north()]));
      await at(n, NavigationPoint(5.5605, -0.183), speed: 8);
      await at(n, NavigationPoint(5.5619, -0.183), speed: 8);
      expect(n.snapshot.state, isNot(NavigationState.arrived));
      await n.dispose();
    });
  });


  group('telemetry', () {
    NavigationSnapshot snap(NavigationRoute route, NavigationState state, {int failures = 0}) =>
        NavigationSnapshot(state: state, route: route, destination: _end, rerouteFailures: failures);

    test('opens a session on the first route, throttles progress, and reports the end', () async {
      final calls = <(String, Map<String, dynamic>)>[];
      Future<dynamic> post(String path, Map<String, dynamic> body) async {
        calls.add((path, body));
        return path == '/rider/nav/session' ? {'session_id': 's1'} : {'ok': true};
      }

      var clock = DateTime.utc(2026, 12, 4, 12);
      final t = NavigationTelemetry(deliveryId: 'd1', engine: 'SAURIMART', pickup: false, post: post, clock: () => clock);
      final route = parseDeliveryRoute(_north());
      t.update(snap(route, NavigationState.ready));
      expect(calls, isEmpty, reason: 'nothing before guidance');
      t.update(snap(route, NavigationState.guiding));
      await Future<void>.delayed(Duration.zero);
      expect(calls.single.$1, '/rider/nav/session');
      expect(calls.single.$2, {'engine': 'SAURIMART', 'delivery_id': 'd1', 'route_distance_m': 556});

      t.update(snap(route, NavigationState.guiding));
      t.update(snap(route, NavigationState.guiding));
      await Future<void>.delayed(Duration.zero);
      final progress = calls.where((c) => c.$1 == '/rider/nav/progress').toList();
      expect(progress, hasLength(1), reason: 'same step, within 10 s');
      expect(progress.single.$2, containsPair('route_id', 'r'));
      expect(progress.single.$2, containsPair('stage', 'to_dropoff'));
      expect(progress.single.$2, containsPair('phase', 'navigating'));

      t.update(snap(route, NavigationState.rerouting));
      t.update(snap(route, NavigationState.guiding, failures: 1));
      clock = clock.add(const Duration(seconds: 11));
      t.update(snap(route, NavigationState.guiding, failures: 1));
      await Future<void>.delayed(Duration.zero);
      expect(calls.where((c) => c.$1 == '/rider/nav/progress'), hasLength(4), reason: 'to rerouting, back to navigating, then the interval');
      expect(calls.where((c) => c.$1 == '/rider/nav/progress').map((c) => c.$2['sequence']), [0, 1, 2, 3]);

      await t.end('SWITCHED', switchedTo: 'GOOGLE');
      expect(calls.last.$1, '/rider/nav/session/end');
      expect(calls.last.$2, {
        'session_id': 's1',
        'end_reason': 'SWITCHED',
        'switched_to': 'GOOGLE',
        'reroute_count': 1,
        'reroute_failures': 1,
      });
      t.update(snap(route, NavigationState.guiding));
      await t.end('ABANDONED');
      expect(calls.last.$1, '/rider/nav/session/end', reason: 'nothing after the end');
    });

    test('never throws and skips progress without a session', () async {
      var posts = 0;
      Future<dynamic> post(String path, Map<String, dynamic> body) async {
        posts++;
        throw StateError('offline');
      }

      final t = NavigationTelemetry(deliveryId: 'd1', engine: 'GOOGLE', pickup: true, post: post);
      t.update(snap(parseDeliveryRoute(_north()), NavigationState.guiding));
      await Future<void>.delayed(Duration.zero);
      t.update(snap(parseDeliveryRoute(_north()), NavigationState.guiding));
      await t.end('ARRIVED');
      expect(posts, 1, reason: 'only the failed session start');
    });
  });

  test('the notification says guidance is retrying', () {
    final s = NavigationSnapshot(
      state: NavigationState.guiding,
      route: parseDeliveryRoute(_north()),
      destination: _end,
      deviation: NavigationDeviation.offRoute,
      rerouteFailures: 2,
    );
    final text = guidanceStepText(s, 'House 12')!;
    expect(text.title, 'No new route yet');
    expect(text.body, contains('House 12'));
    expect(text.rerouting, isTrue);
  });

  group('guidance screen', () {
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (_) async => 1);
    });

    testWidgets('offers another way after repeated failures', (tester) async {
      final fixes = StreamController<NavigationFix>.broadcast();
      var other = 0, maps = 0;
      await tester.pumpWidget(MaterialApp(
        home: SauriMartNavigationView(
          provider: _Scripted([_north(), StateError('offline')]),
          destination: _end,
          fixes: fixes.stream,
          style: 'https://example.invalid/style.json',
          startImmediately: true,
          clock: () => now,
          keepScreenOn: false,
          routeRetryDelays: const [],
          onUseOtherNavigation: () => other++,
          onOpenMapsApp: () => maps++,
          mapBuilder: (context, scene, callbacks) => const SizedBox.expand(),
        ),
      ));
      Future<void> fix(NavigationPoint p, {int seconds = 1}) async {
        now = now.add(Duration(seconds: seconds));
        fixes.add((point: p, accuracy: 5, speed: 8, heading: 0, timestamp: now));
        await tester.pump();
        await tester.pump();
      }

      await fix(NavigationPoint(5.556, -0.183));
      await fix(NavigationPoint(5.557, -0.183));
      for (var i = 0; i < 30 && find.byKey(const Key('guidance-fallback')).evaluate().isEmpty; i++) {
        await fix(_east, seconds: 3);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('guidance-fallback')), findsOneWidget);
      expect(find.text('Open maps app'), findsWidgets);
      await tester.tap(find.text('Continue in Google Navigation'));
      await tester.pumpAndSettle();
      expect(other, 1);
      expect(maps, 0);
      await tester.pumpWidget(const SizedBox());
      await fixes.close();
    });
  });
}
