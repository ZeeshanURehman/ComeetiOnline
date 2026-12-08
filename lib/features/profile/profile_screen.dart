import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/config/app_config.dart';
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
    final session = ref.watch(sessionControllerProvider).value;
    if (session == null) return const SizedBox.shrink();
    final avatar = ref.watch(avatarImageProvider).value;
    final status = session.status;
    final phoneVerified =
        status != AccountStatus.incomplete &&
        status != AccountStatus.otpPending;
    final (identityLabel, identityTone) = switch (status) {
      AccountStatus.approved ||
      AccountStatus.cnicVerified => (l10n.profileVerified, _Tone.good),
      AccountStatus.cnicPending => (l10n.profileIdentityPending, _Tone.waiting),
      AccountStatus.cnicRejected => (l10n.profileNotVerified, _Tone.problem),
      _ => (l10n.profileIdentityNotSubmitted, _Tone.waiting),
    };
    final demoIdentity = !ref
        .watch(appConfigProvider)
        .identityCollectionEnabled;

    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      appBar: AppBar(
        title: Text(l10n.tabProfile),
        backgroundColor: ZyvoColors.porcelain,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.screen,
          Spacing.s,
          Spacing.screen,
          Spacing.xxl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(Spacing.xl),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: ZyvoColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: ZyvoColors.blush,
                    foregroundImage: avatar,
                    child: Text(
                      session.firstName.isEmpty
                          ? '?'
                          : session.firstName[0].toUpperCase(),
                      style: AppTypography.title.copyWith(
                        color: ZyvoColors.maroon,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.m),
                Text(
                  session.fullName,
                  style: AppTypography.title,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.l),
          _Card(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.l,
                  Spacing.l,
                  0,
                ),
                child: Text(
                  l10n.profileVerification,
                  style: AppTypography.cardTitle,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.chat_outlined),
                title: Text(l10n.profileWhatsApp),
                subtitle: Text(maskPakistaniPhone(session.whatsappNumber)),
                trailing: _StatusPill(
                  phoneVerified
                      ? l10n.profileVerified
                      : l10n.profileNotVerified,
                  phoneVerified ? _Tone.good : _Tone.waiting,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(l10n.profileIdentity),
                subtitle: demoIdentity
                    ? Text(l10n.profileIdentityDemoNote)
                    : null,
                trailing: _StatusPill(identityLabel, identityTone),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  0,
                  Spacing.l,
                  Spacing.l,
                ),
                child: Text(
                  l10n.profileVerificationNote,
                  style: AppTypography.caption,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.l),
          _Card(
            children: [
              _Tile(
                Icons.edit_outlined,
                l10n.profileEdit,
                AppRoutes.editProfile,
              ),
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
              _Tile(
                Icons.description_outlined,
                l10n.profileTerms,
                AppRoutes.terms,
              ),
            ],
          ),
          const SizedBox(height: Spacing.l),
          _Card(
            children: [
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(l10n.profileLogout),
                onTap: () =>
                    ref.read(sessionControllerProvider.notifier).signOut(),
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: ZyvoColors.error,
                ),
                title: Text(
                  l10n.profileDeleteAccount,
                  style: const TextStyle(color: ZyvoColors.error),
                ),
                onTap: () => context.push(AppRoutes.deleteAccount),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _Tone { good, waiting, problem }

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.label, this.tone);

  final String label;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (tone) {
      _Tone.good => (ZyvoColors.sage, ZyvoColors.success, Icons.check_circle),
      _Tone.waiting => (
        ZyvoColors.blush,
        ZyvoColors.maroonDeep,
        Icons.schedule,
      ),
      _Tone.problem => (
        ZyvoColors.errorSoft,
        ZyvoColors.error,
        Icons.error_outline,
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

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.card,
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: ZyvoColors.white,
        borderRadius: AppRadius.card,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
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
    leading: Icon(icon, color: ZyvoColors.maroon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(route),
  );
}
