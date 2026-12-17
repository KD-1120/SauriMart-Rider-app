import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/support/rider_support_tickets.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';
import 'package:saurimart_rider/shared/widgets/rider_page_header.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';

class _Gateway implements SupportTicketGateway {
  _Gateway({this.fail = false});
  bool fail;
  @override
  Future<SupportTicket> submit({
    required String subject,
    required String category,
    required String description,
  }) async {
    if (fail) throw Exception('offline');
    return SupportTicket(
      reference: 'TCK-001',
      subject: subject,
      category: category,
      submittedAt: DateTime(2026, 8, 10),
      status: TicketStatus.open,
      messages: [
        TicketMessage(
          message: description,
          date: DateTime(2026, 8, 10),
          fromSupport: false,
        ),
      ],
    );
  }

  @override
  Future<SupportTicket> reply(SupportTicket ticket, String message) async =>
      ticket;
}

Future<void> _fillForm(WidgetTester tester) async {
  await tester.tap(find.text('New Ticket'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), 'Payout issue');
  await tester.tap(find.byType(RiderDropdown<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('App Bug').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(1), 'Please help.');
  await tester.pump();
  await tester.ensureVisible(find.text('Submit Ticket'));
  await tester.tap(find.text('Submit Ticket'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('ticket list fits a compact screen with larger text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.25)),
          child: child!,
        ),
        home: RiderSupportTickets(
          tickets: [
            SupportTicket(
              reference: 'TCK-001',
              subject: 'Earnings Page',
              category: 'App Bug',
              submittedAt: DateTime(2026),
              status: TicketStatus.resolved,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('ticket search filters by subject and reference', (tester) async {
    final tickets = [
      SupportTicket(
        reference: 'TCK-001',
        subject: 'Earnings Page',
        category: 'App Bug',
        submittedAt: DateTime(2026, 7, 13),
        status: TicketStatus.resolved,
      ),
      SupportTicket(
        reference: 'TCK-002',
        subject: 'Delivery help',
        category: 'Delivery',
        submittedAt: DateTime(2026, 7, 14),
        status: TicketStatus.open,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(home: RiderSupportTickets(tickets: tickets)),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Search tickets...'),
      'TCK-001',
    );
    await tester.pumpAndSettle();
    expect(find.text('Earnings Page'), findsOneWidget);
    expect(find.text('Delivery help'), findsNothing);
  });
  testWidgets('successful submission opens confirmation and details', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: RiderSupportTickets(tickets: [], gateway: _Gateway()),
      ),
    );
    await _fillForm(tester);
    expect(find.text('Ticket Submitted'), findsOneWidget);
    expect(find.text('TCK-001'), findsOneWidget);
    await tester.tap(find.text('View Ticket Details'));
    await tester.pumpAndSettle();
    expect(find.text('Ticket Details'), findsOneWidget);
    expect(find.text('Please help.'), findsOneWidget);
  });

  testWidgets('submission error preserves the form for retry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: RiderSupportTickets(tickets: [], gateway: _Gateway(fail: true)),
      ),
    );
    await _fillForm(tester);
    expect(find.text('Couldn’t submit ticket'), findsOneWidget);
    await tester.tap(find.text('Return to Ticket'));
    await tester.pumpAndSettle();
    expect(find.text('Payout issue'), findsOneWidget);
    expect(find.text('Please help.'), findsOneWidget);
  });
  testWidgets(
    'shows original ticket and filters status before opening details',
    (tester) async {
      final tickets = [
        SupportTicket(
          reference: 'TCK-001',
          subject: 'Earnings Page',
          category: 'App Bug',
          submittedAt: DateTime(2026, 8, 10),
          status: TicketStatus.resolved,
          history: [
            TicketStatusEvent(
              status: TicketStatus.resolved,
              date: DateTime(2026, 8, 11),
            ),
          ],
        ),
        SupportTicket(
          reference: 'TCK-002',
          subject: 'Payout',
          category: 'Earnings & Payouts',
          submittedAt: DateTime(2026, 8, 12),
          status: TicketStatus.open,
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(home: RiderSupportTickets(tickets: tickets)),
      );
      await tester.scrollUntilVisible(
        find.textContaining('TCK-001'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.textContaining('TCK-001'), findsOneWidget);
      await tester.ensureVisible(find.text('Resolved (1)'));
      await tester.tap(find.text('Resolved (1)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('TCK-002'), findsNothing);
      await tester.ensureVisible(find.text('Earnings Page'));
      await tester.tap(find.text('Earnings Page'));
      await tester.pumpAndSettle();
      expect(find.byType(RiderHeaderControls), findsOneWidget);
      expect(find.byType(ShellCornerPattern), findsOneWidget);
      expect(find.text('Status History'), findsOneWidget);
      expect(find.text('Resolved'), findsWidgets);
    },
  );

  testWidgets('a ticket without a service is saved as an unsent draft', (
    tester,
  ) async {
    final tickets = <SupportTicket>[];
    await tester.binding.setSurfaceSize(const Size(600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: RiderSupportTickets(tickets: tickets)),
    );
    expect(find.text('No support tickets yet'), findsOneWidget);
    await tester.tap(find.text('New Ticket'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save Ticket'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byType(RiderDropdown<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('App Bug').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'App issue');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Something went wrong.',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Save Ticket'));
    await tester.tap(find.text('Save Ticket'));
    await tester.pumpAndSettle();
    expect(find.text('Ticket saved'), findsOneWidget);
    expect(tickets.single.isDraft, isTrue);
    await tester.tap(find.text('Back to Tickets'));
    await tester.pumpAndSettle();
    expect(find.text('Not sent'), findsOneWidget);
  });
}
