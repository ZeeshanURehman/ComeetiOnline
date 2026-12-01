import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/otp_input.dart';
import '../../data/demo/demo_backend.dart';
import '../../l10n/gen/app_localizations.dart';
import 'auth_widgets.dart';
import 'otp_flow.dart';

/// 6-digit WhatsApp code. Verified by Supabase Auth, never by the app.
class VerifyCodeScreen extends ConsumerStatefulWidget {
  const VerifyCodeScreen({super.key});

  @override
  ConsumerState<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends ConsumerState<VerifyCodeScreen> {
  final _code = TextEditingController();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  /// Redraws once a second until "Resend code" becomes available.
  void _startCountdown() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final resendAt = ref.read(otpFlowProvider).resendAt;
      setState(() {});
      if (resendAt == null || !clock.now().isBefore(resendAt)) {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify(String code) async {
    final ok = await ref.read(otpFlowProvider.notifier).verify(code);
    if (!ok && mounted) _code.clear();
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    final ok = await ref.read(otpFlowProvider.notifier).resend();
    if (ok && mounted) {
      _startCountdown();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.verifyCodeSent)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final flow = ref.watch(otpFlowProvider);
    final request = flow.request;

    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.verifyTitle)),
        body: Padding(
          padding: const EdgeInsets.all(Spacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.verifyMissing),
              const SizedBox(height: Spacing.l),
              FilledButton(
                onPressed: () => context.go(AppRoutes.signIn),
                child: Text(l10n.signInTitle),
              ),
            ],
          ),
        ),
      );
    }

    final secondsLeft = flow.resendAt == null
        ? 0
        : flow.resendAt!.difference(clock.now()).inSeconds.clamp(0, 600);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.verifyTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Spacing.screen),
          children: [
            Text(
              l10n.verifyBody(maskPakistaniPhone(request.phone)),
              style: theme.textTheme.bodyLarge,
            ),
            if (ref.watch(usingDemoBackendProvider)) ...[
              const SizedBox(height: Spacing.s),
              Text(
                l10n.verifyDemoHint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.tertiary,
                ),
              ),
            ],
            const SizedBox(height: Spacing.xl),
            OtpInput(
              controller: _code,
              label: l10n.verifyCodeLabel,
              enabled: !flow.busy,
              onCompleted: _verify,
            ),
            FormErrorText(flow.error),
            const SizedBox(height: Spacing.l),
            if (flow.busy)
              Center(
                child: Semantics(
                  label: l10n.verifyChecking,
                  child: const CircularProgressIndicator(),
                ),
              ),
            const SizedBox(height: Spacing.l),
            TextButton(
              onPressed: secondsLeft > 0 || flow.busy ? null : _resend,
              child: Text(
                secondsLeft > 0
                    ? l10n.verifyResendIn(secondsLeft)
                    : l10n.verifyResend,
              ),
            ),
            TextButton(
              onPressed: flow.busy ? null : () => context.pop(),
              child: Text(l10n.verifyChangeNumber),
            ),
          ],
        ),
      ),
    );
  }
}
