import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'app_typography.dart';

export 'app_colors.dart';
export 'app_tokens.dart';
export 'app_typography.dart';

/// Extra colours that Material's [ColorScheme] has no slot for.
@immutable
class PrizeColors extends ThemeExtension<PrizeColors> {
  const PrizeColors({required this.prize, required this.onPrize});

  /// Prize value text and highlights.
  final Color prize;
  final Color onPrize;

  @override
  PrizeColors copyWith({Color? prize, Color? onPrize}) =>
      PrizeColors(prize: prize ?? this.prize, onPrize: onPrize ?? this.onPrize);

  @override
  PrizeColors lerp(PrizeColors? other, double t) {
    if (other == null) return this;
    return PrizeColors(
      prize: Color.lerp(prize, other.prize, t)!,
      onPrize: Color.lerp(onPrize, other.onPrize, t)!,
    );
  }
}

/// Zyvo theme. Light-only in this phase (approved direction).
abstract final class AppTheme {
  static const _scheme = ColorScheme(
    brightness: Brightness.light,
    primary: ZyvoColors.maroon,
    onPrimary: ZyvoColors.white,
    primaryContainer: ZyvoColors.blush,
    onPrimaryContainer: ZyvoColors.maroonDeep,
    secondary: ZyvoColors.success,
    onSecondary: ZyvoColors.white,
    secondaryContainer: ZyvoColors.sage,
    onSecondaryContainer: Color(0xFF2F4A36),
    tertiary: ZyvoColors.success,
    onTertiary: ZyvoColors.white,
    tertiaryContainer: ZyvoColors.sage,
    onTertiaryContainer: Color(0xFF2F4A36),
    error: ZyvoColors.error,
    onError: ZyvoColors.white,
    errorContainer: ZyvoColors.errorSoft,
    onErrorContainer: Color(0xFF8C1D18),
    surface: ZyvoColors.white,
    onSurface: ZyvoColors.ink,
    onSurfaceVariant: ZyvoColors.inkSoft,
    surfaceContainerLowest: ZyvoColors.white,
    surfaceContainerLow: ZyvoColors.porcelain,
    surfaceContainer: ZyvoColors.porcelain,
    surfaceContainerHigh: Color(0xFFF1F2EE),
    surfaceContainerHighest: Color(0xFFECECE8),
    outline: Color(0xFFCFC6CA),
    outlineVariant: ZyvoColors.line,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: ZyvoColors.ink,
    onInverseSurface: ZyvoColors.white,
    inversePrimary: ZyvoColors.maroonSoft,
    surfaceTint: Colors.transparent,
  );

  static ThemeData light() {
    const scheme = _scheme;
    final text = AppTypography.textTheme();
    // Pill buttons, as in the approved storyboard.
    const buttonShape = StadiumBorder();
    const buttonSize = Size.fromHeight(56);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: AppTypography.family,
      textTheme: text,
      scaffoldBackgroundColor: ZyvoColors.white,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: ZyvoColors.white,
        foregroundColor: ZyvoColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        titleTextStyle: AppTypography.cardTitle.copyWith(fontSize: 18),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ZyvoColors.maroon,
          foregroundColor: ZyvoColors.white,
          disabledBackgroundColor: ZyvoColors.line,
          disabledForegroundColor: ZyvoColors.inkSoft,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: AppTypography.button,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ZyvoColors.maroon,
          minimumSize: buttonSize,
          shape: buttonShape,
          side: const BorderSide(color: ZyvoColors.maroon, width: 1.4),
          textStyle: AppTypography.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ZyvoColors.maroon,
          minimumSize: const Size(48, 48),
          textStyle: AppTypography.label.copyWith(fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ZyvoColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        labelStyle: AppTypography.support,
        floatingLabelStyle: AppTypography.label.copyWith(
          color: ZyvoColors.maroon,
        ),
        hintStyle: AppTypography.support.copyWith(
          color: const Color(0xFFA69EA2),
        ),
        helperStyle: AppTypography.caption,
        errorStyle: AppTypography.validation,
        prefixIconColor: ZyvoColors.inkSoft,
        border: OutlineInputBorder(
          borderRadius: AppRadius.input,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.input,
          borderSide: const BorderSide(color: ZyvoColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.input,
          borderSide: const BorderSide(color: ZyvoColors.maroon, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.input,
          borderSide: const BorderSide(color: ZyvoColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.input,
          borderSide: const BorderSide(color: ZyvoColors.error, width: 1.6),
        ),
      ),
      cardTheme: CardThemeData(
        color: ZyvoColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: const BorderSide(color: ZyvoColors.line),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ZyvoColors.porcelain,
        selectedColor: ZyvoColors.maroon,
        labelStyle: AppTypography.label,
        secondaryLabelStyle: AppTypography.label.copyWith(
          color: ZyvoColors.white,
        ),
        side: const BorderSide(color: ZyvoColors.line),
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ZyvoColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: ZyvoColors.blush,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.l),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? ZyvoColors.maroon
                : ZyvoColors.inkSoft,
            size: 24,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppTypography.caption.copyWith(
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? ZyvoColors.maroon
                : ZyvoColors.inkSoft,
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ZyvoColors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ZyvoColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: AppTypography.title,
        contentTextStyle: AppTypography.support,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ZyvoColors.ink,
        contentTextStyle: AppTypography.body.copyWith(color: ZyvoColors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.m),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: const BorderSide(color: Color(0xFFB9AFB3), width: 1.5),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: ZyvoColors.ink,
        titleTextStyle: AppTypography.bodyStrong,
        subtitleTextStyle: AppTypography.support,
        contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
      ),
      dividerTheme: const DividerThemeData(
        color: ZyvoColors.line,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ZyvoColors.maroon,
        linearTrackColor: ZyvoColors.blush,
      ),
      badgeTheme: const BadgeThemeData(backgroundColor: ZyvoColors.maroon),
      expansionTileTheme: const ExpansionTileThemeData(
        iconColor: ZyvoColors.maroon,
        collapsedIconColor: ZyvoColors.inkSoft,
        shape: Border(),
        collapsedShape: Border(),
      ),
      extensions: const [
        PrizeColors(prize: ZyvoColors.maroon, onPrize: ZyvoColors.white),
      ],
    );
  }
}
