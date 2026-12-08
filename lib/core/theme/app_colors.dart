import 'package:material_ui/material_ui.dart';

/// Zyvo palette: Maroon, White & Soft Sage (approved).
///
/// Contrast on white (WCAG): maroon 7.9:1, ink 9.6:1, inkSoft 5.2:1,
/// success 5.3:1. White on maroon 7.9:1. Maroon on sage 6.6:1.
abstract final class ZyvoColors {
  // Core
  static const maroon = Color(0xFF8C3048);
  static const white = Color(0xFFFFFFFF);
  static const sage = Color(0xFFDFEBE0);

  // Supporting
  static const porcelain = Color(0xFFF7F8F5);
  static const blush = Color(0xFFF5E8EC);
  static const ink = Color(0xFF514047);
  static const inkSoft = Color(0xFF746C70);
  static const success = Color(0xFF39765B);

  // Derived (same family, for states and depth)
  static const maroonDeep = Color(0xFF6E2438);
  static const maroonSoft = Color(0xFFB45A72);
  static const sageDeep = Color(0xFFB9D2BD);
  static const line = Color(0xFFEAE4E6);
  static const error = Color(0xFFB3261E);
  static const errorSoft = Color(0xFFFCE8E6);

  // Restrained pastels for confetti and illustrations only.
  static const lavender = Color(0xFFD9D3EE);
  static const champagne = Color(0xFFF1E2C6);
  static const mutedBlush = Color(0xFFE9C9D3);
}
