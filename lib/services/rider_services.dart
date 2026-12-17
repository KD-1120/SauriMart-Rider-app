import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'server_clock.dart';

class RiderApiException implements Exception {
  RiderApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.requestId,
    this.retryAfterSeconds,
    this.details,
  });
  final String message;
  final int? statusCode;
  final String? code;
  final String? requestId;
  final int? retryAfterSeconds;

  /// Numeric and boolean fields of a coded error body, such as `distance_m`.
  final Map<String, dynamic>? details;
  /// The server refused this because rider maintenance is on.
  bool get isMaintenance => statusCode == 503 && code == 'MAINTENANCE';

  @override
  String toString() => message;
}

/// Extracts known, safe API errors without displaying arbitrary server output.
RiderApiException riderPublicApiError(http.Response response) {
  Object? body;
  try {
    body = jsonDecode(response.body);
  } on FormatException {
    // Proxies may return HTML or an empty response.
  }
  final data = body is Map ? body : const {};
  final message = data['message'];
  final requestId = data['requestId'] ?? response.headers['x-request-id'];
  final retryValue =
      data['retryAfterSeconds'] ?? response.headers['retry-after'];
  final retrySeconds = retryValue is int
      ? retryValue
      : int.tryParse('$retryValue');
  final duplicate =
      message is String &&
      message == 'A rider with this phone or email already exists';
  return RiderApiException(
    duplicate
        ? message
        : 'Request failed (${response.statusCode}). Please try again.',
    statusCode: response.statusCode,
    retryAfterSeconds:
        retrySeconds != null && retrySeconds > 0 && retrySeconds <= 86400
        ? retrySeconds
        : null,
    requestId:
        requestId is String &&
            RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(requestId)
        ? requestId
        : null,
    code: data['code'] is String && RegExp(r'^[A-Z_]{1,40}$').hasMatch(data['code'] as String)
        ? data['code'] as String
        : null,
  );
}

/// Outcome of signing in with Google or Apple (`POST /rider/auth/social`).
sealed class SocialSignInResult {
  const SocialSignInResult();
}

/// Signed in; the session holds the tokens.
class SocialSignedIn extends SocialSignInResult {
  const SocialSignedIn();
}

/// The account has an authenticator app: answer [otpToken] with its code.
class SocialSecondFactor extends SocialSignInResult {
  const SocialSecondFactor(this.otpToken);
  final String otpToken;
}

/// No account is linked yet: confirm an email address with a code, then
/// finish with [RiderSession.socialComplete].
class SocialEmailRequired extends SocialSignInResult {
  const SocialEmailRequired(this.signupToken, {this.email, this.name});
  final String signupToken;
  final String? email, name;
}

/// The second-factor challenge returned by the password step of sign-in.
class RiderLoginChallenge {
  const RiderLoginChallenge(this.token, {this.authenticator = false});
  final String token;

  /// True when the rider must enter an authenticator-app (or recovery) code
  /// instead of an emailed one.
  final bool authenticator;
}

class RiderSession {
  RiderSession({FlutterSecureStorage? storage, this._client})
    : _storage = storage ?? const FlutterSecureStorage();
  static final instance = RiderSession();

  /// Fires whenever any request is refused for maintenance, so the home
  /// screen can reload the app config and show the maintenance screen.
  static final maintenanceSignals = StreamController<void>.broadcast();

  /// Platform build number (Android versionCode / iOS CFBundleVersion), sent
  /// as X-App-Build so the server can switch features off for old builds.
  static int? appBuild;

  /// "version+build", sent as X-App-Version; the server stores it with each
  /// policy acceptance as evidence of what the rider saw.
  static String? appVersion;
  static Future<void>? _appBuildLoad;
  static Future<void> loadAppBuild() => _appBuildLoad ??= () async {
    try {
      final info = await PackageInfo.fromPlatform();
      final build = int.tryParse(info.buildNumber);
      if (build != null && build > 0) appBuild = build;
      if (info.version.isNotEmpty) {
        appVersion = info.buildNumber.isEmpty
            ? info.version
            : '${info.version}+${info.buildNumber}';
      }
    } catch (_) {
      // Unknown build: the server treats it as below any minimum build.
    }
  }();

  static const baseUrl = String.fromEnvironment(
    'DELIVERY_API_URL',
    defaultValue: 'https://delivery.saurimart.com',
  );
  final FlutterSecureStorage _storage;
  final http.Client? _client;
  static const _sessionKey = 'rider_session';
  static const _deliveryRecoveryKey = 'rider_delivery_recovery';
  static const _supportEmailKey = 'rider_support_email';
  String? _access;
  String? _refresh;
  Future<void>? _refreshing;
  bool get signedIn => _access != null && _refresh != null;

  /// Told the signed-in rider's id (null after sign-out), for crash reports.
  static void Function(String? riderId)? identityListener;
  void _announceIdentity() {
    try {
      identityListener?.call(riderId);
    } catch (_) {
      // Diagnostics must never affect the session.
    }
  }

  String? get riderId {
    try {
      final parts = _access?.split('.');
      if (parts == null || parts.length != 3) return null;
      final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final id = claims is Map ? claims['sub'] : null;
      return id is String && id.isNotEmpty ? id : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDeliveryRecovery(Map<String, dynamic> value) async {
    final id = riderId;
    if (id == null || !signedIn) return;
    await _storage.write(key: _deliveryRecoveryKey, value: jsonEncode({'rider': id, 'data': value}));
  }

  Future<Map<String, dynamic>?> readDeliveryRecovery() async {
    final id = riderId;
    if (id == null || !signedIn) return null;
    try {
      final raw = await _storage.read(key: _deliveryRecoveryKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['rider'] != id || decoded['data'] is! Map) return null;
      return Map<String, dynamic>.from(decoded['data'] as Map);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearDeliveryRecovery() => _storage.delete(key: _deliveryRecoveryKey);

  Future<void> saveSupportEmail(String email) async {
    final id = riderId;
    if (id == null || !signedIn) return;
    await _storage.write(key: _supportEmailKey, value: jsonEncode({'rider': id, 'email': email}));
  }

  Future<String?> readSupportEmail() async {
    try {
      final id = riderId;
      if (id == null || !signedIn) return null;
      final raw = await _storage.read(key: _supportEmailKey);
      if (raw == null) return null;
      final data = jsonDecode(raw);
      final email = data is Map && data['rider'] == id ? data['email'] : null;
      if (email is! String || !RegExp(r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9.-]*[A-Za-z0-9])?$").hasMatch(email)) return null;
      return email;
    } catch (_) { return null; }
  }

  Future<bool> restore() async {
    final encoded = await _storage.read(key: _sessionKey);
    if (encoded != null) {
      Object? data;
      try {
        data = jsonDecode(encoded);
      } on FormatException {
        await clear();
        return false;
      }
      if (data is! Map ||
          data['access'] is! String ||
          data['refresh'] is! String ||
          (data['access'] as String).isEmpty ||
          (data['refresh'] as String).isEmpty) {
        await clear();
        return false;
      }
      _access = data['access'] as String;
      _refresh = data['refresh'] as String;
      _announceIdentity();
      return true;
    }
    final access = await _storage.read(key: 'rider_access');
    final refresh = await _storage.read(key: 'rider_refresh');
    if (access == null ||
        access.isEmpty ||
        refresh == null ||
        refresh.isEmpty) {
      _access = null;
      _refresh = null;
      return false;
    }
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({'access': access, 'refresh': refresh}),
    );
    _access = access;
    _refresh = refresh;
    _announceIdentity();
    return true;
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response =
        await (_client?.post(
                  Uri.parse('$baseUrl$path'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode(body),
                ) ??
                http.post(
                  Uri.parse('$baseUrl$path'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode(body),
                ))
            .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw riderPublicApiError(response);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<String> login(String email, String password) async =>
      (await loginChallenge(email, password)).token;

  /// Password step of sign-in. The server then challenges the second factor:
  /// an emailed code, or the authenticator app when the rider enrolled one.
  Future<RiderLoginChallenge> loginChallenge(String email, String password) async {
    final body = await _post('/rider/auth/login', {
      'email': email,
      'password': password,
    });
    return RiderLoginChallenge(
      body['otp_token'] as String,
      authenticator: body['method'] == 'totp',
    );
  }

  /// Keeps fresh tokens the service returned for this device, e.g. after
  /// turning off 2FA ends every other session. Ignores bodies without them.
  Future<void> adoptTokens(Object? body) async {
    if (body is Map<String, dynamic> &&
        body['access_token'] is String &&
        body['refresh_token'] is String) {
      await _save(body);
    }
  }

  /// Signs in with a Google or Apple ID token, verified by delivery-service.
  Future<SocialSignInResult> socialSignIn(String provider, String idToken, {String? nonce}) async {
    final body = await _post('/rider/auth/social', {
      'provider': provider,
      'id_token': idToken,
      'nonce': ?nonce,
    });
    return _socialResult(body);
  }

  Future<SocialSignInResult> _socialResult(Map<String, dynamic> body) async {
    switch (body['status']) {
      case 'email_required':
        return SocialEmailRequired(
          body['signup_token'] as String,
          email: body['email'] as String?,
          name: body['name'] as String?,
        );
      case 'mfa_required':
        return SocialSecondFactor(body['otp_token'] as String);
      default:
        await _save(body);
        return const SocialSignedIn();
    }
  }

  /// Emails a code to [email] for a social sign-up.
  Future<void> socialRequestEmail(String signupToken, String email) =>
      _post('/rider/auth/social/email', {'signup_token': signupToken, 'email': email});

  /// Finishes a social sign-up with the emailed code. A new account needs
  /// [phone]; without it the service answers with code `PHONE_REQUIRED`
  /// and the code stays valid.
  Future<SocialSignInResult> socialComplete(
    String signupToken,
    String email,
    String otp, {
    String? phone,
    String? country,
  }) async => _socialResult(
    await _post('/rider/auth/social/complete', {
      'signup_token': signupToken,
      'email': email,
      'otp': otp,
      'phone': ?phone,
      'country': ?country,
    }),
  );

  /// Completes an authenticator challenge with a 6-digit code or a recovery code.
  Future<void> verifySecondFactor(String token, {String? otp, String? recoveryCode}) async => _save(
    await _post('/rider/auth/verify-login', {
      'otp_token': token,
      'otp': ?otp,
      'recovery_code': ?recoveryCode,
    }),
  );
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
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({'access': access, 'refresh': refresh}),
    );
    _access = access;
    _refresh = refresh;
    _announceIdentity();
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

  /// The device locale as a BCP 47 tag (e.g. en-GH), for Accept-Language.
  static String deviceLanguageTag() {
    try {
      return PlatformDispatcher.instance.locale.toLanguageTag();
    } catch (_) {
      return 'en';
    }
  }

  Future<dynamic> get(String path) => request('GET', path);
  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      request('POST', path, body: body);

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    Future<http.Response> send() async {
      final request = http.Request(method, Uri.parse('$baseUrl$path'));
      request.headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_access',
        if (appBuild != null) 'X-App-Build': '$appBuild',
        'X-App-Version': ?appVersion,
        'Accept-Language': deviceLanguageTag(),
        ...?headers,
      });
      if (body != null) request.body = jsonEncode(body);
      // An injected client (tests, the integration stub server) is shared and
      // stays open; a client made here is closed after the request.
      final client = _client ?? http.Client();
      try {
        final sentAt = DateTime.now();
        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 15));
        ServerClock.observe(
          response.headers['date'],
          sentAt: sentAt,
          receivedAt: DateTime.now(),
        );
        return await http.Response.fromStream(response)
            .timeout(const Duration(seconds: 15));
      } finally {
        if (_client == null) client.close();
      }
    }

    if (!signedIn) {
      throw RiderApiException('Please sign in to go online.', statusCode: 401);
    }
    final initialAccess = _access;
    var response = await send();
    // A wrong current password is a credential validation failure, not an
    // expired access token. Retrying it and clearing the session would sign
    // out a rider who simply mistyped their password.
    bool wrongCurrentPassword(http.Response result) {
      if (path != '/rider/auth/change-password' || result.statusCode != 401) {
        return false;
      }
      try {
        final error = jsonDecode(result.body);
        return error is Map &&
            error['message'] == 'Current password is incorrect';
      } catch (_) {
        /* Authentication errors need not be JSON. */
      }
      return false;
    }

    if (response.statusCode == 401 && !wrongCurrentPassword(response)) {
      if (_access == initialAccess) {
        final refresh = _refreshing ??= _rotate();
        try {
          await refresh;
        } finally {
          if (identical(_refreshing, refresh)) _refreshing = null;
        }
      }
      response = await send();
      if (response.statusCode == 401 && !wrongCurrentPassword(response)) {
        await clear();
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? code;
      String? requestId;
      Map<String, dynamic>? details;
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['code'] is String) {
          code = body['code'] as String;
          // Coded errors carry structured fields (distance_m, attempts_remaining,
          // retry_after_s, wait_remaining_s); keep numbers and booleans only.
          details = {
            for (final entry in body.entries)
              if (entry.key is String && (entry.value is num || entry.value is bool))
                entry.key as String: entry.value,
          };
        }
        if (body is Map && body['requestId'] is String) {
          requestId = body['requestId'] as String;
        }
      } catch (_) {
        /* Error bodies are not necessarily JSON. */
      }
      if (response.statusCode == 503 && code == 'MAINTENANCE') {
        maintenanceSignals.add(null);
      }
      throw RiderApiException(
        'Service request failed (${response.statusCode}).',
        statusCode: response.statusCode,
        code: code,
        details: details,
        requestId:
            RegExp(r'^[A-Za-z0-9_-]{1,80}$')
                .hasMatch(requestId ?? response.headers['x-request-id'] ?? '')
            ? (requestId ?? response.headers['x-request-id'])
            : null,
      );
    }
    if (response.body.trim().isEmpty) return null;
    return jsonDecode(response.body);
  }

  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _announceIdentity();
    await _storage.delete(key: 'rider_access');
    await _storage.delete(key: 'rider_refresh');
    await _storage.delete(key: _sessionKey);
    await clearDeliveryRecovery();
    await _storage.delete(key: _supportEmailKey);
    await clearOnboardingProgress();
  }

  /// Supplies this device's FCM token, so logout stops pushes to this device
  /// without affecting the rider's other devices. Set by the push service.
  static Future<String?> Function()? pushTokenProvider;

  Future<void> logout() async {
    try {
      if (_access != null) {
        String? token;
        try {
          token = await pushTokenProvider?.call();
        } catch (_) {}
        await http
            .post(
              Uri.parse('$baseUrl/rider/auth/logout'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $_access',
              },
              body: jsonEncode({'fcm_token': ?token}),
            )
            .timeout(const Duration(seconds: 5));
      }
    } finally {
      await clear();
    }
  }
}

class LocationAccess {
  /// Approximate access still permits going online, but can affect arrival and
  /// navigation. The rider can choose whether to enable precise location.
  static Future<bool> isReducedAccuracy() async =>
      await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.reduced;

  static Future<bool> isAvailable() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    return await Geolocator.isLocationServiceEnabled() &&
        await Geolocator.checkPermission() == LocationPermission.always;
  }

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

/// On duty, a fix every 15 s or 20 m keeps battery use down for dispatch
/// tracking. Turn-by-turn guidance needs about one fix a second: step advance
/// (30 m entry, 5 m exit) and voice cue timing assume it, as Ferrostar's do.
LocationSettings riderLocationSettings({
  required bool android,
  required bool guidance,
}) {
  if (android) {
    return AndroidSettings(
      accuracy: guidance
          ? LocationAccuracy.bestForNavigation
          : LocationAccuracy.high,
      distanceFilter: guidance ? 0 : 20,
      intervalDuration: guidance
          ? const Duration(seconds: 1)
          : const Duration(seconds: 15),
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'SauriMart Rider is online',
        notificationText: 'Your location is shared while you are on duty.',
        enableWakeLock: true,
      ),
    );
  }
  return AppleSettings(
    accuracy: guidance
        ? LocationAccuracy.bestForNavigation
        : LocationAccuracy.high,
    distanceFilter: guidance ? 0 : 20,
    activityType: ActivityType.automotiveNavigation,
    pauseLocationUpdatesAutomatically: false,
    showBackgroundLocationIndicator: true,
  );
}

class RiderLocationWorker {
  RiderLocationWorker._();
  static final instance = RiderLocationWorker._();
  StreamSubscription<Position>? _subscription;
  final _fixes = StreamController<Position>.broadcast();
  Stream<Position> get fixes => _fixes.stream;
  Position? _latestFix;
  Position? get latestFix => _latestFix;
  DateTime? _lastSent;
  bool _sending = false;
  Future<void>? _pendingSend;
  bool get active => _subscription != null;
  Future<void> start(void Function(Object) onError) async {
    if (active) return;
    await LocationAccess.request();
    await RiderSession.instance.patch('/rider/status', {'online': true});
    _onStreamError = (Object error) async {
      try {
        await stop();
      } catch (_) {
        /* The local stream is already stopped. */
      }
      onError(error);
    };
    try {
      _onPosition = (position) {
        _latestFix = position;
        _fixes.add(position);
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
                await RiderSession.instance.patch('/rider/location', payload);
                break;
              } catch (error) {
                final status = error is RiderApiException
                    ? error.statusCode
                    : null;
                final retryable =
                    status == null || status == 429 || status >= 500;
                if (!retryable || attempt >= 2 || !active) rethrow;
                await Future<void>.delayed(Duration(seconds: 2 << attempt));
                if (!active) break;
              }
            }
          } catch (error) {
            onError(error);
            if (!RiderSession.instance.signedIn) {
              unawaited(stop().catchError((Object _) {}));
            }
          } finally {
            _sending = false;
          }
        }();
      };
      _subscribe();
    } catch (_) {
      await RiderSession.instance.patch('/rider/status', {'online': false});
      rethrow;
    }
  }

  void Function(Position)? _onPosition;
  void Function(Object)? _onStreamError;

  /// Screens showing turn-by-turn guidance. While any is open, fixes arrive
  /// about once a second; uploads stay throttled to one per 15 s.
  int _guidanceUsers = 0;
  bool get guidanceRate => _guidanceUsers > 0;

  void _subscribe() {
    final onPosition = _onPosition!;
    final previous = _subscription;
    _subscription = Geolocator.getPositionStream(
      locationSettings: riderLocationSettings(
        android: Platform.isAndroid,
        guidance: guidanceRate,
      ),
    ).listen(onPosition, onError: _onStreamError);
    unawaited(previous?.cancel());
  }

  /// Raises the GPS rate for turn-by-turn guidance. Pair with [endGuidance].
  void beginGuidance() {
    _guidanceUsers++;
    if (_guidanceUsers == 1 && active) _subscribe();
  }

  void endGuidance() {
    if (_guidanceUsers == 0) return;
    _guidanceUsers--;
    if (_guidanceUsers == 0 && active) _subscribe();
  }

  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    _latestFix = null;
    _fixes.addError(StateError('On-duty location stopped'));
    await subscription?.cancel();
    // Wait for any in-flight location update before marking the rider offline.
    // Do not await from inside the update itself.
    if (_sending && RiderSession.instance.signedIn) await _pendingSend;
    if (RiderSession.instance.signedIn) {
      await RiderSession.instance.patch('/rider/status', {'online': false});
    }
  }
}
