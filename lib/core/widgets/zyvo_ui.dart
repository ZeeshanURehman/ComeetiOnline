import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// White rounded card with the soft Zyvo shadow. Uses a Material so list
/// tiles and ink effects inside it paint correctly.
class ZyvoCard extends StatelessWidget {
  const ZyvoCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.color = ZyvoColors.white,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.card,
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: color,
        borderRadius: AppRadius.card,
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// An icon in a soft coloured circle: the small illustration used at the
/// top of forms, states and sheets.
class IconBubble extends StatelessWidget {
  const IconBubble(
    this.icon, {
    super.key,
    this.size = 88,
    this.background = ZyvoColors.sage,
    this.color = ZyvoColors.maroon,
  });

  final IconData icon;
  final double size;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: size * 0.46, color: color),
      ),
    );
  }
}

/// Sage (or blush) notice with an icon, for demo and safety messages.
class InfoNotice extends StatelessWidget {
  const InfoNotice(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.color = ZyvoColors.sage,
  });

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.m),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.m),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: ZyvoColors.maroon, size: 22),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Text(
              text,
              style: AppTypography.support.copyWith(
                color: ZyvoColors.ink,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centred heading block for a step or form: illustration, title, intro.
class StepIntro extends StatelessWidget {
  const StepIntro({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.art,
  });

  final IconData icon;
  final String title;
  final String? body;

  /// Replaces the icon bubble when given.
  final Widget? art;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        art ?? IconBubble(icon),
        const SizedBox(height: Spacing.l),
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTypography.title,
            textAlign: TextAlign.center,
          ),
        ),
        if (body != null) ...[
          const SizedBox(height: Spacing.s),
          Text(
            body!,
            style: AppTypography.support.copyWith(height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// Small rounded status label with an icon (never colour alone).
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = StatusTone.good});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (tone) {
      StatusTone.good => (
        ZyvoColors.sage,
        ZyvoColors.success,
        Icons.check_circle,
      ),
      StatusTone.waiting => (
        ZyvoColors.blush,
        ZyvoColors.maroonDeep,
        Icons.schedule,
      ),
      StatusTone.problem => (
        ZyvoColors.errorSoft,
        ZyvoColors.error,
        Icons.error_outline,
      ),
      StatusTone.neutral => (
        ZyvoColors.porcelain,
        ZyvoColors.inkSoft,
        Icons.remove_circle_outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.s + 2,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

enum StatusTone { good, waiting, problem, neutral }

/// A scrolling form page. Unlike a lazy list it keeps every field built,
/// so form state, validation and screen readers see the whole form.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(Spacing.screen),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
