import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/state_views.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';
import '../competitions/competition_widgets.dart';

/// Tab 1: featured carousel and the list of competitions by status.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  CompetitionFilter _filter = CompetitionFilter.open;
  final _carousel = PageController(viewportFraction: 0.88);

  @override
  void dispose() {
    _carousel.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(featuredProvider)
      ..invalidate(competitionListProvider(_filter))
      ..invalidate(notificationsProvider);
    await ref.read(competitionListProvider(_filter).future);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionControllerProvider).value;
    final firstName = session?.firstName ?? '';
    final avatar = ref.watch(avatarImageProvider).value;
    final unread = ref.watch(unreadCountProvider);
    final featured = ref.watch(featuredProvider).value ?? const <Competition>[];
    final list = ref.watch(competitionListProvider(_filter));

    return Scaffold(
      appBar: AppBar(
        titleSpacing: Spacing.screen,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              foregroundImage: avatar,
              child: Text(firstName.isEmpty ? '?' : firstName[0].toUpperCase()),
            ),
            const SizedBox(width: Spacing.m),
            Flexible(
              child: Text(
                l10n.homeWelcome(firstName),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.homeNotificationsTooltip,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => context.push(AppRoutes.notifications),
          ),
          const SizedBox(width: Spacing.xs),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            if (ref.watch(appConfigProvider).demoMode)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  Spacing.screen,
                  Spacing.s,
                  Spacing.screen,
                  0,
                ),
                sliver: SliverToBoxAdapter(child: DemoModeBanner()),
              ),
            if (featured.isNotEmpty) ...[
              _SectionTitle(l10n.homeFeatured),
              SliverToBoxAdapter(
                child: SizedBox(
                  // Grows with the user's text size.
                  height: 190 + MediaQuery.textScalerOf(context).scale(110),
                  child: PageView(
                    controller: _carousel,
                    padEnds: false,
                    children: [
                      for (final c in featured)
                        Padding(
                          padding: const EdgeInsets.only(left: Spacing.screen),
                          child: CompetitionCard(competition: c, compact: true),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            _SectionTitle(l10n.homeAvailable),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
                child: Row(
                  children: [
                    for (final f in CompetitionFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: Spacing.s),
                        child: ChoiceChip(
                          label: Text(switch (f) {
                            CompetitionFilter.open => l10n.filterOpen,
                            CompetitionFilter.upcoming => l10n.filterUpcoming,
                            CompetitionFilter.closed => l10n.filterClosed,
                          }),
                          selected: _filter == f,
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: Spacing.m)),
            ...switch (list) {
              AsyncData(:final value) when value.isEmpty => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(
                    icon: Icons.emoji_events_outlined,
                    title: l10n.homeEmptyTitle,
                    message: switch (_filter) {
                      CompetitionFilter.open => l10n.homeEmptyOpen,
                      CompetitionFilter.upcoming => l10n.homeEmptyUpcoming,
                      CompetitionFilter.closed => l10n.homeEmptyClosed,
                    },
                  ),
                ),
              ],
              AsyncData(:final value) => [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.screen,
                  ),
                  sliver: SliverList.separated(
                    itemCount: value.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: Spacing.m),
                    itemBuilder: (_, i) =>
                        CompetitionCard(competition: value[i]),
                  ),
                ),
                if (ref.read(competitionListProvider(_filter).notifier).hasMore)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.l),
                      child: OutlinedButton(
                        onPressed: () => ref
                            .read(competitionListProvider(_filter).notifier)
                            .loadMore(),
                        child: Text(l10n.loadMore),
                      ),
                    ),
                  ),
              ],
              AsyncError() => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorView(
                    onRetry: () =>
                        ref.invalidate(competitionListProvider(_filter)),
                  ),
                ),
              ],
              _ => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: LoadingView(),
                ),
              ],
            },
            const SliverToBoxAdapter(child: SizedBox(height: Spacing.xl)),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(
      Spacing.screen,
      Spacing.l,
      Spacing.screen,
      Spacing.s,
    ),
    sliver: SliverToBoxAdapter(
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      ),
    ),
  );
}
