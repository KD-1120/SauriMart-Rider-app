import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/app_theme.dart';
import '../../shared/rider_feedback.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../navigation/navigation_practice.dart';
import '../navigation/navigation_remote_config.dart';
import '../navigation/offline/offline_region_manager.dart';
import '../navigation/offline/offline_region_section.dart';
import '../../l10n/l10n.dart';

enum RiderNavigationApp { saurimart, google, mapsApp }

abstract class NavigationPreferenceStore {
  Future<RiderNavigationApp> load();
  Future<void> save(RiderNavigationApp value);
}

class DeviceNavigationPreferenceStore implements NavigationPreferenceStore {
  DeviceNavigationPreferenceStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();
  final SharedPreferencesAsync _preferences;
  static const _key = 'rider_navigation_app';

  @override
  Future<RiderNavigationApp> load() async {
    final stored = await _preferences.getString(_key);
    return RiderNavigationApp.values
            .where((value) => value.name == stored)
            .firstOrNull ??
        defaultNavigationApp;
  }

  /// Production default: Google in-app navigation where the build enables it,
  /// otherwise the maps app. SauriMart Navigation stays opt-in until piloted.
  static const defaultNavigationApp = bool.fromEnvironment('GOOGLE_NAVIGATION_ENABLED')
      ? RiderNavigationApp.google
      : RiderNavigationApp.mapsApp;

  @override
  Future<void> save(RiderNavigationApp value) =>
      _preferences.setString(_key, value.name);
}

class RiderNavigationSettings extends StatefulWidget {
  const RiderNavigationSettings({
    super.key,
    this.store,
    this.remoteConfig,
    this.offlineManager,
  });
  final NavigationPreferenceStore? store;
  final NavigationRemoteConfig? remoteConfig;
  final OfflineRegionManager? offlineManager;
  @override
  State<RiderNavigationSettings> createState() =>
      _RiderNavigationSettingsState();
}

class _RiderNavigationSettingsState extends State<RiderNavigationSettings> {
  late final NavigationPreferenceStore _store;
  RiderNavigationApp? _selected;
  bool _loading = true, _saving = false;
  String? _error;
  NavigationFeatures _features = NavigationFeatures.off;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? DeviceNavigationPreferenceStore();
    _load();
    _loadFeatures();
  }

  Future<void> _loadFeatures() async {
    final features =
        await (widget.remoteConfig ?? NavigationRemoteConfig.instance).load();
    if (mounted) setState(() => _features = features);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final selection = await _store.load();
      if (mounted) setState(() => _selected = selection);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Couldn’t load your navigation preference. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_selected == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _store.save(_selected!);
      if (mounted) Navigator.pop(context, _selected);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Couldn’t save your selection. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: _loading
              ? Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: RiderPageHeader(
                        title: context.l10n.navigationSettingsNavigationApp,
                        subtitle: context.l10n.navigationSettingsChooseTheNavigationAppYou,
                        onBack: () => Navigator.pop(context),
                      ),
                    ),
                    const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RiderPageHeader(
                        title: context.l10n.navigationSettingsNavigationApp,
                        subtitle: context.l10n.navigationSettingsChooseTheNavigationAppYou,
                        onBack: () => Navigator.pop(context),
                      ),
                      const SizedBox(height: 24),
                      for (final option in RiderNavigationApp.values) ...[
                        _option(option),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 8),
                      if (const bool.fromEnvironment(
                            'NAVIGATION_PRACTICE_ENABLED',
                          ) &&
                          _features.practice)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NavigationPractice(),
                            ),
                          ),
                          icon: const Icon(Icons.route),
                          label: Text(context.l10n.navigationSettingsPracticeSaurimartNavigation),
                        ),
                      if (_features.offline) ...[
                        const SizedBox(height: 12),
                        OfflineRegionSection(manager: widget.offlineManager),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF1F7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline, color: Color(0xFF1786B9)),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.navigationSettingsGoodToKnow,
                                    style: TextStyle(
                                      fontFamily: 'Boing',
                                      color: riderInk,
                                      fontSize: 17,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    context.l10n.navigationSettingsYourChoiceAppliesWhenYou,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        RiderInlineNotice(message: _error!),
                      ],
                      if (_selected == null) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _load,
                          child: Text(context.l10n.commonTryAgain),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _selected == null || _saving
                              ? null
                              : _save,
                          child: Text(_saving ? 'Saving…' : 'Save selection'),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    ),
  );

  Widget _option(RiderNavigationApp option) {
    final (title, description, icon, color) = switch (option) {
      RiderNavigationApp.saurimart => (
        'SauriMart Navigation',
        'Built-in navigation for your delivery and its stops.',
        Icons.add_location_alt_outlined,
        riderAccent,
      ),
      RiderNavigationApp.google => (
        'Google Navigation',
        'Use Google Maps for navigation.',
        Icons.location_on,
        const Color(0xFF4285F4),
      ),
      RiderNavigationApp.mapsApp => (
        'Open in maps app',
        'Hand off to the maps app on your phone.',
        Icons.map_outlined,
        const Color(0xFF5063CD),
      ),
    };
    final selected = _selected == option;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFFFFF3EA) : Colors.white,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? riderAccent : riderBorder,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: InkWell(
          onTap: _selected == null || _saving
              ? null
              : () => setState(() => _selected = option),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : const Color(0xFFF0F3F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 31),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Boing',
                          fontSize: 18,
                          color: riderInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          color: Color(0xFF46566D),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? riderAccent : const Color(0xFF526581),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
