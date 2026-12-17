import 'package:material_ui/material_ui.dart';

/// Named colours of the rider app.
///
/// Every value here is a colour the app already used in several places; the
/// names let screens share one definition instead of repeating hex values.
/// Shades that are close but not identical keep separate names (numbered),
/// so naming them changes nothing on screen.
abstract final class RiderColors {
  // Brand.
  static const ink = Color(0xFF10283F);
  static const accent = Color(0xFFFF7000);

  /// Orange for text and links on white.
  static const accentText = Color(0xFFAC4000);

  // Text.
  static const inkMuted = Color(0xFF526581);
  static const inkSecondary = Color(0xFF46566D);
  static const inkSlate = Color(0xFF526077);
  static const inkSoft = Color(0xFF34465E);
  static const inkBlueGrey = Color(0xFF566A91);

  // Navy surfaces and blue accents.
  static const navy = Color(0xFF102E50);
  static const navyDeep = Color(0xFF092448);
  static const blue = Color(0xFF145B83);

  // Surfaces and lines.
  static const surface = Color(0xFFF7F8FA);
  static const surfaceCool = Color(0xFFF8FAFD);
  static const surfaceWarm = Color(0xFFF8F3EF);
  static const tintSlate = Color(0xFFEEF2F6);
  static const tintBlue = Color(0xFFF1F7FB);
  static const tintGrey = Color(0xFFF1F4F8);
  static const tintGrey2 = Color(0xFFF1F4F7);
  static const tintBlueGrey = Color(0xFFEAF0F6);
  static const border = Color(0xFFDDE3E9);
  static const borderBlueGrey = Color(0xFFE0E8F1);
  static const borderStrong = Color(0xFFC4D0E1);

  // Orange tints.
  static const accentSoft = Color(0xFFFFF1E7);
  static const accentSoft2 = Color(0xFFFFF1E8);
  static const accentSoft3 = Color(0xFFFFF0E4);

  // Status.
  static const success = Color(0xFF11783D);
  static const success2 = Color(0xFF168541);
  static const success3 = Color(0xFF168343);
  static const success4 = Color(0xFF13833D);
  static const successSoft = Color(0xFFE8F6EC);
  static const warning = Color(0xFF85551C);
  static const danger = Color(0xFFAF322B);
  static const danger2 = Color(0xFFC62828);
  static const danger3 = Color(0xFFE5483B);
  static const danger4 = Color(0xFFD82118);
  static const danger5 = Color(0xFFC52A21);
  static const danger6 = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFFF3F1);
}
