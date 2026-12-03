import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';

void main() {
  testWidgets('options open beside the field and close after selection', (
    tester,
  ) async {
    String? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 260,
              child: StatefulBuilder(
                builder: (context, setState) => RiderDropdown<String>(
                  value: selection,
                  label: 'Country',
                  options: const [
                    RiderDropdownOption(value: 'gh', label: 'Ghana'),
                    RiderDropdownOption(value: 'ng', label: 'Nigeria'),
                  ],
                  onChanged: (value) => setState(() => selection = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final field = find.byType(RiderDropdown<String>);
    final fieldBottom = tester.getBottomLeft(field).dy;
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      tester.getTopLeft(find.text('Ghana')).dy,
      greaterThanOrEqualTo(fieldBottom),
    );
    await tester.tap(find.text('Nigeria'));
    await tester.pumpAndSettle();
    expect(selection, 'ng');
    expect(find.text('Ghana'), findsNothing);
    expect(find.text('Nigeria'), findsOneWidget);
  });

  testWidgets('long dropdowns can be searched', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 250,
              child: RiderDropdown<int>(
                label: 'Bank',
                options: List.generate(
                  12,
                  (index) =>
                      RiderDropdownOption(value: index, label: 'Bank $index'),
                ),
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(RiderDropdown<int>));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search options'),
      'Bank 11',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Bank 11'),
      ),
      findsOneWidget,
    );
    expect(find.text('Bank 0'), findsNothing);
  });
}
