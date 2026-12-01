import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';

/// Frame for the registration steps: title, "Step n of 3" and sign out.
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
    return Scaffold(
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
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screen,
              0,
              Spacing.screen,
              Spacing.s,
            ),
            child: Row(
              children: [
                Text(
                  l10n.setupStep(step, totalSteps),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: step / totalSteps,
                      borderRadius: BorderRadius.circular(4),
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
