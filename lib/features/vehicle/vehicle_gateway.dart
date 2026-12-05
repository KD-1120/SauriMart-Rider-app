import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../services/rider_services.dart';
import '../identity/kyc_upload.dart';

/// App labels for the vehicle types delivery-service accepts. The service
/// stores MOTORCYCLE, BICYCLE or CAR, the values dispatch matches on.
const vehicleTypeLabels = {'MOTORCYCLE': 'Bike', 'BICYCLE': 'Bicycle', 'CAR': 'Car'};

String vehicleTypeLabel(String? serverType) {
  final type = (serverType ?? '').trim().toUpperCase();
  return vehicleTypeLabels[type] ??
      (type == 'BIKE' || type == 'MOTORBIKE' ? 'Bike' : (serverType ?? ''));
}

String vehicleTypeForServer(String label) => switch (label) {
  'Bike' => 'MOTORCYCLE',
  'Bicycle' => 'BICYCLE',
  'Car' => 'CAR',
  _ => label.toUpperCase(),
};

/// Where the rider's vehicle stands in review, from the account's KYC state.
enum VehicleReviewState { notSubmitted, underReview, needsChanges, verified }

/// The rider's vehicle as delivery-service holds it. Images are short-lived
/// signed URLs, not bytes.
class VehicleRecord {
  const VehicleRecord({
    required this.type,
    required this.model,
    required this.plate,
    required this.review,
    this.photoUrl,
    this.registrationUrl,
    this.roadworthyUrl,
    this.reviewMessage,
  });

  /// Null when the account has no vehicle details yet.
  static VehicleRecord? fromMe(Object? me) {
    if (me is! Map) return null;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    final type = text(me['vehicle_type']);
    final plate = text(me['license_plate']);
    final photo = text(me['vehicle_image']);
    if (type == null && plate == null && photo == null) return null;
    final status = '${me['kyc_status'] ?? ''}'.toUpperCase();
    final flagged = me['flagged_sections'];
    final vehicleFlagged = flagged is List && flagged.contains('VEHICLE_VERIFICATION');
    final review = switch (status) {
      'APPROVED' => VehicleReviewState.verified,
      'REJECTED' || 'MORE_INFO_REQUESTED' || 'FLAGGED'
          when vehicleFlagged || flagged is! List || flagged.isEmpty =>
        VehicleReviewState.needsChanges,
      'UNDER_REVIEW' || 'FLAGGED' || 'MORE_INFO_REQUESTED' => VehicleReviewState.underReview,
      _ => me['kyc_submitted_at'] != null
          ? VehicleReviewState.underReview
          : VehicleReviewState.notSubmitted,
    };
    return VehicleRecord(
      type: vehicleTypeLabel(type),
      model: text(me['vehicle_model']) ?? '',
      plate: plate ?? '',
      review: review,
      photoUrl: text(me['vehicle_image_url']),
      registrationUrl: text(me['vehicle_registration_doc_url']),
      roadworthyUrl: text(me['vehicle_roadworthy_doc_url']),
      reviewMessage: review == VehicleReviewState.needsChanges
          ? text(me['kyc_status_message']) ?? text(me['rejection_reason'])
          : null,
    );
  }

  final String type, model, plate;
  final VehicleReviewState review;
  final String? photoUrl, registrationUrl, roadworthyUrl, reviewMessage;
  bool get hasRegistration => registrationUrl != null;
}

/// What the rider changes on the vehicle form. Null images keep the stored one.
class VehicleSubmission {
  const VehicleSubmission({
    required this.type,
    required this.model,
    required this.plate,
    this.photo,
    this.registration,
    this.roadworthy,
  });
  final String type, model, plate;
  final Uint8List? photo, registration, roadworthy;
}

/// A rider-facing reason a vehicle submission was refused.
class RiderVehicleMessage implements Exception {
  const RiderVehicleMessage(this.message);
  final String message;
}

abstract class VehicleGateway {
  Future<VehicleRecord?> load();
  Future<VehicleRecord?> submit(VehicleSubmission submission);
}

class ServerVehicleGateway implements VehicleGateway {
  ServerVehicleGateway(this.session, {this.client});
  final RiderSession session;
  final http.Client? client;

  @override
  Future<VehicleRecord?> load() async => VehicleRecord.fromMe(await session.get('/rider/me'));

  @override
  Future<VehicleRecord?> submit(VehicleSubmission s) async {
    Future<String?> upload(String field, Uint8List? bytes) async =>
        bytes == null ? null : uploadKycImage(session, field, bytes, client: client);
    final photo = await upload('vehicle_image', s.photo);
    final registration = await upload('vehicle_registration_doc', s.registration);
    final roadworthy = await upload('vehicle_roadworthy_doc', s.roadworthy);
    final dynamic saved;
    try {
      saved = await session.request('PATCH', '/rider/me', body: {
      'vehicle_type': vehicleTypeForServer(s.type),
      'vehicle_model': s.model,
      'license_plate': s.plate,
      'vehicle_image_key': ?photo,
      'vehicle_registration_doc_key': ?registration,
      'vehicle_roadworthy_doc_key': ?roadworthy,
      });
    } on RiderApiException catch (error) {
      if (error.statusCode == 400) {
        throw const RiderVehicleMessage('Check your vehicle details and photos, then try again.');
      }
      rethrow;
    }
    return VehicleRecord.fromMe(saved) ?? await load();
  }
}
