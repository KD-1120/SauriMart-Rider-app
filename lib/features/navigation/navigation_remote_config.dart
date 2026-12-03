import 'dart:convert';

import 'package:saurimart_navigation/saurimart_navigation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/rider_services.dart';

/// Navigation features the server currently allows for this rider and build.
/// Each one is usable only when its build flag is also set.
class NavigationFeatures {
  const NavigationFeatures({
    required this.saurimart,
    required this.google,
    required this.practice,
    required this.offline,
    this.ttl = const Duration(minutes: 5),
  });

  static const off = NavigationFeatures(
    saurimart: false,
    google: false,
    practice: false,
    offline: false,
  );

  final bool saurimart, google, practice, offline;
  final Duration ttl;

  /// Strict parse: anything but literal true is off.
  factory NavigationFeatures.fromJson(Object? json) {
    if (json is! Map) return off;
    final ttlSeconds = json['ttlSeconds'];
    return NavigationFeatures(
      saurimart: json['saurimart'] == true,
      google: json['google'] == true,
      practice: json['practice'] == true,
      offline: json['offline'] == true,
      ttl: Duration(
        seconds: ttlSeconds is int ? ttlSeconds.clamp(30, 3600) : 300,
      ),
    );
  }

  Map<String, Object> toJson() => {
    'saurimart': saurimart,
    'google': google,
    'practice': practice,
    'offline': offline,
    'ttlSeconds': ttl.inSeconds,
  };
}

abstract interface class NavigationConfigStore {
  Future<String?> read();
  Future<void> write(String value);
}

class DeviceNavigationConfigStore implements NavigationConfigStore {
  static const key = 'rider_nav_config';
  // Created on use: constructing it throws where no platform is registered,
  // and callers already treat read/write failures as "no cache".
  @override
  Future<String?> read() async => SharedPreferencesAsync().getString(key);
  @override
  Future<void> write(String value) async => SharedPreferencesAsync().setString(key, value);
}

typedef NavigationConfigFetch = Future<Object?> Function();
typedef RiderPost = Future<dynamic> Function(String path, Map<String, dynamic> body);

/// Wraps an authenticated post for the routing provider: a NAV_DISABLED
/// refusal (remote kill switch) becomes [NavigationDisabledException], which
/// the guidance view shows as paused rather than as a retryable failure.
RiderPost navigationPost([RiderPost? post]) {
  final send = post ?? RiderSession.instance.post;
  return (path, body) async {
    try {
      return await send(path, body);
    } on RiderApiException catch (error) {
      if (error.code == 'NAV_DISABLED') {
        NavigationRemoteConfig.instance.invalidate();
        throw const NavigationDisabledException();
      }
      rethrow;
    }
  };
}

/// Remote kill switch for rider navigation.
///
/// A successful fetch is used and cached. When the server cannot be reached,
/// a cached answer up to [maxStale] old is used. Otherwise every feature is
/// off and the rider is offered their maps app instead.
class NavigationRemoteConfig {
  NavigationRemoteConfig({
    NavigationConfigFetch? fetch,
    NavigationConfigStore? store,
    DateTime Function()? clock,
  }) : _fetch = fetch ?? _defaultFetch,
       _store = store ?? DeviceNavigationConfigStore(),
       _clock = clock ?? DateTime.now;

  static final instance = NavigationRemoteConfig();
  static const maxStale = Duration(hours: 24);

  final NavigationConfigFetch _fetch;
  final NavigationConfigStore _store;
  final DateTime Function() _clock;
  NavigationFeatures? _fresh;
  DateTime? _freshAt;

  static Future<Object?> _defaultFetch() async {
    await RiderSession.loadAppBuild();
    return RiderSession.instance.get('/rider/nav/config');
  }

  /// Drops the in-memory answer, e.g. after a NAV_DISABLED refusal.
  void invalidate() {
    _fresh = null;
    _freshAt = null;
  }

  Future<NavigationFeatures> load() async {
    final now = _clock();
    final fresh = _fresh, freshAt = _freshAt;
    if (fresh != null &&
        freshAt != null &&
        now.difference(freshAt) < fresh.ttl &&
        !now.isBefore(freshAt)) {
      return fresh;
    }
    try {
      final features = NavigationFeatures.fromJson(await _fetch());
      _fresh = features;
      _freshAt = now;
      try {
        await _store.write(
          jsonEncode({
            'fetchedAt': now.toUtc().toIso8601String(),
            'config': features.toJson(),
          }),
        );
      } catch (_) {
        // A cache write failure must not hide a fresh answer.
      }
      return features;
    } catch (_) {
      return _cached(now);
    }
  }

  Future<NavigationFeatures> _cached(DateTime now) async {
    try {
      final raw = await _store.read();
      if (raw == null) return NavigationFeatures.off;
      final json = jsonDecode(raw);
      if (json is! Map) return NavigationFeatures.off;
      final fetchedAt = DateTime.tryParse('${json['fetchedAt']}');
      if (fetchedAt == null ||
          fetchedAt.isAfter(now.add(const Duration(minutes: 5))) ||
          now.difference(fetchedAt) > maxStale) {
        return NavigationFeatures.off;
      }
      return NavigationFeatures.fromJson(json['config']);
    } catch (_) {
      return NavigationFeatures.off;
    }
  }
}
