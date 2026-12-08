import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/decor.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/prize_art.dart';
import '../../core/widgets/state_views.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';
import '../competitions/competition_widgets.dart';

/// Tab 1: greeting, featured banners and competitions by status.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  CompetitionFilter _filter = CompetitionFilter.open;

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
    final featured = ref.watch(featuredProvider).value ?? const <Competition>[];
    final list = ref.watch(competitionListProvider(_filter));

    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: _HomeHeader()),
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
                SliverToBoxAdapter(child: _FeaturedCarousel(items: featured)),
              ],
              _SectionTitle(l10n.homeAvailable),
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.screen,
                  ),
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
                      icon: Icons.redeem_outlined,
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
                    sliver: SliverGrid.builder(
                      gridDelegate: _tileGrid(context),
                      itemCount: value.length,
                      itemBuilder: (_, i) => FadeSlideIn(
                        index: i,
                        child: CompetitionTile(competition: value[i]),
                      ),
                    ),
                  ),
                  if (ref
                      .read(competitionListProvider(_filter).notifier)
                      .hasMore)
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
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.screen,
                    ),
                    sliver: SliverGrid.builder(
                      gridDelegate: _tileGrid(context),
                      itemCount: 4,
                      itemBuilder: (_, _) => const CompetitionTileSkeleton(),
                    ),
                  ),
                ],
              },
              const SliverToBoxAdapter(child: SizedBox(height: Spacing.xl)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two columns of competition tiles; taller when the text is larger.
SliverGridDelegate _tileGrid(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  final columns = MediaQuery.sizeOf(context).width < 340 ? 1 : 2;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    mainAxisSpacing: Spacing.m,
    crossAxisSpacing: Spacing.m,
    mainAxisExtent: 128 + 150 * scale,
  );
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionControllerProvider).value;
    final firstName = session?.firstName ?? '';
    final avatar = ref.watch(avatarImageProvider).value;
    final unread = ref.watch(unreadCountProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.screen,
        Spacing.l,
        Spacing.m,
        Spacing.s,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: ZyvoColors.sage,
            foregroundColor: ZyvoColors.maroon,
            foregroundImage: avatar,
            child: Text(
              firstName.isEmpty ? '?' : firstName[0].toUpperCase(),
              style: AppTypography.section.copyWith(color: ZyvoColors.maroon),
            ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.homeWelcome(firstName),
                          style: AppTypography.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    // Decorative wave, as in the storyboard.
                    const ExcludeSemantics(
                      child: Text(' \u{1F44B}', style: TextStyle(fontSize: 20)),
                    ),
                  ],
                ),
                Text(l10n.homeGreeting, style: AppTypography.support),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: ZyvoColors.white,
              shape: BoxShape.circle,
              boxShadow: AppShadows.card,
            ),
            child: IconButton(
              tooltip: l10n.homeNotificationsTooltip,
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(
                  Icons.notifications_outlined,
                  color: ZyvoColors.ink,
                ),
              ),
              onPressed: () => context.push(AppRoutes.notifications),
            ),
          ),
        ],
      ),
    );
  }
}

/// Featured banners. Swiped by hand only: no automatic advance.
class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({required this.items});

  final List<Competition> items;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  final _controller = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = widget.items.length;
    return Column(
      children: [
        SizedBox(
          // Grows with the user's text size.
          height: 124 + MediaQuery.textScalerOf(context).scale(100),
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            itemCount: count,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(
                left: Spacing.screen,
                right: i == count - 1 ? Spacing.screen : 0,
              ),
              child: Semantics(
                container: true,
                label: l10n.homeFeaturedPage(i + 1, count),
                child: FeaturedBanner(competition: widget.items[i]),
              ),
            ),
          ),
        ),
        if (count > 1) ...[
          const SizedBox(height: Spacing.m),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  AnimatedContainer(
                    duration: AppDurations.medium,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 20 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? ZyvoColors.maroon
                          : ZyvoColors.sageDeep,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Sage featured banner (approved storyboard): label, prize, value, a pill
/// button and the floating prize art in its orbit ring. The art is
/// illustrative, never presented as a photo of the actual product.
class FeaturedBanner extends StatelessWidget {
  const FeaturedBanner({super.key, required this.competition});

  final Competition competition;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = competition;
    void open() => context.push(AppRoutes.competition(c.id));
    return PressableScale(
      onTap: open,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [ZyvoColors.sage, Color(0xFFEAF2EB)],
          ),
          boxShadow: AppShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ZyvoColors.white.withValues(alpha: 0.45),
                ),
              ),
            ),
            Positioned(
              right: Spacing.s,
              top: 0,
              bottom: 0,
              width: 150,
              child: ExcludeSemantics(
                child: Center(
                  child: FloatingY(
                    child: Hero(
                      tag: 'prize-art-${c.id}',
                      child: OrbitRing(
                        widthFactor: 1.1,
                        heightFactor: 0.3,
                        yOffset: 0.18,
                        child: PrizeArt(
                          kind: prizeKindFor(c.prizeTitle),
                          size: 130,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.l,
                150,
                Spacing.l,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.homeFeaturedLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            color: ZyvoColors.maroon,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      if (c.isDemo) ...[
                        const SizedBox(width: Spacing.s),
                        const DemoBadge(),
                      ],
                    ],
                  ),
                  const SizedBox(height: Spacing.xs),
                  // The title gives way first when text is very large.
                  Flexible(
                    child: Text(
                      c.prizeTitle,
                      style: AppTypography.title.copyWith(
                        fontSize: 20,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 2),
                  PrizeValue(c.prizeValuePkr),
                  const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: open,
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.l,
                        ),
                        textStyle: AppTypography.label,
                      ),
                      label: Text(l10n.homeViewDetails),
                    ),
                  ),
                ],
              ),
            ),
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
      Spacing.xl,
      Spacing.screen,
      Spacing.m,
    ),
    sliver: SliverToBoxAdapter(
      child: Semantics(
        header: true,
        child: Text(text, style: AppTypography.section),
      ),
    ),
  );
}
