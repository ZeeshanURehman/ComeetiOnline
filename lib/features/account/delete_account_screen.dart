import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/otp_input.dart';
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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Text(l10n.deleteIntro, style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.s),
          for (final item in [
            l10n.deleteItem1,
            l10n.deleteItem2,
            l10n.deleteItem3,
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.remove_circle_outline,
                color: theme.colorScheme.error,
              ),
              title: Text(item),
            ),
          Text(l10n.deleteKept, style: theme.textTheme.bodyMedium),
          const SizedBox(height: Spacing.l),
          CheckRow(
            value: _understood,
            onChanged: (v) => setState(() => _understood = v),
            label: Text(l10n.deleteConfirm),
          ),
          FormErrorText(_error),
          const SizedBox(height: Spacing.l),
          if (!_codeSent)
            FilledButton(
              onPressed: _understood && !_busy ? _sendCode : null,
              child: Text(l10n.deleteSendCode),
            )
          else ...[
            Text(l10n.deleteEnterCode),
            Text(maskPakistaniPhone(_phone), style: theme.textTheme.bodySmall),
            if (ref.watch(usingDemoBackendProvider)) Text(l10n.verifyDemoHint),
            const SizedBox(height: Spacing.m),
            OtpInput(
              controller: _code,
              label: l10n.verifyCodeLabel,
              enabled: !_busy,
              onCompleted: (code) {},
            ),
            const SizedBox(height: Spacing.l),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: _busy ? null : () => _delete(_code.text),
              child: Text(l10n.deleteAction),
            ),
          ],
        ],
      ),
    );
  }
}
