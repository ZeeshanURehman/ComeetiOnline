import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../data/registration/registration_models.dart';
import '../../data/registration/registration_repository.dart';
import '../../l10n/gen/app_localizations.dart';
import 'auth_widgets.dart';
import 'dev_preview_card.dart';
import 'otp_flow.dart';

/// Registration step 1: name, WhatsApp number, age and terms. The code is
/// sent next; CNIC upload comes only after the number is verified.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

/// Name as on a CNIC: letters, spaces and . ' - only.
String? validateFullName(String? value, AppLocalizations l10n) {
  final v = (value ?? '').trim();
  final ok =
      v.length >= 3 &&
      v.length <= 80 &&
      RegExp(r"^[A-Za-z؀-ۿ][A-Za-z؀-ۿ .'\-]*$").hasMatch(v);
  return ok ? null : l10n.nameInvalid;
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _adult = false;
  bool _terms = false;
  bool _showCheckErrors = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _showCheckErrors = true);
    final valid = _form.currentState!.validate();
    if (!valid || !_adult || !_terms) return;
    final settings = await ref
        .read(appSettingsProvider.future)
        .catchError((_) => AppSettings.defaults);
    final ok = await ref
        .read(otpFlowProvider.notifier)
        .start(
          phoneInput: _phone.text,
          fullName: _name.text,
          termsVersion: settings.termsVersion,
          createAccount: true,
        );
    if (ok && mounted) await context.push(AppRoutes.verify);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.watch(otpFlowProvider);
    final linkStyle = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      decoration: TextDecoration.underline,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.registerTitle)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(Spacing.screen),
            children: [
              Text(
                l10n.registerIntro,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: Spacing.xl),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.nameLabel,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                validator: (v) => validateFullName(v, l10n),
              ),
              const SizedBox(height: Spacing.l),
              PhoneField(controller: _phone),
              const SizedBox(height: Spacing.l),
              CheckRow(
                value: _adult,
                onChanged: (v) => setState(() => _adult = v),
                label: Text(l10n.ageConfirm),
                errorText: _showCheckErrors && !_adult
                    ? l10n.ageRequired
                    : null,
              ),
              CheckRow(
                value: _terms,
                onChanged: (v) => setState(() => _terms = v),
                label: Text.rich(
                  TextSpan(
                    text: '${l10n.termsAccept} ',
                    children: [
                      TextSpan(
                        text: l10n.termsRead,
                        style: linkStyle,
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => showTermsSheet(context),
                      ),
                    ],
                  ),
                ),
                errorText: _showCheckErrors && !_terms
                    ? l10n.termsRequired
                    : null,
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
                onPressed: () => context.go(AppRoutes.signIn),
                child: Text(l10n.registerHaveAccount),
              ),
              const SizedBox(height: Spacing.xl),
              const DevPreviewCard(),
            ],
          ),
        ),
      ),
    );
  }
}
