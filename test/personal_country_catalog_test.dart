import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/profile/rider_personal_information.dart';
import 'package:saurimart_rider/services/rider_country_catalog.dart';
import 'package:saurimart_rider/shared/widgets/rider_country_flag.dart';

void main() {
  testWidgets(
    'shows service countries and does not save an unreviewed change',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var saved = false;
      await tester.pumpWidget(
        MaterialApp(
          home: RiderPersonalInformation(
            information: const PersonalInformation(
              firstName: 'Ama',
              email: 'ama@example.com',
              country: 'GH',
            ),
            loadCountries: () async => const [
              RiderCountry(code: 'GH', name: 'Ghana'),
              RiderCountry(code: 'NG', name: 'Nigeria'),
            ],
            onSave: (_) async {
              saved = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ghana'), findsOneWidget);
      expect(find.byType(RiderCountryFlag), findsOneWidget);
      await tester.tap(find.text('Edit Information'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ghana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nigeria').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pump();
      expect(saved, isFalse);
      expect(find.text('Country change requires review'), findsOneWidget);
    },
  );
}
