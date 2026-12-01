import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../data/demo/demo_backend.dart';
import '../../data/session/account_status.dart';
import '../../l10n/gen/app_localizations.dart';

/// Dev builds without a backend: enter the app as a fictional user, or
/// preview any account status. Nothing is stored or sent.
class DevPreviewCard extends ConsumerWidget {
  const DevPreviewCard({super.key});

  static bool visible(WidgetRef ref) =>
      ref.watch(appConfigProvider).showDevTools &&
      ref.watch(usingDemoBackendProvider);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!visible(ref)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final demo = ref.read(demoBackendProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.devToolsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.m),
            FilledButton.tonal(
              onPressed: () => demo.signInAs(AccountStatus.approved),
              child: Text(l10n.devContinueApproved),
            ),
            const SizedBox(height: Spacing.s),
            OutlinedButton(
              onPressed: () async {
                final status = await showModalBottomSheet<AccountStatus>(
                  context: context,
                  showDragHandle: true,
                  builder: (context) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final s in AccountStatus.values)
                          ListTile(
                            title: Text(s.wireName),
                            onTap: () => Navigator.of(context).pop(s),
                          ),
                      ],
                    ),
                  ),
                );
                if (status != null) demo.signInAs(status);
              },
              child: Text(l10n.devPreviewStatus),
            ),
          ],
        ),
      ),
    );
  }
}
