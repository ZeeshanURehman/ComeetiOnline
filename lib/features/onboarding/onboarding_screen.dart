import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/storage/preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gift_box.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/prize_art.dart';
import '../../core/widgets/zyvo_brand.dart';
import '../../l10n/gen/app_localizations.dart';

/// Three short pages, shown once per device.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish(String route) async {
    await ref.read(onboardingSeenProvider.notifier).markSeen();
    if (mounted) context.go(route);
  }

  void _goTo(int page) {
    if (reduceMotion(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: AppDurations.medium,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = [
      (l10n.onboardingTitle1, l10n.onboardingBody1, const _DiscoverArt()),
      (l10n.onboardingTitle2, l10n.onboardingBody2, const _ExploreArt()),
      (l10n.onboardingTitle3, l10n.onboardingBody3, const _ResultsArt()),
    ];
    final isLast = _page == pages.length - 1;

    return Scaffold(
      backgroundColor: ZyvoColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.screen,
                Spacing.s,
                Spacing.s,
                0,
              ),
              child: Row(
                children: [
                  const ZyvoWordmark(size: 26),
                  const Spacer(),
                  Visibility(
                    visible: !isLast,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: TextButton(
                      onPressed: () => _goTo(pages.length - 1),
                      child: Text(l10n.onboardingSkip),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, index) {
                  final (title, body, art) = pages[index];
                  return LayoutBuilder(
                    builder: (context, c) => SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.screen,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: c.maxHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: Spacing.l),
                            ExcludeSemantics(
                              child: AspectRatio(aspectRatio: 1.05, child: art),
                            ),
                            const SizedBox(height: Spacing.xxl),
                            Text(
                              title,
                              style: AppTypography.display.copyWith(
                                fontSize: 28,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: Spacing.m),
                            Text(
                              body,
                              style: AppTypography.body.copyWith(
                                color: ZyvoColors.inkSoft,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: Spacing.l),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
              child: _PageDots(count: pages.length, current: _page),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.screen,
                Spacing.xl,
                Spacing.screen,
                Spacing.l,
              ),
              child: isLast
                  ? Column(
                      children: [
                        FilledButton(
                          onPressed: () => _finish(AppRoutes.register),
                          child: Text(l10n.onboardingCreateAccount),
                        ),
                        const SizedBox(height: Spacing.s),
                        OutlinedButton(
                          onPressed: () => _finish(AppRoutes.signIn),
                          child: Text(l10n.onboardingHaveAccount),
                        ),
                      ],
                    )
                  : FilledButton(
                      onPressed: () => _goTo(_page + 1),
                      child: Row(
                        children: [
                          const SizedBox(width: 24),
                          Expanded(
                            child: Text(
                              l10n.onboardingNext,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const Icon(Icons.arrow_forward, size: 22),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft sage shapes the onboarding illustrations float on (storyboard:
/// no hard frame around the art).
class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: c.maxWidth * 0.04,
            top: c.maxHeight * 0.1,
            child: Container(
              width: c.maxWidth * 0.82,
              height: c.maxWidth * 0.82,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: c.maxWidth * 0.36,
              height: c.maxWidth * 0.36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ZyvoColors.blush.withValues(alpha: 0.7),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Places [child] at a fractional position of the panel, sized by width.
class _At extends StatelessWidget {
  const _At(this.x, this.y, this.size, this.child, {this.phase = 0});

  final double x, y, size, phase;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment(x, y),
      child: FractionallySizedBox(
        widthFactor: size,
        child: AspectRatio(
          aspectRatio: 1,
          child: FloatingY(
            phase: phase,
            child: FittedBox(
              child: SizedBox.square(dimension: 200, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscoverArt extends StatelessWidget {
  const _DiscoverArt();

  @override
  Widget build(BuildContext context) => const _Panel(
    children: [
      _At(
        -0.55,
        -0.6,
        0.5,
        PrizeArt(kind: PrizeKind.headphones, size: 200),
        phase: 0.3,
      ),
      _At(
        0.75,
        -0.5,
        0.42,
        PrizeArt(kind: PrizeKind.phone, size: 200, shadow: false),
        phase: 0.6,
      ),
      _At(0.25, 0.75, 0.74, GiftBox(size: 200, yaw: -0.5)),
    ],
  );
}

class _ExploreArt extends StatelessWidget {
  const _ExploreArt();

  @override
  Widget build(BuildContext context) => _Panel(
    children: [
      for (final (x, y, kind, phase) in const [
        (-0.5, -0.45, PrizeKind.phone, 0.0),
        (0.5, -0.45, PrizeKind.headphones, 0.25),
        (-0.5, 0.55, PrizeKind.watch, 0.5),
        (0.5, 0.55, PrizeKind.tv, 0.75),
      ])
        _At(
          x,
          y,
          0.42,
          _ArtCard(child: PrizeArt(kind: kind, size: 150)),
          phase: phase,
        ),
    ],
  );
}

class _ResultsArt extends StatelessWidget {
  const _ResultsArt();

  @override
  Widget build(BuildContext context) => const _Panel(
    children: [
      _At(
        -0.1,
        0.6,
        0.78,
        GiftBox(
          size: 200,
          yaw: -0.3,
          ribbon: 0,
          bow: 0,
          lidAngle: 0.12,
          lidLift: 0.42,
          glow: 0.9,
        ),
      ),
      _At(0.8, -0.55, 0.3, _CheckBadge(), phase: 0.4),
    ],
  );
}

class _ArtCard extends StatelessWidget {
  const _ArtCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ZyvoColors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: AppShadows.card,
      ),
      child: Center(child: child),
    );
  }
}

class _CheckBadge extends StatelessWidget {
  const _CheckBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(30),
      decoration: const BoxDecoration(
        color: ZyvoColors.white,
        shape: BoxShape.circle,
        boxShadow: AppShadows.raised,
      ),
      child: const Icon(Icons.verified, color: ZyvoColors.maroon, size: 90),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        children: List.generate(count, (i) {
          final active = i == current;
          return AnimatedContainer(
            duration: AppDurations.medium,
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: Spacing.xs),
            width: active ? 26 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: active ? ZyvoColors.maroon : ZyvoColors.sageDeep,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          );
        }),
      ),
    );
  }
}
