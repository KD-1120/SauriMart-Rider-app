import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Low-data mode: the rider's switch for using less mobile data.
///
/// When on, background refreshes run less often (pushes still refresh at
/// once), proof-of-delivery photos are smaller, the pre-guidance route
/// preview is skipped and the available-deliveries map starts as a list.
/// Location updates are unchanged: dispatch and the customer rely on them.
class LowDataMode {
  LowDataMode._();
  static const _key = 'settings.low_data_mode';
  static final enabled = ValueNotifier<bool>(false);

  static bool get on => enabled.value;

  static Future<void> load() async {
    try {
      enabled.value = (await SharedPreferences.getInstance()).getBool(_key) ?? false;
    } catch (_) {
      // Stays off; the switch in Settings can still turn it on.
    }
  }

  static Future<void> set(bool value) async {
    enabled.value = value;
    await (await SharedPreferences.getInstance()).setBool(_key, value);
  }

  /// A refresh interval, three times longer in low-data mode.
  static Duration poll(Duration normal) => on ? normal * 3 : normal;

  /// Camera capture settings for proof photos.
  static ({int quality, double maxWidth}) get photo =>
      on ? (quality: 55, maxWidth: 1024) : (quality: 80, maxWidth: 1600);
}
