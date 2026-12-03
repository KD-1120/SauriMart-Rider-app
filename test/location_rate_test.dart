import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:saurimart_rider/services/rider_services.dart';

void main() {
  test('on duty: one fix per 15 s or 20 m', () {
    final android = riderLocationSettings(android: true, guidance: false) as AndroidSettings;
    expect(android.intervalDuration, const Duration(seconds: 15));
    expect(android.distanceFilter, 20);
    final apple = riderLocationSettings(android: false, guidance: false) as AppleSettings;
    expect(apple.distanceFilter, 20);
  });

  test('guiding: about one fix a second with no distance filter', () {
    final android = riderLocationSettings(android: true, guidance: true) as AndroidSettings;
    expect(android.intervalDuration, const Duration(seconds: 1));
    expect(android.distanceFilter, 0);
    expect(android.accuracy, LocationAccuracy.bestForNavigation);
    expect(android.foregroundNotificationConfig, isNotNull, reason: 'keeps the on-duty service notification');
    final apple = riderLocationSettings(android: false, guidance: true) as AppleSettings;
    expect(apple.distanceFilter, 0);
    expect(apple.activityType, ActivityType.automotiveNavigation);
  });

  test('guidance rate is reference counted and never goes negative', () {
    final worker = RiderLocationWorker.instance;
    expect(worker.guidanceRate, isFalse);
    worker.beginGuidance();
    worker.beginGuidance();
    worker.endGuidance();
    expect(worker.guidanceRate, isTrue);
    worker.endGuidance();
    worker.endGuidance();
    expect(worker.guidanceRate, isFalse);
  });
}
