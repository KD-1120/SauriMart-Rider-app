import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../services/rider_services.dart';

/// Content type of a JPEG, PNG or WebP image, from its leading bytes.
String kycImageContentType(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4e && bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
    return 'image/webp';
  }
  throw const FormatException('Unsupported image format');
}

/// Uploads a KYC image through `POST /rider/kyc/upload-intent` and returns
/// the storage key to send with `PATCH /rider/me`. [field] is one of
/// id_image, id_image_back, profile_photo, vehicle_image,
/// vehicle_registration_doc or vehicle_roadworthy_doc.
Future<String> uploadKycImage(
  RiderSession session,
  String field,
  Uint8List bytes, {
  http.Client? client,
}) async {
  final contentType = kycImageContentType(bytes);
  final intent = await session.post('/rider/kyc/upload-intent', {
    'field': field,
    'contentType': contentType,
  });
  if (intent is! Map || intent['uploadUrl'] is! String || intent['key'] is! String) {
    throw const FormatException('Invalid upload intent');
  }
  final uri = Uri.parse(intent['uploadUrl'] as String);
  if (uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    throw const FormatException('Invalid upload URL');
  }
  final uploadClient = client ?? http.Client();
  late http.Response response;
  try {
    response = await uploadClient
        .put(uri, headers: {'Content-Type': contentType}, body: bytes)
        .timeout(const Duration(seconds: 30));
  } finally {
    if (client == null) uploadClient.close();
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw RiderApiException('Could not upload the image.');
  }
  return intent['key'] as String;
}
