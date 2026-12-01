import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class RiderApiException implements Exception {
  RiderApiException(this.message, {this.statusCode, this.code});
  final String message;
  final int? statusCode;
  final String? code;
  @override
  String toString() => message;
}

class RiderSession {
  RiderSession._();
  static final instance = RiderSession._();
  static const baseUrl = String.fromEnvironment(
    'DELIVERY_API_URL',
    defaultValue: 'https://delivery.saurimart.com',
  );
  final _storage = const FlutterSecureStorage();
  String? _access;
  String? _refresh;
  Future<void>? _refreshing;
  bool get signedIn => _access != null && _refresh != null;

  Future<bool> restore() async {
    try {
      _access = await _storage.read(key: 'rider_access');
      _refresh = await _storage.read(key: 'rider_refresh');
    } catch (_) {
      return false;
    }
    return signedIn;
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RiderApiException(
        'Request failed (${response.statusCode}). Please try again.',
        statusCode: response.statusCode,
      );
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<String> login(String email, String password) async =>
      (await _post('/rider/auth/login', {
            'email': email,
            'password': password,
          }))['otp_token']
          as String;
  Future<Map<String, dynamic>> publicPost(
    String path,
    Map<String, dynamic> body,
  ) => _post(path, body);
  Future<void> verifyRegistration(String token, String code) async => _save(
    await _post('/rider/auth/verify-registration', {
      'verify_token': token,
      'otp': code,
    }),
  );

  Future<void> saveOnboardingProgress(String country, int page) async {
    await _storage.write(
      key: 'rider_onboarding',
      value: jsonEncode({'country': country, 'page': page}),
    );
  }

  Future<({String country, int page})?> readOnboardingProgress() async {
    try {
      final encoded = await _storage.read(key: 'rider_onboarding');
      if (encoded == null) return null;
      final data = jsonDecode(encoded);
      if (data is! Map ||
          !const ['GH', 'NG'].contains(data['country']) ||
          data['page'] is! int ||
          (data['page'] as int) < 0 ||
          (data['page'] as int) > 6) {
        return null;
      }
      return (country: data['country'] as String, page: data['page'] as int);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearOnboardingProgress() =>
      _storage.delete(key: 'rider_onboarding');
  Future<void> verify(String token, String code) async => _save(
    await _post('/rider/auth/verify-login', {'otp_token': token, 'otp': code}),
  );
  Future<void> _save(Map<String, dynamic> data) async {
    final access = data['access_token'] as String;
    final refresh = data['refresh_token'] as String;
    await _storage.write(key: 'rider_refresh', value: refresh);
    await _storage.write(key: 'rider_access', value: access);
    _access = access;
    _refresh = refresh;
  }

  Future<void> _rotate() async {
    if (_refresh == null) {
      throw RiderApiException('Please sign in again.', statusCode: 401);
    }
    try {
      await _save(
        await _post('/rider/auth/refresh', {'refresh_token': _refresh}),
      );
    } on RiderApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) await clear();
      rethrow;
    }
  }

  Future<void> patch(String path, Map<String, dynamic> body) async {
    await request('PATCH', path, body: body);
  }

  Future<dynamic> get(String path) => request('GET', path);
  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      request('POST', path, body: body);

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    Future<http.Response> send() async {
      final request = http.Request(method, Uri.parse('$baseUrl$path'));
      request.headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_access',
      });
      if (body != null) request.body = jsonEncode(body);
      final client = http.Client();
      try {
        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 15));
        return await http.Response.fromStream(response)
            .timeout(const Duration(seconds: 15));
      } finally {
        client.close();
      }
    }

    if (!signedIn) {
      throw RiderApiException('Please sign in to go online.', statusCode: 401);
    }
    final initialAccess = _access;
    var response = await send();
    if (response.statusCode == 401) {
      if (_access == initialAccess) {
        final refresh = _refreshing ??= _rotate();
        try {
          await refresh;
        } finally {
          if (identical(_refreshing, refresh)) _refreshing = null;
        }
      }
      response = await send();
      if (response.statusCode == 401) await clear();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? code;
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['code'] is String) {
          code = body['code'] as String;
        }
      } catch (_) {
        /* Error bodies are not necessarily JSON. */
      }
      throw RiderApiException(
        'Service request failed (${response.statusCode}).',
        statusCode: response.statusCode,
        code: code,
      );
    }
    if (response.body.trim().isEmpty) return null;
    return jsonDecode(response.body);
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    await _storage.delete(key: 'rider_access');
    await _storage.delete(key: 'rider_refresh');
    await clearOnboardingProgress();
  }

  Future<void> logout() async {
    try {
      if (_access != null) {
        await http
            .post(
              Uri.parse('$baseUrl/rider/auth/logout'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $_access',
              },
              body: '{}',
            )
            .timeout(const Duration(seconds: 5));
      }
    } finally {
      await clear();
    }
  }
}

class LocationAccess {
  static Future<void> request() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw RiderApiException(
        'Location tracking is available on Android and iOS.',
      );
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw RiderApiException('Turn on device location services to go online.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw RiderApiException(
        'Location permission is required. Enable it in device settings.',
      );
    }
    if (permission != LocationPermission.always) {
      throw RiderApiException(
        'Allow location all the time in device settings to receive deliveries while the app is in the background.',
      );
    }
  }
}

class RiderLocationWorker {
  RiderLocationWorker._();
  static final instance = RiderLocationWorker._();
  StreamSubscription<Position>? _subscription;
  DateTime? _lastSent;
  bool _sending = false;
  Future<void>? _pendingSend;
  bool get active => _subscription != null;
  Future<void> start(void Function(Object) onError) async {
    if (active) return;
    await LocationAccess.request();
    await RiderSession.instance.patch('/rider/status', {'online': true});
    final LocationSettings settings = Platform.isAndroid
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 20,
            intervalDuration: const Duration(seconds: 15),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'SauriMart Rider is online',
              notificationText:
                  'Your location is shared while you are on duty.',
              enableWakeLock: true,
            ),
          )
        : AppleSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 20,
            activityType: ActivityType.automotiveNavigation,
            pauseLocationUpdatesAutomatically: false,
            showBackgroundLocationIndicator: true,
          );
    try {
      _subscription = Geolocator.getPositionStream(locationSettings: settings)
          .listen(
            (position) {
              if (_sending ||
                  (_lastSent != null &&
                      DateTime.now().difference(_lastSent!) <
                          const Duration(seconds: 15))) {
                return;
              }
              _sending = true;
              _lastSent = DateTime.now();
              _pendingSend = () async {
                try {
                  final payload = <String, dynamic>{
                    'lat': position.latitude,
                    'lng': position.longitude,
                    if (position.heading >= 0 && position.heading <= 360)
                      'heading': position.heading,
                    if (position.speed >= 0) 'speed': position.speed,
                    if (position.accuracy >= 0 && position.accuracy <= 10000)
                      'accuracy_m': position.accuracy,
                    'timestamp': position.timestamp.toUtc().toIso8601String(),
                  };
                  for (var attempt = 0; ; attempt++) {
                    try {
                      await RiderSession.instance.patch(
                        '/rider/location',
                        payload,
                      );
                      break;
                    } catch (error) {
                      final status = error is RiderApiException
                          ? error.statusCode
                          : null;
                      final retryable =
                          status == null || status == 429 || status >= 500;
                      if (!retryable || attempt >= 2 || !active) rethrow;
                      await Future<void>.delayed(
                        Duration(seconds: 2 << attempt),
                      );
                      if (!active) break;
                    }
                  }
                } catch (error) {
                  onError(error);
                  if (!RiderSession.instance.signedIn) {
                    await stop();
                  }
                } finally {
                  _sending = false;
                }
              }();
            },
            onError: (Object error) async {
              try {
                await stop();
              } catch (_) {
                /* The local stream is already stopped. */
              }
              onError(error);
            },
          );
    } catch (_) {
      await RiderSession.instance.patch('/rider/status', {'online': false});
      rethrow;
    }
  }

  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    // Wait for any in-flight location update before marking the rider offline.
    // Do not await from inside the update itself.
    if (_sending && RiderSession.instance.signedIn) await _pendingSend;
    if (RiderSession.instance.signedIn) {
      await RiderSession.instance.patch('/rider/status', {'online': false});
    }
  }
}
