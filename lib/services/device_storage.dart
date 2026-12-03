import 'dart:io';

import 'package:flutter/services.dart';

/// Native free-space probe (MainActivity.kt on Android: StatFs; AppDelegate
/// on iOS: volumeAvailableCapacityForImportantUsage).
const storageChannel = MethodChannel('saurimart/storage');

/// Bytes available to the app on the volume holding [directory], or null when
/// unknown (desktop, tests, or a platform error). Callers treat null as
/// "cannot check" and still handle a full disk during writes.
Future<int?> deviceFreeBytes(Directory directory, {MethodChannel channel = storageChannel}) async {
  try {
    final value = await channel.invokeMethod<Object>('freeBytes', {'path': directory.path});
    if (value is int && value >= 0) return value;
    return null;
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
