import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/support/rider_support_tickets.dart';

void main() {
  testWidgets('refreshing an empty ticket list displays returned tickets', (
    tester,
  ) async {
    final items = <SupportTicket>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RiderSupportTickets(
          tickets: items,
          onRefresh: () async => [
            SupportTicket(
              reference: 'TCK-001',
              subject: 'Account help',
              category: 'Account',
              submittedAt: DateTime(2026),
              status: TicketStatus.open,
            ),
          ],
        ),
      ),
    );
    expect(find.text('No support tickets yet'), findsOneWidget);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    expect(find.text('Account help'), findsOneWidget);
  });
}
