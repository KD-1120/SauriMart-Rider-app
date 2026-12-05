import 'package:flutter_test/flutter_test.dart';
import 'package:saurimart_rider/shared/low_data_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('low-data mode persists and stretches polls and shrinks photos', () async {
    SharedPreferences.setMockInitialValues({});
    await LowDataMode.load();
    expect(LowDataMode.on, isFalse);
    expect(LowDataMode.poll(const Duration(seconds: 15)), const Duration(seconds: 15));
    expect(LowDataMode.photo.quality, 80);

    await LowDataMode.set(true);
    expect(LowDataMode.poll(const Duration(seconds: 15)), const Duration(seconds: 45));
    expect(LowDataMode.photo, (quality: 55, maxWidth: 1024.0));

    LowDataMode.enabled.value = false;
    await LowDataMode.load();
    expect(LowDataMode.on, isTrue, reason: 'restored from storage');
    await LowDataMode.set(false);
  });
}
