import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../data/demo/demo_backend.dart';
import '../../data/registration/registration_models.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/account_status.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';

/// Where a signed-in account waits: CNIC under review, rejected (with the
/// reason and a way to upload again), or suspended. Updates live when staff
/// decide, through the session's realtime subscription.
class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider).value;
    final status = session?.status ?? AccountStatus.incomplete;
    final controller = ref.read(sessionControllerProvider.notifier);

    final (icon, title) = switch (status) {
      AccountStatus.otpPending => (
        Icons.sms_outlined,
        l10n.statusOtpPendingTitle,
      ),
      AccountStatus.cnicPending => (
        Icons.hourglass_top,
        l10n.statusCnicPendingTitle,
      ),
      AccountStatus.cnicVerified => (
        Icons.verified_outlined,
        l10n.statusCnicVerifiedTitle,
      ),
      AccountStatus.cnicRejected => (
        Icons.report_gmailerrorred,
        l10n.statusCnicRejectedTitle,
      ),
      AccountStatus.suspended => (Icons.block, l10n.statusSuspendedTitle),
      _ => (Icons.edit_note, l10n.statusIncompleteTitle),
    };

    final body = switch (status) {
      AccountStatus.otpPending => Text(l10n.statusOtpPendingBody),
      AccountStatus.cnicPending => Text(l10n.statusCnicPendingBody),
      AccountStatus.cnicVerified => Text(l10n.statusCnicVerifiedBody),
      AccountStatus.cnicRejected => const _RejectionDetails(),
      AccountStatus.suspended => Text(l10n.statusSuspendedBody),
      _ => Text(l10n.statusIncompleteBody),
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(icon, size: 64, color: theme.colorScheme.primary),
                const SizedBox(height: Spacing.xl),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: Spacing.m),
                DefaultTextStyle.merge(
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                  child: body,
                ),
                const SizedBox(height: Spacing.xxl),
                if (status == AccountStatus.cnicPending ||
                    status == AccountStatus.cnicVerified) ...[
                  FilledButton.tonal(
                    onPressed: controller.refresh,
                    child: Text(l10n.statusCheckAgain),
                  ),
                  const SizedBox(height: Spacing.s),
                ],
                OutlinedButton(
                  onPressed: () => context.push(AppRoutes.support),
                  child: Text(l10n.statusContactSupport),
                ),
                const SizedBox(height: Spacing.s),
                TextButton(
                  onPressed: controller.signOut,
                  child: Text(l10n.statusSignOut),
                ),
                if (status == AccountStatus.cnicPending)
                  const _DevReviewControls(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RejectionDetails extends ConsumerWidget {
  const _RejectionDetails();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final history = ref.watch(identityHistoryProvider);
    final settings =
        ref.watch(appSettingsProvider).value ?? AppSettings.defaults;

    return history.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Text(l10n.reasonOther),
      data: (h) {
        final latest = h.latest;
        final reason = switch (latest?.rejectionReason) {
          RejectionReason.blurry => l10n.reasonBlurry,
          RejectionReason.mismatch => l10n.reasonMismatch,
          RejectionReason.expired => l10n.reasonExpired,
          RejectionReason.duplicate => l10n.reasonDuplicate,
          RejectionReason.underage => l10n.reasonUnderage,
          _ => l10n.reasonOther,
        };
        final left = (settings.maxCnicAttempts - h.attemptsUsed).clamp(
          0,
          settings.maxCnicAttempts,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(reason),
            if (latest?.rejectionNote case final note?) ...[
              const SizedBox(height: Spacing.s),
              Text(
                '"$note"',
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: Spacing.l),
            if (left > 0) ...[
              Text(l10n.cnicAttemptsLeft(left, settings.maxCnicAttempts)),
              const SizedBox(height: Spacing.l),
              FilledButton(
                onPressed: () => context.go(AppRoutes.setupCnic),
                child: Text(l10n.statusUploadAgain),
              ),
            ] else
              Text(l10n.statusNoAttempts),
          ],
        );
      },
    );
  }
}

/// Dev builds on the demo backend: stand in for the staff decision.
class _DevReviewControls extends ConsumerWidget {
  const _DevReviewControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(appConfigProvider).showDevTools ||
        !ref.watch(usingDemoBackendProvider)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final demo = ref.read(demoBackendProvider);
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.xl),
      child: Card(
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
                onPressed: () => demo.simulateReview(approve: true),
                child: Text(l10n.devSimulateApprove),
              ),
              const SizedBox(height: Spacing.s),
              OutlinedButton(
                onPressed: () {
                  ref.invalidate(identityHistoryProvider);
                  demo.simulateReview(approve: false);
                },
                child: Text(l10n.devSimulateReject),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
