import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/profile/rider_profile.dart';
import 'package:saurimart_rider/services/rider_app_config.dart';

void main() {
  test('only an explicitly active valid maintenance record enables maintenance', () {
    final base = {'features': <String, dynamic>{}, 'releases': <String, dynamic>{}};
    final active = RiderAppConfig.parse({...base, 'maintenance': {'active': true, 'ends_at': '2026-12-03T15:00:00Z'}}, platform: 'android', installedBuild: 1);
    expect(active.maintenance?.expectedEnd, DateTime.utc(2026, 12, 3, 15));
    expect(RiderAppConfig.parse({...base, 'maintenance': {'active': false}}, platform: 'android', installedBuild: 1).maintenance, isNull);
    expect(RiderAppConfig.parse({...base, 'maintenance': {'active': true, 'ends_at': 'bad'}}, platform: 'android', installedBuild: 1).maintenance, isNull);
  });
  final response = {
    'features': {'referrals': false, 'reviews': false, 'tickets': false},
    'releases': {
      'android': {
        'latest_build': 12,
        'store_url': 'https://play.google.com/store/apps/details?id=example',
      },
    },
  };
  test(
    'flags and updates are interpreted per platform and installed build',
    () {
      final config = RiderAppConfig.parse(
        response,
        platform: 'android',
        installedBuild: 11,
      );
      expect(config.referrals, isFalse);
      expect(config.reviews, isFalse);
      expect(config.tickets, isFalse);
      expect(config.updateUrl?.host, 'play.google.com');
      expect(
        RiderAppConfig.parse(
          response,
          platform: 'android',
          installedBuild: 12,
        ).updateUrl,
        isNull,
      );
      expect(
        RiderAppConfig.parse(
          response,
          platform: 'ios',
          installedBuild: 1,
        ).updateUrl,
        isNull,
      );
      expect(
        RiderAppConfig.parse(
          response,
          platform: 'android',
          installedBuild: null,
        ).updateUrl,
        isNull,
      );
    },
  );
  test('invalid update links are not shown', () {
    final config = RiderAppConfig.parse(
      {
        'features': {},
        'releases': {
          'android': {'latest_build': 2, 'store_url': 'javascript:alert(1)'},
        },
      },
      platform: 'android',
      installedBuild: 1,
    );
    expect(config.updateUrl, isNull);
    expect(config.referrals, isTrue);
  });
  testWidgets('account shows update and hides disabled features', (
    tester,
  ) async {
    final config = RiderAppConfig.parse(
      response,
      platform: 'android',
      installedBuild: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: RiderProfile(appConfig: config)),
        ),
      ),
    );
    expect(find.text('A new version is available'), findsOneWidget);
    expect(find.text('Reviews'), findsNothing);
    expect(find.text('Raise a Ticket'), findsNothing);
    expect(find.text('Refer a Friend, Earn Rewards'), findsNothing);
    expect(find.text('Chat with Support'), findsOneWidget);
  });
}
