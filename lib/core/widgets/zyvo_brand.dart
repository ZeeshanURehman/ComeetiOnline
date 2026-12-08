import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The Zyvo wordmark: lowercase "zyvo" in signature maroon with the sage
/// accent dot from the app icon.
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'zyvo',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: AppTypography.family,
              fontSize: size,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -size * 0.04,
              height: 1,
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: size * 0.12, left: size * 0.04),
            child: Container(
              width: size * 0.2,
              height: size * 0.2,
              decoration: BoxDecoration(
                color: ZyvoColors.sage,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ZyvoColors.sageDeep,
                  width: size * 0.02,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ZyvoTagline extends StatelessWidget {
  const ZyvoTagline({super.key, this.fontSize = 15});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Expect Extraordinary.',
      style: AppTypography.support.copyWith(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: ZyvoColors.inkSoft,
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
