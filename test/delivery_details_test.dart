import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/deliveries/rider_deliveries.dart';
import 'package:saurimart_rider/features/deliveries/rider_delivery_details.dart';
import 'package:saurimart_rider/features/earnings/rider_delivery_log.dart';
import 'package:saurimart_rider/shared/app_theme.dart';

void main() {
  testWidgets('delivery log opens the selected delivery details', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 20, 18);
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: RiderDeliveryLog(now: now, entries: sampleDeliveryLog(now)),
      ),
    );
    await tester.tap(find.text('Delivery Completed').first);
    await tester.pumpAndSettle();
    expect(find.text('Delivery Details'), findsOneWidget);
    expect(find.text('Order #MOCK-SM-5345'), findsOneWidget);
    expect(find.text('SauriMart – Accra Mall'), findsOneWidget);
    expect(find.text('East Legon, Accra'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Delivery Log'), findsOneWidget);
  });
  testWidgets(
    'delivery list passes its own data without inventing missing fields',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RiderDeliveries(
                deliveries: [
                  DeliveryItem(
                    id: '123',
                    pickup: 'Osu',
                    dropoff: 'Labone',
                    status: DeliveryStatus.completed,
                    amount: 'GH₵28.00',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delivery #123'));
      await tester.pumpAndSettle();
      expect(find.text('Order #123'), findsOneWidget);
      expect(find.text('Osu'), findsOneWidget);
      expect(find.text('Labone'), findsOneWidget);
      expect(find.text('Not available'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Item details unavailable'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Item details unavailable'), findsOneWidget);
    },
  );
  testWidgets('details copy the order number and expand supplied items', (
    tester,
  ) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: RiderDeliveryDetails(
          details: DeliveryDetails(
            status: 'Delivery Completed',
            orderId: 'A123',
            items: ['Package A', 'Package B'],
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Copy order number'));
    await tester.pump();
    expect(copied, 'A123');
    await tester.scrollUntilVisible(
      find.text('2 items'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 items'));
    await tester.pumpAndSettle();
    expect(find.text('Package A'), findsOneWidget);
  });
  testWidgets('delivery details reflow on a compact screen with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.25)),
          child: child!,
        ),
        home: const RiderDeliveryDetails(
          details: DeliveryDetails(
            status: 'Delivery Completed',
            orderId: 'MOCK-SM-5345',
            pickup: 'SauriMart – Accra Mall',
            dropoff: 'East Legon, Accra',
            deliveryTime: '5:08 PM – 5:30 PM (22 mins)',
            earnings: 'GH₵14.46',
            totalEarned: '+GH₵14.46',
            itemCount: 3,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Get Help'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
