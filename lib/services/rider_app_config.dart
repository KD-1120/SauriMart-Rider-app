import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

class RiderAppConfig {
  const RiderAppConfig({
    this.referrals = true,
    this.reviews = true,
    this.tickets = true,
    this.updateUrl,
    this.maintenance,
    this.supportEmail,
  });
  final bool referrals, reviews, tickets;
  final Uri? updateUrl;
  final RiderMaintenanceConfig? maintenance;
  final String? supportEmail;

  static Future<RiderAppConfig> fromResponse(Object? response) async {
    int? installedBuild;
    try {
      final info = await PackageInfo.fromPlatform();
      installedBuild = int.tryParse(info.buildNumber);
    } catch (_) {
      // Feature flags still apply when platform version metadata is unavailable.
    }
    final platform = kIsWeb
        ? null
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => 'android',
            TargetPlatform.iOS => 'ios',
            TargetPlatform.windows => 'windows',
            _ => null,
          };
    return parse(response, platform: platform, installedBuild: installedBuild);
  }

  static RiderAppConfig parse(
    Object? response, {
    required String? platform,
    required int? installedBuild,
  }) {
    if (response is! Map) {
      throw const FormatException('Invalid app configuration');
    }
    final features = response['features'];
    final releases = response['releases'];
    if (features is! Map || releases is! Map) {
      throw const FormatException('Invalid app configuration');
    }
    bool enabled(String name) =>
        features[name] is bool ? features[name] as bool : true;
    final release = releases[platform];
    Uri? updateUrl;
    if (release is Map && installedBuild != null) {
      final latest = release['latest_build'];
      final url = release['store_url'];
      final parsed = url is String ? Uri.tryParse(url) : null;
      if (latest is int &&
          latest > installedBuild &&
          parsed != null &&
          parsed.scheme == 'https' &&
          parsed.host.isNotEmpty &&
          parsed.userInfo.isEmpty) {
        updateUrl = parsed;
      }
    }
    final rawMaintenance = response['maintenance'];
    RiderMaintenanceConfig? maintenance;
    if (rawMaintenance is Map && rawMaintenance['active'] == true) {
      final endValue = rawMaintenance['ends_at'];
      final messageValue = rawMaintenance['message'];
      if ((endValue == null || endValue is String) &&
          (messageValue == null || messageValue is String)) {
        final end = endValue is String ? DateTime.tryParse(endValue) : null;
        if (endValue == null || end != null) {
          maintenance = RiderMaintenanceConfig(
            expectedEnd: end,
            message: messageValue as String?,
          );
        }
      }
    }
    return RiderAppConfig(
      referrals: enabled('referrals'),
      reviews: enabled('reviews'),
      tickets: enabled('tickets'),
      updateUrl: updateUrl,
      maintenance: maintenance,
      supportEmail: response['support_email'] is String ? response['support_email'] as String : null,
    );
  }
}

class RiderMaintenanceConfig {
  const RiderMaintenanceConfig({this.expectedEnd, this.message});
  final DateTime? expectedEnd;
  final String? message;
}
