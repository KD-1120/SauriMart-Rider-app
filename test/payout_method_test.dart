import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/payout/payout_models.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/shared/app_theme.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';

class FakePayoutGateway implements PayoutConfirmationGateway {
  PayoutDraft? draft;
  PayoutAccountMatch? confirmed;
  int lookupCount = 0, otpCount = 0, verifyCount = 0;
  bool mismatch = false;
  bool mismatchResult = false;
  @override
  Future<PayoutMethod> confirmAccount(PayoutAccountMatch account) async {
    confirmed = account;
    return PayoutMethod(
      type: draft!.type,
      institution: draft!.institution,
      maskedAccount: draft!.accountNumber,
      holderName: mismatchResult ? 'Different Holder' : 'Ama Mensah',
    );
  }

  @override
  Future<PayoutAccountMatch> lookupAccount(PayoutDraft input) async {
    draft = input;
    lookupCount++;
    return PayoutAccountMatch(
      holderName: 'Ama Mensah',
      maskedAccount: mismatch ? '•••• 9999' : input.accountNumber,
      token: 'lookup-token',
    );
  }

  @override
  Future<PayoutChallenge> requestOtp(PayoutAccountMatch account) async {
    otpCount++;
    confirmed = account;
    return const PayoutChallenge(token: 'challenge-token', codeLength: 6);
  }

  @override
  Future<PayoutMethod> verifyOtp(PayoutChallenge challenge, String code) async {
    verifyCount++;
    if (code != '123456') throw StateError('invalid code');
    return PayoutMethod(
      type: draft!.type,
      institution: draft!.institution,
      maskedAccount: draft!.accountNumber,
      holderName: mismatchResult ? 'Different Holder' : 'Ama Mensah',
    );
  }
}

Future<void> showWidget(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
    await tester.pumpAndSettle();
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the service-provided Nigeria payout threshold', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RiderPayoutMethod(country: 'NG', minimumPesewas: 1100000)));
    await showWidget(tester, find.textContaining('₦11000'));
    expect(find.textContaining('₦11000'), findsOneWidget);
  });
  testWidgets(
    'unavailable verification offers a support route without saving a payout method',
    (tester) async {
      var contacted = false;
      await tester.pumpWidget(
        MaterialApp(
          home: RiderPayoutMethod(onManualReview: () => contacted = true),
        ),
      );
      await tester.tap(find.text('Set Up Payout Method'));
      await tester.pumpAndSettle();
      await showWidget(tester, find.text('Contact support'));
      await tester.tap(find.text('Contact support'));
      expect(contacted, isTrue);
    },
  );
  test('account masking handles raw, masked and short inputs', () {
    expect(displayMaskedPayoutAccount('+233591551652'), '•••• 1652');
    expect(displayMaskedPayoutAccount('•••• 1652'), '•••• 1652');
    expect(displayMaskedPayoutAccount('123'), '••••');
    expect(displayMaskedPayoutAccount(null), 'Not added');
  });
  testWidgets('mobile money requires valid details and account confirmation', (
    tester,
  ) async {
    final gateway = FakePayoutGateway();
    PayoutMethod? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: RiderPayoutMethod(
          gateway: gateway,
          onSaved: (method) => saved = method,
        ),
      ),
    );
    expect(find.text('No payout method set up yet'), findsOneWidget);
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save Payout Details');
    await showWidget(tester, save);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    final dropdown = find.byType(RiderDropdown<String>);
    await showWidget(tester, dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MTN MoMo').last);
    await tester.pumpAndSettle();
    final phone = find.byKey(const Key('payout-number'));
    await showWidget(tester, phone);
    await tester.enterText(phone, '0591551652');
    await tester.pump();
    await showWidget(tester, save);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(gateway.draft!.accountNumber, '+233591551652');
    expect(find.text('Ama Mensah'), findsOneWidget);
    expect(find.text('•••• 1652'), findsOneWidget);
    expect(find.textContaining('591551652'), findsNothing);
    expect(saved, isNull);
    await tester.tap(find.text('Confirm payout method'));
    await tester.pumpAndSettle();
    expect(gateway.otpCount, 0);
    expect(gateway.confirmed!.maskedAccount, '•••• 1652');
    expect(find.text('Payout method configured'), findsOneWidget);
    expect(saved!.maskedAccount, '•••• 1652');
    await tester.tap(find.text('View Payout Method'));
    await tester.pumpAndSettle();
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('•••• 1652'), findsOneWidget);
    expect(find.text('Change Payout Method'), findsOneWidget);
  });
  testWidgets('bank account requires bank name and account number', (
    tester,
  ) async {
    final gateway = FakePayoutGateway();
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: RiderPayoutMethod(gateway: gateway),
      ),
    );
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    final bank = find.byKey(const Key('payout-bank'));
    await showWidget(tester, bank);
    await tester.enterText(bank, 'Example Bank');
    final account = find.byKey(const Key('payout-number'));
    await tester.enterText(account, '1234567890');
    await tester.pump();
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    expect(gateway.draft!.type, PayoutType.bank);
    expect(gateway.draft!.institution, 'Example Bank');
    expect(find.text('•••• 7890'), findsOneWidget);
    expect(find.text('1234567890'), findsNothing);
    await tester.tap(find.text('Confirm payout method'));
    await tester.pumpAndSettle();
    expect(find.text('Payout method configured'), findsOneWidget);
    await tester.tap(find.text('View Payout Method'));
    await tester.pumpAndSettle();
    expect(find.text('Bank Account'), findsOneWidget);
    expect(find.text('•••• 7890'), findsOneWidget);
  });
  testWidgets('without a gateway, no account is confirmed or saved', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: riderTheme, home: const RiderPayoutMethod()),
    );
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(RiderDropdown<String>);
    await showWidget(tester, dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telecel Cash').last);
    await tester.pumpAndSettle();
    final phone = find.byKey(const Key('payout-number'));
    await showWidget(tester, phone);
    await tester.enterText(phone, '591551652');
    await tester.pump();
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('payment service is connected'), findsOneWidget);
    expect(find.text('Payout method configured'), findsNothing);
  });
  testWidgets('account mismatch never advances to confirmation', (
    tester,
  ) async {
    final gateway = FakePayoutGateway()..mismatch = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: RiderPayoutMethod(gateway: gateway),
      ),
    );
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(RiderDropdown<String>);
    await showWidget(tester, dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('AT Money').last);
    await tester.pumpAndSettle();
    final phone = find.byKey(const Key('payout-number'));
    await showWidget(tester, phone);
    await tester.enterText(phone, '591551652');
    await tester.pump();
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('could not confirm this account'),
      findsOneWidget,
    );
    expect(find.text('Confirm payout method'), findsNothing);
    expect(gateway.otpCount, 0);
  });
  testWidgets('verified method is shared by Earnings and Profile', (
    tester,
  ) async {
    final gateway = FakePayoutGateway();
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: RiderHome(payoutGateway: gateway),
      ),
    );
    await tester.tap(find.text('Earnings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set up payout method'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(RiderDropdown<String>);
    await showWidget(tester, dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MTN MoMo').last);
    await tester.pumpAndSettle();
    final phone = find.byKey(const Key('payout-number'));
    await showWidget(tester, phone);
    await tester.enterText(phone, '591551652');
    await tester.pump();
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm payout method'));
    await tester.pumpAndSettle();
    expect(find.text('Payout method configured'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Automatic payout'), findsOneWidget);
    expect(find.text('Withdraw'), findsNothing);
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    final payout = find.text('Payout Method');
    await tester.scrollUntilVisible(
      payout,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('•••• 1652'), findsOneWidget);
    expect(find.textContaining('591551652'), findsNothing);
    await tester.drag(find.byType(ListView).first, const Offset(0, -280));
    await tester.pumpAndSettle();
    await tester.tap(payout);
    await tester.pumpAndSettle();
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('•••• 1652'), findsOneWidget);
  });
  testWidgets('payout form adapts to compact screens with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.25)),
          child: child!,
        ),
        home: const RiderPayoutMethod(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await showWidget(tester, find.text('Set Up Payout Method'));
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Save Payout Details'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    final bank = find.text('Bank');
    await showWidget(tester, bank);
    await tester.tap(bank);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'a changed holder after confirmation does not replace the existing method',
    (tester) async {
      final gateway = FakePayoutGateway()..mismatchResult = true;
      PayoutMethod? saved;
      const original = PayoutMethod(
        type: PayoutType.bank,
        institution: 'Existing Bank',
        maskedAccount: '•••• 4321',
        holderName: 'Old Holder',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: riderTheme,
          home: RiderPayoutMethod(
            initialMethod: original,
            gateway: gateway,
            onSaved: (method) => saved = method,
          ),
        ),
      );
      await tester.tap(find.text('Change Payout Method'));
      await tester.pumpAndSettle();
      final dropdown = find.byType(RiderDropdown<String>);
      await showWidget(tester, dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('MTN MoMo').last);
      await tester.pumpAndSettle();
      final phone = find.byKey(const Key('payout-number'));
      await showWidget(tester, phone);
      await tester.enterText(phone, '591551652');
      await tester.pump();
      await showWidget(tester, find.text('Save Payout Details'));
      await tester.tap(find.text('Save Payout Details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm payout method'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(
        find.textContaining('could not confirm the saved account'),
        findsOneWidget,
      );
      expect(find.text('Payout method configured'), findsNothing);
      for (var i = 0; i < 2; i++) {
        await showWidget(tester, find.byTooltip('Back'));
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Existing Bank'), findsOneWidget);
      expect(find.text('•••• 4321'), findsOneWidget);
    },
  );
  testWidgets(
    'configured status without account details is not shown as empty',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: riderTheme,
          home: const RiderPayoutMethod(hasExistingMethod: true),
        ),
      );
      expect(find.text('Payout method configured'), findsOneWidget);
      expect(find.text('No payout method set up yet'), findsNothing);
      expect(find.text('Change Payout Method'), findsOneWidget);
    },
  );
}
