import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';

/// Shown on Home while the app runs on demonstration data.
class DemoModeBanner extends StatelessWidget {
  const DemoModeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.l,
          vertical: Spacing.m,
        ),
        decoration: BoxDecoration(
          color: ZyvoColors.sage,
          borderRadius: AppRadius.card,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: ZyvoColors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.info_outline,
                size: 18,
                color: ZyvoColors.maroon,
              ),
            ),
            const SizedBox(width: Spacing.m),
            Expanded(
              child: Text(
                AppLocalizations.of(context).commonDemoBanner,
                style: AppTypography.support.copyWith(color: ZyvoColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small "Demo" label for competitions and results.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.s, vertical: 3),
      decoration: BoxDecoration(
        color: ZyvoColors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: ZyvoColors.sageDeep),
      ),
      child: Text(
        AppLocalizations.of(context).commonDemoBadge,
        style: AppTypography.caption.copyWith(
          color: ZyvoColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
