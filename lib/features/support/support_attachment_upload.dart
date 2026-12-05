import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../services/rider_services.dart';
import 'rider_support_tickets.dart';

/// Content type of a support attachment from its leading bytes: JPEG, PNG,
/// WebP or PDF. Anything else is refused before it is uploaded.
String supportAttachmentContentType(Uint8List bytes) {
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
  if (bytes.length >= 5 && String.fromCharCodes(bytes.sublist(0, 5)) == '%PDF-') {
    return 'application/pdf';
  }
  throw const FormatException('Unsupported attachment format');
}

/// Uploads [attachment] through `POST /rider/tickets/attachments/upload-url`
/// and returns the storage key to send with the ticket or reply.
Future<String> uploadSupportAttachment(
  RiderSession session,
  SupportAttachment attachment, {
  http.Client? client,
}) async {
  final contentType = supportAttachmentContentType(attachment.bytes);
  final intent = await session.post('/rider/tickets/attachments/upload-url', {
    'content_type': contentType,
    'size': attachment.bytes.length,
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
        .put(uri, headers: {'Content-Type': contentType}, body: attachment.bytes)
        .timeout(const Duration(seconds: 60));
  } finally {
    if (client == null) uploadClient.close();
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw RiderApiException('Could not upload the attachment.');
  }
  return intent['key'] as String;
}
