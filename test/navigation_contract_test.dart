import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

void main() {
  test('trace replay preserves recorded timing and poor accuracy', () {
    const data='[{"ms":0,"lat":5.6,"lng":-0.2,"accuracyM":5},{"ms":700,"lat":5.61,"lng":-0.2,"accuracyM":120}]';
    final samples=readNavigationTrace(data);
    expect(samples.last.elapsedMs,700);
    expect(samples.last.accuracy,120);
    expect(()=>readNavigationTrace(data.replaceFirst('700','0')),throwsFormatException);
  });
  final payload = {
    'id': 'r1',
    'engine': {'name': 'valhalla'},
    'distanceM': 200,
    'durationS': 20,
    'legs': [
      {
        'steps': [
          {
            'shape': '?????gE',
            'maneuver': {'type': 'depart'},
            'voice': [
              {'text': 'Prepare to turn right', 'triggerM': 100},
              {'text': 'Turn right', 'triggerM': 20},
            ],
          },
          {
            'shape': '?gE?gE',
            'maneuver': {'type': 'turn', 'modifier': 'right'},
          },
          {
            'shape': '?oK',
            'maneuver': {'type': 'arrive'},
          },
        ],
      },
    ],
  };
  test('authenticated transport receives motorcycle route query and normalizes step boundaries', () async {
    final provider = DeliveryRoutingProvider((path, body) async {
      expect(path, '/rider/nav/route');
      expect(body['vehicle_type'], 'motorcycle');
      expect(body['destination'], {'lat': 0.0, 'lng': 0.002});
      return payload;
    });
    final destination = NavigationDestination(
      point: NavigationPoint(0, .002),
      label: 'Stop',
    );
    final session = SauriMartNavigator(routingProvider: provider);
    await session.preview(NavigationPoint(0, 0), destination);
    expect(session.snapshot.state, NavigationState.ready);
    expect(session.snapshot.route!.maneuvers[1].geometryIndex, 2);
    session.startGuidance();
    await session.updateLocation(NavigationPoint(0, .0005), accuracyMeters: 5);
    expect(session.snapshot.progress!.maneuver.instruction, 'turn right');
    expect(session.snapshot.progress!.remainingMeters, closeTo(150, 1));
    expect(session.snapshot.progress!.voiceCue?.text, 'Prepare to turn right');
    await session.updateLocation(NavigationPoint(0, .00093), accuracyMeters: 5);
    expect(session.snapshot.progress!.voiceCue?.text, 'Turn right');
    await session.dispose();
  });
  test(
    'assigned reroutes use server-owned coordinates and the delivery stop',
    () async {
      final provider = DeliveryRoutingProvider.assigned(
        (path, body) async {
          expect(path, '/rider/nav/v1/route');
          expect(body, {
            'delivery_id': 'assigned-id',
            'stop': 'dropoff',
            'origin': {'lat': 5.5, 'lng': -0.2},
          });
          return payload;
        },
        deliveryId: 'assigned-id',
        pickup: false,
      );
      final route = await provider.route(
        NavigationPoint(5.5, -0.2),
        NavigationDestination(
          point: NavigationPoint(5.51, -0.2),
          label: 'Customer',
        ),
      );
      expect(route.isNavigable, true);
    },
  );
  test('rejects truncated geometry and fallback provenance', () {
    expect(() => decodePolyline5('_'), throwsFormatException);
    expect(
      () => parseDeliveryRoute({
        ...payload,
        'engine': {'name': 'haversine'},
      }),
      throwsFormatException,
    );
  });
}
