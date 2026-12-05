import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/profile/country_change.dart';
import 'package:saurimart_rider/features/profile/rider_personal_information.dart';
import 'package:saurimart_rider/services/rider_country_catalog.dart';

class _Gateway implements CountryChangeGateway {
  _Gateway([this.existing]);
  CountryChangeRequest? existing;
  String? requestedTo, reason;
  bool cancelled = false;

  @override
  Future<CountryChangeRequest?> current() async => existing;

  @override
  Future<CountryChangeRequest> request(String toCountry, String reason) async {
    requestedTo = toCountry;
    this.reason = reason;
    return existing = CountryChangeRequest(id: 'c1', fromCountry: 'GH', toCountry: toCountry, status: 'PENDING');
  }

  @override
  Future<void> cancel() async => cancelled = true;
}

Widget _screen(_Gateway gateway, {Future<void> Function(PersonalInformation)? onSave}) => MaterialApp(
  home: RiderPersonalInformation(
    information: const PersonalInformation(firstName: 'Ama', email: 'ama@example.com', country: 'GH'),
    loadCountries: () async => const [
      RiderCountry(code: 'GH', name: 'Ghana'),
      RiderCountry(code: 'NG', name: 'Nigeria'),
    ],
    onSave: onSave,
    countryChange: gateway,
  ),
);

void main() {
  testWidgets('choosing another country sends a request for review instead of saving it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = _Gateway();
    var saved = false;
    await tester.pumpWidget(_screen(gateway, onSave: (_) async => saved = true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit Information'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ghana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nigeria').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Move to Nigeria?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Relocating to Lagos for work');
    await tester.pump();
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();

    expect(saved, isFalse);
    expect(gateway.requestedTo, 'NG');
    expect(gateway.reason, 'Relocating to Lagos for work');
    expect(find.text('Move to Nigeria waiting for review'), findsOneWidget);
    expect(find.text('Ghana'), findsWidgets);
  });

  testWidgets('a pending request can be withdrawn and a rejection shows the reason', (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = _Gateway(const CountryChangeRequest(id: 'c1', fromCountry: 'GH', toCountry: 'NG', status: 'PENDING'));
    await tester.pumpWidget(_screen(gateway));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Withdraw request'));
    await tester.pumpAndSettle();
    expect(gateway.cancelled, isTrue);
    expect(find.text('Move to Nigeria waiting for review'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_screen(_Gateway(const CountryChangeRequest(
      id: 'c2', fromCountry: 'GH', toCountry: 'NG', status: 'REJECTED', reviewNote: 'Withdraw your balance first.',
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Move to Nigeria not approved'), findsOneWidget);
    expect(find.text('Withdraw your balance first.'), findsOneWidget);
  });
}
