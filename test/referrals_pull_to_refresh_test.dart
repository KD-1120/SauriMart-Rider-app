import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/referrals/rider_referrals.dart';

void main() {
  testWidgets('referrals can be refreshed by pulling down', (tester) async {
    var count = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderReferrals(
          onRefresh: () async {
            count++;
          },
        ),
      ),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(count, 1);
  });
}
