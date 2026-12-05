import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saurimart_rider/features/support/rider_support_tickets.dart';
import 'package:saurimart_rider/features/support/support_attachment_upload.dart';
import 'package:saurimart_rider/services/rider_services.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({'rider_access': 'a', 'rider_refresh': 'r'}));

  test('detects allowed attachment types from their bytes', () {
    expect(supportAttachmentContentType(Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0])), 'image/jpeg');
    expect(supportAttachmentContentType(Uint8List.fromList(utf8.encode('%PDF-1.7 ...'))), 'application/pdf');
    expect(() => supportAttachmentContentType(Uint8List.fromList(utf8.encode('<html>'))), throwsFormatException);
  });

  test('asks for an upload URL, PUTs the file there and returns the key', () async {
    final bytes = Uint8List.fromList(utf8.encode('%PDF-1.7 receipt'));
    Map<String, dynamic>? intentBody;
    final api = MockClient((request) async {
      intentBody = jsonDecode(request.body) as Map<String, dynamic>;
      expect(request.url.path, endsWith('/rider/tickets/attachments/upload-url'));
      return http.Response(jsonEncode({'uploadUrl': 'https://r2.example/put?sig=1', 'key': 'support/r1/1_abc.pdf'}), 200);
    });
    http.Request? put;
    final storage = MockClient((request) async {
      put = request;
      return http.Response('', 200);
    });
    final session = RiderSession(client: api);
    await session.restore();

    final key = await uploadSupportAttachment(session, SupportAttachment(name: 'receipt.pdf', bytes: bytes), client: storage);

    expect(key, 'support/r1/1_abc.pdf');
    expect(intentBody, {'content_type': 'application/pdf', 'size': bytes.length});
    expect(put!.method, 'PUT');
    expect(put!.headers['Content-Type'], startsWith('application/pdf'));
    expect(put!.bodyBytes, bytes);
  });

  test('refuses a non-https upload URL', () async {
    final api = MockClient((_) async => http.Response(jsonEncode({'uploadUrl': 'http://r2.example/put', 'key': 'k'}), 200));
    final session = RiderSession(client: api);
    await session.restore();
    await expectLater(
      uploadSupportAttachment(session, SupportAttachment(name: 'a.png', bytes: Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0, 0, 0, 0]))),
      throwsFormatException,
    );
  });
}
