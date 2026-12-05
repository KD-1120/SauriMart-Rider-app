import 'package:material_ui/material_ui.dart';

import 'generated/app_localizations.dart';

export 'generated/app_localizations.dart';

/// Localisation delegates for the app root. Material and Cupertino strings
/// come from material_ui's own delegates, which its widgets look up; the
/// generated `AppLocalizations.localizationsDelegates` would bring
/// flutter_localizations' copies instead.
const riderLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

extension RiderL10n on BuildContext {
  /// The app's strings; English when no Localizations ancestor provides them
  /// (widget tests that pump a screen without the app root).
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
}
