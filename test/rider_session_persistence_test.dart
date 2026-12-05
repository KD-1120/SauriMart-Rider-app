import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';
import 'package:saurimart_rider/features/onboarding/rider_launch.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class FailingStorage extends FlutterSecureStorage {
  const FailingStorage();
  @override
  Future<String?> read({
    required String key,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw StateError('Secure storage unavailable');
  }
}

class FailingDeletionStorage extends FlutterSecureStorage {
  const FailingDeletionStorage();

  @override
  Future<void> delete({
    required String key,
    AndroidOptions? aOptions,
    AppleOptions? iOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw StateError('Secure storage unavailable');
  }
}

class HomeSession extends RiderSession {
  @override
  Future<dynamic> get(String path) async => switch (path) {
    '/rider/me' => {'name': 'Rider', 'country': 'GH'},
    '/rider/wallet' => {
      'currency': 'GHS',
      'available': 0,
      'min_withdrawal': 100,
      'transactions': [],
    },
    '/rider/me/stats/weekly' => {
      'earnings': [0, 0, 0, 0, 0, 0, 0],
    },
    _ => {'data': []},
  };
}

Future<void> waitForLaunch(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 200 && target.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'verified login survives a new session and sign out removes it',
    () async {
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({
            'access_token': 'access-token',
            'refresh_token': 'refresh-token',
          }),
          200,
        ),
      );
      final first = RiderSession(client: client);
      await first.verify('otp-token', '123456');
      final restarted = RiderSession();
      expect(await restarted.restore(), isTrue);
      expect(restarted.signedIn, isTrue);
      await restarted.clear();
      expect(await RiderSession().restore(), isFalse);
      client.close();
    },
  );

  test('existing saved tokens are migrated and can be restored', () async {
    FlutterSecureStorage.setMockInitialValues({
      'rider_access': 'old-access',
      'rider_refresh': 'old-refresh',
    });
    expect(await RiderSession().restore(), isTrue);
    expect(await RiderSession().restore(), isTrue);
    await RiderSession().clear();
    expect(await RiderSession().restore(), isFalse);
  });

  test('malformed stored sessions and legacy tokens are cleared', () async {
    for (final corrupted in [
      '{broken',
      'null',
      '{}',
      '{"access":"","refresh":"r"}',
      '{"access":"a","refresh":42}',
    ]) {
      FlutterSecureStorage.setMockInitialValues({
        'rider_session': corrupted,
        'rider_access': 'stale-access',
        'rider_refresh': 'stale-refresh',
        'rider_onboarding': '{"country":"GH","page":2}',
      });
      final session = RiderSession();
      expect(await session.restore(), isFalse);
      expect(session.signedIn, isFalse);
      expect(await RiderSession().restore(), isFalse);
      expect(await session.readOnboardingProgress(), isNull);
    }
  });

  test(
    'a storage failure while clearing corruption remains retryable',
    () async {
      FlutterSecureStorage.setMockInitialValues({'rider_session': '{broken'});
      await expectLater(
        RiderSession(storage: const FailingDeletionStorage()).restore(),
        throwsStateError,
      );
      expect(await RiderSession().restore(), isFalse);
    },
  );

  testWidgets('a corrupted session returns to welcome', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'rider_session': '{broken'});
    await tester.pumpWidget(
      MaterialApp(home: RiderLaunch(session: RiderSession())),
    );
    await tester.pump(const Duration(seconds: 2));
    await waitForLaunch(tester, find.byType(RiderWelcome));
    expect(find.byType(RiderWelcome), findsOneWidget);
  });

  testWidgets('saved session returns to the home screen', (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      'rider_session': jsonEncode({'access': 'access', 'refresh': 'refresh'}),
    });
    await tester.pumpWidget(
      MaterialApp(home: RiderLaunch(session: HomeSession())),
    );
    await tester.pump(const Duration(seconds: 2));
    await waitForLaunch(tester, find.byType(ServerRiderHome));
    expect(find.byType(ServerRiderHome), findsOneWidget);
  });

  testWidgets('storage failure offers a retry instead of signing out', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderLaunch(
          session: RiderSession(storage: const FailingStorage()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await waitForLaunch(tester, find.text('Unable to restore your session'));
    expect(find.text('Unable to restore your session'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(RiderWelcome), findsNothing);
  });
}
