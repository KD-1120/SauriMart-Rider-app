import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/home/rider_dashboard.dart';

void main() {
  testWidgets('home renders empty state and balance visibility', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RiderDashboard(
              requests: const [],
              online: true,
              onOnlineChanged: (_) {},
              onAccept: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('GH₵31.15'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide balance'));
    await tester.pump();
    expect(find.text('GH₵31.15'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('No delivery requests nearby'),
      200,
      scrollable: find.byType(Scrollable),
    );
    expect(find.textContaining('No delivery requests nearby'), findsOneWidget);
  });
  testWidgets('home displays requests and sends selected item to callback', (
    tester,
  ) async {
    DeliveryRequest? accepted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RiderDashboard(
              requests: sampleHomeRequests,
              online: true,
              onOnlineChanged: (_) {},
              onAccept: (request) => accepted = request,
            ),
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('SauriMart Supermarket'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'View').first);
    expect(accepted?.merchant, 'SauriMart Supermarket');
  });

  testWidgets('view all opens the available deliveries flow', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RiderDashboard(
              requests: sampleHomeRequests,
              online: true,
              onOnlineChanged: (_) {},
              onAccept: (_) {},
              onViewAll: () => opened = true,
            ),
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.textContaining('View all'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.tap(find.textContaining('View all'));
    expect(opened, isTrue);
  });
}
