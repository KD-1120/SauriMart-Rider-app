import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_available_deliveries.dart';
import 'package:saurimart_rider/features/home/rider_dashboard.dart';
import 'package:saurimart_rider/shared/widgets/sauri_map.dart';

void main() {
  testWidgets('map shows supplied approximate pickup and drop-off locations', (
    tester,
  ) async {
    final requests = ValueNotifier<List<DeliveryRequest>>([
      const DeliveryRequest(
        id: '1',
        merchant: 'Shop',
        pickup: 'Osu',
        dropoff: 'Accra',
        pickupDistance: 'Unavailable',
        dropoffDistance: 'Unavailable',
        duration: 'Unavailable',
        distance: 'Unavailable',
        amount: '—',
        icon: Icons.store,
        pickupLatitude: 5.603,
        pickupLongitude: -0.187,
        dropoffLatitude: 5.605,
        dropoffLongitude: -0.185,
      ),
    ]);
    addTearDown(requests.dispose);
    List<SauriMapPin> pins = const [];
    SauriMap.debugBuilder = (_, map) {
      pins = map.pins;
      return const SizedBox.expand();
    };
    addTearDown(() => SauriMap.debugBuilder = null);
    await tester.pumpWidget(
      MaterialApp(
        home: RiderAvailableDeliveries(
          requests: requests,
          onViewOffer: (_) async => null,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Locations are approximate'), findsOneWidget);
    expect(pins.map((p) => (p.kind, p.title)), [
      (SauriPinKind.pickup, 'Pickup: Shop'),
      (SauriPinKind.dropoff, 'Drop-off: Shop'),
    ]);
    expect(pins.first.latitude, 5.603);
  });
  testWidgets('list expands, opens offers and reflects request updates', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requests = ValueNotifier<List<DeliveryRequest>>([
      sampleHomeRequests.first,
    ]);
    addTearDown(requests.dispose);
    DeliveryRequest? viewed;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderAvailableDeliveries(
          requests: requests,
          onViewOffer: (item) async {
            viewed = item;
            return null;
          },
        ),
      ),
    );
    expect(find.text('1 available delivery'), findsOneWidget);
    expect(
      find.text('Map locations aren’t available for these offers.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Expand delivery list'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Collapse delivery list'), findsOneWidget);
    await tester.tap(find.text('View offer'));
    await tester.pump();
    expect(viewed, same(sampleHomeRequests.first));
    requests.value = [];
    await tester.pump();
    expect(find.text('0 available deliveries'), findsOneWidget);
    expect(find.text('No available deliveries right now.'), findsOneWidget);
  });

  testWidgets('location filter excludes requests without coordinates', (
    tester,
  ) async {
    final requests = ValueNotifier<List<DeliveryRequest>>([
      sampleHomeRequests.first,
    ]);
    addTearDown(requests.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: RiderAvailableDeliveries(
          requests: requests,
          onViewOffer: (_) async => null,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Show deliveries with map locations'));
    await tester.pumpAndSettle();
    expect(find.text('No deliveries have map locations yet.'), findsOneWidget);
    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(find.text('1 available delivery'), findsOneWidget);
  });
}
