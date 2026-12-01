import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/state_views.dart';
import '../../data/competitions/competition_models.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';
import '../competitions/competition_widgets.dart';

/// Tab 3: results published by the team. Every demo result is labelled.
class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabResults)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(resultsProvider.future),
        child: AsyncValueView<List<PublishedResult>>(
          value: ref.watch(resultsProvider),
          onRetry: () => ref.invalidate(resultsProvider),
          isEmpty: (r) => r.isEmpty,
          empty: EmptyView(
            icon: Icons.campaign_outlined,
            title: l10n.resultsEmptyTitle,
            message: l10n.resultsEmptyBody,
          ),
          data: (results) => ListView.separated(
            padding: const EdgeInsets.all(Spacing.screen),
            itemCount: results.length,
            separatorBuilder: (_, _) => const SizedBox(height: Spacing.m),
            itemBuilder: (_, i) {
              final r = results[i];
              return Card(
                margin: EdgeInsets.zero,
                child: InkWell(
                  onTap: () => context.push('/competitions/${r.competitionId}'),
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            PrizeImage(
                              path: r.imagePath,
                              altText: r.prizeTitle,
                              radius: 12,
                            ),
                            if (r.isDemo)
                              const Positioned(
                                top: Spacing.s,
                                left: Spacing.s,
                                child: DemoBadge(),
                              ),
                          ],
                        ),
                        const SizedBox(height: Spacing.m),
                        Text(r.prizeTitle, style: theme.textTheme.titleMedium),
                        Text(r.title, style: theme.textTheme.bodyMedium),
                        PrizeValue(r.prizeValuePkr),
                        Text(
                          l10n.resultsAnnounced(formatPktDate(r.announcedAt)),
                          style: theme.textTheme.bodySmall,
                        ),
                        const Divider(height: Spacing.xl),
                        for (final w in r.winners)
                          Row(
                            children: [
                              const Icon(Icons.emoji_events),
                              const SizedBox(width: Spacing.s),
                              Expanded(
                                child: Text(
                                  '${l10n.resultsWinner}: ${w.displayName}, ${w.city}',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                        if (r.isDemo) ...[
                          const SizedBox(height: Spacing.s),
                          Text(
                            l10n.resultsDemoNote,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.tertiary,
                            ),
                          ),
                        ],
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
