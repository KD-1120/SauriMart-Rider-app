import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/features/profile/rider_profile.dart';

void main() {
  test('mobile money number exposes only its last four digits', () {
    expect(maskMobileMoneyNumber('+233591551652'), '•••• 1652');
    expect(maskMobileMoneyNumber('123'), '••••');
    expect(maskMobileMoneyNumber(null), 'Not added');
  });

  testWidgets('profile details and fixed navigation remain accessible', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: RiderHome(profileName: 'KD')),
    );
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, KD'), findsOneWidget);
    expect(find.text('Profile details'), findsOneWidget);
    await tester.tap(find.text('View Details'));
    await tester.pumpAndSettle();
    expect(find.text('Identity Verification'), findsOneWidget);
    expect(find.text('Vehicle details'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Account'),
      ),
      findsOneWidget,
    );
    expect(find.text('Not set up'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Available Requests'), findsOneWidget);
  });
}
