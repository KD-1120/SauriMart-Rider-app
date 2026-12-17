import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/app_theme.dart';
import '../../../shared/rider_feedback.dart';
import '../navigation_map_provider.dart';
import 'offline_map_tiles.dart';
import 'offline_region_manager.dart';
import '../../../l10n/l10n.dart';

typedef WifiCheck = Future<bool> Function();

Future<bool> _onWifi() async {
  try {
    final results = await Connectivity().checkConnectivity();
    return results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
  } catch (_) {
    return true;
  }
}

/// Offline map download for the rider's region: size, version, progress and
/// install, update, remove or restore actions.
class OfflineRegionSection extends StatefulWidget {
  const OfflineRegionSection({super.key, this.manager, this.wifiCheck});
  final OfflineRegionManager? manager;
  final WifiCheck? wifiCheck;
  @override
  State<OfflineRegionSection> createState() => _OfflineRegionSectionState();
}

class _OfflineRegionSectionState extends State<OfflineRegionSection> {
  OfflineRegionManager? _manager;
  ({String id, String label})? _region;
  InstalledRegion? _installed;
  RegionRelease? _latest;
  bool _hasPrevious = false, _loading = true, _onWifiNow = true;
  OfflineRegionProgress? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<OfflineRegionManager> _resolveManager() async {
    final existing = widget.manager ?? _manager;
    if (existing != null) return existing;
    // Map tiles download only for a MapLibre map; Google's tiles may not be
    // stored for offline use.
    return _manager = await OfflineRegionManager.device(
      mapTiles: navigationMapProvider == NavigationMapProvider.mapLibre
          ? const MapLibreOfflineTiles(navigationStyleUrl)
          : null,
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final manager = await _resolveManager();
      final regions = await manager.available();
      final region = regions.isEmpty ? null : regions.first;
      InstalledRegion? installed;
      RegionRelease? latest;
      var hasPrevious = false;
      if (region != null) {
        installed = await manager.installed(region.id);
        hasPrevious = await manager.hasPrevious(region.id);
        try {
          latest = await manager.fetchRelease(region.id);
        } on OfflineRegionException catch (error) {
          if (installed == null) rethrow;
          _error = error.message;
        }
      }
      final wifi = await (widget.wifiCheck ?? _onWifi)();
      if (!mounted) return;
      setState(() {
        _region = region;
        _installed = installed;
        _latest = latest;
        _hasPrevious = hasPrevious;
        _onWifiNow = wifi;
      });
    } on OfflineRegionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn’t check offline maps. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<void> Function(OfflineRegionManager manager, String id) action) async {
    final region = _region;
    if (region == null || _progress != null) return;
    setState(() {
      _error = null;
      _progress = const OfflineRegionProgress(OfflineRegionPhase.checking);
    });
    try {
      await action(await _resolveManager(), region.id);
    } on OfflineRegionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _progress = null);
      await _load();
    }
  }

  Future<void> _install() => _run((manager, id) => manager.install(
    id,
    onProgress: (p) {
      if (mounted) setState(() => _progress = p);
    },
  ));

  String _size(int bytes) {
    final mb = bytes / (1024 * 1024);
    return mb >= 1024 ? '${(mb / 1024).toStringAsFixed(1)} GB' : '${mb.ceil()} MB';
  }

  String _version(String stamp) =>
      '${stamp.substring(6, 8)}/${stamp.substring(4, 6)}/${stamp.substring(0, 4)}';

  String _phaseLabel(OfflineRegionProgress p) => switch (p.phase) {
    OfflineRegionPhase.checking => 'Checking…',
    OfflineRegionPhase.downloadingGraph => 'Downloading road data · ${_size(p.received)} of ${_size(p.total)}',
    OfflineRegionPhase.verifying => 'Verifying…',
    OfflineRegionPhase.installing => 'Installing…',
    OfflineRegionPhase.downloadingMap => 'Downloading map tiles…',
    OfflineRegionPhase.done => 'Done',
  };

  @override
  Widget build(BuildContext context) {
    final installed = _installed;
    final latest = _latest;
    final progress = _progress;
    final updateAvailable = installed != null && latest != null &&
        (latest.manifest.graphVersion != installed.graphVersion || !installed.mapTilesReady);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: riderBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.download_for_offline_outlined, color: riderInk),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.offlineRegionSectionOfflineMap,
                  style: TextStyle(fontFamily: 'Boing', color: riderInk, fontSize: 17),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading && progress == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_region == null && _error == null)
            Text(context.l10n.offlineRegionSectionNoOfflineMapIsAvailable)
          else ...[
            if (_region != null)
              Text(
                installed != null
                    ? '${installed.label} · ${_size(installed.totalBytes)} · updated ${_version(installed.graphVersion)}'
                    : latest != null
                    ? '${latest.label} · ${_size(latest.manifest.totalBytes)} download'
                    : _region!.label,
                style: const TextStyle(color: RiderColors.inkSecondary),
              ),
            const SizedBox(height: 6),
            Text(
              context.l10n.offlineRegionSectionKeepsTheMapVisibleWithout,
              style: TextStyle(color: RiderColors.inkSecondary, fontSize: 13),
            ),
            if (progress != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                label: _phaseLabel(progress),
                child: LinearProgressIndicator(
                  value: progress.phase == OfflineRegionPhase.checking ? null : progress.fraction.clamp(0, 1).toDouble(),
                ),
              ),
              const SizedBox(height: 6),
              Text(_phaseLabel(progress), style: const TextStyle(fontSize: 13)),
            ],
            if (!_onWifiNow && progress == null && (installed == null || updateAvailable)) ...[
              const SizedBox(height: 12),
              RiderInlineNotice(
                message: context.l10n.offlineRegionSectionYouReNotOnWi,
                isError: false,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              RiderInlineNotice(message: _error!),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_region != null && installed == null && progress == null)
                  FilledButton(
                    onPressed: latest == null ? _load : _install,
                    child: Text(latest == null ? 'Try again' : 'Download'),
                  ),
                if (updateAvailable && progress == null)
                  FilledButton(onPressed: _install, child: Text(context.l10n.offlineRegionSectionUpdate)),
                if (installed != null && progress == null)
                  OutlinedButton(
                    onPressed: () => _run((m, id) => m.remove(id)),
                    child: Text(context.l10n.commonRemove),
                  ),
                if (installed != null && _hasPrevious && progress == null)
                  TextButton(
                    onPressed: () => _run((m, id) async => m.rollback(id)),
                    child: Text(context.l10n.offlineRegionSectionRestorePrevious),
                  ),
                if (_region == null && _error != null)
                  OutlinedButton(onPressed: _load, child: Text(context.l10n.commonTryAgain)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
