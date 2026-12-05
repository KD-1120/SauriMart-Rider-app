import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/vehicle/rider_vehicle.dart';
import 'package:saurimart_rider/features/vehicle/vehicle_gateway.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class _Session extends RiderSession {
  final patches = <Map<String, dynamic>>[];
  Map<String, dynamic> me = {};

  @override
  Future<dynamic> get(String path) async => me;

  @override
  Future<dynamic> request(String method, String path, {Map<String, dynamic>? body, Map<String, String>? headers}) async {
    patches.add(body!);
    return {...me, ...body, 'kyc_status': 'UNDER_REVIEW'};
  }
}

class _FakeGateway implements VehicleGateway {
  _FakeGateway(this.record);
  VehicleRecord? record;
  final submissions = <VehicleSubmission>[];

  @override
  Future<VehicleRecord?> load() async => record;

  @override
  Future<VehicleRecord?> submit(VehicleSubmission submission) async {
    submissions.add(submission);
    return record = VehicleRecord(
      type: submission.type, model: submission.model, plate: submission.plate,
      review: VehicleReviewState.underReview, photoUrl: 'https://x/p.jpg',
      registrationUrl: 'https://x/r.jpg',
    );
  }
}

void main() {
  test('maps the server account onto a vehicle record and review state', () {
    expect(VehicleRecord.fromMe({'kyc_status': 'PENDING'}), isNull);
    final r = VehicleRecord.fromMe({
      'vehicle_type': 'MOTORCYCLE', 'vehicle_model': 'Honda CG 125', 'license_plate': 'GR-1-16',
      'vehicle_image': 'kyc/r/v.jpg', 'vehicle_image_url': 'https://x/v.jpg',
      'vehicle_registration_doc_url': 'https://x/r.jpg', 'kyc_status': 'UNDER_REVIEW',
    })!;
    expect(r.type, 'Bike');
    expect(r.review, VehicleReviewState.underReview);
    expect(r.hasRegistration, isTrue);
    final flagged = VehicleRecord.fromMe({
      'vehicle_type': 'CAR', 'kyc_status': 'FLAGGED', 'flagged_sections': ['VEHICLE_VERIFICATION'],
      'kyc_status_message': 'Plate is unreadable',
    })!;
    expect(flagged.review, VehicleReviewState.needsChanges);
    expect(flagged.reviewMessage, 'Plate is unreadable');
    final idOnly = VehicleRecord.fromMe({
      'vehicle_type': 'CAR', 'kyc_status': 'FLAGGED', 'flagged_sections': ['ID_VERIFICATION'],
    })!;
    expect(idOnly.review, VehicleReviewState.underReview);
    expect(VehicleRecord.fromMe({'vehicle_type': 'BICYCLE', 'kyc_status': 'APPROVED'})!.review, VehicleReviewState.verified);
  });

  test('sends the canonical vehicle type and only the details when no new photos', () async {
    final session = _Session();
    final saved = await ServerVehicleGateway(session).submit(
      const VehicleSubmission(type: 'Bike', model: 'Honda CG 125', plate: 'GR-1-16'),
    );
    expect(session.patches.single, {
      'vehicle_type': 'MOTORCYCLE', 'vehicle_model': 'Honda CG 125', 'license_plate': 'GR-1-16',
    });
    expect(saved?.type, 'Bike');
    expect(saved?.review, VehicleReviewState.underReview);
  });

  testWidgets('loads the stored vehicle, then updates it for review', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final gateway = _FakeGateway(const VehicleRecord(
      type: 'Bike', model: 'Honda CG 125', plate: 'GR-1-16',
      review: VehicleReviewState.verified, photoUrl: null, registrationUrl: 'https://x/r.jpg',
    ));
    await tester.pumpWidget(MaterialApp(home: RiderVehicle(
      vehicles: [],
      gateway: gateway,
      photoCapture: () async => Uint8List.fromList([0xff, 0xd8, 0xff, 0x00]),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Add Another Vehicle'), findsNothing);

    await tester.tap(find.text('Update Vehicle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Bajaj Boxer');
    // No stored photo, so a new one is needed before submitting.
    final submit = find.widgetWithText(FilledButton, 'Submit for Review');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.tap(find.text('Capture').first);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(gateway.submissions.single.model, 'Bajaj Boxer');
    expect(gateway.submissions.single.photo, isNotNull);
    expect(gateway.submissions.single.registration, isNull, reason: 'stored registration card is kept');
    expect(find.text('Under review'), findsOneWidget);
  });
}
