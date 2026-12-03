import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saurimart_rider/features/navigation/offline/offline_region_manager.dart';

const stamp = '20261201030000';

class Server {
  Server(this.graph, {this.valhalla = '3.5.1', this.version = stamp});
  List<int> graph;
  String valhalla, version;
  late SimpleKeyPair keys;
  late String publicKey;
  final requests = <http.BaseRequest>[];
  int apiCalls = 0;

  /// Bytes to send before dropping the connection (null = full body).
  int? cutAfter;
  bool expireNext = false;
  bool corrupt = false;
  bool badSignature = false;

  Future<void> init() async {
    keys = await Ed25519().newKeyPair();
    publicKey = base64.encode((await keys.extractPublicKey()).bytes);
  }

  Future<Object?> api(String path) async {
    apiCalls++;
    if (path == '/rider/nav/offline/regions') {
      return {'regions': [{'id': 'accra', 'label': 'Greater Accra'}]};
    }
    final manifest = jsonEncode({
      'schema': 1, 'region': 'accra', 'graphVersion': version, 'valhalla': valhalla,
      'bbox': [-0.5, 5.45, 0.15, 5.9],
      'files': [{'name': 'accra-graph.tar', 'size': graph.length, 'sha256': crypto.sha256.convert(graph).toString()}],
    });
    final signed = await Ed25519().sign(utf8.encode(manifest), keyPair: keys);
    final sig = signed.bytes.toList();
    if (badSignature) sig[0] ^= 1;
    return {
      'id': 'accra', 'label': 'Greater Accra', 'manifest': manifest, 'signature': base64.encode(sig),
      'files': [{'name': 'accra-graph.tar', 'url': 'https://storage.example/accra-graph.tar?sig=$apiCalls'}],
    };
  }

  MockClient get client => MockClient.streaming((request, _) async {
    requests.add(request);
    if (expireNext) {
      expireNext = false;
      return http.StreamedResponse(Stream.value(utf8.encode('ExpiredToken')), 400);
    }
    final body = corrupt ? List<int>.filled(graph.length, 7) : graph;
    final range = request.headers['Range'];
    var start = 0;
    if (range != null) start = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
    var slice = body.sublist(start);
    if (cutAfter != null) {
      slice = slice.sublist(0, cutAfter!.clamp(0, slice.length));
      cutAfter = null;
    }
    return http.StreamedResponse(
      Stream.value(slice),
      range == null ? 200 : 206,
      headers: range == null ? {} : {'content-range': 'bytes $start-${body.length - 1}/${body.length}'},
    );
  });
}

class FakeTiles implements OfflineMapTiles {
  int downloads = 0, removals = 0;
  bool fail = false;
  @override
  Future<void> download(String regionId, List<double> bbox, void Function(double) onProgress) async {
    downloads++;
    onProgress(0.5);
    if (fail) throw OfflineRegionException('Offline map download stopped. Please try again.');
    onProgress(1);
  }

  @override
  Future<void> remove(String regionId) async => removals++;
}

void main() {
  late Directory root;
  late Server server;
  late FakeTiles tiles;
  final graph = List<int>.generate(50000, (i) => i % 251);

  OfflineRegionManager manager({int? freeBytes, String? key}) => OfflineRegionManager(
    root: root,
    api: server.api,
    publicKey: key ?? server.publicKey,
    client: server.client,
    freeSpace: (_) async => freeBytes,
    mapTiles: tiles,
  );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('nav_regions_test');
    server = Server(List.of(graph));
    await server.init();
    tiles = FakeTiles();
  });
  tearDown(() => root.delete(recursive: true));

  test('installs a verified region and its map tiles', () async {
    final progress = <OfflineRegionProgress>[];
    final installed = await manager().install('accra', onProgress: progress.add);
    expect(installed.graphVersion, stamp);
    expect(installed.mapTilesReady, isTrue);
    expect(await File('${installed.directory.path}/accra-graph.tar').readAsBytes(), graph);
    expect(progress.last.phase, OfflineRegionPhase.done);
    expect(progress.map((p) => p.fraction), orderedEquals([...progress.map((p) => p.fraction)]..sort()));
    expect(tiles.downloads, 1);
  });

  test('resumes an interrupted download with a Range request', () async {
    server.cutAfter = 20000;
    await expectLater(manager().install('accra'), throwsA(isA<OfflineRegionException>()));
    final part = File('${root.path}/accra/staging/$stamp/accra-graph.tar.part');
    expect(await part.length(), 20000);
    final installed = await manager().install('accra');
    expect(server.requests.last.headers['Range'], 'bytes=20000-');
    expect(await File('${installed.directory.path}/accra-graph.tar').readAsBytes(), graph);
  });

  test('discards a download whose checksum does not match', () async {
    server.corrupt = true;
    await expectLater(
      manager().install('accra'),
      throwsA(isA<OfflineRegionException>().having((e) => e.message, 'message', contains('corrupted'))),
    );
    expect(await File('${root.path}/accra/staging/$stamp/accra-graph.tar.part').exists(), isFalse);
    expect(await manager().installed('accra'), isNull);
  });

  test('refuses a bad signature, a wrong key and an unsupported engine version', () async {
    server.badSignature = true;
    await expectLater(manager().install('accra'), throwsA(isA<OfflineRegionException>()));
    server.badSignature = false;
    final other = base64.encode((await (await Ed25519().newKeyPair()).extractPublicKey()).bytes);
    await expectLater(manager(key: other).install('accra'), throwsA(isA<OfflineRegionException>()));
    server.valhalla = '3.6.0';
    await expectLater(manager().install('accra'), throwsA(isA<OfflineRegionException>()));
    expect(server.requests, isEmpty);
  });

  test('stops before downloading when storage is short', () async {
    await expectLater(
      manager(freeBytes: 1000).install('accra'),
      throwsA(isA<OfflineRegionException>().having((e) => e.message, 'message', contains('storage'))),
    );
    expect(server.requests, isEmpty);
  });

  test('refreshes an expired signed URL for the same version', () async {
    server.expireNext = true;
    final installed = await manager().install('accra');
    expect(installed.graphVersion, stamp);
    expect(server.requests.map((r) => r.url.queryParameters['sig']).toSet().length, 2);
  });

  test('keeps the previous version and restores it on rollback', () async {
    await manager().install('accra');
    server
      ..graph = List<int>.generate(30000, (i) => (i * 7) % 256)
      ..version = '20261208030000';
    final updated = await manager().install('accra');
    expect(updated.graphVersion, '20261208030000');
    expect(await manager().hasPrevious('accra'), isTrue);
    final restored = await manager().rollback('accra');
    expect(restored.graphVersion, stamp);
    expect(await File('${restored.directory.path}/accra-graph.tar').readAsBytes(), graph);
  });

  test('recovers from a crash in the middle of activation', () async {
    await manager().install('accra');
    // Simulate a crash after active/ moved to previous/ but before staging moved in.
    final base = '${root.path}/accra';
    await Directory('$base/active').rename('$base/previous');
    await Directory('$base/staging/20261208030000').create(recursive: true);
    await File('$base/activating.json').writeAsString(jsonEncode({'version': '20261208030000'}));
    final recovered = await manager().installed('accra');
    expect(recovered?.graphVersion, stamp);
    expect(await File('$base/activating.json').exists(), isFalse);
  });

  test('keeps the graph when map tiles fail and retries only the tiles', () async {
    tiles.fail = true;
    await expectLater(manager().install('accra'), throwsA(isA<OfflineRegionException>()));
    final graphOnly = await manager().installed('accra');
    expect(graphOnly?.mapTilesReady, isFalse);
    tiles.fail = false;
    final requestsBefore = server.requests.length;
    final installed = await manager().install('accra');
    expect(installed.mapTilesReady, isTrue);
    expect(server.requests.length, requestsBefore);
  });

  test('remove deletes the graph and the map tiles', () async {
    await manager().install('accra');
    await manager().remove('accra');
    expect(await manager().installed('accra'), isNull);
    expect(tiles.removals, 1);
  });

  test('accepts a manifest signed by build-region-package.sh (OpenSSL)', () async {
    // Produced with: openssl genpkey -algorithm ed25519; openssl pkeyutl -sign
    // -rawin; openssl pkey -pubout -outform DER (SubjectPublicKeyInfo form).
    const manifest = '{"schema":1,"region":"accra","graphVersion":"20261201030000","valhalla":"3.5.1",'
        '"bbox":[-0.5,5.45,0.15,5.9],"files":[{"name":"accra-graph.tar","size":3,'
        '"sha256":"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"}]}';
    const signature = 'tPH5nqAJnPUS2n5xcFDZwkV5SwekTRSByE/g+BozCALUvF/bGkpaqLfYUsZ0hlbVmOfTgkftjHBwNSuwSCj7CA==';
    const publicKey = 'MCowBQYDK2VwAyEASDoOkAP5p51vBHq691cptT2ZW2aR7nz9F3EbnQLWHOI=';
    expect(crypto.sha256.convert(utf8.encode(manifest)).toString(),
        '0cb2e9e864c3794638349f4b8b7eb5161e7d7dde3e73875f684e9cb3e4a8a8e8');
    final regions = OfflineRegionManager(
      root: root,
      publicKey: publicKey,
      api: (_) async => {
        'label': 'Greater Accra', 'manifest': manifest, 'signature': signature,
        'files': [{'name': 'accra-graph.tar', 'url': 'https://storage.example/a'}],
      },
    );
    final release = await regions.fetchRelease('accra');
    expect(release.manifest.files.single.size, 3);
    final tampered = OfflineRegionManager(
      root: root,
      publicKey: publicKey,
      api: (_) async => {
        'manifest': manifest.replaceFirst('"size":3', '"size":4'), 'signature': signature,
        'files': [{'name': 'accra-graph.tar', 'url': 'https://storage.example/a'}],
      },
    );
    await expectLater(tampered.fetchRelease('accra'), throwsA(isA<OfflineRegionException>()));
  });
}
