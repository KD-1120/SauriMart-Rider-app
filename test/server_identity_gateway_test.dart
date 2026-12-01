import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';
import 'package:saurimart_rider/features/identity/identity_verification_service.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class FakeSession implements RiderSession {
  final fields = <String>[];
  Map<String, dynamic>? saved;
  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    expect(path, '/rider/kyc/upload-intent');
    final field = body['field'] as String;
    fields.add(field);
    return {'uploadUrl': 'https://upload.example/$field', 'key': 'kyc/$field'};
  }

  @override
  Future<void> patch(String path, Map<String, dynamic> body) async {
    expect(path, '/rider/me');
    saved = body;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final image = Uint8List.fromList([0xff, 0xd8, 0xff, 0]);
  test('uploads identity evidence and submits only the signed keys', () async {
    final session = FakeSession();
    final client = MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.headers['content-type'], 'image/jpeg');
      return http.Response('', 200);
    });
    final gateway = ServerIdentityGateway(session, 'GH', client: client);
    await gateway.submitForReview(
      IdentityEvidence(
        country: IdentityCountry.ghana,
        idNumber: 'ABC123',
        front: image,
        back: image,
        selfie: image,
      ),
    );
    expect(session.fields, ['id_image', 'id_image_back', 'profile_photo']);
    expect(session.saved, containsPair('id_image_key', 'kyc/id_image'));
    expect(
      session.saved,
      containsPair('profile_photo_key', 'kyc/profile_photo'),
    );
    expect(session.saved, containsPair('liveness_passed', true));
    client.close();
  });
  test('rejects a mismatch with the account country before upload', () async {
    final session = FakeSession();
    final gateway = ServerIdentityGateway(session, 'NG');
    await expectLater(
      gateway.submitForReview(
        IdentityEvidence(
          country: IdentityCountry.ghana,
          idNumber: 'ABC123',
          front: image,
          back: image,
          selfie: image,
        ),
      ),
      throwsA(isA<RiderApiException>()),
    );
    expect(session.fields, isEmpty);
  });
  test('requires a back image for a Ghanaian identity document', () async {
    final session = FakeSession();
    final gateway = ServerIdentityGateway(session, 'GH');
    await expectLater(
      gateway.submitForReview(IdentityEvidence(country: IdentityCountry.ghana, idNumber: 'ABC123', front: image, back: null, selfie: image)),
      throwsA(isA<RiderApiException>()),
    );
    expect(session.fields, isEmpty);
  });
  test('does not update profile after an upload fails', () async {
    final session = FakeSession();
    final client = MockClient((_) async => http.Response('', 500));
    final gateway = ServerIdentityGateway(session, 'NG', client: client);
    await expectLater(
      gateway.submitForReview(
        IdentityEvidence(
          country: IdentityCountry.nigeria,
          idNumber: 'ABC123',
          front: image,
          back: null,
          selfie: image,
        ),
      ),
      throwsA(isA<RiderApiException>()),
    );
    expect(session.saved, isNull);
    client.close();
  });
}
