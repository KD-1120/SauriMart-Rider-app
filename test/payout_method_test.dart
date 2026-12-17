import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/payout/payout_models.dart';
import 'package:saurimart_rider/features/payout/rider_payout_method.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/app_theme.dart';

/// The service's Ghana defaults, as `GET /rider/payout-config` sends them.
const ghanaConfig = {
  'country': 'GH',
  'methods': [
    {
      'id': 'mobile_money', 'label': 'Mobile Money', 'icon': 'phone', 'rail': 'mobile_money', 'dial_code': '233',
      'institution': {'source': 'payout_api', 'label': 'Mobile Money provider', 'hint': 'Select a provider'},
      'fields': [
        {'key': 'account_number', 'label': 'Mobile Money number', 'hint': '24 123 4567', 'keyboard': 'phone', 'required': true,
          'min_length': 9, 'max_length': 9, 'pattern': '[1-9][0-9]{8}', 'icon': 'phone'},
        {'key': 'account_name', 'label': 'Account holder name', 'hint': 'Name registered on the account', 'keyboard': 'name',
          'required': true, 'min_length': 2, 'max_length': 100, 'icon': 'person'},
      ],
      'help': 'Use the number and name registered with your provider. Never enter your Mobile Money PIN.',
    },
    {
      'id': 'bank', 'label': 'Bank account', 'icon': 'bank', 'rail': 'bank_account',
      'institution': {'source': 'payout_api', 'label': 'Bank name', 'hint': 'Select a bank'},
      'fields': [
        {'key': 'account_number', 'label': 'Account number', 'hint': 'Enter your account number', 'keyboard': 'number',
          'required': true, 'min_length': 6, 'max_length': 34},
        {'key': 'account_name', 'label': 'Account holder name', 'hint': 'Name registered on the account', 'keyboard': 'name',
          'required': true, 'min_length': 2, 'max_length': 100},
      ],
      'help': 'Use the account number and name registered with your bank.',
    },
  ],
};

List<PayoutMethodConfig> methodsFrom(Map<String, Object> config) =>
    [for (final m in config['methods']! as List) PayoutMethodConfig.fromJson(m)!];

class FakePayoutGateway implements PayoutGateway {
  FakePayoutGateway({this.current = const PayoutStatus(), this.failSubmit = false, List<PayoutMethodConfig>? config})
      : config = config ?? methodsFrom(ghanaConfig);
  PayoutStatus current;
  bool failSubmit;
  final List<PayoutMethodConfig> config;
  final submitted = <(String, PayoutInstitution, Map<String, String>)>[];

  @override
  Future<List<PayoutMethodConfig>> methods() async => config;

  @override
  Future<List<PayoutInstitution>> institutions(PayoutMethodConfig method) async =>
      method.institutions ??
      (method.type == PayoutType.bank
          ? const [PayoutInstitution(code: 'GCB', name: 'GCB Bank'), PayoutInstitution(code: 'ECO', name: 'Ecobank')]
          : const [PayoutInstitution(code: 'MTN', name: 'MTN MoMo'), PayoutInstitution(code: 'VOD', name: 'Telecel Cash')]);

  @override
  Future<PayoutReview> submit(PayoutMethodConfig method, PayoutInstitution institution, Map<String, String> values) async {
    if (failSubmit) throw StateError('offline');
    submitted.add((method.id, institution, values));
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

/// Opens the dropdown with [key] and chooses [option].
Future<void> pick(WidgetTester tester, String key, String option) async {
  final dropdown = find.byKey(Key(key));
  await showWidget(tester, dropdown);
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, String fieldKey, String text) async {
  final field = find.byKey(Key('payout-field-$fieldKey'));
  await showWidget(tester, field);
  await tester.enterText(field, text);
  await tester.pump();
}

bool saveEnabled(WidgetTester tester) => tester
        .widget<FilledButton>(find.ancestor(of: find.text('Save Payout Details'), matching: find.byWidgetPredicate((w) => w is FilledButton)))
        .onPressed !=
    null;

/// The icon shown inside a detail field, if any.
IconData? fieldIcon(WidgetTester tester, String fieldKey) {
  final decoration = tester.widget<TextField>(find.byKey(Key('payout-field-$fieldKey'))).decoration;
  final icon = decoration?.prefixIcon;
  return icon is Icon ? icon.icon : null;
}

class _PayoutSession extends RiderSession {
  final posts = <(String, Map<String, dynamic>)>[];
  final gets = <String>[];
  @override
  Future<dynamic> get(String path) async {
    gets.add(path);
    if (path == '/rider/payout-config') return ghanaConfig;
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

  test('field rules match the service: phone numbers without dial code or leading 0', () {
    final momo = methodsFrom(ghanaConfig).first;
    final number = momo.fields.first;
    for (final input in ['0591551652', '591551652', '233591551652', '+233 59 155 1652']) {
      expect(number.accepts(input, dialCode: '233'), isTrue, reason: input);
      expect(number.measured(input, dialCode: '233'), '591551652');
    }
    expect(number.accepts('05915', dialCode: '233'), isFalse);
    expect(number.accepts('', dialCode: '233'), isFalse);
    expect(momo.fields.last.measured('  Ama   Mensah '), 'Ama Mensah');
  });

  testWidgets('the payout method is a dropdown from the service configuration', (tester) async {
    final gateway = FakePayoutGateway();
    PayoutMethod? saved;
    await tester.pumpWidget(MaterialApp(
      theme: riderTheme,
      home: RiderPayoutMethod(gateway: gateway, onSaved: (m) => saved = m),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Set up Mobile Money or Bank account to receive your earnings.'), findsOneWidget);
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('payout-method')), findsOneWidget);
    expect(find.text('Mobile Money details'), findsOneWidget, reason: 'the first configured method is preselected');
    await showWidget(tester, find.text('Use the number and name registered with your provider. Never enter your Mobile Money PIN.'));
    await pick(tester, 'payout-institution', 'MTN MoMo');
    await type(tester, 'account_number', '0591551652');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isFalse, reason: 'the holder name is required');
    await type(tester, 'account_name', '  Ama   Mensah ');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isTrue);
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();

    final (method, institution, values) = gateway.submitted.single;
    expect(method, 'mobile_money');
    expect(institution.code, 'MTN');
    expect(values, {'account_number': '0591551652', 'account_name': 'Ama   Mensah'});
    expect(find.text('Payout details submitted'), findsOneWidget);
    expect(find.text('Ama Mensah'), findsOneWidget);
    expect(find.textContaining('Payouts start once they are approved'), findsOneWidget);
    expect(saved, isNull, reason: 'nothing is active until approved');

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('No payout method set up yet'), findsNothing);
  });

  testWidgets('bank details need a listed bank, show no field icons, and follow the configured length', (tester) async {
    final gateway = FakePayoutGateway();
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: RiderPayoutMethod(gateway: gateway)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    expect(fieldIcon(tester, 'account_number'), Icons.phone_outlined, reason: 'Mobile Money keeps its configured icon');

    await pick(tester, 'payout-method', 'Bank account');
    expect(find.text('Bank account details'), findsOneWidget);
    expect(fieldIcon(tester, 'account_number'), isNull);
    expect(fieldIcon(tester, 'account_name'), isNull);

    await type(tester, 'account_number', '12345');
    await type(tester, 'account_name', 'Ama Mensah');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isFalse, reason: 'no bank yet, and 5 digits is below the minimum of 6');
    await pick(tester, 'payout-institution', 'GCB Bank');
    await showWidget(tester, find.text('Save Payout Details'));
    expect(saveEnabled(tester), isFalse);
    await type(tester, 'account_number', '1234567890');
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    final (method, institution, values) = gateway.submitted.single;
    expect(method, 'bank');
    expect(institution.code, 'GCB');
    expect(values['account_number'], '1234567890');
  });

  testWidgets('a new configured method renders with its own list and extra details', (tester) async {
    final gateway = FakePayoutGateway(config: [
      PayoutMethodConfig.fromJson({
        'id': 'wallet_two', 'label': 'Wallet Two', 'icon': 'wallet', 'rail': 'mobile_money', 'dial_code': '234',
        'institution': {
          'source': 'static', 'label': 'Wallet', 'hint': 'Select a wallet',
          'options': [{'code': 'W2', 'name': 'Wallet Two'}],
        },
        'fields': [
          {'key': 'account_number', 'label': 'Wallet number', 'keyboard': 'phone', 'required': true, 'min_length': 10, 'max_length': 10},
          {'key': 'account_name', 'label': 'Name on wallet', 'keyboard': 'name', 'required': true, 'min_length': 2},
          {'key': 'wallet_tag', 'label': 'Wallet tag', 'keyboard': 'text', 'required': false},
        ],
      })!,
    ]);
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: RiderPayoutMethod(gateway: gateway)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Up Payout Method'));
    await tester.pumpAndSettle();
    expect(find.text('Wallet Two details'), findsOneWidget);
    await showWidget(tester, find.text('Wallet tag (optional)'));
    await pick(tester, 'payout-institution', 'Wallet Two');
    await type(tester, 'account_number', '08031234567');
    await type(tester, 'account_name', 'Tunde Bello');
    await type(tester, 'wallet_tag', 'tunde');
    await showWidget(tester, find.text('Save Payout Details'));
    await tester.tap(find.text('Save Payout Details'));
    await tester.pumpAndSettle();
    expect(gateway.submitted.single.$3, {'account_number': '08031234567', 'account_name': 'Tunde Bello', 'wallet_tag': 'tunde'});
  });

  testWidgets('a failed submission keeps the form and the current method', (tester) async {
    final gateway = FakePayoutGateway(failSubmit: true);
    const original = PayoutMethod(type: PayoutType.bank, institution: 'Existing Bank', maskedAccount: '•••• 4321', holderName: '');
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: RiderPayoutMethod(initialMethod: original, gateway: gateway)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change Payout Method'));
    await tester.pumpAndSettle();
    await pick(tester, 'payout-institution', 'MTN MoMo');
    await type(tester, 'account_number', '591551652');
    await type(tester, 'account_name', 'Ama Mensah');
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
    expect(find.text('Sign in to set up your payout method.'), findsOneWidget);
    await showWidget(tester, find.text('Contact support'));
    await tester.tap(find.text('Contact support'));
    expect(contacted, isTrue);
  });

  test('the server gateway reads the configuration and posts the configured contract', () async {
    final session = _PayoutSession();
    final gateway = ServerPayoutGateway(session);
    final methods = await gateway.methods();
    expect(methods.map((m) => m.id), ['mobile_money', 'bank']);
    expect(methods.first.dialCode, '233');

    final networks = await gateway.institutions(methods.first);
    expect(session.gets.last, '/rider/payout-banks?method=mobile_money');
    expect(networks.map((n) => n.code), ['ATL', 'MTN']);

    final review = await gateway.submit(
      methods.first,
      const PayoutInstitution(code: 'MTN', name: 'MTN MoMo'),
      {'account_number': '0591551652', 'account_name': 'Ama Mensah'},
    );
    expect(session.posts.single.$1, '/rider/payout-methods');
    expect(session.posts.single.$2, {
      'method': 'mobile_money',
      'institution_code': 'MTN',
      'institution_name': 'MTN MoMo',
      'fields': {'account_number': '0591551652', 'account_name': 'Ama Mensah'},
    });
    expect(review.status, PayoutReviewStatus.pending);

    final status = await gateway.status();
    expect(status.method?.institution, 'MTN MoMo');
    expect(status.method?.maskedAccount, '•••• 1652');
    expect(status.review?.status, PayoutReviewStatus.rejected);
    expect(status.review?.reason, 'Name does not match');
  });

  test('a fixed institution list comes from the configuration without a request', () async {
    final session = _PayoutSession();
    final method = PayoutMethodConfig.fromJson({
      'id': 'w', 'label': 'W', 'rail': 'mobile_money',
      'institution': {'source': 'static', 'label': 'Wallet', 'hint': 'Pick', 'options': [{'code': 'B', 'name': 'Beta'}, {'code': 'A', 'name': 'Alpha'}]},
      'fields': [
        {'key': 'account_number', 'label': 'N', 'keyboard': 'phone'},
        {'key': 'account_name', 'label': 'Name', 'keyboard': 'name'},
      ],
    })!;
    expect((await ServerPayoutGateway(session).institutions(method)).map((i) => i.name), ['Alpha', 'Beta']);
    expect(session.gets, isEmpty);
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
    await pick(tester, 'payout-method', 'Bank account');
    expect(tester.takeException(), isNull);
  });

  testWidgets('configured status without account details is not shown as empty', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: riderTheme, home: const RiderPayoutMethod(hasExistingMethod: true)));
    expect(find.text('Payout method configured'), findsOneWidget);
    expect(find.text('No payout method set up yet'), findsNothing);
    expect(find.text('Change Payout Method'), findsOneWidget);
  });
}
