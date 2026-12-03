import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/services/device_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(storageChannel, null));

  test('asks the native side for free bytes of the given directory', () async {
    MethodCall? seen;
    messenger.setMockMethodCallHandler(storageChannel, (call) async {
      seen = call;
      return 5 * 1024 * 1024 * 1024;
    });
    expect(await deviceFreeBytes(Directory('/data/user/0/app/files/nav_regions/accra')), 5 * 1024 * 1024 * 1024);
    expect(seen?.method, 'freeBytes');
    expect(seen?.arguments, {'path': '/data/user/0/app/files/nav_regions/accra'});
  });

  test('treats missing plugins, platform errors and bad values as unknown', () async {
    expect(await deviceFreeBytes(Directory('/tmp')), isNull); // no handler: MissingPluginException
    messenger.setMockMethodCallHandler(storageChannel, (call) async => throw PlatformException(code: 'UNAVAILABLE'));
    expect(await deviceFreeBytes(Directory('/tmp')), isNull);
    messenger.setMockMethodCallHandler(storageChannel, (call) async => -1);
    expect(await deviceFreeBytes(Directory('/tmp')), isNull);
    messenger.setMockMethodCallHandler(storageChannel, (call) async => 'lots');
    expect(await deviceFreeBytes(Directory('/tmp')), isNull);
  });
}
