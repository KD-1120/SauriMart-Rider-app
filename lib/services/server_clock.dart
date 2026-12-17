import 'dart:async';
import 'dart:io' show HttpDate;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How far this device's clock is from the backend's.
///
/// Offer expiry times come from the server as absolute times. A phone whose
/// clock runs a minute fast would otherwise show an offer as expired the
/// moment it arrives, and a slow clock would keep a dead offer on screen.
/// Every API response carries a `Date` header; [observe] learns the offset
/// from it and [toDevice] moves server times onto the device clock, which is
/// what countdowns and expiry checks compare against.
abstract final class ServerClock {
  /// Server time minus device time.
  static Duration _offset = Duration.zero;
  static Duration get offset => _offset;

  /// `Date` headers have one-second resolution and requests take time, so
  /// differences smaller than this are noise and are ignored.
  static const tolerance = Duration(milliseconds: 1500);

  /// Records the server time from a response's `Date` header. [sentAt] and
  /// [receivedAt] are device times around the request.
  static void observe(
    String? dateHeader, {
    required DateTime sentAt,
    required DateTime receivedAt,
  }) {
    if (dateHeader == null || dateHeader.isEmpty) return;
    final DateTime server;
    try {
      // The header is truncated to the second: assume the middle of it.
      server = HttpDate.parse(dateHeader)
          .add(const Duration(milliseconds: 500));
    } catch (_) {
      return;
    }
    final rtt = receivedAt.difference(sentAt);
    if (rtt.isNegative || rtt > const Duration(seconds: 10)) return;
    final deviceMid = sentAt.add(rtt ~/ 2);
    record(server.difference(deviceMid));
  }

  /// Stores a measured offset (server minus device).
  static void record(Duration measured) {
    final next = measured.abs() < tolerance ? Duration.zero : measured;
    final changed = (next - _offset).abs() >= tolerance;
    _offset = next;
    if (changed) unawaited(_save(next));
  }

  static const _prefsKey = 'server_clock_offset_ms';

  /// Loads the last measured offset, so an offer opened from a notification
  /// on a cold start is timed right before the first API response arrives.
  static Future<void> restore() => _restoring ??= _restore();
  static Future<void>? _restoring;

  static Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_prefsKey);
      // A response may already have measured it in the meantime.
      if (saved != null && _offset == Duration.zero) {
        _offset = Duration(milliseconds: saved);
      }
    } catch (_) {}
  }

  static Future<void> _save(Duration offset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsKey, offset.inMilliseconds);
    } catch (_) {}
  }

  /// [serverTime] expressed on the device clock, in local time.
  static DateTime toDevice(DateTime serverTime) =>
      serverTime.subtract(_offset).toLocal();

  @visibleForTesting
  static void reset() {
    _offset = Duration.zero;
    _restoring = null;
  }
}
