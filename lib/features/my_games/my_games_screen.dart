import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/state_views.dart';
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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabMyGames)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myEntriesProvider.future),
        child: AsyncValueView<List<MyEntry>>(
          value: ref.watch(myEntriesProvider),
          onRetry: () => ref.invalidate(myEntriesProvider),
          isEmpty: (e) => e.isEmpty,
          empty: EmptyView(
            icon: Icons.emoji_events_outlined,
            title: l10n.myGamesEmptyTitle,
            message: l10n.myGamesEmptyBody,
            actionLabel: l10n.myGamesBrowse,
            onAction: () => context.go(AppRoutes.home),
          ),
          data: (entries) => ListView.separated(
            padding: const EdgeInsets.all(Spacing.screen),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: Spacing.m),
            itemBuilder: (_, i) {
              final e = entries[i];
              return Card(
                margin: EdgeInsets.zero,
                child: InkWell(
                  onTap: () => context.push('/competitions/${e.competitionId}'),
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.m),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 112,
                          child: PrizeImage(
                            path: e.imagePath,
                            altText: e.prizeTitle,
                            prizeTitle: e.prizeTitle,
                            radius: 10,
                          ),
                        ),
                        const SizedBox(width: Spacing.m),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: Spacing.xs,
                                children: [
                                  CompetitionStatusChip(
                                    status: e.competitionStatus,
                                  ),
                                  if (e.isDemo) const DemoBadge(),
                                ],
                              ),
                              const SizedBox(height: Spacing.xs),
                              Text(
                                e.prizeTitle,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                l10n.myGamesReference(e.reference),
                                style: theme.textTheme.bodyMedium,
                              ),
                              Text(
                                l10n.myGamesJoined(formatPktDate(e.createdAt)),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
