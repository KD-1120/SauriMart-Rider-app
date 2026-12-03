import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/settings/rider_security.dart';

void main() {
  testWidgets('changes a valid password and signs out after confirmation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(500, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? current, replacement;
    var signedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderSecurity(
          changePassword: (a, b) async {
            current = a;
            replacement = b;
          },
          onPasswordChanged: () async {
            signedOut = true;
          },
        ),
      ),
    );
    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'old password');
    await tester.enterText(find.byType(TextField).at(1), 'newpassword');
    await tester.enterText(find.byType(TextField).at(2), 'different');
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Update Password'),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField).at(2), 'newpassword');
    await tester.pump();
    await tester.ensureVisible(find.text('Update Password'));
    await tester.tap(find.text('Update Password'));
    await tester.pumpAndSettle();
    expect(current, 'old password');
    expect(replacement, 'newpassword');
    expect(find.text('Password changed'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });
}
