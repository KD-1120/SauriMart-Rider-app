import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';

void main() {
  testWidgets('offers support instead of saving unverified details', (
    tester,
  ) async {
    var openedSupport = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderPayoutMethod(onManualReview: () => openedSupport = true),
      ),
    );
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Contact support'));
    await tester.tap(find.text('Contact support'));
    expect(openedSupport, isTrue);
  });
}
