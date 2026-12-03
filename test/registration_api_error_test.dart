import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:saurimart_rider/features/auth/rider_registration.dart';
import 'package:saurimart_rider/services/rider_services.dart';

void main() {
  test('duplicate account response directs the rider to sign in', () {
    final error = riderPublicApiError(
      http.Response(
        '{"statusCode":400,"message":"A rider with this phone or email already exists"}',
        400,
      ),
    );
    expect(registrationErrorMessage(error), contains('already exists'));
    expect(registrationErrorMessage(error), contains('signing in'));
  });

  test('rate limits use the server retry time when available', () {
    final error = riderPublicApiError(
      http.Response('{"retryAfterSeconds":90}', 429),
    );
    expect(registrationErrorMessage(error), contains('2 minutes'));
    final unknown = riderPublicApiError(http.Response('{}', 429));
    expect(registrationErrorMessage(unknown), contains('try again later'));
  });

  test('server errors show a safe reference, not the response body', () {
    final error = riderPublicApiError(
      http.Response('{"message":"internal secret","requestId":"req_123"}', 500),
    );
    expect(registrationErrorMessage(error), contains('req_123'));
    expect(registrationErrorMessage(error), isNot(contains('internal secret')));
  });

  test('uncertain network errors do not encourage duplicate signups', () {
    expect(
      registrationErrorMessage(TimeoutException('timeout')),
      contains('try signing in'),
    );
  });
}
