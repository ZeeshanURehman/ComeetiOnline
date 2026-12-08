import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The Zyvo wordmark: lowercase "zyvo." in signature maroon, as in the
/// approved storyboard (the native splash uses the same artwork).
class ZyvoWordmark extends StatelessWidget {
  const ZyvoWordmark({
    super.key,
    this.size = 44,
    this.color = ZyvoColors.maroon,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Zyvo',
      excludeSemantics: true,
      child: Builder(
        builder: (context) {
          final style = TextStyle(
            fontFamily: AppTypography.family,
            fontSize: size,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: -size * 0.04,
            height: 1,
          );
          // The full stop sits tight against the "o", as in the logo.
          return Text.rich(
            TextSpan(
              text: 'zyv',
              children: [
                TextSpan(
                  text: 'o',
                  style: TextStyle(letterSpacing: -size * 0.1),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            textScaler: TextScaler.noScaling,
            style: style,
          );
        },
      ),
    );
  }
}

class ZyvoTagline extends StatelessWidget {
  const ZyvoTagline({super.key, this.fontSize = 15, this.color});

  final double fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Expect Extraordinary.',
      style: AppTypography.support.copyWith(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: color ?? ZyvoColors.maroon.withValues(alpha: 0.88),
      ),
    );
  }
}

/// Wordmark with the tagline underneath, for auth screens.
class ZyvoBrandHeader extends StatelessWidget {
  const ZyvoBrandHeader({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ZyvoWordmark(size: size),
        const SizedBox(height: Spacing.s),
        const ZyvoTagline(),
      ],
    );
  }
}
