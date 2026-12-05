import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_navigation/navigation_view.dart' show registerNavigationLicenses;
import 'package:saurimart_rider/features/settings/rider_licenses.dart';
import 'package:saurimart_rider/features/settings/rider_settings.dart';

void main() {
  test("Ferrostar's BSD-3 notice is registered with the licence page", () async {
    registerNavigationLicenses();
    registerNavigationLicenses(); // idempotent
    final entries = await LicenseRegistry.licenses.toList();
    final ferrostar = entries.where((e) => e.packages.contains('Ferrostar')).toList();
    expect(ferrostar, hasLength(1));
    final text = ferrostar.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('Copyright (c) 2023, Stadia Maps, Inc.'));
    expect(text, contains('Redistributions in binary form must reproduce the above copyright notice'));
  });

  testWidgets('settings opens the open-source licences page', (tester) async {
    // RiderHome hosts settings inside a ListView.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            RiderSettings(
              onBack: () {},
              preferences: const NotificationPreferences(),
              onPreferencesChanged: (_) {},
            ),
          ],
        ),
      ),
    ));
    final row = find.text('Open-source licences');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RiderLicenses), findsOneWidget);
  });
}
