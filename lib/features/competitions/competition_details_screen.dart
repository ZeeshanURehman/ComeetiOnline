import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/prize_art.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/success_dialog.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/competitions/competition_repository.dart';
import '../../l10n/gen/app_localizations.dart';
import 'competition_providers.dart';
import 'competition_widgets.dart';
import 'product_stage.dart';

/// Full competition page, opened on top of the tabs.
class CompetitionDetailsScreen extends ConsumerWidget {
  const CompetitionDetailsScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(competitionProvider(id));
    final c = value.value;
    final now = clock.now().toUtc();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.detailsScreenTitle),
        actions: [
          if (c != null)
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
      // The main action stays in reach while reading.
      bottomNavigationBar: c == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(
                Spacing.screen,
                Spacing.s,
                Spacing.screen,
                Spacing.l,
              ),
              child: FilledButton(
                onPressed: c.canParticipate(now)
                    ? () => _participate(context, ref, c)
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text(participationLabel(l10n, c, now))),
                    const SizedBox(width: Spacing.s),
                    Icon(
                      c.isParticipating
                          ? Icons.check_circle
                          : Icons.arrow_forward,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.competition});

  final Competition competition;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = competition;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Spacing.screen,
        Spacing.xs,
        Spacing.screen,
        Spacing.xl,
      ),
      children: [
        // Hero: real photos when the competition has them, otherwise the
        // illustrative prize on its podium.
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: SizedBox(
            height: 250,
            child: c.images.isEmpty
                ? DecoratedBox(
                    decoration: sageStudio,
                    child: ProductStage(
                      competitionId: c.id,
                      prizeTitle: c.prizeTitle,
                    ),
                  )
                : PageView(
                    children: [
                      for (final img in c.images)
                        PrizeImage(
                          path: img.path,
                          altText: img.altText,
                          prizeTitle: c.prizeTitle,
                          radius: 0,
                          expand: true,
                        ),
                    ],
                  ),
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
          child: Text(
            c.prizeTitle,
            style: AppTypography.display.copyWith(
              color: ZyvoColors.ink,
              fontSize: 26,
            ),
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(c.title, style: AppTypography.support),
        const SizedBox(height: Spacing.l),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatTile(
                icon: Icons.event_outlined,
                label: l10n.detailsCloses,
                value: formatPktShort(c.closesAt),
              ),
              const SizedBox(width: Spacing.s),
              _StatTile(
                icon: Icons.groups_outlined,
                label: l10n.detailsParticipants,
                value: '${c.verifiedParticipants}',
              ),
              const SizedBox(width: Spacing.s),
              _StatTile(
                icon: Icons.redeem_outlined,
                label: l10n.detailsPrizeValue,
                value: formatPkr(c.prizeValuePkr),
                highlight: true,
              ),
            ],
          ),
        ),
        if (c.isParticipating) ...[
          const SizedBox(height: Spacing.l),
          Container(
            padding: const EdgeInsets.all(Spacing.l),
            decoration: BoxDecoration(
              color: ZyvoColors.sage,
              borderRadius: AppRadius.card,
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: ZyvoColors.success),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.detailsYourEntry,
                        style: AppTypography.bodyStrong,
                      ),
                      Text(
                        l10n.detailsReference(c.myReference!),
                        style: AppTypography.support.copyWith(
                          color: ZyvoColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (c.status == CompetitionStatus.resultsPublished) ...[
          const SizedBox(height: Spacing.l),
          _ResultPanel(competitionId: c.id),
        ],
        if (c.description.isNotEmpty) ...[
          const SizedBox(height: Spacing.xl),
          Text(l10n.detailsAbout, style: AppTypography.section),
          const SizedBox(height: Spacing.s),
          Text(c.description, style: AppTypography.body.copyWith(height: 1.5)),
        ],
        const SizedBox(height: Spacing.xl),
        Text(l10n.detailsEligibility, style: AppTypography.section),
        const SizedBox(height: Spacing.m),
        for (final line in [
          l10n.eligibilityVerified,
          l10n.eligibilityAge(c.minAge),
          l10n.eligibilityOnce,
          l10n.eligibilityFree,
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.s),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: ZyvoColors.sage,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 16,
                    color: ZyvoColors.success,
                  ),
                ),
                const SizedBox(width: Spacing.m),
                Expanded(child: Text(line, style: AppTypography.body)),
              ],
            ),
          ),
        if (c.rulesText != null) ...[
          const SizedBox(height: Spacing.m),
          Container(
            decoration: BoxDecoration(
              color: ZyvoColors.porcelain,
              borderRadius: AppRadius.card,
            ),
            padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.description_outlined,
                color: ZyvoColors.maroon,
              ),
              title: Text(
                l10n.detailsRules(c.rulesVersion ?? 1),
                style: AppTypography.bodyStrong,
              ),
              childrenPadding: const EdgeInsets.only(bottom: Spacing.l),
              children: [
                Text(
                  c.rulesText!,
                  style: AppTypography.support.copyWith(height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.s,
          vertical: Spacing.m,
        ),
        decoration: BoxDecoration(
          color: ZyvoColors.white,
          borderRadius: BorderRadius.circular(AppRadius.l),
          border: Border.all(color: ZyvoColors.line),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          children: [
            Icon(icon, color: ZyvoColors.maroon, size: 22),
            const SizedBox(height: Spacing.xs),
            Text(
              label,
              style: AppTypography.caption,
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: AppTypography.bodyStrong.copyWith(
                color: highlight ? ZyvoColors.maroon : ZyvoColors.ink,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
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
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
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
              style: AppTypography.title,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Spacing.l),
            Container(
              padding: const EdgeInsets.all(Spacing.m),
              decoration: BoxDecoration(
                color: ZyvoColors.porcelain,
                borderRadius: AppRadius.card,
              ),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: ZyvoColors.sage,
                      borderRadius: BorderRadius.circular(AppRadius.m),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: PrizeArt(
                        kind: prizeKindFor(c.prizeTitle),
                        size: 52,
                        shadow: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: Spacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.prizeTitle, style: AppTypography.cardTitle),
                        PrizeValue(c.prizeValuePkr),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.l),
            Text(
              l10n.confirmBody(c.rulesVersion ?? 1),
              style: AppTypography.support.copyWith(color: ZyvoColors.ink),
              textAlign: TextAlign.center,
            ),
            if (c.isDemo) ...[
              const SizedBox(height: Spacing.m),
              Container(
                padding: const EdgeInsets.all(Spacing.m),
                decoration: BoxDecoration(
                  color: ZyvoColors.sage,
                  borderRadius: BorderRadius.circular(AppRadius.m),
                ),
                child: Text(
                  l10n.confirmDemo,
                  style: AppTypography.support.copyWith(color: ZyvoColors.ink),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.confirmAction),
            ),
            const SizedBox(height: Spacing.s),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.confirmCancel),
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
    final openMyGames = await showSuccessDialog(
      context,
      title: l10n.successTitle,
      message: l10n.successBody(reference),
      actionLabel: l10n.successAction,
      secondaryLabel: l10n.successMyGames,
    );
    if (openMyGames && context.mounted) context.go(AppRoutes.myGames);
  } catch (error) {
    if (!context.mounted) return;
    refreshAfterParticipation(ref, c.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(AppFailure.from(error).message)));
  }
}

/// The published result for this competition (Results tab details).
class _ResultPanel extends ConsumerWidget {
  const _ResultPanel({required this.competitionId});

  final String competitionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final result = ref
        .watch(resultsProvider)
        .value
        ?.where((r) => r.competitionId == competitionId)
        .firstOrNull;
    if (result == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(Spacing.l),
      decoration: BoxDecoration(
        color: ZyvoColors.sage,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events_outlined, color: ZyvoColors.maroon),
              const SizedBox(width: Spacing.s),
              Expanded(
                child: Text(l10n.statusResult, style: AppTypography.cardTitle),
              ),
            ],
          ),
          const SizedBox(height: Spacing.s),
          for (final w in result.winners)
            Text(
              '${l10n.resultsWinner}: ${w.displayName}, ${w.city}',
              style: AppTypography.bodyStrong,
            ),
          const SizedBox(height: Spacing.xs),
          Text(
            l10n.resultsAnnounced(formatPktDate(result.announcedAt)),
            style: AppTypography.caption.copyWith(color: ZyvoColors.ink),
          ),
          if (result.isDemo) ...[
            const SizedBox(height: Spacing.xs),
            Text(
              l10n.resultsDemoNote,
              style: AppTypography.caption.copyWith(color: ZyvoColors.ink),
            ),
          ],
        ],
      ),
    );
  }
}
