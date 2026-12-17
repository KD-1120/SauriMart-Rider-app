import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/widgets/sauri_error_kind.dart';
import 'package:saurimart_rider/shared/widgets/sauri_error_state.dart';

void main() {
  test('classifies failures without calling every server error offline', () {
    expect(
      classifySauriError(const SocketException('network'), offline: true),
      SauriErrorKind.offline,
    );
    expect(
      classifySauriError(const SocketException('dns'), offline: false),
      SauriErrorKind.server,
    );
    expect(
      classifySauriError(TimeoutException('slow'), offline: false),
      SauriErrorKind.timeout,
    );
    expect(
      classifySauriError(
        RiderApiException('down', statusCode: 503),
        offline: false,
      ),
      SauriErrorKind.server,
    );
    expect(
      classifySauriError(
        RiderApiException('maintenance', statusCode: 503, code: 'MAINTENANCE'),
        offline: false,
      ),
      SauriErrorKind.maintenance,
    );
    expect(
      classifySauriError(
        RiderApiException('expired', statusCode: 401),
        offline: false,
      ),
      SauriErrorKind.sessionExpired,
    );
    expect(
      classifySauriError(
        RiderApiException('forbidden', statusCode: 403),
        offline: false,
      ),
      SauriErrorKind.account,
    );
    expect(
      classifySauriError(const FormatException('profile'), offline: false),
      SauriErrorKind.account,
    );
  });
  testWidgets(
    'error state provides retry and sign out and disables both while loading',
    (tester) async {
      var retries = 0;
      var signOuts = 0;
      Widget screen(bool loading) => MaterialApp(
        home: SauriErrorState(
          heading: "We can't load your account",
          description: 'Please try again.',
          actionLabel: 'Retry',
          loading: loading,
          onAction: () => retries++,
          onSignOut: () => signOuts++,
        ),
      );
      await tester.pumpWidget(screen(false));
      await tester.tap(find.text('Retry'));
      await tester.tap(find.text('Sign out'));
      expect(retries, 1);
      expect(signOuts, 1);
      await tester.pumpWidget(screen(true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
    },
  );
  testWidgets('timeout design shows its artwork and retains both actions', (tester) async {
    var retries = 0;
    var signOuts = 0;
    await tester.pumpWidget(MaterialApp(home: SauriErrorState(
      heading: SauriErrorKind.timeout.heading,
      description: SauriErrorKind.timeout.description,
      actionLabel: SauriErrorKind.timeout.action,
      timeoutDesign: true,
      onAction: () => retries++,
      onSignOut: () => signOuts++,
    )));
    expect(find.text('Request timed out'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.tap(find.text('Sign out'));
    expect(retries, 1);
    expect(signOuts, 1);
  });
}
