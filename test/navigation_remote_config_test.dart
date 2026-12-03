import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:saurimart_rider/features/navigation/navigation_remote_config.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class MemoryStore implements NavigationConfigStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

void main() {
  final on = {'saurimart': true, 'google': false, 'practice': true, 'offline': true, 'ttlSeconds': 300};
  var now = DateTime.utc(2026, 12, 2, 8);

  test('uses and caches a fresh answer, reusing it within its TTL', () async {
    final store = MemoryStore();
    var calls = 0;
    final config = NavigationRemoteConfig(fetch: () async { calls++; return on; }, store: store, clock: () => now);
    final features = await config.load();
    expect(features.saurimart, isTrue);
    expect(features.google, isFalse);
    expect(jsonDecode(store.value!)['config']['saurimart'], isTrue);
    await config.load();
    expect(calls, 1);
    now = now.add(const Duration(minutes: 6));
    await config.load();
    expect(calls, 2);
  });

  test('uses a cached answer under 24 hours old when offline', () async {
    final store = MemoryStore()
      ..value = jsonEncode({'fetchedAt': now.subtract(const Duration(hours: 23)).toIso8601String(), 'config': on});
    final config = NavigationRemoteConfig(fetch: () async => throw Exception('offline'), store: store, clock: () => now);
    expect((await config.load()).saurimart, isTrue);
  });

  test('turns everything off without a recent answer', () async {
    final stale = MemoryStore()
      ..value = jsonEncode({'fetchedAt': now.subtract(const Duration(hours: 25)).toIso8601String(), 'config': on});
    Future<Object?> fail() async => throw Exception('offline');
    final features = await NavigationRemoteConfig(fetch: fail, store: stale, clock: () => now).load();
    expect([features.saurimart, features.google, features.practice, features.offline], everyElement(isFalse));
    expect((await NavigationRemoteConfig(fetch: fail, store: MemoryStore(), clock: () => now).load()).saurimart, isFalse);
    final future = MemoryStore()
      ..value = jsonEncode({'fetchedAt': now.add(const Duration(days: 2)).toIso8601String(), 'config': on});
    expect((await NavigationRemoteConfig(fetch: fail, store: future, clock: () => now).load()).saurimart, isFalse);
  });

  test('parses strictly: only literal true enables a feature', () {
    final features = NavigationFeatures.fromJson({'saurimart': 'true', 'google': 1, 'offline': true});
    expect(features.saurimart, isFalse);
    expect(features.google, isFalse);
    expect(features.offline, isTrue);
    expect(NavigationFeatures.fromJson('nope').saurimart, isFalse);
  });

  test('maps a NAV_DISABLED refusal to NavigationDisabledException', () async {
    final post = navigationPost((path, body) async =>
        throw RiderApiException('Service request failed (403).', statusCode: 403, code: 'NAV_DISABLED'));
    await expectLater(post('/rider/nav/v1/route', {}), throwsA(isA<NavigationDisabledException>()));
    final other = navigationPost((path, body) async =>
        throw RiderApiException('Service request failed (503).', statusCode: 503));
    await expectLater(other('/rider/nav/v1/route', {}), throwsA(isA<RiderApiException>()));
  });
}
