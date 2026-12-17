import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saurimart_rider/features/profile/profile_photo_cache.dart';

void main() {
  test('reuses a cached photo across signed URLs and separates changed photos', () async {
    final directory = await Directory.systemTemp.createTemp('rider-photo-test-');
    addTearDown(() => directory.delete(recursive: true));
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      return http.Response.bytes([requests], 200);
    });
    addTearDown(client.close);
    final cache = ProfilePhotoCache(directory: () async => directory, client: client);

    expect(await cache.load(Uri.parse('https://storage.test/photo-a?signature=first')), [1]);
    expect(await cache.load(Uri.parse('https://storage.test/photo-a?signature=second')), [1]);
    expect(await cache.load(Uri.parse('https://storage.test/photo-b?signature=third')), [2]);
    expect(requests, 2);
  });

  test('does not cache unsuccessful responses', () async {
    final directory = await Directory.systemTemp.createTemp('rider-photo-test-');
    addTearDown(() => directory.delete(recursive: true));
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      return requests == 1 ? http.Response('denied', 403) : http.Response.bytes([7], 200);
    });
    addTearDown(client.close);
    final cache = ProfilePhotoCache(directory: () async => directory, client: client);
    final uri = Uri.parse('https://storage.test/photo');

    await expectLater(cache.load(uri), throwsFormatException);
    expect(await cache.load(uri), [7]);
  });
}
