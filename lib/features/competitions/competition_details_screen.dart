import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/success_dialog.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/competitions/competition_repository.dart';
import '../../l10n/gen/app_localizations.dart';
import 'competition_providers.dart';
import 'competition_widgets.dart';

/// Full competition page, opened on top of the tabs.
class CompetitionDetailsScreen extends ConsumerWidget {
  const CompetitionDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(competitionProvider(id));
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (value.value case final c?)
            IconButton(
              tooltip: l10n.detailsShare,
              icon: const Icon(Icons.share_outlined),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '${c.title} on Zyvo'));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.detailsShareCopied)),
                );
              },
            ),
        ],
      ),
      body: AsyncValueView<Competition?>(
        value: value,
        onRetry: () => ref.invalidate(competitionProvider(id)),
        isEmpty: (c) => c == null,
        empty: EmptyView(
          icon: Icons.search_off,
          title: l10n.detailsNotFound,
          message: '',
        ),
        data: (c) => _Details(competition: c!),
      ),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.competition});

  final Competition competition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = competition;
    final now = clock.now().toUtc();

    Widget fact(IconData icon, String label, String value) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Spacing.screen,
        0,
        Spacing.screen,
        Spacing.xxl,
      ),
      children: [
        SizedBox(
          height: 220,
          child: c.images.length <= 1
              ? PrizeImage(
                  path: c.images.firstOrNull?.path,
                  altText: c.images.firstOrNull?.altText ?? c.prizeTitle,
                  prizeTitle: c.prizeTitle,
                )
              : PageView(
                  children: [
                    for (final img in c.images)
                      Padding(
                        padding: const EdgeInsets.only(right: Spacing.s),
                        child: PrizeImage(
                          path: img.path,
                          altText: img.altText,
                          prizeTitle: c.prizeTitle,
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: Spacing.l),
        Wrap(
          spacing: Spacing.s,
          children: [
            CompetitionStatusChip(status: c.status),
            if (c.isDemo) const DemoBadge(),
          ],
        ),
        const SizedBox(height: Spacing.s),
        Semantics(
          header: true,
          child: Text(c.prizeTitle, style: theme.textTheme.headlineSmall),
        ),
        Text(
          c.title,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Spacing.m),
        Text(l10n.detailsPrizeValue, style: theme.textTheme.bodySmall),
        PrizeValue(c.prizeValuePkr, large: true),
        if (c.description.isNotEmpty) ...[
          const SizedBox(height: Spacing.m),
          Text(c.description, style: theme.textTheme.bodyLarge),
        ],
        const SizedBox(height: Spacing.s),
        fact(
          Icons.event_available,
          l10n.detailsOpens,
          formatPktDateTime(c.opensAt),
        ),
        fact(
          Icons.event_busy,
          l10n.detailsCloses,
          formatPktDateTime(c.closesAt),
        ),
        fact(
          Icons.people_outline,
          l10n.detailsParticipants,
          '${c.verifiedParticipants}',
        ),
        if (c.isParticipating)
          Card(
            color: theme.colorScheme.primaryContainer,
            child: ListTile(
              leading: Icon(
                Icons.check_circle,
                color: theme.colorScheme.onPrimaryContainer,
              ),
              title: Text(l10n.detailsYourEntry),
              subtitle: Text(l10n.detailsReference(c.myReference!)),
            ),
          ),
        const SizedBox(height: Spacing.m),
        Text(l10n.detailsEligibility, style: theme.textTheme.titleMedium),
        const SizedBox(height: Spacing.s),
        for (final line in [
          l10n.eligibilityVerified,
          l10n.eligibilityAge(c.minAge),
          l10n.eligibilityOnce,
          l10n.eligibilityFree,
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check, size: 20),
                const SizedBox(width: Spacing.s),
                Expanded(child: Text(line)),
              ],
            ),
          ),
        if (c.rulesText != null)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(l10n.detailsRules(c.rulesVersion ?? 1)),
            children: [Text(c.rulesText!, style: theme.textTheme.bodyMedium)],
          ),
        const SizedBox(height: Spacing.l),
        FilledButton(
          onPressed: c.canParticipate(now)
              ? () => _participate(context, ref, c)
              : null,
          child: Text(participationLabel(l10n, c, now)),
        ),
      ],
    );
  }

  Future<void> _participate(
    BuildContext context,
    WidgetRef ref,
    Competition c,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.xl,
            0,
            Spacing.xl,
            Spacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.confirmTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: Spacing.m),
              Text(
                c.prizeTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: Spacing.s),
              Text(l10n.confirmBody(c.rulesVersion ?? 1)),
              if (c.isDemo) ...[
                const SizedBox(height: Spacing.s),
                Text(
                  l10n.confirmDemo,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
                ),
              ],
              const SizedBox(height: Spacing.xl),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.confirmAction),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final reference = await ref
          .read(competitionRepositoryProvider)
          .participate(c.id);
      refreshAfterParticipation(ref, c.id);
      if (!context.mounted) return;
      await showSuccessDialog(
        context,
        title: l10n.successTitle,
        message: l10n.successBody(reference),
        actionLabel: l10n.successAction,
      );
    } catch (error) {
      if (!context.mounted) return;
      refreshAfterParticipation(ref, c.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AppFailure.from(error).message)));
    }
  }
}
