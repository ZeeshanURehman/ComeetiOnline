import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/state_views.dart';
import '../../data/competitions/competition_models.dart';
import '../../data/competitions/competition_repository.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';

/// Opens on top of the tabs from the Home bell.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _markRead(WidgetRef ref, [List<String>? ids]) async {
    await ref.read(competitionRepositoryProvider).markNotificationsRead(ids);
    ref.invalidate(notificationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(notificationsProvider);
    final hasUnread = value.value?.any((n) => !n.isRead) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: () => _markRead(ref),
              child: Text(l10n.notificationsMarkAll),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future),
        child: AsyncValueView<List<AppNotification>>(
          value: value,
          onRetry: () => ref.invalidate(notificationsProvider),
          isEmpty: (n) => n.isEmpty,
          empty: EmptyView(
            icon: Icons.notifications_none,
            title: l10n.notificationsEmptyTitle,
            message: l10n.notificationsEmptyBody,
          ),
          data: (items) => ListView.separated(
            padding: const EdgeInsets.all(Spacing.screen),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: Spacing.s),
            itemBuilder: (_, i) {
              final n = items[i];
              return Material(
                color: n.isRead ? ZyvoColors.white : const Color(0xFFFBF3F5),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.card,
                  side: const BorderSide(color: ZyvoColors.line),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: Spacing.screen,
                    vertical: Spacing.xs,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: ZyvoColors.sage,
                    foregroundColor: ZyvoColors.maroon,
                    child: Icon(switch (n.kind) {
                      NotificationKind.verification => Icons.badge_outlined,
                      NotificationKind.competition => Icons.redeem_outlined,
                      NotificationKind.result => Icons.campaign_outlined,
                      NotificationKind.account => Icons.person_outline,
                    }),
                  ),
                  title: Text(
                    n.title,
                    style: n.isRead
                        ? null
                        : const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${n.body}\n${formatPktDateTime(n.createdAt)}',
                  ),
                  isThreeLine: true,
                  trailing: n.isRead
                      ? null
                      : Semantics(
                          label: l10n.notificationsUnread,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: ZyvoColors.maroon,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                  onTap: () async {
                    if (!n.isRead) await _markRead(ref, [n.id]);
                    final link = n.link;
                    if (link != null && context.mounted) context.go(link);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
