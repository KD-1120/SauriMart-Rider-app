import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/referrals/rider_referrals.dart';

void main() {
  testWidgets('referral policy, copy, share and records use provided data', (
    tester,
  ) async {
    String? shared;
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
      MaterialApp(
        home: RiderReferrals(
          code: '8R9RS5',
          successfulReferrals: 1,
          totalEarned: '5.00',
          referrals: const [ReferralRecord(name: 'Ama', status: 'Verified')],
          onShare: (code) => shared = code,
        ),
      ),
    );
    expect(find.text('8R9RS5'), findsOneWidget);
    await tester.tap(find.text('Copy Code'));
    await tester.pumpAndSettle();
    expect(copied, '8R9RS5');
    await tester.tap(find.text('Share'));
    expect(shared, '8R9RS5');
    await tester.scrollUntilVisible(
      find.textContaining('current qualification requirements'),
      250,
      scrollable: find.byType(Scrollable),
    );
    expect(
      find.textContaining('current qualification requirements'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.textContaining('current program terms'),
      200,
      scrollable: find.byType(Scrollable),
    );
    expect(find.textContaining('current program terms'), findsOneWidget);
    expect(find.textContaining('GH₵150'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Ama'),
      250,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Verified'), findsOneWidget);
  });
  testWidgets('unconnected code cannot be copied or shared', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RiderReferrals()));
    expect(find.text('Not available'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Copy Code'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Share'))
          .onPressed,
      isNull,
    );
  });
}
