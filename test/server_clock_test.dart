import 'dart:io' show HttpDate;

import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/features/notifications/sauri_notification.dart';
import 'package:saurimart_rider/features/notifications/sauri_push_service.dart';
import 'package:saurimart_rider/services/server_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ServerClock.reset();
  });
  tearDown(ServerClock.reset);

  group('ServerClock', () {
    test('learns a fast device clock from the Date header', () {
      final device = DateTime.utc(2026, 12, 16, 9, 0, 0);
      // The server is 90 seconds behind the device.
      final server = device.subtract(const Duration(seconds: 90));
      ServerClock.observe(
        HttpDate.format(server),
        sentAt: device,
        receivedAt: device.add(const Duration(milliseconds: 200)),
      );
      expect(ServerClock.offset.inSeconds, closeTo(-90, 1));
      // An offer the server says ends in 30 s ends 30 s from now on the device.
      final expiry = ServerClock.toDevice(
        server.add(const Duration(seconds: 30)),
      );
      expect(expiry.difference(device).inSeconds, closeTo(30, 1));
    });

    test('ignores sub-second noise and slow requests', () {
      final device = DateTime.utc(2026, 12, 16, 9);
      ServerClock.observe(
        HttpDate.format(device),
        sentAt: device,
        receivedAt: device.add(const Duration(milliseconds: 300)),
      );
      expect(ServerClock.offset, Duration.zero);

      ServerClock.observe(
        HttpDate.format(device.add(const Duration(minutes: 5))),
        sentAt: device,
        receivedAt: device.add(const Duration(seconds: 30)),
      );
      expect(ServerClock.offset, Duration.zero);

      ServerClock.observe('not a date', sentAt: device, receivedAt: device);
      expect(ServerClock.offset, Duration.zero);
    });

    test('restores the saved offset on a cold start', () async {
      SharedPreferences.setMockInitialValues({
        'server_clock_offset_ms': 120000,
      });
      await ServerClock.restore();
      expect(ServerClock.offset, const Duration(minutes: 2));
    });

    test('offer expiry from a push follows the server clock', () {
      ServerClock.record(const Duration(minutes: -2));
      final serverExpiry = DateTime.utc(2026, 12, 16, 9, 1);
      final offer = SauriNotification.fromPush(
        data: {
          'type': 'delivery_offer',
          'delivery_id': 'd1',
          'expires_at': serverExpiry.toIso8601String(),
        },
      );
      expect(
        offer.expiresAt!.toUtc(),
        serverExpiry.add(const Duration(minutes: 2)),
      );
    });

    test('payload round trip does not shift the send time twice', () {
      ServerClock.record(const Duration(minutes: 3));
      final sent = DateTime.utc(2026, 12, 16, 9);
      final first = SauriNotification.fromPush(
        data: {'type': 'delivery_offer', 'timeout_secs': '30'},
        sentAt: sent,
      );
      final again = SauriNotification.fromPush(
        data: first.toPayload(),
        sentAt: DateTime.parse(first.toPayload()['sent_at']!),
      );
      expect(again.createdAt, first.createdAt);
      expect(again.expiresAt, first.expiresAt);
    });
  });

  group('offerHasEnded', () {
    final now = DateTime(2026, 12, 16, 9);
    SauriNotification offer(String id, DateTime expires) => SauriNotification(
      id: 'n-$id-${expires.millisecondsSinceEpoch}',
      type: 'delivery_offer',
      title: 'New delivery',
      body: '',
      createdAt: expires.subtract(const Duration(seconds: 30)),
      data: {'delivery_id': id},
      expiresAt: expires,
    );

    test('keeps live and unknown offers', () {
      final known = [offer('d1', now.add(const Duration(seconds: 10)))];
      expect(SauriPushService.offerHasEnded('d1', known, now), isFalse);
      expect(SauriPushService.offerHasEnded('d2', known, now), isFalse);
      expect(SauriPushService.offerHasEnded('', known, now), isFalse);
    });

    test('clears expired offers', () {
      final known = [offer('d1', now.subtract(const Duration(seconds: 1)))];
      expect(SauriPushService.offerHasEnded('d1', known, now), isTrue);
    });

    test('a re-sent offer counts, not the older one', () {
      final known = [
        offer('d1', now.subtract(const Duration(minutes: 2))),
        offer('d1', now.add(const Duration(seconds: 20))),
      ];
      expect(SauriPushService.offerHasEnded('d1', known, now), isFalse);
    });

    test('clears an offer that went to another rider', () {
      final known = [
        offer('d1', now.add(const Duration(seconds: 20))),
        SauriNotification(
          id: 'lost',
          type: 'delivery_revoked',
          title: 'Taken',
          body: '',
          createdAt: now,
          data: const {'delivery_id': 'd1'},
        ),
      ];
      expect(SauriPushService.offerHasEnded('d1', known, now), isTrue);
    });
  });
}
