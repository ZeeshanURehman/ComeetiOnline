import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/otp_input.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../data/account/account_repository.dart';
import '../../data/auth/phone_auth_repository.dart';
import '../../data/demo/demo_backend.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_widgets.dart';

/// Explains what is deleted, then confirms with a fresh WhatsApp code
/// (required by the server) before deleting the account.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _code = TextEditingController();
  bool _understood = false;
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String get _phone =>
      ref.read(sessionControllerProvider).value?.whatsappNumber ?? '';

  Future<void> _run(Future<void> Function() step) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
    await ref
        .read(phoneAuthRepositoryProvider)
        .requestCode(_phone, createAccount: false);
    if (mounted) setState(() => _codeSent = true);
  });

  Future<void> _delete(String code) => _run(() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(phoneAuthRepositoryProvider).verifyCode(_phone, code);
    await ref.read(accountRepositoryProvider).deleteAccount();
    messenger.showSnackBar(SnackBar(content: Text(l10n.deleteDone)));
    await ref.read(sessionControllerProvider.notifier).signOut();
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: ZyvoColors.white,
      appBar: AppBar(title: Text(l10n.deleteTitle)),
      body: FormPage(
        padding: const EdgeInsets.fromLTRB(
          Spacing.screen,
          Spacing.s,
          Spacing.screen,
          Spacing.xxl,
        ),
        children: [
          const Center(
            child: IconBubble(
              Icons.delete_outline_rounded,
              background: ZyvoColors.errorSoft,
              color: ZyvoColors.error,
            ),
          ),
          const SizedBox(height: Spacing.l),
          Semantics(
            header: true,
            child: Text(
              l10n.deleteIntro,
              style: AppTypography.title,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Spacing.l),
          ZyvoCard(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.l,
              vertical: Spacing.s,
            ),
            child: Column(
              children: [
                for (final item in [
                  l10n.deleteItem1,
                  l10n.deleteItem2,
                  l10n.deleteItem3,
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.s),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.remove_circle_outline,
                          color: ZyvoColors.error,
                          size: 22,
                        ),
                        const SizedBox(width: Spacing.m),
                        Expanded(child: Text(item, style: AppTypography.body)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.m),
          InfoNotice(
            l10n.deleteKept,
            icon: Icons.policy_outlined,
            color: ZyvoColors.porcelain,
          ),
          const SizedBox(height: Spacing.m),
          CheckRow(
            value: _understood,
            onChanged: (v) => setState(() => _understood = v),
            label: Text(l10n.deleteConfirm, style: AppTypography.bodyStrong),
          ),
          FormErrorText(_error),
          const SizedBox(height: Spacing.l),
          if (!_codeSent)
            FilledButton(
              onPressed: _understood && !_busy ? _sendCode : null,
              child: Text(l10n.deleteSendCode),
            )
          else ...[
            ZyvoCard(
              padding: const EdgeInsets.all(Spacing.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.deleteEnterCode, style: AppTypography.bodyStrong),
                  const SizedBox(height: 2),
                  Text(
                    maskPakistaniPhone(_phone),
                    style: AppTypography.support,
                  ),
                  if (ref.watch(usingDemoBackendProvider)) ...[
                    const SizedBox(height: Spacing.m),
                    InfoNotice(l10n.verifyDemoHint),
                  ],
                  const SizedBox(height: Spacing.l),
                  OtpInput(
                    controller: _code,
                    label: l10n.verifyCodeLabel,
                    enabled: !_busy,
                    onCompleted: (code) {},
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.l),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ZyvoColors.error,
                foregroundColor: ZyvoColors.white,
              ),
              onPressed: _busy ? null : () => _delete(_code.text),
              child: Text(l10n.deleteAction),
            ),
          ],
          const SizedBox(height: Spacing.s),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
            child: Text(l10n.confirmCancel),
          ),
        ],
      ),
    );
  }
}
