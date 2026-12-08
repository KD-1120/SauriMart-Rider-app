import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/settings/rider_navigation_settings.dart';

class _Store implements NavigationPreferenceStore {
  RiderNavigationApp selection = RiderNavigationApp.saurimart;
  bool failSave = false;
  @override
  Future<RiderNavigationApp> load() async => selection;
  @override
  Future<void> save(RiderNavigationApp value) async {
    if (failSave) throw StateError('save failed');
    selection = value;
  }
}

void main() {
  test('default navigation uses the bundled Google guidance', () {
    expect(DeviceNavigationPreferenceStore.defaultNavigationApp, RiderNavigationApp.google);
  });

  testWidgets('selection is saved and restored when the screen is reopened', (
    tester,
  ) async {
    final store = _Store();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<RiderNavigationApp>(
                  builder: (_) => RiderNavigationSettings(store: store),
                ),
              ),
              child: const Text('Open settings'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Navigation'));
    await tester.ensureVisible(find.text('Save selection'));
    await tester.tap(find.text('Save selection'));
    await tester.pumpAndSettle();
    expect(store.selection, RiderNavigationApp.google);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(find.ancestor(of: find.text('Google Navigation'), matching: find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.selected == true)), findsOneWidget);
  });

  testWidgets('save failure stays on the screen and reports the error', (
    tester,
  ) async {
    final store = _Store()..failSave = true;
    await tester.pumpWidget(
      MaterialApp(home: RiderNavigationSettings(store: store)),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save selection'));
    await tester.tap(find.text('Save selection'));
    await tester.pumpAndSettle();
    expect(
      find.text('Couldn’t save your selection. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Navigation App'), findsOneWidget);
  });
}
