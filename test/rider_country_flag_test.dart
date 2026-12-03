import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/shared/widgets/rider_country_flag.dart';

void main() {
  testWidgets('unknown countries use a neutral flag rather than Nigeria', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: RiderCountryFlag(country: 'ZZ')),
    );
    expect(find.byIcon(Icons.public), findsOneWidget);
    expect(find.byType(Row), findsNothing);
  });
  testWidgets('Ghana flag accepts lowercase country codes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: RiderCountryFlag(country: 'gh')),
    );
    expect(find.byIcon(Icons.star), findsOneWidget);
  });
}
