import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_sign_in.dart';
import 'package:saurimart_rider/features/onboarding/rider_launch.dart';
import 'package:saurimart_rider/shared/app_theme.dart';

void main() {
  testWidgets('primary buttons and brand use bold white styling', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: riderTheme, home: const RiderWelcome()),
    );
    final start = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Get Started'),
    );
    expect(start.style!.foregroundColor!.resolve({}), Colors.white);
    expect(start.style!.textStyle!.resolve({})!.fontWeight, FontWeight.w700);
    expect(start.style!.textStyle!.resolve({})!.fontFamily, 'Boing');
    final brand = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.textSpan?.toPlainText() == 'SauriMart',
      ),
    );
    expect(brand.style!.fontWeight, FontWeight.w700);
    await tester.pumpWidget(
      MaterialApp(theme: riderTheme, home: const RiderSignIn()),
    );
    final signIn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Sign In'),
    );
    expect(signIn.style!.foregroundColor!.resolve({}), Colors.white);
    expect(signIn.style!.textStyle!.resolve({})!.fontWeight, FontWeight.w700);
    expect(
      riderTheme.filledButtonTheme.style!.foregroundColor!.resolve({}),
      Colors.white,
    );
    expect(
      riderTheme.filledButtonTheme.style!.textStyle!.resolve({})!.fontWeight,
      FontWeight.w700,
    );
  });
}
