import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/home/server_rider_home.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/app_theme.dart';
import 'package:saurimart_rider/shared/widgets/shell_background.dart';

class _Session implements RiderSession {
  bool authenticated = true;
  bool fail = true;
  bool expireOnNextLoad = false;
  String? failingPath;
  bool missingAvailable = false;
  bool missingBalance = false;
  int profileRequests = 0;

  @override
  bool get signedIn => authenticated;

  @override
  Future<dynamic> get(String path) async {
    if (path == failingPath) {
      throw RiderApiException(
        'Unavailable',
        statusCode: 404,
        requestId: 'req_test123',
      );
    }
    if (path == '/rider/me') {
      profileRequests++;
      if (expireOnNextLoad) {
        authenticated = false;
        throw RiderApiException('Session expired', statusCode: 401);
      }
      if (fail) throw RiderApiException('Unavailable', statusCode: 503);
      return {'name': 'Ama', 'country': 'GH', 'kyc_status': 'PENDING'};
    }
    return switch (path) {
      '/rider/wallet' => {
        'currency': 'GHS',
        if (!missingAvailable) 'available': 0,
        if (!missingBalance) 'balance': 0,
        'min_withdrawal': 100,
        'transactions': [],
      },
      '/rider/me/stats/weekly' => {
        'earnings': [0, 0, 0, 0, 0, 0, 0],
      },
      _ => {'data': []},
    };
  }

  @override
  Future<void> logout() async {
    authenticated = false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('signed-in riders can open settings', (tester) async {
    final session = _Session()..fail = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: ServerRiderHome(session: session),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Account'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(
      find.text('Manage your app, account and preferences.'),
      findsOneWidget,
    );
  });
  testWidgets('wallet schema errors log field presence without values', (
    tester,
  ) async {
    final session = _Session()
      ..fail = false
      ..missingAvailable = true
      ..missingBalance = true;
    final messages = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };
    addTearDown(() => debugPrint = original);
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: ServerRiderHome(session: session),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      messages,
      contains(
        '[Rider home] Wallet contract: available=absent; balance field absent.',
      ),
    );
  });
  testWidgets('a failed endpoint is logged safely and its reference is shown', (
    tester,
  ) async {
    final session = _Session()
      ..fail = false
      ..failingPath = '/rider/me/reviews';
    final messages = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };
    addTearDown(() => debugPrint = original);
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: ServerRiderHome(session: session),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      messages,
      contains(
        '[Rider home] /rider/me/reviews failed (HTTP 404, reference req_test123).',
      ),
    );
    expect(find.textContaining('Reference: req_test123'), findsOneWidget);
  });
  testWidgets('an authenticated session loads account data on first attempt', (
    tester,
  ) async {
    final session = _Session()..fail = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: ServerRiderHome(session: session),
      ),
    );
    await tester.pumpAndSettle();
    expect(session.profileRequests, 1);
    expect(find.text('Welcome back,'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'retry after a failed home load is synchronous and loads account data',
    (tester) async {
      final session = _Session();
      await tester.pumpWidget(
        MaterialApp(
          theme: riderTheme,
          home: ServerRiderHome(session: session),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);
      session.fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(session.profileRequests, 2);
      expect(find.text('Welcome back,'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an expired session presents sign in instead of retrying', (
    tester,
  ) async {
    final session = _Session()..expireOnNextLoad = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: ServerRiderHome(session: session),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Please sign in again'), findsOneWidget);
    expect(find.byType(ShellCornerPattern), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/brand/session-expired.webp',
      ),
      findsOneWidget,
    );
    expect(find.text('Sign in'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('session expiry during refresh clears displayed account data', (
    tester,
  ) async {
    final session = _Session()..fail = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: ServerRiderHome(session: session),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Welcome back,'), findsOneWidget);
    session.expireOnNextLoad = true;
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('Please sign in again'), findsOneWidget);
    expect(find.text('Welcome back,'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
