import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Sound and vibration for an incoming delivery request while the app is
/// open. In the background the system plays the same ringtone through the
/// notification channel (Android) or the APNs `sound` (iOS).
abstract class SauriAlertPlayer {
  /// Starts the ringtone loop and vibration until [stop] or [until].
  Future<void> startDeliveryAlert({DateTime? until});
  Future<void> stop();
}

/// Plays `assets/sounds/delivery_request.wav` as a ringtone for at most
/// [maxDuration] (10 seconds), or until the offer expires if that is sooner.
/// The file is itself 10 seconds long, so a notification played by the
/// system while the app is in the background rings for the same time.
///
/// The ringtone audio usage follows the device ring volume, so silent and
/// vibrate modes are respected on Android; the iOS ambient category respects
/// the silent switch. Vibration uses system haptics, which follow the
/// device's touch-feedback setting.
class SauriRingtonePlayer implements SauriAlertPlayer {
  SauriRingtonePlayer({this.maxDuration = ringDuration});

  /// How long a new delivery request rings and vibrates.
  static const ringDuration = Duration(seconds: 10);

  /// Upper bound for a single alert; an earlier offer expiry stops it sooner.
  final Duration maxDuration;
  AudioPlayer? _player;
  Timer? _vibration;
  Timer? _deadline;

  static final _context = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.notificationRingtone,
      audioFocus: AndroidAudioFocus.gainTransientMayDuck,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  @override
  Future<void> startDeliveryAlert({DateTime? until}) async {
    await stop();
    var duration = maxDuration;
    if (until != null) {
      final remaining = until.difference(DateTime.now());
      if (remaining <= Duration.zero) return;
      if (remaining < duration) duration = remaining;
    }
    _deadline = Timer(duration, () => unawaited(stop()));
    _pulse();
    _vibration = Timer.periodic(
      const Duration(milliseconds: 1150),
      (_) => _pulse(),
    );
    try {
      final player = _player = AudioPlayer(playerId: 'sauri_delivery_alert');
      await player.setAudioContext(_context);
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(AssetSource('sounds/delivery_request.wav'));
    } catch (_) {
      // Audio can be unavailable (for example during a call); keep vibrating.
    }
  }

  void _pulse() {
    unawaited(HapticFeedback.heavyImpact());
    Timer(const Duration(milliseconds: 160), () {
      unawaited(HapticFeedback.heavyImpact());
    });
  }

  @override
  Future<void> stop() async {
    _vibration?.cancel();
    _deadline?.cancel();
    _vibration = null;
    _deadline = null;
    final player = _player;
    _player = null;
    if (player == null) return;
    try {
      await player.stop();
      await player.dispose();
    } catch (_) {}
  }
}

/// No-op player for tests and platforms without audio.
class SilentAlertPlayer implements SauriAlertPlayer {
  const SilentAlertPlayer();
  @override
  Future<void> startDeliveryAlert({DateTime? until}) async {}
  @override
  Future<void> stop() async {}
}
