import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/safety/rider_safety.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements SafetyGateway {
  _Gateway([this.numbers = const [], this.offline = false]);
  final List<EmergencyContact> numbers;
  final bool offline;
  final sos = <(SafetyFix, SosKind?, String?)>[];
  int safe = 0;
  @override
  Future<List<EmergencyContact>> emergencyNumbers() async {
    if (offline) throw Exception('offline');
    return numbers;
  }
  @override
  Future<void> sendSos(SafetyFix fix, {SosKind? kind, String? deliveryId}) async {
    if (offline) throw Exception('offline');
    sos.add((fix, kind, deliveryId));
  }
  @override
  Future<void> markSafe() async => safe++;
}

const SafetyFix _fix = (latitude: 5.6037, longitude: -0.187, accuracy: 8.0);

const _ghana = <EmergencyContact>[
  (service: EmergencyService.police, number: '191'),
  (service: EmergencyService.ambulance, number: '193'),
  (service: EmergencyService.fire, number: '192'),
];

Future<void> _open(WidgetTester tester, _Gateway gateway, List<Uri> opened, {SafetyFix? fix = _fix}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: RiderSafetyScreen(
    gateway: gateway,
    deliveryId: 'd-1',
    orderRef: 'ON-7',
    locate: () async => fix,
    launcher: (uri) async {
      opened.add(uri);
      return true;
    },
  )));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
        'safety.contact.name': 'Esi',
        'safety.contact.phone': '0241234567',
      }));

  test('reads the service list, skipping malformed entries', () {
    expect(
      parseEmergencyContacts([
        {'service': 'POLICE', 'number': '191'},
        {'service': 'fire', 'number': ' 192 '},
        {'service': 'COAST_GUARD', 'number': '1'},
        {'service': 'AMBULANCE', 'number': 'n/a'},
        'junk',
      ]),
      [(service: EmergencyService.police, number: '191'), (service: EmergencyService.fire, number: '192')],
    );
    expect(parseEmergencyContacts(null), isEmpty);
  });

  testWidgets('holding SOS sends the delivery and fix to dispatch, then the rider can say they are safe', (tester) async {
    final gateway = _Gateway(_ghana);
    await _open(tester, gateway, []);
    expect(find.text('Emergency SOS'), findsOneWidget);
    final sosTitleRow = find.ancestor(of: find.text('Emergency SOS'), matching: find.byType(Row)).first;
    expect(find.descendant(of: sosTitleRow, matching: find.byIcon(Icons.chevron_right_rounded)), findsNothing,
        reason: 'the SOS card has no forward arrow');

    expect(find.text('Send your location to dispatch.'), findsOneWidget);
    expect(find.text('Threat or robbery'), findsNothing);
    await tester.ensureVisible(find.text('Hold to Send SOS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hold to Send SOS'));
    await tester.pumpAndSettle();
    expect(gateway.sos, isEmpty, reason: 'a tap alone must not send');
    await tester.longPress(find.text('Hold to Send SOS'));
    await tester.pumpAndSettle();
    expect(gateway.sos.single.$1, _fix);
    expect(gateway.sos.single.$2, isNull);
    expect(gateway.sos.single.$3, 'd-1');
    expect(find.text('SOS sent to dispatch'), findsOneWidget);
    await tester.tap(find.text("I'm safe"));
    await tester.pumpAndSettle();
    expect(gateway.safe, 1);
  });

  testWidgets('call emergency services offers the country numbers in a sheet', (tester) async {
    final opened = <Uri>[];
    await _open(tester, _Gateway(_ghana), opened);
    expect(find.text('Share my trip'), findsNothing);
    expect(find.textContaining('trusted contact'), findsNothing);
    expect(find.textContaining('safety line'), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('safety.contact.phone'), isNull,
        reason: 'the retired trusted contact is removed from the phone');

    await tester.scrollUntilVisible(find.text('Call emergency services'), 200);
    expect(find.text('Police 191 · Ambulance 193 · Fire service 192'), findsOneWidget);
    await tester.tap(find.text('Call emergency services'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty, reason: 'the sheet opens first');
    expect(find.text('Police'), findsOneWidget);
    expect(find.text('Ambulance'), findsOneWidget);
    expect(find.text('Fire service'), findsOneWidget);
    await tester.tap(find.text('Ambulance'));
    await tester.pumpAndSettle();
    expect(opened.single, Uri(scheme: 'tel', path: '193'));
  });

  testWidgets('without configured numbers the sheet offers 112', (tester) async {
    final opened = <Uri>[];
    await _open(tester, _Gateway(), opened);
    await tester.scrollUntilVisible(find.text('Call emergency services'), 200);
    await tester.tap(find.text('Call emergency services'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('112'));
    await tester.pumpAndSettle();
    expect(opened.single, Uri(scheme: 'tel', path: '112'));
  });

  testWidgets('offline, the numbers saved on an earlier visit are still offered', (tester) async {
    await _open(tester, _Gateway(_ghana), []);
    expect((await SharedPreferences.getInstance()).getString('safety.emergencyNumbers'), contains('193'));

    final opened = <Uri>[];
    await _open(tester, _Gateway(const [], true), opened);
    await tester.scrollUntilVisible(find.text('Call emergency services'), 200);
    expect(find.text('Police 191 · Ambulance 193 · Fire service 192'), findsOneWidget);
  });

  Future<void> holdSos(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Hold to Send SOS'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Hold to Send SOS'));
    await tester.pumpAndSettle();
  }

  testWidgets('when SOS cannot reach SauriMart the emergency numbers open by themselves', (tester) async {
    SharedPreferences.setMockInitialValues({
      'safety.emergencyNumbers': '[{"service":"POLICE","number":"191"},{"service":"AMBULANCE","number":"193"}]',
    });
    final opened = <Uri>[];
    await _open(tester, _Gateway(const [], true), opened);
    await holdSos(tester);
    expect(find.text('Choose who to call. Your phone dials straight away.'), findsOneWidget);
    await tester.tap(find.text('Police'));
    await tester.pumpAndSettle();
    expect(opened.single, Uri(scheme: 'tel', path: '191'));
  });

  testWidgets('without a location fix SOS offers the emergency numbers', (tester) async {
    final gateway = _Gateway(_ghana);
    await _open(tester, gateway, [], fix: null);
    await holdSos(tester);
    expect(gateway.sos, isEmpty);
    expect(find.text('Choose who to call. Your phone dials straight away.'), findsOneWidget);
    expect(find.text('Fire service'), findsOneWidget);
  });
}
