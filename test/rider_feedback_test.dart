import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/services/rider_services.dart';
import 'package:saurimart_rider/shared/app_theme.dart';
import 'package:saurimart_rider/shared/rider_feedback.dart';

void main() {
  test('maps sign-in and network errors without exposing status codes', () {
    expect(
      riderErrorMessage(
        RiderApiException('Request failed (401)', statusCode: 401),
        unauthorized: 'Check your email and password.',
      ),
      'Check your email and password.',
    );
    expect(
      riderErrorMessage(TimeoutException('secret')),
      'Check your internet connection and try again.',
    );
    expect(
      riderErrorMessage(
        RiderApiException('Request failed (503)', statusCode: 503),
      ),
      'The service is temporarily unavailable. Please try again.',
    );
  });

  testWidgets('notice uses branded presentation and can be dismissed', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: riderTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showRiderNotice(
                context,
                type: RiderNoticeType.error,
                title: 'Could not sign in',
                message: 'Check your email and password.',
              ),
              child: const Text('Show'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();
    expect(find.text('Could not sign in'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Check your email and password.'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss message'));
    await tester.pumpAndSettle();
    expect(find.text('Could not sign in'), findsNothing);
  });
}
