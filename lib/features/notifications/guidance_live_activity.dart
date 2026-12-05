import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The iOS counterpart of the Android turn-by-turn notification: a Live
/// Activity on the Lock Screen and in the Dynamic Island
/// (ios/SauriMartLiveActivity, driven by GuidanceLiveActivityController).
class GuidanceLiveActivity {
  GuidanceLiveActivity._();
  static final instance = GuidanceLiveActivity._();

  static const _channel = MethodChannel('saurimart/live_activity');

  @visibleForTesting
  static bool? debugSupported;

  bool get supported => debugSupported ?? (!kIsWeb && Platform.isIOS);

  /// Starts the activity or updates the running one. False when the rider
  /// has turned Live Activities off or it could not be shown.
  Future<bool> show({
    required String destination,
    required String distance,
    required String instruction,
    required String detail,
    required String symbol,
    DateTime? arrival,
    bool rerouting = false,
  }) async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('show', {
            'destination': destination,
            'distance': distance,
            'instruction': instruction,
            'detail': detail,
            'maneuver': symbol,
            'arrivalEpochMs': ?arrival?.millisecondsSinceEpoch,
            'rerouting': rerouting,
          }) ??
          false;
    } catch (error) {
      debugPrint('[LiveActivity] Could not show guidance: $error');
      return false;
    }
  }

  Future<void> end() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('end');
    } catch (_) {}
  }
}

/// SF Symbol for an OSRM maneuver, for the Live Activity arrow.
String maneuverSymbol(String? type, String? modifier) {
  final m = modifier?.toLowerCase() ?? '';
  final left = m.contains('left');
  switch (type?.toLowerCase()) {
    case 'arrive':
      return 'flag.checkered';
    case 'roundabout':
    case 'rotary':
    case 'roundabout turn':
    case 'exit roundabout':
    case 'exit rotary':
      return 'arrow.triangle.turn.up.right.circle';
    case 'fork':
      return 'arrow.triangle.branch';
    case 'merge':
      return 'arrow.triangle.merge';
  }
  if (m == 'uturn' || m == 'u-turn') return 'arrow.uturn.down';
  if (m.startsWith('slight')) return left ? 'arrow.up.left' : 'arrow.up.right';
  if (m.contains('left')) return 'arrow.turn.up.left';
  if (m.contains('right')) return 'arrow.turn.up.right';
  return 'arrow.up';
}
