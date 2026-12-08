import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/safety/rider_safety.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements SafetyGateway {
  final sos = <(SafetyFix, SosKind?, String?)>[];
  int safe = 0;
  @override
  Future<String?> safetyLine() async => '+233302000000';
  @override
  Future<void> sendSos(SafetyFix fix, {SosKind? kind, String? deliveryId}) async => sos.add((fix, kind, deliveryId));
  @override
  Future<void> markSafe() async => safe++;
}

const SafetyFix _fix = (latitude: 5.6037, longitude: -0.187, accuracy: 8.0);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the trip-share text has the rider location and order, and the SMS body is percent-encoded', () {
    final text = tripShareMessage(_fix, orderRef: 'ON-7', at: DateTime(2026, 12, 5, 9, 4));
    expect(text, contains('order ON-7'));
    expect(text, contains('09:04'));
    expect(text, contains('https://maps.google.com/?q=5.603700,-0.187000'));
    final uri = smsDraft('+233 24-123-4567', 'a b');
    expect(uri.toString(), 'sms:+233241234567?body=a%20b');
  });

  testWidgets('holding SOS sends the kind, delivery and fix, then the rider can say they are safe', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final gateway = _Gateway();
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(home: RiderSafetyScreen(
      gateway: gateway,
      deliveryId: 'd-1',
      orderRef: 'ON-7',
      locate: () async => _fix,
      launcher: (uri) async { opened.add(uri); return true; },
    )));
    await tester.pumpAndSettle();
    // The safety line sits below the SOS card on a small screen.
    await tester.scrollUntilVisible(find.text('+233302000000'), 200);
    expect(find.text('+233302000000'), findsOneWidget);
    await tester.ensureVisible(find.text('Threat or robbery'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Threat or robbery'));
    await tester.pump();
    await tester.tap(find.text('SOS'));
    await tester.pumpAndSettle();
    expect(gateway.sos, isEmpty, reason: 'a tap alone must not send');
    await tester.longPress(find.text('SOS'));
    await tester.pumpAndSettle();
    expect(gateway.sos.single.$2, SosKind.threat);
    expect(gateway.sos.single.$3, 'd-1');
    expect(find.text('SauriMart safety team alerted'), findsOneWidget);
    await tester.tap(find.text("I'm safe"));
    await tester.pumpAndSettle();
    expect(gateway.safe, 1);

    await tester.ensureVisible(find.text('Call emergency services'));
    await tester.tap(find.text('Call emergency services'));
    await tester.pumpAndSettle();
    expect(opened.last, Uri(scheme: 'tel', path: '112'));
  });

  testWidgets('sharing a trip asks for a trusted contact once, then drafts a text', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final opened = <Uri>[];
    await tester.pumpWidget(MaterialApp(home: RiderSafetyScreen(
      gateway: _Gateway(),
      locate: () async => _fix,
      launcher: (uri) async { opened.add(uri); return true; },
    )));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Share my trip'), 200);
    await tester.tap(find.text('Share my trip'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Esi');
    await tester.enterText(find.widgetWithText(TextField, 'Phone number'), '0241234567');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(opened.single.scheme, 'sms');
    expect(opened.single.path, '0241234567');
    expect((await TrustedContact.load())?.name, 'Esi');
    expect(find.text('Text your location to Esi'), findsOneWidget);
  });
}
