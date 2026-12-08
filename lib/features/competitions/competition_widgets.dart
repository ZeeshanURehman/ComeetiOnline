import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/prize_art.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/competitions/competition_repository.dart';
import '../../l10n/gen/app_localizations.dart';

/// 16:9 prize photo. While loading, or without a photo, it shows an
/// illustrative prize on sage (never presented as the actual product).
class PrizeImage extends ConsumerWidget {
  const PrizeImage({
    super.key,
    this.path,
    this.altText = '',
    this.radius = AppRadius.m,
    this.expand = false,
    this.prizeTitle = '',
  });

  final String? path;
  final String altText;
  final double radius;

  /// Fill the given space (featured carousel) instead of a fixed 16:9 box.
  final bool expand;

  /// Picks the illustration shown when there is no photo.
  final String prizeTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(competitionRepositoryProvider).imageUrl(path);
    final placeholder = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [ZyvoColors.sage, ZyvoColors.porcelain],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
      ),
      child: Center(
        child: FractionallySizedBox(
          heightFactor: 0.72,
          child: AspectRatio(
            aspectRatio: 1,
            child: FittedBox(child: PrizeArt(kind: prizeKindFor(prizeTitle))),
          ),
        ),
      ),
    );
    final Widget image = url == null
        ? Semantics(label: altText, image: true, child: placeholder)
        : Image.network(
            url,
            fit: BoxFit.cover,
            semanticLabel: altText,
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : placeholder,
            errorBuilder: (_, _, _) => placeholder,
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: expand
          ? SizedBox.expand(child: image)
          : AspectRatio(aspectRatio: 16 / 9, child: image),
    );
  }
}

/// Status chip with words (never colour alone).
class CompetitionStatusChip extends StatelessWidget {
  const CompetitionStatusChip({super.key, required this.status});

  final CompetitionStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label, bg, fg) = switch (status) {
      CompetitionStatus.open => (
        l10n.statusOpen,
        ZyvoColors.maroon,
        ZyvoColors.white,
      ),
      CompetitionStatus.scheduled => (
        l10n.statusUpcoming,
        ZyvoColors.blush,
        ZyvoColors.maroonDeep,
      ),
      CompetitionStatus.resultsPublished => (
        l10n.statusResult,
        ZyvoColors.white,
        ZyvoColors.success,
      ),
      CompetitionStatus.cancelled => (
        l10n.statusCancelled,
        ZyvoColors.errorSoft,
        ZyvoColors.error,
      ),
      _ => (l10n.statusClosed, ZyvoColors.white, ZyvoColors.inkSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.s, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: bg == ZyvoColors.white
            ? Border.all(color: ZyvoColors.line)
            : null,
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Prize value in signature maroon, the largest number on a card.
class PrizeValue extends StatelessWidget {
  const PrizeValue(this.amount, {super.key, this.large = false});

  final int amount;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prize = theme.extension<PrizeColors>()!.prize;
    return Text(
      formatPkr(amount),
      style:
          (large ? theme.textTheme.headlineSmall : theme.textTheme.titleLarge)
              ?.copyWith(color: prize, fontWeight: FontWeight.w700),
    );
  }
}

/// What the participation button says for this user and competition.
String participationLabel(AppLocalizations l10n, Competition c, DateTime now) {
  if (c.isParticipating) return l10n.actionParticipating;
  if (c.status == CompetitionStatus.scheduled || now.isBefore(c.opensAt)) {
    return l10n.actionOpensOn(formatPktShort(c.opensAt));
  }
  if (c.isFull && c.status == CompetitionStatus.open) return l10n.actionFull;
  if (c.status == CompetitionStatus.open && now.isBefore(c.closesAt)) {
    return l10n.actionParticipate;
  }
  return l10n.statusClosed;
}

/// Competition card for Home: illustration or photo, prize, value, dates
/// and what the user can do. No participant counts or urgency cues here.
class CompetitionCard extends StatelessWidget {
  const CompetitionCard({super.key, required this.competition});

  final Competition competition;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = competition;
    final now = clock.now().toUtc();
    final image = c.images.isEmpty ? null : c.images.first;
    void open() => context.push(AppRoutes.competition(c.id));

    return PressableScale(
      onTap: open,
      child: Container(
        decoration: BoxDecoration(
          color: ZyvoColors.white,
          borderRadius: AppRadius.card,
          boxShadow: AppShadows.card,
        ),
        padding: const EdgeInsets.all(Spacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                PrizeImage(
                  path: image?.path,
                  altText: image?.altText ?? c.prizeTitle,
                  prizeTitle: c.prizeTitle,
                  radius: AppRadius.m,
                ),
                if (c.isDemo)
                  const Positioned(
                    top: Spacing.s,
                    left: Spacing.s,
                    child: DemoBadge(),
                  ),
                Positioned(
                  top: Spacing.s,
                  right: Spacing.s,
                  child: CompetitionStatusChip(status: c.status),
                ),
              ],
            ),
            const SizedBox(height: Spacing.m),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.prizeTitle,
                    style: AppTypography.cardTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    c.title,
                    style: AppTypography.support,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: Spacing.xs),
                  PrizeValue(c.prizeValuePkr),
                  const SizedBox(height: Spacing.s),
                  Row(
                    children: [
                      const Icon(
                        Icons.event_outlined,
                        size: 16,
                        color: ZyvoColors.inkSoft,
                      ),
                      const SizedBox(width: Spacing.xs),
                      Expanded(
                        child: Text(
                          l10n.cardDates(
                            formatPktShort(c.opensAt),
                            formatPktShort(c.closesAt),
                          ),
                          style: AppTypography.caption,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Spacing.m),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.m,
                          vertical: Spacing.xs + 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.isParticipating
                              ? ZyvoColors.sage
                              : ZyvoColors.blush,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (c.isParticipating) ...[
                              const Icon(
                                Icons.check_circle,
                                size: 16,
                                color: ZyvoColors.success,
                              ),
                              const SizedBox(width: Spacing.xs),
                            ],
                            Text(
                              participationLabel(l10n, c, now),
                              style: AppTypography.label.copyWith(
                                color: c.isParticipating
                                    ? ZyvoColors.success
                                    : ZyvoColors.maroon,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_forward,
                        size: 20,
                        color: ZyvoColors.maroon,
                      ),
                    ],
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

/// Placeholder card while competitions load.
class CompetitionCardSkeleton extends StatelessWidget {
  const CompetitionCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ZyvoColors.white,
        borderRadius: AppRadius.card,
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.all(Spacing.m),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Skeleton(height: double.infinity, radius: AppRadius.m),
          ),
          SizedBox(height: Spacing.m),
          Skeleton(height: 18, width: 180),
          SizedBox(height: Spacing.s),
          Skeleton(height: 14, width: 120),
          SizedBox(height: Spacing.s),
          Skeleton(height: 22, width: 140),
        ],
      ),
    );
  }
}
