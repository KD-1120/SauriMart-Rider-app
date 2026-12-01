import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/identity/identity_verification_service.dart';
import 'package:saurimart_rider/features/vehicle/rider_vehicle.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';

class _Scanner implements IdentityScanner {
  @override
  Future<IdentityScan?> capture({
    required String idNumber,
    required bool checkNumber,
  }) async => IdentityScan(Uint8List.fromList([1, 2, 3]));
}

void main() {
  testWidgets(
    'requires vehicle details, vehicle photo and registration document',
    (tester) async {
      final vehicles = <VehicleDetails>[];
      await tester.binding.setSurfaceSize(const Size(600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: RiderVehicle(
            vehicles: vehicles,
            scanner: _Scanner(),
            photoCapture: () async => Uint8List.fromList([4, 5, 6]),
          ),
        ),
      );
      final save = find.widgetWithText(FilledButton, 'Save Vehicle');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.tap(find.byType(RiderDropdown<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bike').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Honda CG 125');
      await tester.enterText(find.byType(TextField).at(1), 'GH-123-16');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.ensureVisible(find.text('Capture').first);
      await tester.tap(find.text('Capture').first);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.ensureVisible(find.text('Capture').first);
      await tester.tap(find.text('Capture').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(vehicles.single.registration, 'GH-123-16');
      expect(vehicles.single.verified, isFalse);
      expect(find.text('Not submitted'), findsOneWidget);
      expect(find.text('Honda CG 125'), findsOneWidget);
    },
  );
}
