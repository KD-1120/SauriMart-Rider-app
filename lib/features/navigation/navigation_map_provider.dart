import 'package:saurimart_navigation/navigation_view.dart';

import 'google_scene_map.dart';

/// Which map SauriMart Navigation draws on.
///
/// Google Maps is the default: it is already in the app (the same SDK and
/// key as Google Navigation and the delivery maps), has no per-load cost on
/// mobile, and provides night colours itself. MapLibre is opt-in with
/// `--dart-define=NAVIGATION_MAP_PROVIDER=maplibre` plus an https
/// `NAVIGATION_STYLE_URL`; it is the only option that can download map
/// tiles for offline use, which Google's terms do not allow.
enum NavigationMapProvider { google, mapLibre }

const _requested = String.fromEnvironment('NAVIGATION_MAP_PROVIDER', defaultValue: 'google');
const navigationStyleUrl = String.fromEnvironment('NAVIGATION_STYLE_URL');
const navigationNightStyleUrl = String.fromEnvironment('NAVIGATION_NIGHT_STYLE_URL');

bool get hasMapLibreStyle {
  final uri = Uri.tryParse(navigationStyleUrl);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

/// The provider for this build, or null when it is misconfigured (MapLibre
/// requested without a style).
NavigationMapProvider? get navigationMapProvider => switch (_requested) {
      'maplibre' => hasMapLibreStyle ? NavigationMapProvider.mapLibre : null,
      _ => NavigationMapProvider.google,
    };

/// The map builder to pass to `SauriMartNavigationView`; null selects its
/// built-in MapLibre map.
NavigationMapBuilder? get navigationMapBuilder =>
    navigationMapProvider == NavigationMapProvider.google ? googleNavigationMap : null;
