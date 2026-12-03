import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_auth_code.dart';

void main() {
  testWidgets(
    'failed registration email offers a resend without discarding the challenge',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RiderVerifyCode(
            email: 'rider@example.com',
            otpToken: 'registration-challenge',
            registration: true,
            emailSent: false,
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text('We could not send your code. Try sending it again.'),
        findsOneWidget,
      );
      expect(find.text('Resend email code'), findsOneWidget);
    },
  );
}
