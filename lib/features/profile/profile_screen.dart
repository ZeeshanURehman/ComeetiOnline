import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../data/session/account_status.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';

/// Tab 4: the user's profile, help, legal pages, deletion and log out.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider).value;
    if (session == null) return const SizedBox.shrink();
    final avatar = ref.watch(avatarImageProvider).value;
    final approved = session.status == AccountStatus.approved;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabProfile)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.l),
        children: [
          Center(
            child: CircleAvatar(
              radius: 48,
              foregroundImage: avatar,
              child: Text(
                session.firstName.isEmpty
                    ? '?'
                    : session.firstName[0].toUpperCase(),
                style: theme.textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: Spacing.m),
          Text(
            session.fullName,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Spacing.l),
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(l10n.profileWhatsApp),
            subtitle: Text(maskPakistaniPhone(session.whatsappNumber)),
          ),
          ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: Text(l10n.profileVerification),
            trailing: Chip(
              avatar: Icon(
                approved ? Icons.check_circle : Icons.hourglass_top,
                size: 18,
              ),
              label: Text(
                approved ? l10n.profileVerified : l10n.profileNotVerified,
              ),
            ),
          ),
          const Divider(),
          _Tile(Icons.edit_outlined, l10n.profileEdit, AppRoutes.editProfile),
          _Tile(
            Icons.support_agent_outlined,
            l10n.profileSupport,
            AppRoutes.support,
          ),
          _Tile(
            Icons.privacy_tip_outlined,
            l10n.profilePrivacy,
            AppRoutes.privacy,
          ),
          _Tile(Icons.description_outlined, l10n.profileTerms, AppRoutes.terms),
          ListTile(
            leading: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            title: Text(
              l10n.profileDeleteAccount,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            onTap: () => context.push(AppRoutes.deleteAccount),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(l10n.profileLogout),
            onTap: () => ref.read(sessionControllerProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.label, this.route);

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(route),
  );
}
