import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/main.dart';

void main() {
  testWidgets('Launch opens welcome and its account entry points', (
    tester,
  ) async {
    await tester.pumpWidget(const RiderApp());
    expect(find.bySemanticsLabel('SauriMart Rider'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Ride with Us.\nEarn with Us.'), findsOneWidget);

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
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(4)).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(4)).obscureText,
      isFalse,
    );

    await tester.tap(find.text('City'));
    await tester.pumpAndSettle();
    expect(find.text('Select City'), findsOneWidget);
    expect(find.text('Accra'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('City'), findsOneWidget);

    await tester.tap(find.text('City'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search city'),
      'xyz',
    );
    await tester.pump();
    expect(find.text('No cities found.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search city'),
      'ACC',
    );
    await tester.pump();
    await tester.tap(find.text('Accra'));
    await tester.pumpAndSettle();
    expect(find.text('Select City'), findsNothing);
    expect(find.text('Accra'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);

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
    expect(find.text('Welcome back'), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, 'Sign In');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    await enter('Email address', 'ama@example.com');
    await enter('Password', 'sample-password');
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);

    final forgot = find.widgetWithText(TextButton, 'Forgot password?');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.text('Forgot Password'), findsOneWidget);
    await enter('Email Address', 'ama@example.com');
    await tester.tap(find.text('Send Code'));
    await tester.pumpAndSettle();
    expect(find.text('Verify Code'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Verify Code'), findsOneWidget);
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('Enter all six digits.'), findsOneWidget);
    await enter('6-digit code', '012345');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('Nearby requests'), findsOneWidget);
    final bidAction = find.text('Place bid').first;
    await tester.ensureVisible(bidAction);
    await tester.tap(bidAction);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save preview bid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bids'));
    await tester.pumpAndSettle();
    expect(find.text('Osu to Labone'), findsOneWidget);
  });
}
