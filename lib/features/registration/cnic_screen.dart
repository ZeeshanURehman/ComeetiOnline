import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/images/photo_picker.dart';
import '../../core/images/photo_processing.dart';
import '../../core/theme/app_theme.dart';
import '../../data/registration/registration_models.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_widgets.dart';
import 'cnic_input.dart';
import 'setup_scaffold.dart';

/// Registration step 3: consent, CNIC number, front and back photos, review.
class CnicScreen extends ConsumerStatefulWidget {
  const CnicScreen({super.key});

  @override
  ConsumerState<CnicScreen> createState() => _CnicScreenState();
}

enum _Step { consent, number, front, back, review }

class _CnicScreenState extends ConsumerState<CnicScreen> {
  final _numberForm = GlobalKey<FormState>();
  final _number = TextEditingController();
  _Step _step = _Step.consent;
  bool _consent = false;
  ProcessedPhoto? _front;
  ProcessedPhoto? _back;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _go(_Step step) => setState(() {
    _step = step;
    _error = null;
  });

  void _previous() => _go(_Step.values[_step.index - 1]);

  Future<void> _capture(bool front) async {
    final l10n = AppLocalizations.of(context);
    final raw = await ref.read(photoPickerProvider).pick(PhotoSource.camera);
    if (raw == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await ref.read(photoProcessorProvider).cnic(raw);
      if (mounted) setState(() => front ? _front = photo : _back = photo);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.photoUnreadable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(registrationRepositoryProvider)
          .submitCnic(
            cnicNumber: CnicInputFormatter.format(cnicDigits(_number.text)!),
            front: _front!.bytes,
            back: _back!.bytes,
            consentVersion: cnicConsentVersion,
          );
      ref.invalidate(identityHistoryProvider);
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
    return PopScope(
      canPop: _step == _Step.consent,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _previous();
      },
      child: SetupScaffold(
        title: l10n.cnicTitle,
        step: 3,
        leading: _step == _Step.consent
            ? null
            : BackButton(onPressed: _busy ? null : _previous),
        child: switch (_step) {
          _Step.consent => _consentStep(l10n),
          _Step.number => _numberStep(l10n),
          _Step.front => _captureStep(l10n, front: true),
          _Step.back => _captureStep(l10n, front: false),
          _Step.review => _reviewStep(l10n),
        },
      ),
    );
  }

  Widget _consentStep(AppLocalizations l10n) {
    final settings =
        ref.watch(appSettingsProvider).value ?? AppSettings.defaults;
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: Spacing.l),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: Spacing.m),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(Spacing.screen),
      children: [
        Text(l10n.consentTitle, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: Spacing.l),
        point(Icons.verified_user_outlined, l10n.consentWhy),
        point(Icons.lock_outline, l10n.consentWho),
        point(
          Icons.auto_delete_outlined,
          l10n.consentRetention(settings.cnicRetentionDays),
        ),
        point(Icons.location_off_outlined, l10n.consentMetadata),
        CheckRow(
          value: _consent,
          onChanged: (v) => setState(() => _consent = v),
          label: Text(l10n.consentAgree),
        ),
        const SizedBox(height: Spacing.xl),
        FilledButton(
          onPressed: _consent ? () => _go(_Step.number) : null,
          child: Text(l10n.commonContinue),
        ),
      ],
    );
  }

  Widget _numberStep(AppLocalizations l10n) {
    return Form(
      key: _numberForm,
      child: ListView(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Text(
            l10n.cnicNumberTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: Spacing.l),
          TextFormField(
            controller: _number,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: const [CnicInputFormatter()],
            decoration: InputDecoration(
              labelText: l10n.cnicNumberLabel,
              hintText: l10n.cnicNumberHint,
              prefixIcon: const Icon(Icons.badge_outlined),
            ),
            validator: (v) =>
                cnicDigits(v ?? '') == null ? l10n.cnicNumberInvalid : null,
          ),
          const SizedBox(height: Spacing.xl),
          FilledButton(
            onPressed: () {
              if (_numberForm.currentState!.validate()) _go(_Step.front);
            },
            child: Text(l10n.commonContinue),
          ),
        ],
      ),
    );
  }

  Widget _captureStep(AppLocalizations l10n, {required bool front}) {
    final photo = front ? _front : _back;
    final theme = Theme.of(context);
    final issues = photo?.issues ?? const <PhotoIssue>{};
    void accept() => _go(front ? _Step.back : _Step.review);

    return ListView(
      padding: const EdgeInsets.all(Spacing.screen),
      children: [
        Text(
          front ? l10n.cnicFrontTitle : l10n.cnicBackTitle,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: Spacing.l),
        CardGuideFrame(
          child: photo == null
              ? (_busy
                    ? Center(
                        child: Semantics(
                          label: l10n.photoProcessing,
                          child: const CircularProgressIndicator(),
                        ),
                      )
                    : Icon(
                        Icons.credit_card,
                        size: 72,
                        color: theme.colorScheme.outline,
                      ))
              : Image.memory(
                  photo.bytes,
                  fit: BoxFit.cover,
                  semanticLabel: front
                      ? l10n.cnicFrontTitle
                      : l10n.cnicBackTitle,
                ),
        ),
        const SizedBox(height: Spacing.l),
        if (photo == null)
          Text(l10n.cnicTips, style: theme.textTheme.bodyMedium)
        else
          _PhotoCheck(issues: issues),
        FormErrorText(_error),
        const SizedBox(height: Spacing.xl),
        if (photo == null)
          FilledButton.icon(
            onPressed: _busy ? null : () => _capture(front),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(front ? l10n.cnicTakeFront : l10n.cnicTakeBack),
          )
        else if (issues.isEmpty) ...[
          FilledButton(onPressed: accept, child: Text(l10n.cnicUsePhoto)),
          const SizedBox(height: Spacing.s),
          OutlinedButton(
            onPressed: _busy ? null : () => _capture(front),
            child: Text(l10n.cnicRetake),
          ),
        ] else ...[
          FilledButton(
            onPressed: _busy ? null : () => _capture(front),
            child: Text(l10n.cnicRetake),
          ),
          const SizedBox(height: Spacing.s),
          TextButton(onPressed: accept, child: Text(l10n.cnicUseAnyway)),
        ],
      ],
    );
  }

  Widget _reviewStep(AppLocalizations l10n) {
    final settings =
        ref.watch(appSettingsProvider).value ?? AppSettings.defaults;
    final used = ref.watch(identityHistoryProvider).value?.attemptsUsed ?? 0;
    final left = (settings.maxCnicAttempts - used).clamp(
      0,
      settings.maxCnicAttempts,
    );
    final theme = Theme.of(context);
    Widget thumb(ProcessedPhoto p, String label) => Expanded(
      child: Column(
        children: [
          CardGuideFrame(
            child: Image.memory(
              p.bytes,
              fit: BoxFit.cover,
              semanticLabel: label,
            ),
          ),
          const SizedBox(height: Spacing.xs),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(Spacing.screen),
      children: [
        Text(l10n.cnicReviewTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: Spacing.s),
        Text(l10n.cnicReviewBody),
        const SizedBox(height: Spacing.l),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.badge_outlined),
          title: Text(l10n.cnicNumberLabel),
          subtitle: Text(_number.text),
        ),
        Row(
          children: [
            thumb(_front!, l10n.cnicFrontTitle),
            const SizedBox(width: Spacing.m),
            thumb(_back!, l10n.cnicBackTitle),
          ],
        ),
        const SizedBox(height: Spacing.l),
        Text(
          l10n.cnicAttemptsLeft(left, settings.maxCnicAttempts),
          style: theme.textTheme.bodyMedium,
        ),
        FormErrorText(_error),
        const SizedBox(height: Spacing.xl),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: Spacing.m),
                    Text(l10n.cnicUploading),
                  ],
                )
              : Text(l10n.cnicSubmit),
        ),
      ],
    );
  }
}

/// Card-shaped frame (ID-1 proportions, 85.6 x 54 mm) with corner marks.
class CardGuideFrame extends StatelessWidget {
  const CardGuideFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 85.6 / 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.primary, width: 2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _PhotoCheck extends StatelessWidget {
  const _PhotoCheck({required this.issues});

  final Set<PhotoIssue> issues;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (issues.isEmpty) {
      return Row(
        children: [
          Icon(Icons.check_circle, color: scheme.primary),
          const SizedBox(width: Spacing.s),
          Expanded(child: Text(l10n.cnicLooksClear)),
        ],
      );
    }
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final issue in issues)
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, color: scheme.error),
                  const SizedBox(width: Spacing.s),
                  Expanded(
                    child: Text(switch (issue) {
                      PhotoIssue.blurry => l10n.cnicIssueBlurry,
                      PhotoIssue.glare => l10n.cnicIssueGlare,
                      PhotoIssue.tooSmall => l10n.cnicIssueTooSmall,
                    }),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
