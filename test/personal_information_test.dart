import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/profile/rider_personal_information.dart';

void main() {
  const info = PersonalInformation(
    firstName: 'KD',
    email: 'kd@example.com',
    phone: '+233 591 551 652',
    country: 'Ghana',
  );
  testWidgets('displays details and saves validated edits through callback', (
    tester,
  ) async {
    PersonalInformation? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderPersonalInformation(
          information: info,
          onSave: (value) async {
            saved = value;
          },
        ),
      ),
    );
    expect(find.text('Personal Information'), findsOneWidget);
    expect(find.text('kd@example.com'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Edit Information'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Edit Information'));
    await tester.pumpAndSettle();
    final first = find.widgetWithText(TextFormField, 'First Name');
    await tester.ensureVisible(first);
    await tester.enterText(first, 'Ama');
    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(saved?.firstName, 'Ama');
    expect(find.text('Ama'), findsOneWidget);
  });
  testWidgets('without backend save, changes are not reported as saved', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: RiderPersonalInformation(information: info)),
    );
    await tester.scrollUntilVisible(
      find.text('Edit Information'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Edit Information'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    expect(
      find.textContaining('once your account is connected'),
      findsOneWidget,
    );
    expect(find.text('Save Changes'), findsOneWidget);
  });
}
