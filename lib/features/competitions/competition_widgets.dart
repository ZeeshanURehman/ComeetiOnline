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

/// Competition tile for the Home grid (approved storyboard): prize art or
/// photo on sage, prize, value, closing date and what the user can do. No
/// participant counts, countdowns or other urgency cues.
class CompetitionTile extends StatelessWidget {
  const CompetitionTile({super.key, required this.competition});

  final Competition competition;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = competition;
    final now = clock.now().toUtc();
    final image = c.images.isEmpty ? null : c.images.first;
    final upcoming =
        c.status == CompetitionStatus.scheduled || now.isBefore(c.opensAt);
    final canJoin = c.canParticipate(now);

    return Semantics(
      button: true,
      child: PressableScale(
        onTap: () => context.push(AppRoutes.competition(c.id)),
        child: Container(
          decoration: BoxDecoration(
            color: ZyvoColors.white,
            borderRadius: AppRadius.card,
            boxShadow: AppShadows.card,
          ),
          padding: const EdgeInsets.all(Spacing.s + 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 118,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: image == null
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.m,
                                ),
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  Spacing.s,
                                  Spacing.l,
                                  Spacing.s,
                                  Spacing.xs,
                                ),
                                child: FittedBox(
                                  child: PrizeArt(
                                    kind: prizeKindFor(c.prizeTitle),
                                    size: 120,
                                  ),
                                ),
                              ),
                            )
                          : PrizeImage(
                              path: image.path,
                              altText: image.altText,
                              prizeTitle: c.prizeTitle,
                              expand: true,
                            ),
                    ),
                    Positioned(
                      top: Spacing.xs + 2,
                      left: Spacing.xs + 2,
                      child: CompetitionStatusChip(status: c.status),
                    ),
                    if (c.isDemo)
                      const Positioned(
                        top: Spacing.xs + 2,
                        right: Spacing.xs + 2,
                        child: DemoBadge(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.s),
              Text(
                c.prizeTitle,
                style: AppTypography.cardTitle.copyWith(fontSize: 15),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                formatPkr(c.prizeValuePkr),
                style: AppTypography.bodyStrong.copyWith(
                  color: ZyvoColors.maroon,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  const Icon(
                    Icons.schedule,
                    size: 14,
                    color: ZyvoColors.inkSoft,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      upcoming
                          ? l10n.actionOpensOn(formatPktShort(c.opensAt))
                          : '${l10n.detailsCloses} ${formatPktShort(c.closesAt)}',
                      style: AppTypography.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.s),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: Spacing.s),
                decoration: BoxDecoration(
                  color: c.isParticipating
                      ? ZyvoColors.sage
                      : canJoin
                      ? ZyvoColors.maroon
                      : ZyvoColors.blush,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  participationLabel(l10n, c, now),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    color: c.isParticipating
                        ? ZyvoColors.success
                        : canJoin
                        ? ZyvoColors.white
                        : ZyvoColors.maroonDeep,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder tile while competitions load.
class CompetitionTileSkeleton extends StatelessWidget {
  const CompetitionTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ZyvoColors.white,
        borderRadius: AppRadius.card,
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.all(Spacing.s + 2),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton(height: 118, radius: AppRadius.m),
          SizedBox(height: Spacing.s),
          Skeleton(height: 16, width: 110),
          SizedBox(height: Spacing.s),
          Skeleton(height: 14, width: 70),
          Spacer(),
          Skeleton(height: 34, radius: AppRadius.pill),
        ],
      ),
    );
  }
}
