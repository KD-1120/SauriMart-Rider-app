import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../services/rider_services.dart';

enum SauriErrorKind {
  offline,
  server,
  timeout,
  account,
  sessionExpired,
  maintenance,
}

SauriErrorKind classifySauriError(
  Object error, {
  required bool offline,
  bool sessionExpired = false,
}) {
  if (error is RiderApiException) {
    if (error.statusCode == 401 ||
        (error.statusCode == 403 && sessionExpired)) {
      return SauriErrorKind.sessionExpired;
    }
    if (error.statusCode == 503 && error.code?.toUpperCase() == 'MAINTENANCE') {
      return SauriErrorKind.maintenance;
    }
    if (error.statusCode != null && error.statusCode! >= 500) {
      return SauriErrorKind.server;
    }
  }
  if (error is TimeoutException) return SauriErrorKind.timeout;
  if (error is SocketException) {
    return offline ? SauriErrorKind.offline : SauriErrorKind.server;
  }
  return SauriErrorKind.account;
}

extension SauriErrorCopy on SauriErrorKind {
  String get heading => switch (this) {
    SauriErrorKind.offline => "You're offline",
    SauriErrorKind.server => 'Something went wrong',
    SauriErrorKind.timeout => "It's taking longer than expected",
    SauriErrorKind.account => "We can't load your account",
    SauriErrorKind.sessionExpired => 'Please sign in again',
    SauriErrorKind.maintenance => "We'll be back shortly",
  };
  String get description => switch (this) {
    SauriErrorKind.offline => 'Check your internet connection and try again.',
    SauriErrorKind.server =>
      'The service is unavailable right now. Please try again shortly.',
    SauriErrorKind.timeout => 'The request took too long. Please try again.',
    SauriErrorKind.account =>
      'We couldn’t load your account details. Please try again.',
    SauriErrorKind.sessionExpired =>
      'Your session has expired. Sign in to continue.',
    SauriErrorKind.maintenance =>
      'SauriMart is undergoing scheduled maintenance. Please try again later.',
  };
  String get action => switch (this) {
    SauriErrorKind.server || SauriErrorKind.maintenance => 'Try again',
    SauriErrorKind.sessionExpired => 'Sign in',
    _ => 'Retry',
  };
  IconData get icon => switch (this) {
    SauriErrorKind.timeout => Icons.schedule_rounded,
    SauriErrorKind.account => Icons.person_off_outlined,
    SauriErrorKind.sessionExpired => Icons.lock_outline_rounded,
    SauriErrorKind.maintenance => Icons.build_circle_outlined,
    _ => Icons.cloud_off_outlined,
  };
}
