import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';

/// Pilot builds only: records guided rides for tuning
/// (`--dart-define=NAV_TRACE_RECORDING=true`). Recordings stay on the device
/// and hold positions and routes but no rider, delivery or device identifier.
const navTraceRecording = bool.fromEnvironment('NAV_TRACE_RECORDING');

/// At most this many recordings are kept; the oldest go first.
const maxNavRecordings = 50;

/// Android: the external app files directory's `nav_recordings`, readable
/// over USB with `adb pull /sdcard/Android/data/com.saurimart.rider/files/nav_recordings`.
/// iOS: the app's Documents/nav_recordings.
Future<Directory> navRecordingsDirectory() async {
  final base = Platform.isAndroid
      ? (await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory())
      : await getApplicationDocumentsDirectory();
  return Directory('${base.path}${Platform.pathSeparator}nav_recordings').create(recursive: true);
}

Future<File?> saveNavRecording(
  NavigationRecorder recorder, {
  Future<Directory> Function() directory = navRecordingsDirectory,
  DateTime Function() clock = DateTime.now,
}) async {
  if (recorder.isEmpty) return null;
  final dir = await directory();
  final stamp = clock().toUtc().toIso8601String().replaceAll(RegExp('[^0-9]'), '').substring(0, 14);
  final file = File('${dir.path}${Platform.pathSeparator}ride-$stamp.json');
  await file.writeAsString(recorder.toJson(), flush: true);
  final existing = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  if (existing.length > maxNavRecordings) {
    for (final old in existing.take(existing.length - maxNavRecordings)) {
      await old.delete();
    }
  }
  return file;
}

/// Wraps a routing transport so every route response is recorded.
NavigationPost recordingPost(NavigationPost post, NavigationRecorder recorder) => (path, body) async {
  final raw = await post(path, body);
  recorder.addRoute(raw);
  return raw;
};
