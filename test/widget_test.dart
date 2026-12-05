import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:saurimart_rider/main.dart';
import 'package:saurimart_rider/features/auth/rider_auth_code.dart';

Future<void> waitForLaunch(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 200 && target.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('launch and account entry validate data', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const RiderApp());
    expect(find.bySemanticsLabel('SauriMart Rider'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    await waitForLaunch(tester, find.text('Ride with Us.\nEarn with Us.'));
    expect(find.text('Ride with Us.\nEarn with Us.'), findsOneWidget);
    final bannerKey = await const AssetImage(
      'assets/brand/home-rider-banner.webp',
    ).obtainKey(ImageConfiguration.empty);
    expect(PaintingBinding.instance.imageCache.containsKey(bannerKey), isTrue);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text("Let's get Started"), findsOneWidget);
    final continueButton = find.widgetWithText(FilledButton, 'Continue');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
    Future<void> enter(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await tester.pump();
    }

    await enter('First Name', 'Ama');
    await enter('Last Name', 'Mensah');
    await enter('Email Address', 'ama@example.com');
    await enter('Phone Number', '0241234567');
    await enter('Password', 'sample-password');
    final consent = find.byType(Checkbox);
    await tester.ensureVisible(consent);
    await tester.tap(consent);
    await tester.pump();
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNotNull);
    await tester.ensureVisible(find.byTooltip('Back'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(TextButton, 'Have an account already? Sign In'),
    );
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Sign In');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('verification requires six digits and accepts pasted codes', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RiderVerifyCode()));
    await tester.ensureVisible(find.text('Verify'));
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('Enter all six digits.'), findsOneWidget);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(6));
    await tester.showKeyboard(fields.first);
    tester.testTextInput.enterText('012345');
    await tester.pump();
    expect(
      List.generate(
        6,
        (i) => tester.widget<TextField>(fields.at(i)).controller!.text,
      ).join(),
      '012345',
    );
  });
}
