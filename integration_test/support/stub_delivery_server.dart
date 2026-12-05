import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// A small in-process stand-in for delivery-service, for smoke tests that go
/// through real HTTP. It serves sign-in, token refresh and the endpoints the
/// home screen loads; anything else is a JSON 404 so gaps show up as errors.
class StubDeliveryServer {
  StubDeliveryServer._(this._server) {
    _server.listen(_handle);
  }

  final HttpServer _server;

  /// Every request received: method, path and Authorization header.
  final requests = <({String method, String path, String? auth})>[];

  /// When true, the next authorised request gets a 401 so the client refreshes.
  bool expireNextAccess = false;
  int _tokenGeneration = 0;

  /// Extra or replacement routes, keyed by "METHOD /path".
  final routes = <String, Object? Function(Map<String, dynamic> body)>{};

  static Future<StubDeliveryServer> start({int port = 0}) async =>
      StubDeliveryServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, port));

  Uri get uri => Uri.parse('http://${_server.address.address}:${_server.port}');

  Future<void> close() => _server.close(force: true);

  static String _jwt(String sub, int generation) {
    String part(Object value) => base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    return '${part({'alg': 'none'})}.${part({'sub': sub, 'gen': generation})}.sig';
  }

  Map<String, dynamic> _tokens() {
    _tokenGeneration++;
    return {
      'access_token': _jwt('rider-smoke', _tokenGeneration),
      'refresh_token': 'refresh-$_tokenGeneration',
    };
  }

  String get currentAccess => _jwt('rider-smoke', _tokenGeneration);

  Object? _defaultRoute(String key, Map<String, dynamic> body) => switch (key) {
    'POST /rider/auth/login' => {'otp_token': 'otp-smoke', 'method': 'email'},
    'POST /rider/auth/verify-login' => body['otp'] == '123456' ? _tokens() : const _Status(401, 'Invalid code'),
    'POST /rider/auth/refresh' => body['refresh_token'] == 'refresh-$_tokenGeneration' ? _tokens() : const _Status(401, 'Expired'),
    'GET /rider/me' => {
      'id': 'rider-smoke', 'name': 'Ama Mensah', 'email': 'ama@example.com', 'phone': '+233241234567',
      'country': 'GH', 'kyc_status': 'APPROVED', 'vehicle_type': 'MOTORCYCLE', 'email_verified': true,
    },
    'GET /rider/wallet' => {'currency': 'GHS', 'balance': '31.15', 'available': '31.15', 'min_withdrawal': 100, 'transactions': []},
    'GET /rider/me/stats/weekly' => {'earnings': [0, 0, 0, 0, 0, 0, 0]},
    'GET /rider/deliveries/available' => {'data': []},
    'GET /rider/me/deliveries' => {'data': []},
    'GET /rider/me/reviews' => {'data': []},
    'GET /rider/app-config' => <String, dynamic>{},
    'GET /rider/settings' => {'sosPhone': '+233302000000', 'minWithdrawal': 100, 'currency': 'GHS'},
    _ => null,
  };

  Future<void> _handle(HttpRequest request) async {
    final auth = request.headers.value(HttpHeaders.authorizationHeader);
    final path = request.uri.path;
    requests.add((method: request.method, path: path, auth: auth));
    final raw = await utf8.decodeStream(request);
    Map<String, dynamic> body = const {};
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) body = decoded;
      } on FormatException {
        // Treated as an empty body.
      }
    }
    final key = '${request.method} $path';
    Object? result;
    if (auth != null && !path.startsWith('/rider/auth/')) {
      if (expireNextAccess || auth != 'Bearer $currentAccess') {
        expireNextAccess = false;
        result = const _Status(401, 'Token expired');
      }
    }
    result ??= routes.containsKey(key) ? routes[key]!(body) : _defaultRoute(key, body);
    result ??= const _Status(404, 'Not found');
    final status = result is _Status ? result.code : 200;
    final payload = result is _Status ? {'message': result.message, 'statusCode': result.code} : result;
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(payload));
    await request.response.close();
  }
}

class _Status {
  const _Status(this.code, this.message);
  final int code;
  final String message;
}

/// Sends every request to [target] instead of its own host, so a session
/// built for the production URL talks to the stub over real HTTP.
class RedirectingClient extends http.BaseClient {
  RedirectingClient(this.target);
  final Uri target;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final url = request.url.replace(scheme: target.scheme, host: target.host, port: target.port);
    final copy = http.Request(request.method, url)
      ..headers.addAll(request.headers)
      ..followRedirects = request.followRedirects;
    if (request is http.Request) copy.bodyBytes = request.bodyBytes;
    return _inner.send(copy);
  }

  @override
  void close() => _inner.close();
}
