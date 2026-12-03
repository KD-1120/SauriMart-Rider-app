import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/identity/identity_verification_service.dart';
import 'package:saurimart_rider/features/identity/rider_identity_verification.dart';
import 'package:saurimart_rider/shared/widgets/rider_dropdown.dart';

class FakeScanner implements IdentityScanner {
  int captures = 0;
  bool matches = true;
  @override
  Future<IdentityScan?> capture({
    required String idNumber,
    required bool checkNumber,
  }) async {
    captures++;
    return IdentityScan(Uint8List.fromList([1]), matches: matches);
  }
}

void main() {
  testWidgets(
    'verified identity masks personal data and shows review details',
    (tester) async {
      var viewed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: RiderIdentityVerification(
            verified: true,
            verifiedDetails: VerifiedIdentityDetails(
              documentType: 'National ID',
              idNumber: 'GHA-123456789-1',
              fullName: 'Kevin Dogbe',
              submittedAt: DateTime(2026, 8, 13),
            ),
            onViewDocument: () => viewed = true,
          ),
        ),
      );
      expect(find.text('Verified'), findsWidgets);
      expect(find.text('GHA-123456789-1'), findsNothing);
      expect(find.text('•••• 89-1'), findsOneWidget);
      expect(find.text('Kevin Dogbe'), findsNothing);
      await tester.ensureVisible(find.text('View'));
      await tester.tap(find.text('View'));
      expect(viewed, isTrue);
    },
  );
  test('OCR matches complete ID numbers while allowing spaces and hyphens', () {
    expect(
      idNumberAppearsInOcr('GHA-123456789-1', 'ID GHA 123456789 1'),
      isTrue,
    );
    expect(idNumberAppearsInOcr('12345678901', 'NIN: 12345678901'), isTrue);
    expect(idNumberAppearsInOcr('12345678901', 'NIN: 123456789012'), isFalse);
    expect(idNumberAppearsInOcr('12345678901', 'NIN: 123456789O1'), isFalse);
    expect(idNumberAppearsInOcr('', 'anything'), isFalse);
  });

  testWidgets('Ghana needs both sides; Nigeria needs only the front', (
    tester,
  ) async {
    final scanner = FakeScanner();
    await tester.pumpWidget(
      MaterialApp(
        home: RiderIdentityVerification(
          scanner: scanner,
          livenessRunner: (_) async => Uint8List.fromList([2]),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Start Identity Verification'));
    await tester.tap(find.text('Start Identity Verification'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'GHA-123456789-1');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Capture Front of ID'));
    await tester.pumpAndSettle();
    var button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue to liveness'),
    );
    expect(button.onPressed, isNull);
    await tester.tap(find.text('Capture Back of ID'));
    await tester.pumpAndSettle();
    button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue to liveness'),
    );
    expect(button.onPressed, isNotNull);
    await tester.tap(find.byType(RiderDropdown<IdentityCountry>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nigeria').last);
    await tester.pumpAndSettle();
    expect(find.text('Capture Back of ID'), findsNothing);
    button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue to liveness'),
    );
    expect(button.onPressed, isNull);
    await tester.tap(find.text('Capture Front of ID'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue to liveness'));
    await tester.tap(find.text('Continue to liveness'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start liveness check'));
    await tester.pumpAndSettle();
    expect(find.text('Review your details'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Submit for review'),
          )
          .onPressed,
      isNull,
    );
  });
}
