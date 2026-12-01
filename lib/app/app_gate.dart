import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_version.dart';
import '../core/theme/app_theme.dart';
import '../data/registration/registration_models.dart';
import '../data/registration/registration_repository.dart';
import '../l10n/gen/app_localizations.dart';

/// Shows a maintenance or "update required" screen when app_config asks for
/// it. If the settings cannot be loaded the app carries on normally: the
/// server enforces every rule regardless.
class AppGate extends ConsumerWidget {
  const AppGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSettings? settings = ref.watch(appSettingsProvider).value;
    if (settings == null) return child;

    final l10n = AppLocalizations.of(context);
    if (settings.maintenance) {
      return _GateScreen(
        icon: Icons.construction_outlined,
        title: l10n.maintenanceTitle,
        body: l10n.maintenanceBody,
        onRetry: () => ref.invalidate(appSettingsProvider),
      );
    }
    if (isOlderVersion(appVersion, settings.minAppVersion)) {
      return _GateScreen(
        icon: Icons.system_update_outlined,
        title: l10n.updateTitle,
        body: l10n.updateBody,
        onRetry: () => ref.invalidate(appSettingsProvider),
      );
    }
    return child;
  }
}

class _GateScreen extends StatelessWidget {
  const _GateScreen({
    required this.icon,
    required this.title,
    required this.body,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 64, color: theme.colorScheme.primary),
                const SizedBox(height: Spacing.xl),
                Text(
                  title,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Spacing.m),
                Text(
                  body,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Spacing.xl),
                OutlinedButton(
                  onPressed: onRetry,
                  child: Text(AppLocalizations.of(context).gateRetry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
