import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';

/// Frame for the registration steps: title, sign out and a three-part
/// progress bar (Details, Photo, Identity) with "Step n of 3".
class SetupScaffold extends ConsumerWidget {
  const SetupScaffold({
    super.key,
    required this.title,
    required this.step,
    required this.child,
    this.leading,
  });

  static const totalSteps = 3;

  final String title;
  final int step;
  final Widget child;
  final Widget? leading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final names = [
      l10n.setupStepDetails,
      l10n.setupStepPhoto,
      l10n.setupStepIdentity,
    ];
    return Scaffold(
      backgroundColor: ZyvoColors.white,
      appBar: AppBar(
        leading: leading,
        automaticallyImplyLeading: false,
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () =>
                ref.read(sessionControllerProvider.notifier).signOut(),
            child: Text(l10n.setupSignOut),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(78),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screen,
              0,
              Spacing.screen,
              Spacing.m,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.setupStep(step, totalSteps),
                  style: AppTypography.caption,
                ),
                const SizedBox(height: Spacing.xs),
                Semantics(
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var i = 1; i <= totalSteps; i++) ...[
                          if (i > 1) const SizedBox(width: Spacing.s),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedContainer(
                                  duration: AppDurations.medium,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i <= step
                                        ? ZyvoColors.maroon
                                        : ZyvoColors.sage,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Spacing.xs),
                                Text(
                                  names[i - 1],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: i == step
                                        ? ZyvoColors.maroon
                                        : ZyvoColors.inkSoft,
                                    fontWeight: i == step
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(child: child),
    );
  }
}
