import 'package:material_ui/material_ui.dart';

import 'design/rider_tokens.dart';

export 'design/rider_tokens.dart';

// The app's colours are named in [RiderColors]; these are the original
// short names for the most used ones.
const riderInk = RiderColors.ink;
const riderAccent = RiderColors.accent;
const riderAccentText = RiderColors.accentText;
const riderSurface = RiderColors.surface;
const riderBorder = RiderColors.border;

final riderTheme = ThemeData(
  useMaterial3: true,
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.android: RiderPageTransitionsBuilder(),
      TargetPlatform.iOS: RiderPageTransitionsBuilder(),
      TargetPlatform.linux: RiderPageTransitionsBuilder(),
      TargetPlatform.macOS: RiderPageTransitionsBuilder(),
      TargetPlatform.windows: RiderPageTransitionsBuilder(),
      TargetPlatform.fuchsia: RiderPageTransitionsBuilder(),
    },
  ),
  shadowColor: Colors.transparent,
  fontFamily: 'Poppins',
  scaffoldBackgroundColor: riderSurface,
  appBarTheme: const AppBarTheme(
    backgroundColor: riderSurface,
    surfaceTintColor: Colors.transparent,
  ),
  colorScheme: ColorScheme.fromSeed(
    seedColor: riderAccent,
    primary: riderAccent,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: riderInk,
  ),
  textTheme: const TextTheme(
    displayLarge: TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
    ),
    displayMedium: TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
    ),
    displaySmall: TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
    ),
    headlineLarge: TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
    ),
    headlineMedium: TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
    ),
    headlineSmall: TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
    ),
    bodyLarge: TextStyle(fontWeight: FontWeight.w500, color: riderInk),
    bodyMedium: TextStyle(fontWeight: FontWeight.w500, color: riderInk),
    bodySmall: TextStyle(fontWeight: FontWeight.w500, color: riderInk),
    titleLarge: TextStyle(fontWeight: FontWeight.w500, color: riderInk),
    titleMedium: TextStyle(fontWeight: FontWeight.w500, color: riderInk),
    labelLarge: TextStyle(fontWeight: FontWeight.w500),
  ),
  dividerTheme: const DividerThemeData(color: riderBorder, thickness: 1),
  snackBarTheme: SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.white,
    contentTextStyle: const TextStyle(
      fontFamily: 'Poppins',
      color: riderInk,
      fontSize: 14,
    ),
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: riderBorder),
      borderRadius: BorderRadius.circular(12),
    ),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: riderBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    titleTextStyle: const TextStyle(
      fontFamily: 'Boing',
      fontWeight: FontWeight.w700,
      color: riderInk,
      fontSize: 21,
    ),
    contentTextStyle: const TextStyle(
      fontFamily: 'Poppins',
      color: riderInk,
      fontSize: 14,
      height: 1.5,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: riderAccent,
      foregroundColor: Colors.white,
      textStyle: const TextStyle(
        fontFamily: 'Boing',
        fontWeight: FontWeight.w700,
      ),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: riderAccent,
      foregroundColor: Colors.white,
      textStyle: const TextStyle(
        fontFamily: 'Boing',
        fontWeight: FontWeight.w700,
      ),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: riderInk,
      side: const BorderSide(color: riderBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: riderAccentText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    errorStyle: const TextStyle(
      fontFamily: 'Poppins',
      color: RiderColors.danger,
      fontSize: 12,
    ),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: riderBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: riderBorder),
    ),
  ),
);

class RiderPageTransitionsBuilder extends PageTransitionsBuilder {
  const RiderPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).chain(CurveTween(curve: Curves.easeInOut)).animate(animation),
    child: child,
  );
}
