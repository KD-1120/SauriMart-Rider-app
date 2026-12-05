import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/payout/payout_models.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/app_theme.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';

class FakePayoutGateway implements PayoutGateway {
  FakePayoutGateway({this.current = const PayoutStatus(), this.failSubmit = false});
  PayoutStatus current;
  bool failSubmit;
  final submitted = <PayoutSubmission>[];

  @override
  Future<List<PayoutInstitution>> institutions(PayoutType type) async => type == PayoutType.bank
      ? const [PayoutInstitution(code: 'GCB', name: 'GCB Bank'), PayoutInstitution(code: 'ECO', name: 'Ecobank')]
      : const [PayoutInstitution(code: 'MTN', name: 'MTN MoMo'), PayoutInstitution(code: 'VOD', name: 'Telecel Cash')];

  @override
  Future<PayoutReview> submit(PayoutSubmission submission) async {
    if (failSubmit) throw StateError('offline');
    submitted.add(submission);
    return const PayoutReview(status: PayoutReviewStatus.pending, label: 'MTN MoMo •••• 1652');
  }

  @override
  Future<PayoutStatus> status() async => current;
}

Future<void> showWidget(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
    await tester.pumpAndSettle();
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);
    }
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> pick(WidgetTester tester, String option) async {
  final dropdown = find.byType(RiderDropdown<String>);
  await showWidget(tester, dropdown);
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, Key key, String text) async {
  final field = find.byKey(key);
  await showWidget(tester, field);
  await tester.enterText(field, text);
  await tester.pump();
}

bool saveEnabled(WidgetTester tester) => tester
        .widget<FilledButton>(find.ancestor(of: find.text('Save Payout Details'), matching: find.byWidgetPredicate((w) => w is FilledButton)))
        .onPressed !=
    null;

class _PayoutSession extends RiderSession {
  final posts = <(String, Map<String, dynamic>)>[];
  final gets = <String>[];
  @override
  Future<dynamic> get(String path) async {
    gets.add(path);
    if (path.startsWith('/rider/payout-banks')) {
      return {
        'banks': [
          {'code': 'MTN', 'name': 'MTN MoMo'},
          {'code': 'MTN', 'name': 'duplicate'},
          {'code': '', 'name': 'no code'},
          {'code': 'ATL', 'name': 'AT Money'},
        ],
      };
    }
    return {
      'payout_method_type': 'mobile_money',
      'payout_method_label': 'MTN MoMo •••• 1652',
      'payout_method_verified': true,
      'review': {'id': 'r2', 'status': 'REJECTED', 'label': 'GCB Bank •••• 9999', 'review_reason': 'Name does not match'},
    };
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    posts.add((path, body));
    return {
      'ok': true,
      'review': {'id': 'r3', 'status': 'PENDING', 'label': 'MTN MoMo •••• 1652'},
    };
  }
}

void main() {
  testWidgets('shows the service-provided Nigeria payout threshold', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RiderPayoutMethod(country: 'NG', minimumPesewas: 1100000)));
    await showWidget(tester, find.textContaining('₦11000'));
    expect(find.textContaining('₦11000'), findsOneWidget);
  });

  test('account masking handles raw, masked and short inputs', () {
    expect(displayMaskedPayoutAccount('+233591551652'), '•••• 1652');
    expect(displayMaskedPayoutAccount('•••• 1652'), '•••• 1652');
    expect(displayMaskedPayoutAccount('123'), '••••');
    expect(displayMaskedPayoutAccount(null), 'Not added');
  });

  testWidgets('mobile money is submitted for review without any account lookup', (tester) async {
    final gateway = FakePayoutGateway();
    PayoutMethod? saved;
    await tester.pumpWidget(MaterialApp(
      theme: riderTheme,
      home: RiderPayoutMethod(gateway: gateway, onSaved: (m) => saved = m),
    ));
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    await pick(tester, 'MTN MoMo');
    await type(tester, const Key('payout-number'), '0591551652');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isFalse, reason: 'the holder name is required');
    await type(tester, const Key('payout-name'), '  Ama   Mensah ');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isTrue);
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();

    final s = gateway.submitted.single;
    expect(s.type, PayoutType.mobileMoney);
    expect(s.institution, 'MTN MoMo');
    expect(s.institutionCode, 'MTN');
    expect(s.accountNumber, '+233591551652');
    expect(s.accountName, 'Ama Mensah');
    expect(find.text('Payout details submitted'), findsOneWidget);
    expect(find.textContaining('Payouts start once they are approved'), findsOneWidget);
    expect(find.textContaining('payment service is connected'), findsNothing);
    expect(saved, isNull, reason: 'nothing is active until approved');

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('No payout method set up yet'), findsNothing);
  });

  testWidgets('bank details need a listed bank and an account number', (tester) async {
    final gateway = FakePayoutGateway();
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: RiderPayoutMethod(gateway: gateway)));
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    await type(tester, const Key('payout-number'), '12345');
    await type(tester, const Key('payout-name'), 'Ama Mensah');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isFalse);
    await pick(tester, 'GCB Bank');
    await type(tester, const Key('payout-number'), '1234567890');
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    expect(gateway.submitted.single.institutionCode, 'GCB');
    expect(gateway.submitted.single.accountNumber, '1234567890');
  });

  testWidgets('a failed submission keeps the form and the current method', (tester) async {
    final gateway = FakePayoutGateway(failSubmit: true);
    const original = PayoutMethod(type: PayoutType.bank, institution: 'Existing Bank', maskedAccount: '•••• 4321', holderName: '');
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: RiderPayoutMethod(initialMethod: original, gateway: gateway)));
    await tester.tap(find.text('Change Payout Method'));
    await tester.pumpAndSettle();
    await pick(tester, 'MTN MoMo');
    await type(tester, const Key('payout-number'), '591551652');
    await type(tester, const Key('payout-name'), 'Ama Mensah');
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save your payout details'), findsOneWidget);
    await showWidget(tester, find.byTooltip('Back'));
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Existing Bank'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });

  testWidgets('shows the approved method and a refused change from the service', (tester) async {
    PayoutMethod? saved;
    await tester.pumpWidget(MaterialApp(
      theme: riderTheme,
      home: RiderPayoutMethod(
        gateway: FakePayoutGateway(
          current: const PayoutStatus(
            method: PayoutMethod(type: PayoutType.mobileMoney, institution: 'MTN MoMo', maskedAccount: '•••• 1652', holderName: ''),
            review: PayoutReview(status: PayoutReviewStatus.rejected, label: 'GCB Bank •••• 9999', reason: 'Name does not match'),
          ),
        ),
        onSaved: (m) => saved = m,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('•••• 1652'), findsOneWidget);
    expect(find.text('Not approved'), findsOneWidget);
    expect(find.textContaining('Name does not match'), findsOneWidget);
    expect(saved?.maskedAccount, '•••• 1652');
  });

  testWidgets('signed out, saving is refused and support is offered', (tester) async {
    var contacted = false;
    await tester.pumpWidget(MaterialApp(home: RiderPayoutMethod(onManualReview: () => contacted = true)));
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    await showWidget(tester, find.text('Contact support'));
    await tester.tap(find.text('Contact support'));
    expect(contacted, isTrue);
  });

  test('the server gateway posts the service contract and reads the review', () async {
    final session = _PayoutSession();
    final gateway = ServerPayoutGateway(session);
    final networks = await gateway.institutions(PayoutType.mobileMoney);
    expect(session.gets.single, '/rider/payout-banks?account_type=mobile_money');
    expect(networks.map((n) => n.code), ['ATL', 'MTN']);

    final review = await gateway.submit(const PayoutSubmission(
      type: PayoutType.mobileMoney,
      institution: 'MTN MoMo',
      institutionCode: 'MTN',
      accountNumber: '+233591551652',
      accountName: 'Ama Mensah',
    ));
    expect(session.posts.single.$1, '/rider/payout-methods');
    expect(session.posts.single.$2, {
      'type': 'mobile_money',
      'bank_code': 'MTN',
      'account_name': 'Ama Mensah',
      'provider': 'MTN MoMo',
      'phone': '+233591551652',
    });
    expect(review.status, PayoutReviewStatus.pending);

    await gateway.submit(const PayoutSubmission(
      type: PayoutType.bank,
      institution: 'GCB Bank',
      institutionCode: 'GCB',
      accountNumber: '1234567890',
      accountName: 'Ama Mensah',
    ));
    expect(session.posts.last.$2, {
      'type': 'bank_account',
      'bank_code': 'GCB',
      'account_name': 'Ama Mensah',
      'bank_name': 'GCB Bank',
      'account_number': '1234567890',
    });

    final status = await gateway.status();
    expect(status.method?.institution, 'MTN MoMo');
    expect(status.method?.maskedAccount, '•••• 1652');
    expect(status.review?.status, PayoutReviewStatus.rejected);
    expect(status.review?.reason, 'Name does not match');
  });

  testWidgets('payout form adapts to compact screens with larger text', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: riderTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.25)),
        child: child!,
      ),
      home: RiderPayoutMethod(gateway: FakePayoutGateway()),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await showWidget(tester, find.text('Set Up Payout Method'));
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await showWidget(tester, find.text('Save Payout Details'));
    expect(tester.takeException(), isNull);
    await showWidget(tester, find.text('Bank'));
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('configured status without account details is not shown as empty', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: const RiderPayoutMethod(hasExistingMethod: true)));
    expect(find.text('Payout method configured'), findsOneWidget);
    expect(find.text('No payout method set up yet'), findsNothing);
    expect(find.text('Change Payout Method'), findsOneWidget);
  });
}
