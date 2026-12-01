import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/support/rider_help_center.dart';

void main() {
  testWidgets('FAQ expands one at a time and filters by search and topic', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(700, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: RiderHelpCenter()));
    final first = riderHelpFaqs[0];
    final second = riderHelpFaqs[1];
    await tester.ensureVisible(find.text(first.question));
    await tester.tap(find.text(first.question));
    await tester.pump();
    expect(find.text(first.answer), findsOneWidget);
    await tester.ensureVisible(find.text(second.question));
    await tester.tap(find.text(second.question));
    await tester.pump();
    expect(find.text(first.answer), findsNothing);
    expect(find.text(second.answer), findsOneWidget);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'unreachable');
    await tester.pump();
    expect(find.text(riderHelpFaqs[3].question), findsOneWidget);
    expect(find.text(first.question), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.text('Earnings & Payouts'));
    await tester.pump();
    expect(find.text(first.question), findsOneWidget);
    expect(find.text(second.question), findsNothing);
  });

  testWidgets(
    'chat invokes the dispatch callback and support email remains visible',
    (tester) async {
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(home: RiderHelpCenter(onChat: () => opened = true)),
      );
      await tester.ensureVisible(find.text('Chat with Support'));
      await tester.tap(find.text('Chat with Support'));
      expect(opened, isTrue);
      expect(find.text('support@saurimart.com'), findsOneWidget);
    },
  );
}
