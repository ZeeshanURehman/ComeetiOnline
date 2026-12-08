import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// 4-point spacing scale.
abstract final class Spacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Default screen margin.
  static const double screen = 20;
}

/// Same scale under the design-system name.
typedef AppSpacing = Spacing;

abstract final class AppRadius {
  static const double s = 10;
  static const double m = 14;
  static const double l = 20;
  static const double xl = 28;
  static const double pill = 999;

  static final card = BorderRadius.circular(l);
  static final input = BorderRadius.circular(m);
  static final button = BorderRadius.circular(m + 2);
}

/// Soft, realistic shadows (maroon-tinted so they sit well on white).
abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0F8C3048), blurRadius: 24, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x08000000), blurRadius: 6, offset: Offset(0, 1)),
  ];

  static const raised = [
    BoxShadow(color: Color(0x1A8C3048), blurRadius: 32, offset: Offset(0, 14)),
    BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  static const button = [
    BoxShadow(color: Color(0x338C3048), blurRadius: 18, offset: Offset(0, 8)),
  ];

  static const navBar = [
    BoxShadow(color: Color(0x1A6E2438), blurRadius: 28, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x0A514047), blurRadius: 6, offset: Offset(0, 1)),
  ];

  /// Floor shadow under floating illustrations.
  static BoxDecoration floor(double opacity) => BoxDecoration(
    shape: BoxShape.circle,
    gradient: RadialGradient(
      colors: [
        ZyvoColors.ink.withValues(alpha: 0.18 * opacity),
        ZyvoColors.ink.withValues(alpha: 0),
      ],
    ),
  );
}

abstract final class AppDurations {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 450);
  static const float = Duration(milliseconds: 3200);

  /// Full gift-unboxing splash (first launch).
  static const splashFull = Duration(milliseconds: 3000);

  /// Shorter version for returning users.
  static const splashShort = Duration(milliseconds: 1600);
}

abstract final class AppAssets {
  static const mark = 'assets/images/zyvo_mark.png';
  static const successAnimation = 'assets/animations/success.json';
}
