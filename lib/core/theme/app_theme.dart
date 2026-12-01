import 'package:material_ui/material_ui.dart';

/// Brand colours kept from the original app.
abstract final class BrandColors {
  static const navy = Color(0xFF0E1A35);
  static const navyLight = Color(0xFF1E335A);

  /// Warm accent reserved for prize value and Featured. Dark enough for
  /// white text and for text on white (WCAG AA, about 5:1).
  static const gold = Color(0xFF8A6414);
}

/// 4-point spacing scale (proposal section 8).
abstract final class Spacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Default screen margin.
  static const double screen = l;
}

/// Extra colours that Material's [ColorScheme] has no slot for.
@immutable
class PrizeColors extends ThemeExtension<PrizeColors> {
  const PrizeColors({required this.prize, required this.onPrize});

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

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    // Tertiary roles (demo banner and badge) come from the gold, so the app
    // stays navy and gold instead of Material's default pink tertiary.
    final gold = ColorScheme.fromSeed(
      seedColor: BrandColors.gold,
      brightness: brightness,
    );
    final scheme =
        ColorScheme.fromSeed(
          seedColor: BrandColors.navy,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? null : BrandColors.navy,
          tertiary: gold.primary,
          onTertiary: gold.onPrimary,
          tertiaryContainer: gold.primaryContainer,
          onTertiaryContainer: gold.onPrimaryContainer,
        );

    // Five sizes only: display 28, title 20, body 16, label 14, caption 12.
    final base = ThemeData(brightness: brightness).textTheme;
    final textTheme = base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 16),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 14),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodySmall: base.bodySmall?.copyWith(fontSize: 12),
      labelSmall: base.labelSmall?.copyWith(fontSize: 12),
    );

    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const minButtonSize = Size(48, 48);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: minButtonSize),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: scheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      extensions: [
        PrizeColors(
          prize: isDark ? const Color(0xFFE8BF62) : BrandColors.gold,
          onPrize: isDark ? BrandColors.navy : Colors.white,
        ),
      ],
    );
  }
}
