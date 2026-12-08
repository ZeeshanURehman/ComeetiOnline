import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/zyvo_brand.dart';
import '../../core/widgets/zyvo_ui.dart';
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
    final session = ref.watch(sessionControllerProvider).value;
    final status = session?.status ?? AccountStatus.incomplete;
    final controller = ref.read(sessionControllerProvider.notifier);

    final (icon, title, tone) = switch (status) {
      AccountStatus.otpPending => (
        Icons.sms_outlined,
        l10n.statusOtpPendingTitle,
        StatusTone.waiting,
      ),
      AccountStatus.cnicPending => (
        Icons.hourglass_top_rounded,
        l10n.statusCnicPendingTitle,
        StatusTone.waiting,
      ),
      AccountStatus.cnicVerified => (
        Icons.verified_outlined,
        l10n.statusCnicVerifiedTitle,
        StatusTone.good,
      ),
      AccountStatus.cnicRejected => (
        Icons.report_gmailerrorred,
        l10n.statusCnicRejectedTitle,
        StatusTone.problem,
      ),
      AccountStatus.suspended => (
        Icons.block,
        l10n.statusSuspendedTitle,
        StatusTone.problem,
      ),
      _ => (Icons.edit_note, l10n.statusIncompleteTitle, StatusTone.waiting),
    };

    final body = switch (status) {
      AccountStatus.otpPending => Text(l10n.statusOtpPendingBody),
      AccountStatus.cnicPending => Text(l10n.statusCnicPendingBody),
      AccountStatus.cnicVerified => Text(l10n.statusCnicVerifiedBody),
      AccountStatus.cnicRejected => const _RejectionDetails(),
      AccountStatus.suspended => Text(l10n.statusSuspendedBody),
      _ => Text(l10n.statusIncompleteBody),
    };
    final (bubble, bubbleIcon) = switch (tone) {
      StatusTone.good => (ZyvoColors.sage, ZyvoColors.success),
      StatusTone.problem => (ZyvoColors.errorSoft, ZyvoColors.error),
      _ => (ZyvoColors.blush, ZyvoColors.maroon),
    };

    return Scaffold(
      backgroundColor: ZyvoColors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: ZyvoWordmark(size: 30)),
                const SizedBox(height: Spacing.xxl),
                // Soft halo around the status illustration.
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: bubble.withValues(alpha: 0.45),
                    ),
                    child: IconBubble(
                      icon,
                      size: 104,
                      background: bubble,
                      color: bubbleIcon,
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.xl),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: AppTypography.display.copyWith(
                      fontSize: 24,
                      color: ZyvoColors.ink,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: Spacing.m),
                DefaultTextStyle.merge(
                  style: AppTypography.body.copyWith(
                    color: ZyvoColors.inkSoft,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                  child: body,
                ),
                const SizedBox(height: Spacing.xl),
                if (status == AccountStatus.cnicPending) const _DemoReview(),
                if (status == AccountStatus.cnicPending ||
                    status == AccountStatus.cnicVerified) ...[
                  FilledButton.tonal(
                    onPressed: controller.refresh,
                    child: Text(l10n.statusCheckAgain),
                  ),
                  const SizedBox(height: Spacing.s),
                ],
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.support),
                  icon: const Icon(Icons.support_agent_outlined),
                  label: Text(l10n.statusContactSupport),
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

/// Demonstration app only: there is no review team, so the tester approves
/// the sample CNIC to continue to Home. Never shown with a real backend.
class _DemoReview extends ConsumerWidget {
  const _DemoReview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(usingDemoBackendProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoNotice(l10n.statusDemoNote),
          const SizedBox(height: Spacing.m),
          FilledButton(
            onPressed: ref.read(demoBackendProvider).approveSampleReview,
            child: Text(l10n.statusDemoApprove),
          ),
        ],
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
              Text(
                l10n.cnicAttemptsLeft(left, settings.maxCnicAttempts),
                style: AppTypography.label.copyWith(color: ZyvoColors.ink),
              ),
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
              Text(l10n.devToolsTitle, style: AppTypography.cardTitle),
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
