import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/demo_banner.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/competitions/competition_repository.dart';
import '../../l10n/gen/app_localizations.dart';

/// 16:9 prize photo with a branded placeholder while loading or when absent.
class PrizeImage extends ConsumerWidget {
  const PrizeImage({
    super.key,
    this.path,
    this.altText = '',
    this.radius = 16,
    this.expand = false,
  });

  final String? path;
  final String altText;
  final double radius;

  /// Fill the given space (featured carousel) instead of a fixed 16:9 box.
  final bool expand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(competitionRepositoryProvider).imageUrl(path);
    const placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [BrandColors.navyLight, BrandColors.navy],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
      ),
      child: Center(
        child: Icon(Icons.emoji_events, size: 56, color: Colors.white54),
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
    final scheme = Theme.of(context).colorScheme;
    final (label, bg, fg) = switch (status) {
      CompetitionStatus.open => (
        l10n.statusOpen,
        scheme.primary,
        scheme.onPrimary,
      ),
      CompetitionStatus.scheduled => (
        l10n.statusUpcoming,
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      CompetitionStatus.resultsPublished => (
        l10n.statusResult,
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      CompetitionStatus.cancelled => (
        l10n.statusCancelled,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      _ => (
        l10n.statusClosed,
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Spacing.s, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Prize value in the gold accent, as the largest number on a card.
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

/// Competition card for Home: image, prize, value, participants, dates.
class CompetitionCard extends StatelessWidget {
  const CompetitionCard({
    super.key,
    required this.competition,
    this.compact = false,
  });

  final Competition competition;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = competition;
    final now = clock.now().toUtc();
    final image = c.images.isEmpty ? null : c.images.first;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push('/competitions/${c.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // In the carousel (fixed height) the photo takes the space
              // left over, so the text never overflows.
              (compact ? Expanded.new : _Natural.new)(
                child: Stack(
                  children: [
                    PrizeImage(
                      path: image?.path,
                      altText: image?.altText ?? c.prizeTitle,
                      radius: 12,
                      expand: compact,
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
              ),
              const SizedBox(height: Spacing.m),
              Text(
                c.prizeTitle,
                style: theme.textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (!compact)
                Text(
                  c.title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: Spacing.xs),
              PrizeValue(c.prizeValuePkr),
              const SizedBox(height: Spacing.xs),
              Text(
                l10n.cardDates(
                  formatPktShort(c.opensAt),
                  formatPktShort(c.closesAt),
                ),
                style: theme.textTheme.bodySmall,
              ),
              if (!compact) ...[
                Text(
                  l10n.cardParticipants(c.verifiedParticipants),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.s),
                Row(
                  children: [
                    if (c.isParticipating)
                      Icon(
                        Icons.check_circle,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                    if (c.isParticipating) const SizedBox(width: Spacing.xs),
                    Text(
                      participationLabel(l10n, c, now),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Leaves its child at its natural size (the non-carousel counterpart of
/// [Expanded] in [CompetitionCard]).
class _Natural extends StatelessWidget {
  const _Natural({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
