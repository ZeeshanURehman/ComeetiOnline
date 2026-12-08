import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Plus Jakarta Sans (bundled, SIL OFL). One scale for the whole app.
abstract final class AppTypography {
  static const family = 'PlusJakartaSans';

  static const _base = TextStyle(
    fontFamily: family,
    color: ZyvoColors.ink,
    height: 1.35,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Hero headings (splash, onboarding).
  static final display = _base.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: -0.6,
    color: ZyvoColors.maroon,
  );

  /// Screen titles.
  static final title = _base.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );

  /// Section headings.
  static final section = _base.copyWith(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  static final cardTitle = _base.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );

  static final body = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w400);

  static final bodyStrong = body.copyWith(fontWeight: FontWeight.w600);

  /// Supporting descriptions.
  static final support = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: ZyvoColors.inkSoft,
  );

  static final label = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static final button = _base.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
  );

  static final caption = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: ZyvoColors.inkSoft,
  );

  static final validation = caption.copyWith(color: ZyvoColors.error);

  /// Material text theme built from the scale above.
  static TextTheme textTheme() => TextTheme(
    displaySmall: display,
    headlineSmall: title.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
    titleLarge: title,
    titleMedium: cardTitle,
    titleSmall: label,
    bodyLarge: body,
    bodyMedium: support.copyWith(color: ZyvoColors.ink),
    bodySmall: caption,
    labelLarge: button,
    labelMedium: label,
    labelSmall: caption.copyWith(fontWeight: FontWeight.w600),
  );
}
