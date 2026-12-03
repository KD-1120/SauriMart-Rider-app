import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../services/device_storage.dart';
import '../../../services/rider_services.dart';

/// Valhalla release the on-device engine will be built against. A package
/// for any other version is refused rather than installed and left unusable.
const supportedValhallaVersion = '3.5.1';

class OfflineRegionException implements Exception {
  OfflineRegionException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RegionFile {
  const RegionFile(this.name, this.size, this.sha256, [this.url]);
  final String name;
  final int size;
  final String sha256;
  final Uri? url;
}

class RegionManifest {
  const RegionManifest({
    required this.region,
    required this.graphVersion,
    required this.valhalla,
    required this.bbox,
    required this.files,
  });
  final String region, graphVersion, valhalla;

  /// minLng, minLat, maxLng, maxLat.
  final List<double> bbox;
  final List<RegionFile> files;
  int get totalBytes => files.fold(0, (sum, f) => sum + f.size);

  static final _name = RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$');
  static final _sha = RegExp(r'^[0-9a-f]{64}$');
  static final _stamp = RegExp(r'^\d{14}$');

  /// Mirrors parseRegionManifest in delivery-service; the device does not
  /// trust the server's validation.
  static RegionManifest parse(String raw) {
    final json = jsonDecode(raw);
    if (json is! Map || json['schema'] != 1) {
      throw OfflineRegionException('Unsupported region package');
    }
    final bbox = json['bbox'];
    final files = json['files'];
    if (bbox is! List ||
        bbox.length != 4 ||
        bbox.any((v) => v is! num || !v.isFinite) ||
        files is! List ||
        files.isEmpty ||
        files.length > 8 ||
        json['region'] is! String ||
        json['valhalla'] is! String ||
        json['graphVersion'] is! String ||
        !_stamp.hasMatch(json['graphVersion'] as String)) {
      throw OfflineRegionException('Invalid region package');
    }
    final box = [for (final v in bbox) (v as num).toDouble()];
    if (!(box[0] < box[2] && box[1] < box[3])) {
      throw OfflineRegionException('Invalid region bounds');
    }
    final parsed = <RegionFile>[];
    for (final f in files) {
      if (f is! Map ||
          f['name'] is! String ||
          !_name.hasMatch(f['name'] as String) ||
          f['size'] is! int ||
          (f['size'] as int) <= 0 ||
          f['sha256'] is! String ||
          !_sha.hasMatch(f['sha256'] as String)) {
        throw OfflineRegionException('Invalid region file entry');
      }
      parsed.add(RegionFile(f['name'] as String, f['size'] as int, f['sha256'] as String));
    }
    return RegionManifest(
      region: json['region'] as String,
      graphVersion: json['graphVersion'] as String,
      valhalla: json['valhalla'] as String,
      bbox: box,
      files: parsed,
    );
  }
}

/// A verified release with short-lived download URLs.
class RegionRelease {
  const RegionRelease(this.id, this.label, this.manifest, this.manifestRaw, this.signature, this.urls);
  final String id, label, manifestRaw, signature;
  final RegionManifest manifest;
  final Map<String, Uri> urls;
}

class InstalledRegion {
  const InstalledRegion({
    required this.id,
    required this.label,
    required this.graphVersion,
    required this.bbox,
    required this.totalBytes,
    required this.installedAt,
    required this.directory,
    this.mapTilesReady = false,
  });
  final String id, label, graphVersion;
  final List<double> bbox;
  final int totalBytes;
  final DateTime installedAt;
  final Directory directory;
  final bool mapTilesReady;
}

enum OfflineRegionPhase { checking, downloadingGraph, verifying, installing, downloadingMap, done }

class OfflineRegionProgress {
  const OfflineRegionProgress(this.phase, {this.received = 0, this.total = 0, this.mapFraction});
  final OfflineRegionPhase phase;
  final int received, total;
  final double? mapFraction;

  /// Overall 0..1: graph bytes are 80%, map tiles the remaining 20%.
  double get fraction => switch (phase) {
    OfflineRegionPhase.checking => 0,
    OfflineRegionPhase.downloadingGraph => total == 0 ? 0 : 0.8 * received / total,
    OfflineRegionPhase.verifying || OfflineRegionPhase.installing => 0.8,
    OfflineRegionPhase.downloadingMap => 0.8 + 0.2 * (mapFraction ?? 0),
    OfflineRegionPhase.done => 1,
  };
}

/// Downloads display tiles for offline map rendering. The MapLibre-backed
/// implementation lives in offline_map_tiles.dart; tests use a fake.
abstract interface class OfflineMapTiles {
  Future<void> download(String regionId, List<double> bbox, void Function(double fraction) onProgress);
  Future<void> remove(String regionId);
}

typedef RegionApiGet = Future<Object?> Function(String path);
typedef FreeSpaceProbe = Future<int?> Function(Directory directory);

/// Offline navigation region packages: signed manifest, resumable download,
/// checksum verification and atomic activation with one previous version.
///
/// Layout under `<root>/<id>/`:
/// ```text
/// staging/<version>/<file>.part   partial download (its size is the resume point)
/// staging/<version>/<file>        verified file
/// active/                         installed version, with region.json
/// previous/                       the version before it, kept for rollback
/// activating.json                 present only while a swap is in progress
/// ```
///
/// The installed graph is not routed on yet: on-device Valhalla is a separate
/// milestone. Guidance still requests routes from delivery-service.
class OfflineRegionManager {
  OfflineRegionManager({
    required this.root,
    required this._api,
    required this._publicKey,
    http.Client? client,
    FreeSpaceProbe? freeSpace,
    this.mapTiles,
  }) : _client = client ?? http.Client(),
       _freeSpace = freeSpace ?? ((_) async => null);

  final Directory root;
  final RegionApiGet _api;
  final String _publicKey;
  final http.Client _client;
  final FreeSpaceProbe _freeSpace;
  final OfflineMapTiles? mapTiles;
  bool _busy = false;

  static const publicKeyDefine = String.fromEnvironment('NAV_REGION_PUBLIC_KEY');

  static Future<OfflineRegionManager> device({OfflineMapTiles? mapTiles}) async {
    final support = await getApplicationSupportDirectory();
    return OfflineRegionManager(
      root: Directory('${support.path}${Platform.pathSeparator}nav_regions'),
      api: (path) async {
        await RiderSession.loadAppBuild();
        return RiderSession.instance.get(path);
      },
      publicKey: publicKeyDefine,
      mapTiles: mapTiles,
      freeSpace: deviceFreeBytes,
    );
  }

  Directory _dir(String id, [String? child]) =>
      Directory([root.path, id, ?child].join(Platform.pathSeparator));
  File _file(Directory dir, String name) => File('${dir.path}${Platform.pathSeparator}$name');

  Future<List<({String id, String label})>> available() async {
    final body = await _api('/rider/nav/offline/regions');
    final regions = body is Map ? body['regions'] : null;
    if (regions is! List) return const [];
    return [
      for (final r in regions)
        if (r is Map && r['id'] is String && r['label'] is String)
          (id: r['id'] as String, label: r['label'] as String),
    ];
  }

  Uint8List _publicKeyBytes() {
    List<int> bytes;
    try {
      bytes = base64.decode(_publicKey.trim());
    } on FormatException {
      throw OfflineRegionException('Offline maps are not configured on this build');
    }
    // Accept a raw 32-byte key or the DER SubjectPublicKeyInfo openssl prints.
    const spkiPrefix = [0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00];
    if (bytes.length == 44 && List.generate(12, (i) => bytes[i]).join(',') == spkiPrefix.join(',')) {
      bytes = bytes.sublist(12);
    }
    if (bytes.length != 32) {
      throw OfflineRegionException('Offline maps are not configured on this build');
    }
    return Uint8List.fromList(bytes);
  }

  /// Fetches a release and verifies its signature before trusting any field.
  Future<RegionRelease> fetchRelease(String id) async {
    final body = await _api('/rider/nav/offline/regions/${Uri.encodeComponent(id)}');
    if (body is! Map || body['manifest'] is! String || body['signature'] is! String || body['files'] is! List) {
      throw OfflineRegionException('Offline region unavailable');
    }
    final raw = body['manifest'] as String;
    List<int> signature;
    try {
      signature = base64.decode(body['signature'] as String);
    } on FormatException {
      throw OfflineRegionException('Region package signature is invalid');
    }
    final valid = signature.length == 64 &&
        await Ed25519().verify(
          utf8.encode(raw),
          signature: Signature(signature, publicKey: SimplePublicKey(_publicKeyBytes(), type: KeyPairType.ed25519)),
        );
    if (!valid) throw OfflineRegionException('Region package signature is invalid');
    final manifest = RegionManifest.parse(raw);
    if (manifest.region != id) throw OfflineRegionException('Region package does not match');
    if (manifest.valhalla != supportedValhallaVersion) {
      throw OfflineRegionException('This region package needs a newer app version');
    }
    final urls = <String, Uri>{};
    for (final f in body['files'] as List) {
      if (f is Map && f['name'] is String && f['url'] is String) {
        final uri = Uri.tryParse(f['url'] as String);
        if (uri != null && uri.scheme == 'https') urls[f['name'] as String] = uri;
      }
    }
    for (final f in manifest.files) {
      if (!urls.containsKey(f.name)) throw OfflineRegionException('Region download link missing');
    }
    return RegionRelease(id, body['label'] is String ? body['label'] as String : id, manifest, raw, body['signature'] as String, urls);
  }

  /// Finishes or undoes a swap interrupted by a crash. With [cleanStaging],
  /// also removes staging directories for versions other than [keepStaging]
  /// (partial downloads of [keepStaging] are kept so they can resume).
  Future<void> recover(String id, {String? keepStaging, bool cleanStaging = false}) async {
    // An interrupted rollback leaves the displaced version in swap/.
    final swap = _dir(id, 'swap');
    if (await swap.exists()) {
      final active = _dir(id, 'active');
      final previous = _dir(id, 'previous');
      if (!await active.exists()) {
        await swap.rename(active.path);
      } else if (!await previous.exists()) {
        await swap.rename(previous.path);
      } else {
        await swap.delete(recursive: true);
      }
    }
    final marker = _file(_dir(id), 'activating.json');
    if (await marker.exists()) {
      String? version;
      try {
        version = (jsonDecode(await marker.readAsString()) as Map)['version'] as String?;
      } catch (_) {}
      final active = _dir(id, 'active');
      final previous = _dir(id, 'previous');
      final activeVersion = await _readVersion(active);
      if (activeVersion == null || activeVersion != version) {
        // The swap did not complete: put the previous version back.
        if (await active.exists() && activeVersion == null) await active.delete(recursive: true);
        if (!await active.exists() && await previous.exists()) await previous.rename(active.path);
      }
      await marker.delete();
    }
    final staging = _dir(id, 'staging');
    if (cleanStaging && await staging.exists()) {
      await for (final entry in staging.list()) {
        final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (entry is Directory && name != keepStaging) await entry.delete(recursive: true);
      }
    }
  }

  Future<String?> _readVersion(Directory dir) async {
    try {
      final json = jsonDecode(await _file(dir, 'region.json').readAsString());
      return json is Map && json['graphVersion'] is String ? json['graphVersion'] as String : null;
    } catch (_) {
      return null;
    }
  }

  Future<InstalledRegion?> _read(String id, String which) async {
    final dir = _dir(id, which);
    try {
      final json = jsonDecode(await _file(dir, 'region.json').readAsString()) as Map;
      final manifest = RegionManifest.parse(json['manifest'] as String);
      for (final f in manifest.files) {
        if (await _file(dir, f.name).length() != f.size) return null;
      }
      return InstalledRegion(
        id: id,
        label: json['label'] as String? ?? id,
        graphVersion: manifest.graphVersion,
        bbox: manifest.bbox,
        totalBytes: manifest.totalBytes,
        installedAt: DateTime.parse(json['installedAt'] as String),
        directory: dir,
        mapTilesReady: json['mapTilesReady'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<InstalledRegion?> installed(String id) async {
    await recover(id);
    return _read(id, 'active');
  }

  Future<bool> hasPrevious(String id) async => await _read(id, 'previous') != null;

  /// Downloads, verifies and activates the latest release of [id].
  Future<InstalledRegion> install(String id, {void Function(OfflineRegionProgress)? onProgress}) async {
    if (_busy) throw OfflineRegionException('A download is already running');
    _busy = true;
    try {
      onProgress?.call(const OfflineRegionProgress(OfflineRegionPhase.checking));
      var release = await fetchRelease(id);
      final version = release.manifest.graphVersion;
      final current = await installed(id);
      if (current != null && current.graphVersion == version && current.mapTilesReady) {
        onProgress?.call(const OfflineRegionProgress(OfflineRegionPhase.done));
        return current;
      }
      if (current == null || current.graphVersion != version) {
        await recover(id, keepStaging: version, cleanStaging: true);
        final stage = _dir(id, 'staging/$version');
        await stage.create(recursive: true);
        final total = release.manifest.totalBytes;
        var already = 0;
        for (final f in release.manifest.files) {
          final done = _file(stage, f.name);
          final part = _file(stage, '${f.name}.part');
          already += await done.exists() ? await done.length() : (await part.exists() ? await part.length() : 0);
        }
        final free = await _freeSpace(stage);
        if (free != null && free < 2 * (total - already)) {
          throw OfflineRegionException('Not enough storage. Free up ${_mb(2 * (total - already) - free)} and try again.');
        }
        var received = already;
        for (final f in release.manifest.files) {
          release = await _downloadFile(id, release, stage, f, (delta) {
            received += delta;
            onProgress?.call(OfflineRegionProgress(OfflineRegionPhase.downloadingGraph, received: received, total: total));
          });
        }
        onProgress?.call(const OfflineRegionProgress(OfflineRegionPhase.installing));
        await _file(stage, 'region.json').writeAsString(jsonEncode({
          'graphVersion': version,
          'label': release.label,
          'manifest': release.manifestRaw,
          'signature': release.signature,
          'installedAt': DateTime.now().toUtc().toIso8601String(),
          'mapTilesReady': false,
        }), flush: true);
        await _activate(id, version);
      }
      final tiles = mapTiles;
      if (tiles != null) {
        await tiles.download(id, release.manifest.bbox, (fraction) {
          onProgress?.call(OfflineRegionProgress(OfflineRegionPhase.downloadingMap, mapFraction: fraction.clamp(0, 1).toDouble()));
        });
        await _markMapTiles(id, true);
      }
      onProgress?.call(const OfflineRegionProgress(OfflineRegionPhase.done));
      return (await _read(id, 'active'))!;
    } on FileSystemException catch (error) {
      // ENOSPC is 28 on Linux/Android and iOS/macOS; 112 on Windows.
      final code = error.osError?.errorCode;
      if (code == 28 || code == 112) {
        throw OfflineRegionException('Not enough storage. Free up some space and try again.');
      }
      rethrow;
    } finally {
      _busy = false;
    }
  }

  String _mb(int bytes) => '${(bytes / (1024 * 1024)).ceil()} MB';

  Future<RegionRelease> _downloadFile(
    String id,
    RegionRelease release,
    Directory stage,
    RegionFile file,
    void Function(int delta) onBytes,
  ) async {
    final done = _file(stage, file.name);
    final part = _file(stage, '${file.name}.part');
    if (await done.exists()) {
      if (await done.length() == file.size && await _sha256(done) == file.sha256) return release;
      await done.delete();
    }
    var refreshed = false;
    for (var attempt = 0; attempt < 4; attempt++) {
      var offset = await part.exists() ? await part.length() : 0;
      if (offset > file.size) {
        await part.delete();
        offset = 0;
      }
      if (offset < file.size) {
        final request = http.Request('GET', release.urls[file.name]!);
        if (offset > 0) request.headers['Range'] = 'bytes=$offset-';
        final http.StreamedResponse response;
        try {
          response = await _client.send(request).timeout(const Duration(seconds: 30));
        } on TimeoutException {
          throw OfflineRegionException('Download timed out. Check your connection and try again.');
        } on SocketException {
          throw OfflineRegionException('Download interrupted. It will resume when you try again.');
        }
        if (response.statusCode == 400 || response.statusCode == 401 || response.statusCode == 403) {
          // Signed URL expired: fetch fresh links for the same version once.
          await response.stream.drain<void>();
          if (refreshed) throw OfflineRegionException('Download link expired. Please try again.');
          final fresh = await fetchRelease(id);
          if (fresh.manifest.graphVersion != release.manifest.graphVersion) {
            throw OfflineRegionException('A newer region version was published. Please try again.');
          }
          release = fresh;
          refreshed = true;
          continue;
        }
        if (response.statusCode == 416) {
          await response.stream.drain<void>();
          await part.delete();
          onBytes(-offset);
          continue;
        }
        if (response.statusCode != 200 && response.statusCode != 206) {
          await response.stream.drain<void>();
          throw OfflineRegionException('Download failed (${response.statusCode}). Please try again.');
        }
        final append = response.statusCode == 206 && offset > 0 && _rangeStartsAt(response, offset);
        if (!append && offset > 0) onBytes(-offset);
        final sink = part.openWrite(mode: append ? FileMode.append : FileMode.write);
        var written = append ? offset : 0;
        try {
          await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
            written += chunk.length;
            if (written > file.size) throw OfflineRegionException('Region download is larger than expected');
            sink.add(chunk);
            onBytes(chunk.length);
          }
        } on TimeoutException {
          throw OfflineRegionException('Download stalled. It will resume when you try again.');
        } on http.ClientException {
          throw OfflineRegionException('Download interrupted. It will resume when you try again.');
        } finally {
          await sink.flush();
          await sink.close();
        }
        if (written < file.size) {
          throw OfflineRegionException('Download interrupted. It will resume when you try again.');
        }
      }
      if (await _sha256(part) != file.sha256) {
        await part.delete();
        onBytes(-file.size);
        throw OfflineRegionException('Region download was corrupted and has been discarded. Please try again.');
      }
      await part.rename(done.path);
      return release;
    }
    throw OfflineRegionException('Download failed. Please try again.');
  }

  bool _rangeStartsAt(http.StreamedResponse response, int offset) {
    final range = response.headers['content-range'];
    final match = range == null ? null : RegExp(r'^bytes (\d+)-').firstMatch(range);
    return match != null && int.parse(match.group(1)!) == offset;
  }

  Future<String> _sha256(File file) async =>
      (await crypto.sha256.bind(file.openRead()).first).toString();

  Future<void> _activate(String id, String version) async {
    final marker = _file(_dir(id), 'activating.json');
    final active = _dir(id, 'active');
    final previous = _dir(id, 'previous');
    final stage = _dir(id, 'staging/$version');
    await marker.writeAsString(jsonEncode({'version': version}), flush: true);
    if (await previous.exists()) await previous.delete(recursive: true);
    if (await active.exists()) await active.rename(previous.path);
    await stage.rename(active.path);
    await marker.delete();
  }

  Future<void> _markMapTiles(String id, bool ready) async {
    final file = _file(_dir(id, 'active'), 'region.json');
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    json['mapTilesReady'] = ready;
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(json), flush: true);
    await temp.rename(file.path);
  }

  /// Restores the previous version. Map tiles are refreshed on next install.
  Future<InstalledRegion> rollback(String id) async {
    await recover(id);
    final previous = _dir(id, 'previous');
    final active = _dir(id, 'active');
    if (await _read(id, 'previous') == null) throw OfflineRegionException('No previous version to restore');
    final swap = _dir(id, 'swap');
    if (await swap.exists()) await swap.delete(recursive: true);
    if (await active.exists()) await active.rename(swap.path);
    await previous.rename(active.path);
    if (await swap.exists()) await swap.rename(previous.path);
    return (await _read(id, 'active'))!;
  }

  Future<void> remove(String id) async {
    await mapTiles?.remove(id);
    final dir = _dir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
