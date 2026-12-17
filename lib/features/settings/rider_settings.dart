import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

import '../../shared/app_theme.dart';
import '../../shared/low_data_mode.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../shared/widgets/rider_option_icon.dart';
import 'rider_licenses.dart';
import '../notifications/sauri_push_service.dart';

class NotificationPreferences {
  const NotificationPreferences({
    this.deliveryRequests = true,
    this.deliveryUpdates = true,
    this.earnings = true,
    this.email = true,
    this.sms = false,
  });
  final bool deliveryRequests, deliveryUpdates, earnings, email, sms;

  NotificationPreferences copyWith({
    bool? deliveryRequests,
    bool? deliveryUpdates,
    bool? earnings,
    bool? email,
    bool? sms,
  }) => NotificationPreferences(
    deliveryRequests: deliveryRequests ?? this.deliveryRequests,
    deliveryUpdates: deliveryUpdates ?? this.deliveryUpdates,
    earnings: earnings ?? this.earnings,
    email: email ?? this.email,
    sms: sms ?? this.sms,
  );
}

class RiderSettings extends StatefulWidget {
  const RiderSettings({
    super.key,
    required this.onBack,
    required this.preferences,
    required this.onPreferencesChanged,
    this.onSecurity,
    this.onNavigation,
    this.onHelp,
    this.onPolicies,
    this.onDeleteAccount,
    this.onSafety,
    this.initialNotifications = false,
  });
  final VoidCallback onBack;
  final NotificationPreferences preferences;
  final ValueChanged<NotificationPreferences> onPreferencesChanged;
  final bool initialNotifications;
  final VoidCallback? onSecurity,
      onNavigation,
      onHelp,
      onPolicies,
      onDeleteAccount,
      onSafety;

  @override
  State<RiderSettings> createState() => _RiderSettingsState();
}

class _RiderSettingsState extends State<RiderSettings> {
  bool _notifications = false;

  @override
  void initState() {
    super.initState();
    _notifications = widget.initialNotifications;
  }

  void _unavailable(String title) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(
        context.l10n.settingsThisFeatureWillBeAvailable,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.commonClose),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 300),
    transitionBuilder: (child, animation) => SlideTransition(
      position: Tween<Offset>(
        begin: Offset(
          child.key == ValueKey(_notifications)
              ? (_notifications ? 1 : -1)
              : (_notifications ? -1 : 1),
          0,
        ),
        end: Offset.zero,
      ).animate(animation),
      child: child,
    ),
    child: Column(
      key: ValueKey(_notifications),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RiderPageHeader(
          horizontalInset: 18,
          onBack: () {
            if (_notifications) {
              setState(() => _notifications = false);
            } else {
              widget.onBack();
            }
          },
          title: _notifications ? 'Notifications' : 'Settings',
          subtitle: _notifications
              ? 'Choose which updates you want to receive.'
              : 'Manage your app, account and preferences.',
        ),
        const SizedBox(height: 22),
        if (_notifications)
          ..._notificationContent()
        else
          ..._settingsContent(),
      ],
    ),
  );

  List<Widget> _settingsContent() => [
    _SettingsRow(
      icon: Icons.notifications_none_outlined,
      title: context.l10n.settingsNotifications,
      subtitle: context.l10n.settingsChooseWhatUpdatesYouReceive,
      highlighted: true,
      onTap: () => setState(() => _notifications = true),
    ),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.shield_outlined,
      blue: true,
      title: context.l10n.settingsSecurityAccount,
      subtitle: context.l10n.settingsPasswordAndAccountSecurity,
      onTap: widget.onSecurity ?? () => _unavailable('Security & Account'),
    ),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.near_me_outlined,
      title: context.l10n.settingsNavigation,
      subtitle: context.l10n.settingsManageNavigationAndPracticeMode,
      onTap: widget.onNavigation ?? () => _unavailable('Navigation'),
    ),
    if (widget.onSafety != null) ...[
      const SizedBox(height: 8),
      _SettingsRow(
        icon: Icons.health_and_safety_outlined,
        blue: true,
        title: context.l10n.settingsSafetyTitle,
        subtitle: context.l10n.settingsSafetySubtitle,
        onTap: widget.onSafety,
      ),
    ],
    const SizedBox(height: 8),
    ValueListenableBuilder<bool>(
      valueListenable: LowDataMode.enabled,
      builder: (context, on, _) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: SwitchListTile(
          secondary: const RiderOptionIcon(Icons.data_saver_on_outlined),
          title: Text(context.l10n.settingsLowDataTitle, style: const TextStyle(color: riderInk, fontWeight: FontWeight.w600)),
          subtitle: Text(context.l10n.settingsLowDataSubtitle),
          value: on,
          onChanged: (v) => LowDataMode.set(v),
        ),
      ),
    ),
    const SizedBox(height: 20),
    const _SectionLabel('Support'),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.headset_mic_outlined,
      blue: true,
      title: context.l10n.settingsHelpCenter,
      subtitle: context.l10n.settingsGetHelpFaqsAndSupport,
      onTap: widget.onHelp ?? () => _unavailable('Help Center'),
    ),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.description_outlined,
      title: context.l10n.settingsTermsPolicies,
      subtitle: context.l10n.settingsTermsPrivacyAndDataUse,
      onTap: widget.onPolicies ?? () => _unavailable('Terms & Policies'),
    ),
    const SizedBox(height: 20),
    const _SectionLabel('About'),
    const SizedBox(height: 8),
    _SettingsRow(
      icon: Icons.info_outline,
      blue: true,
      title: context.l10n.settingsAppVersion,
      trailing: '1.0.0 (1)',
    ),
    const SizedBox(height: 8),
    // Required by bundled open-source licences (e.g. Ferrostar's BSD-3
    // notice, registered in main.dart), which must reach shipped builds.
    _SettingsRow(
      icon: Icons.gavel_outlined,
      title: context.l10n.settingsOpenSourceLicences,
      subtitle: context.l10n.settingsSoftwareAndDataSaurimartRider,
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const RiderLicenses()),
      ),
    ),
    const SizedBox(height: 12),
    _SettingsRow(
      icon: Icons.delete_outline,
      title: context.l10n.settingsDeleteAccount,
      subtitle: context.l10n.settingsPermanentlyCloseYourRiderAccount,
      destructive: true,
      onTap: widget.onDeleteAccount ?? () => _unavailable('Delete Account'),
    ),
  ];

  List<Widget> _notificationContent() => [
    const _DeviceNotificationPermission(),
    const SizedBox(height: 12),
    Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: RiderColors.navy,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.notifications_active, color: riderAccent, size: 38),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.settingsStayInTheLoop,
                  style: TextStyle(
                    fontFamily: 'Boing',
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  context.l10n.settingsGetImportantUpdatesAboutDeliveries,
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 18),
    _NotificationRow(
      icon: Icons.inventory_2_outlined,
      title: context.l10n.settingsDeliveryRequests,
      subtitle: context.l10n.settingsGetNotifiedAboutNewDelivery,
      value: widget.preferences.deliveryRequests,
      onChanged: (v) => widget.onPreferencesChanged(
        widget.preferences.copyWith(deliveryRequests: v),
      ),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.local_shipping_outlined,
      title: context.l10n.settingsDeliveryUpdates,
      subtitle: context.l10n.settingsUpdatesOnPickupDeliveryAnd,
      value: widget.preferences.deliveryUpdates,
      onChanged: (v) => widget.onPreferencesChanged(
        widget.preferences.copyWith(deliveryUpdates: v),
      ),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.account_balance_wallet_outlined,
      title: context.l10n.settingsEarningsPayouts,
      subtitle: context.l10n.settingsAlertsAboutYourEarningsAnd,
      value: widget.preferences.earnings,
      onChanged: (v) =>
          widget.onPreferencesChanged(widget.preferences.copyWith(earnings: v)),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.mail_outline,
      title: context.l10n.settingsEmailNotifications,
      subtitle: context.l10n.settingsVerificationAndPayoutUpdatesTo,
      value: widget.preferences.email,
      onChanged: (v) =>
          widget.onPreferencesChanged(widget.preferences.copyWith(email: v)),
    ),
    const SizedBox(height: 8),
    _NotificationRow(
      icon: Icons.sms_outlined,
      title: context.l10n.settingsSmsAlerts,
      subtitle: context.l10n.settingsTextsWhenAPayoutFails,
      value: widget.preferences.sms,
      onChanged: (v) =>
          widget.onPreferencesChanged(widget.preferences.copyWith(sms: v)),
    ),
  ];
}

class _DeviceNotificationPermission extends StatefulWidget {
  const _DeviceNotificationPermission();

  @override
  State<_DeviceNotificationPermission> createState() => _DeviceNotificationPermissionState();
}

class _DeviceNotificationPermissionState extends State<_DeviceNotificationPermission>
    with WidgetsBindingObserver {
  SauriPushPermission? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final status = await SauriPushService.instance.permission();
      if (mounted) setState(() => _status = status);
    } catch (_) {
      if (mounted) setState(() => _status = null);
    }
  }

  Future<void> _enable() async {
    try {
      final status = await SauriPushService.instance.requestPermission();
      if (!mounted) return;
      setState(() => _status = status);
      if (status != SauriPushPermission.granted && status != SauriPushPermission.unsupported) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Enable device notifications'),
            content: const Text('Allow notifications for SauriMart Rider in your device settings to receive delivery requests and updates.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later')),
              TextButton(onPressed: () { Navigator.pop(context); Geolocator.openAppSettings(); }, child: const Text('Open settings')),
            ],
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not check notification permission. Open your device settings and allow notifications.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_status == null || _status == SauriPushPermission.unsupported) return const SizedBox.shrink();
    final granted = _status == SauriPushPermission.granted;
    return _SettingsRow(
      icon: Icons.phonelink_ring_outlined,
      title: 'Device notifications',
      subtitle: granted ? 'Allowed on this device' : 'Allow notifications on this device',
      trailing: granted ? 'Settings' : 'Enable',
      onTap: granted ? Geolocator.openAppSettings : _enable,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'Boing',
      fontSize: 16,
      color: RiderColors.inkMuted,
    ),
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.highlighted = false,
    this.destructive = false,
    this.blue = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle, trailing;
  final VoidCallback? onTap;
  final bool highlighted, destructive, blue;
  @override
  Widget build(BuildContext context) {
    final tint = destructive ? const Color(0xFFC82320) : riderInk;
    return Material(
      color: destructive
          ? const Color(0xFFFFF1F1)
          : highlighted
          ? RiderColors.accentSoft3
          : Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              RiderOptionIcon(icon, blue: blue, destructive: destructive),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Boing',
                        color: tint,
                        fontSize: 16,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          color: RiderColors.inkSecondary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: const TextStyle(
                    color: RiderColors.inkMuted,
                    fontSize: 12,
                  ),
                ),
              if (onTap != null) Icon(Icons.chevron_right, color: tint),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        RiderOptionIcon(icon, blue: icon == Icons.local_shipping_outlined || icon == Icons.mail_outline),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Boing',
                  color: riderInk,
                  fontSize: 15,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: RiderColors.inkSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: const Color(0xFF173A60),
        ),
      ],
    ),
  );
}
