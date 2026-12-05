import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/auth/rider_auth_code.dart';
import 'package:saurimart_rider/features/auth/rider_social_sign_in.dart';
import 'package:saurimart_rider/services/rider_services.dart';

String _jwt(String sub) =>
    'h.${base64Url.encode(utf8.encode(jsonEncode({'sub': sub}))).replaceAll('=', '')}.s';

class _Identity implements SocialIdentity {
  int googleCalls = 0;
  @override
  bool get appleSupported => false;
  @override
  Future<SocialCredential?> apple() async => null;
  @override
  Future<SocialCredential?> google() async {
    googleCalls++;
    return const SocialCredential('GOOGLE', 'google-id-token');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('parses each social sign-in outcome and stores tokens when signed in', () async {
    final requests = <(String, Map)>[];
    final responses = <Map<String, dynamic>>[
      {'status': 'email_required', 'signup_token': 'st', 'email': 'ama@example.com', 'name': 'Ama'},
      {'status': 'mfa_required', 'otp_token': 'ot', 'method': 'totp'},
      {'status': 'authenticated', 'access_token': _jwt('rider-1'), 'refresh_token': 'r'},
    ];
    final session = RiderSession(client: MockClient((request) async {
      requests.add((request.url.path, jsonDecode(request.body) as Map));
      return http.Response(jsonEncode(responses.removeAt(0)), 200);
    }));
    final first = await session.socialSignIn('GOOGLE', 'tok');
    expect(first, isA<SocialEmailRequired>().having((r) => r.email, 'email', 'ama@example.com'));
    expect(await session.socialSignIn('APPLE', 'tok', nonce: 'n'), isA<SocialSecondFactor>());
    expect(session.signedIn, isFalse);
    expect(await session.socialSignIn('GOOGLE', 'tok'), isA<SocialSignedIn>());
    expect(session.signedIn, isTrue);
    expect(session.riderId, 'rider-1');
    expect(requests[0].$1, '/rider/auth/social');
    expect(requests[0].$2, {'provider': 'GOOGLE', 'id_token': 'tok'});
    expect(requests[1].$2['nonce'], 'n');
  });

  test('a missing phone surfaces the PHONE_REQUIRED code', () async {
    final session = RiderSession(client: MockClient((_) async => http.Response(
      jsonEncode({'message': 'Add your phone number', 'code': 'PHONE_REQUIRED'}), 400,
    )));
    await expectLater(
      session.socialComplete('st', 'ama@example.com', '123456'),
      throwsA(isA<RiderApiException>().having((e) => e.code, 'code', 'PHONE_REQUIRED')),
    );
  });

  testWidgets('a new Google rider confirms email, then adds a phone without a new code', (tester) async {
    final calls = <Map<String, dynamic>>[];
    final session = RiderSession(client: MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      calls.add({'path': request.url.path, ...body});
      return switch (request.url.path) {
        '/rider/auth/social' => http.Response(jsonEncode({'status': 'email_required', 'signup_token': 'st', 'email': 'ama@example.com'}), 200),
        '/rider/auth/social/email' => http.Response(jsonEncode({'sent': true}), 200),
        _ when body['phone'] == null => http.Response(jsonEncode({'code': 'PHONE_REQUIRED', 'message': 'x'}), 400),
        _ => http.Response(jsonEncode({'status': 'mfa_required', 'otp_token': 'ot'}), 200),
      };
    }));
    final identity = _Identity();
    await tester.pumpWidget(MaterialApp(home: Builder(
      builder: (context) => Scaffold(body: Center(child: FilledButton(
        onPressed: () => runSocialSignIn(context, apple: false, identity: identity, session: session),
        child: const Text('Go'),
      ))),
    )));
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm your email'), findsOneWidget);
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Verification code'), '123456');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Create your rider account'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Phone number'), '0241234567');
    await tester.pump();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    final complete = calls.where((c) => c['path'] == '/rider/auth/social/complete').toList();
    expect(complete, hasLength(2));
    expect(complete.last, containsPair('phone', '+233241234567'));
    expect(complete.last, containsPair('country', 'GH'));
    expect(complete.last['otp'], complete.first['otp'], reason: 'same code reused after PHONE_REQUIRED');
    // The account had an authenticator app, so 2FA comes next.
    expect(find.byType(RiderVerifyCode), findsOneWidget);
  });
}
