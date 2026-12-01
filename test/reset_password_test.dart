import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_reset_password.dart';

void main() {
  testWidgets('reset preview validates passwords and does not claim a reset', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RiderResetPassword()));
    final submit = find.text('Reset Password');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.textContaining('Use at least 8 characters'), findsOneWidget);
    final password = find.widgetWithText(TextFormField, 'New password');
    final confirmation = find.widgetWithText(
      TextFormField,
      'Confirm new password',
    );
    await tester.ensureVisible(password);
    await tester.enterText(password, 'Password1');
    await tester.enterText(confirmation, 'Password1');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Password reset unavailable'), findsOneWidget);
    expect(
      find.text('This is a preview. Your password has not been changed.'),
      findsOneWidget,
    );
  });
}
