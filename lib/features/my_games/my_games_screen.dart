import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/gift_box.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/prize_art.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../data/competitions/competition_models.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';
import '../competitions/competition_widgets.dart';

/// Tab 2: competitions the user has joined, with their reference.
class MyGamesScreen extends ConsumerWidget {
  const MyGamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      appBar: AppBar(
        title: Text(l10n.tabMyGames),
        backgroundColor: ZyvoColors.porcelain,
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myEntriesProvider.future),
        child: AsyncValueView<List<MyEntry>>(
          value: ref.watch(myEntriesProvider),
          onRetry: () => ref.invalidate(myEntriesProvider),
          isEmpty: (e) => e.isEmpty,
          empty: EmptyView(
            icon: Icons.sports_esports_outlined,
            title: l10n.myGamesEmptyTitle,
            message: l10n.myGamesEmptyBody,
            actionLabel: l10n.myGamesBrowse,
            onAction: () => context.go(AppRoutes.home),
          ),
          data: (entries) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screen,
              Spacing.s,
              Spacing.screen,
              Spacing.xl,
            ),
            itemCount: entries.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: Spacing.m),
            itemBuilder: (_, i) {
              if (i == 0) return _Summary(count: entries.length);
              return FadeSlideIn(
                index: i - 1,
                child: _EntryCard(entry: entries[i - 1]),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Sage header: how many competitions the user has joined.
class _Summary extends StatelessWidget {
  const _Summary({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.l,
        Spacing.m,
        Spacing.s,
        Spacing.m,
      ),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.myGamesSummaryTitle,
                  style: AppTypography.support.copyWith(color: ZyvoColors.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.myGamesCount(count),
                  style: AppTypography.title.copyWith(
                    color: ZyvoColors.maroon,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
          const ExcludeSemantics(
            child: FloatingY(distance: 3, child: GiftBox(size: 96, yaw: -0.5)),
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});

  final MyEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final e = entry;
    return ZyvoCard(
      onTap: () => context.push(AppRoutes.competition(e.competitionId)),
      padding: const EdgeInsets.all(Spacing.m),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 92,
            child: e.imagePath == null
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.m),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.s),
                      child: FittedBox(
                        child: PrizeArt(
                          kind: prizeKindFor(e.prizeTitle),
                          size: 110,
                        ),
                      ),
                    ),
                  )
                : PrizeImage(
                    path: e.imagePath,
                    altText: e.prizeTitle,
                    prizeTitle: e.prizeTitle,
                    expand: true,
                  ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Spacing.xs,
                  runSpacing: Spacing.xs,
                  children: [
                    CompetitionStatusChip(status: e.competitionStatus),
                    if (e.isDemo) const DemoBadge(),
                  ],
                ),
                const SizedBox(height: Spacing.xs + 2),
                Text(
                  e.prizeTitle,
                  style: AppTypography.cardTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: Spacing.xs),
                Row(
                  children: [
                    const Icon(
                      Icons.confirmation_number_outlined,
                      size: 16,
                      color: ZyvoColors.maroon,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        l10n.myGamesReference(e.reference),
                        style: AppTypography.label.copyWith(
                          color: ZyvoColors.maroon,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.myGamesJoined(formatPktDate(e.createdAt)),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: ZyvoColors.inkSoft),
        ],
      ),
    );
  }
}
