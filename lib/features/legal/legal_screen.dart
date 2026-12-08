import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../l10n/gen/app_localizations.dart';

enum LegalPage { privacy, terms }

/// Privacy policy and terms. Draft text until counsel's review (Phase 7).
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.page});

  final LegalPage page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, body, icon) = switch (page) {
      LegalPage.privacy => (
        l10n.legalPrivacyTitle,
        l10n.legalPrivacyBody,
        Icons.privacy_tip_outlined,
      ),
      LegalPage.terms => (
        l10n.legalTermsTitle,
        l10n.legalTermsBody,
        Icons.description_outlined,
      ),
    };
    // One card per paragraph group keeps long text easy to scan.
    final paragraphs = body
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      appBar: AppBar(title: Text(title), backgroundColor: ZyvoColors.porcelain),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.screen,
          Spacing.s,
          Spacing.screen,
          Spacing.xxl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(Spacing.l),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
              ),
            ),
            child: Row(
              children: [
                IconBubble(icon, size: 56, background: ZyvoColors.white),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: AppTypography.cardTitle),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.legalDraftNotice,
                        style: AppTypography.caption.copyWith(
                          color: ZyvoColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.l),
          ZyvoCard(
            padding: const EdgeInsets.all(Spacing.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, p) in paragraphs.indexed) ...[
                  if (i > 0) const SizedBox(height: Spacing.l),
                  Text(p, style: AppTypography.body.copyWith(height: 1.6)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
