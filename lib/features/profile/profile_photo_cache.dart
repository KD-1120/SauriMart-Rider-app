import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Stores a small, disposable copy of the profile photo on this device.
class ProfilePhotoCache {
  ProfilePhotoCache({Future<Directory> Function()? directory, http.Client? client})
      : _directory = directory ?? getTemporaryDirectory,
        _client = client ?? http.Client();

  final Future<Directory> Function() _directory;
  final http.Client _client;
  static const _maxBytes = 5 * 1024 * 1024;
  static const _maxAge = Duration(days: 7);

  Future<Uint8List> load(Uri uri) async {
    // R2 signs each read URL anew; its host and object path identify the photo.
    final key = sha256.convert(utf8.encode('${uri.origin}${uri.path}')).toString();
    File? file;
    Uint8List? stale;
    try {
      final dir = await _directory();
      file = File('${dir.path}${Platform.pathSeparator}rider-photo-$key');
      if (await file.exists()) {
        final stat = await file.stat();
        if (stat.size > 0 && stat.size <= _maxBytes) {
          stale = await file.readAsBytes();
          if (DateTime.now().difference(stat.modified) < _maxAge) return stale;
        }
      }
    } catch (_) {
      file = null;
    }

    try {
      final response = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty || response.bodyBytes.length > _maxBytes) {
        throw const FormatException('Profile photo could not be loaded');
      }
      if (file != null) {
        try {
          await file.writeAsBytes(response.bodyBytes, flush: true);
        } catch (_) {
          // A full or unavailable cache must not prevent displaying the photo.
        }
      }
      return response.bodyBytes;
    } catch (_) {
      if (stale != null) return stale;
      rethrow;
    }
  }
}
