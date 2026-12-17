import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_registration.dart';
import 'package:saurimart_rider/features/onboarding/rider_onboarding.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/features/payout/payout_models.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/shared/rider_money.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';
import 'package:saurimart_rider/shared/widgets/rider_country_flag.dart';
import 'package:saurimart_rider/services/rider_services.dart';

import 'payout_method_test.dart' show FakePayoutGateway;

void main() {
  test('onboarding progress can be restored and cleared', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await RiderSession.instance.saveOnboardingProgress('NG', 4);
    final progress = await RiderSession.instance.readOnboardingProgress();
    expect(progress?.country, 'NG');
    expect(progress?.page, 4);
    await RiderSession.instance.clearOnboardingProgress();
    expect(await RiderSession.instance.readOnboardingProgress(), isNull);
  });
  testWidgets('registration allows choosing Nigeria', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RiderRegistration()));
    expect(
      tester.widget<RiderCountryFlag>(find.byType(RiderCountryFlag)).country,
      'GH',
    );
    await tester.ensureVisible(find.byType(RiderDropdown<String>));
    await tester.tap(find.byType(RiderDropdown<String>));
    await tester.pumpAndSettle();
    expect(find.byType(RiderCountryFlag), findsNWidgets(3));
    await tester.tap(find.text('Nigeria (+234)'));
    await tester.pumpAndSettle();
    expect(find.text('+234'), findsOneWidget);
    expect(
      tester.widget<RiderCountryFlag>(find.byType(RiderCountryFlag)).country,
      'NG',
    );
  });

  testWidgets(
    'registration explains an invalid phone and enables continue when corrected',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: RiderRegistration()));
      Future<void> fill(String hint, String value) async {
        await tester.enterText(find.widgetWithText(TextFormField, hint), value);
        await tester.pump();
      }

      await fill('First Name', 'Jena');
      await fill('Last Name', 'Ortega');
      await fill('Email Address', 'jena@example.com');
      await fill('Phone Number', '5911551652');
      await fill('Password', 'Password1');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(find.textContaining('9 digits after +233'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNull,
      );
      await fill('Phone Number', '591551652');
      expect(find.textContaining('9 digits after +233'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('new rider can skip tour and each setup step', (tester) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderOnboarding(country: 'NG', onFinished: () => finished = true),
      ),
    );
    expect(find.text('Account created successfully!'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your identity'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Add your vehicle'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nigerian bank account'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('You’re ready to explore'), findsOneWidget);
    await tester.tap(find.text('Go to Home'));
    expect(finished, isTrue);
  });

  testWidgets('the payout form offers only what the country is configured with', (tester) async {
    // Nigeria's service configuration: bank accounts only.
    final nigeria = FakePayoutGateway(config: [
      PayoutMethodConfig.fromJson({
        'id': 'bank', 'label': 'Bank account', 'icon': 'bank', 'rail': 'bank_account',
        'institution': {'source': 'payout_api', 'label': 'Bank name', 'hint': 'Select a bank'},
        'fields': [
          {'key': 'account_number', 'label': 'Account number', 'keyboard': 'number', 'required': true, 'min_length': 10, 'max_length': 10},
          {'key': 'account_name', 'label': 'Account holder name', 'keyboard': 'name', 'required': true},
        ],
      })!,
    ]);
    await tester.pumpWidget(
      MaterialApp(home: RiderPayoutMethod(country: 'NG', gateway: nigeria)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    expect(find.text('Bank account details'), findsOneWidget);
    expect(find.text('Mobile Money provider'), findsNothing);
    expect(find.text('Mobile Money'), findsNothing);
  });

  testWidgets('unverified riders are prompted and cannot go online', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RiderHome()));
    expect(find.text('Complete your profile'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.byType(SwitchListTile)),
      alignment: 0.4,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Complete verification'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });

  test('currencies are localized without converting values', () {
    expect(riderCurrencySymbol('NGN'), '₦');
    expect(riderCurrencySymbol('GHS'), 'GH₵');
  });
}
