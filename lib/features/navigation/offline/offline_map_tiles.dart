import 'dart:async';

import 'package:maplibre_gl/maplibre_gl.dart' as maplibre;

import 'offline_region_manager.dart';

/// Display tiles for offline map rendering, cached by MapLibre's own offline
/// database from the same style the guidance view uses.
class MapLibreOfflineTiles implements OfflineMapTiles {
  const MapLibreOfflineTiles(this.styleUrl, {this.minZoom = 10, this.maxZoom = 16});
  final String styleUrl;
  final double minZoom, maxZoom;

  static const _metadataKey = 'saurimart_region';

  @override
  Future<void> download(String regionId, List<double> bbox, void Function(double) onProgress) async {
    await remove(regionId);
    final finished = Completer<void>();
    await maplibre.downloadOfflineRegion(
      maplibre.OfflineRegionDefinition(
        bounds: maplibre.LatLngBounds(
          southwest: maplibre.LatLng(bbox[1], bbox[0]),
          northeast: maplibre.LatLng(bbox[3], bbox[2]),
        ),
        mapStyleUrl: styleUrl,
        minZoom: minZoom,
        maxZoom: maxZoom,
      ),
      metadata: {_metadataKey: regionId},
      onEvent: (event) {
        if (finished.isCompleted) return;
        if (event is maplibre.InProgress) {
          // MapLibre reports a percentage.
          final p = event.progress;
          onProgress((p > 1 ? p / 100 : p).clamp(0, 1).toDouble());
        } else if (event is maplibre.Success) {
          finished.complete();
        } else if (event is maplibre.Error) {
          finished.completeError(OfflineRegionException(
            event.cause.code == 'TILE_COUNT_LIMIT_EXCEEDED'
                ? 'The offline map is too large for this phone.'
                : 'Offline map download stopped. Please try again.',
          ));
        }
      },
    );
    await finished.future;
  }

  @override
  Future<void> remove(String regionId) async {
    final regions = await maplibre.getListOfRegions();
    for (final region in regions) {
      if (region.metadata[_metadataKey] == regionId) {
        await maplibre.deleteOfflineRegion(region.id);
      }
    }
  }
}
