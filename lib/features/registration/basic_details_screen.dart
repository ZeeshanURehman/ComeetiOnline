import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../data/registration/registration_models.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_widgets.dart';
import '../auth/register_screen.dart' show validateFullName;
import 'setup_scaffold.dart';

/// Name and terms, for verified numbers that do not have them yet (signed
/// in with a new number, or the details were not saved after the code).
class BasicDetailsScreen extends ConsumerStatefulWidget {
  const BasicDetailsScreen({super.key});

  @override
  ConsumerState<BasicDetailsScreen> createState() => _BasicDetailsScreenState();
}

class _BasicDetailsScreenState extends ConsumerState<BasicDetailsScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  bool _adult = false;
  bool _terms = false;
  bool _showCheckErrors = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: ref.read(sessionControllerProvider).value?.fullName ?? '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _showCheckErrors = true);
    if (!_form.currentState!.validate() || !_adult || !_terms || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final settings = await ref
          .read(appSettingsProvider.future)
          .catchError((_) => AppSettings.defaults);
      await ref
          .read(registrationRepositoryProvider)
          .submitBasicDetails(
            fullName: _name.text.trim(),
            termsVersion: settings.termsVersion,
          );
      ref.read(sessionControllerProvider.notifier).refresh();
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SetupScaffold(
      title: l10n.detailsTitle,
      step: 1,
      child: Form(
        key: _form,
        child: FormPage(
          padding: const EdgeInsets.all(Spacing.screen),
          children: [
            StepIntro(
              icon: Icons.person_outline_rounded,
              title: l10n.detailsTitle,
              body: l10n.detailsIntro,
            ),
            const SizedBox(height: Spacing.xl),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.nameLabel,
                helperText: l10n.registerIntro,
                prefixIcon: const Icon(Icons.person_outline),
              ),
              validator: (v) => validateFullName(v, l10n),
            ),
            const SizedBox(height: Spacing.l),
            CheckRow(
              value: _adult,
              onChanged: (v) => setState(() => _adult = v),
              label: Text(l10n.ageConfirm),
              errorText: _showCheckErrors && !_adult ? l10n.ageRequired : null,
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
                      style: const TextStyle(
                        color: ZyvoColors.maroon,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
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
            FormErrorText(_error),
            const SizedBox(height: Spacing.xl),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.commonContinue),
            ),
          ],
        ),
      ),
    );
  }
}
