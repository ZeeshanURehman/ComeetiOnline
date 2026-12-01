import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/gen/app_localizations.dart';
import 'auth_widgets.dart';
import 'dev_preview_card.dart';
import 'otp_flow.dart';

/// Returning users: WhatsApp number, then a code. No passwords.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final ok = await ref
        .read(otpFlowProvider.notifier)
        .start(phoneInput: _phone.text, createAccount: false);
    if (ok && mounted) await context.push(AppRoutes.verify);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.watch(otpFlowProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.signInTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Spacing.screen),
          children: [
            Text(
              l10n.signInIntro,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: Spacing.xl),
            Form(
              key: _form,
              child: PhoneField(controller: _phone, onSubmitted: _submit),
            ),
            FormErrorText(flow.request != null ? flow.error : null),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: flow.busy ? null : _submit,
              child: flow.busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.sendCode),
            ),
            const SizedBox(height: Spacing.s),
            TextButton(
              onPressed: () => context.go(AppRoutes.register),
              child: Text(l10n.signInNoAccount),
            ),
            const SizedBox(height: Spacing.xl),
            const DevPreviewCard(),
          ],
        ),
      ),
    );
  }
}
