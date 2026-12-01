import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/gen/app_localizations.dart';

enum LegalPage { privacy, terms }

/// Privacy policy and terms. Draft text until counsel's review (Phase 7).
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.page});

  final LegalPage page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final (title, body) = switch (page) {
      LegalPage.privacy => (l10n.legalPrivacyTitle, l10n.legalPrivacyBody),
      LegalPage.terms => (l10n.legalTermsTitle, l10n.legalTermsBody),
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Container(
            padding: const EdgeInsets.all(Spacing.m),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              l10n.legalDraftNotice,
              style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
            ),
          ),
          const SizedBox(height: Spacing.l),
          Text(body, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
        ],
      ),
    );
  }
}
