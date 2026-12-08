import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/errors/app_failure.dart';
import '../../core/images/photo_picker.dart';
import '../../core/images/photo_processing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../data/registration/registration_models.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_widgets.dart';
import 'cnic_input.dart';
import 'sample_cnic.dart';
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

  /// False until real identity collection is approved: sample data only.
  bool get _collect => ref.read(appConfigProvider).identityCollectionEnabled;

  void _toNumber() {
    if (!_collect && _number.text.isEmpty) {
      _number.text = ref.read(sampleCnicProvider).number();
    }
    _go(_Step.number);
  }

  Future<void> _useSample(bool front) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await ref.read(sampleCnicProvider).photo(front: front);
      if (mounted) setState(() => front ? _front = photo : _back = photo);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
      padding: const EdgeInsets.symmetric(vertical: Spacing.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(icon, size: 40),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                text,
                style: AppTypography.body.copyWith(height: 1.45),
              ),
            ),
          ),
        ],
      ),
    );
    return FormPage(
      padding: const EdgeInsets.all(Spacing.screen),
      children: [
        if (!_collect) ...[_DemoNotice(l10n.cnicDemoNotice)],
        StepIntro(icon: Icons.verified_user_outlined, title: l10n.consentTitle),
        const SizedBox(height: Spacing.l),
        ZyvoCard(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.l,
            vertical: Spacing.s,
          ),
          child: Column(
            children: [
              point(Icons.verified_user_outlined, l10n.consentWhy),
              point(Icons.lock_outline, l10n.consentWho),
              point(
                Icons.auto_delete_outlined,
                l10n.consentRetention(settings.cnicRetentionDays),
              ),
              point(Icons.location_off_outlined, l10n.consentMetadata),
            ],
          ),
        ),
        const SizedBox(height: Spacing.s),
        CheckRow(
          value: _consent,
          onChanged: (v) => setState(() => _consent = v),
          label: Text(l10n.consentAgree),
        ),
        const SizedBox(height: Spacing.xl),
        FilledButton(
          onPressed: _consent ? _toNumber : null,
          child: Text(l10n.commonContinue),
        ),
      ],
    );
  }

  Widget _numberStep(AppLocalizations l10n) {
    return Form(
      key: _numberForm,
      child: FormPage(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          if (!_collect) _DemoNotice(l10n.cnicDemoNotice),
          StepIntro(icon: Icons.badge_outlined, title: l10n.cnicNumberTitle),
          const SizedBox(height: Spacing.xl),
          TextFormField(
            controller: _number,
            autofocus: _collect,
            readOnly: !_collect,
            keyboardType: TextInputType.number,
            inputFormatters: const [CnicInputFormatter()],
            decoration: InputDecoration(
              labelText: l10n.cnicNumberLabel,
              hintText: l10n.cnicNumberHint,
              prefixIcon: const Icon(Icons.badge_outlined),
              helperText: _collect ? null : l10n.cnicDemoNumberHelp,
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
    final issues = photo?.issues ?? const <PhotoIssue>{};
    void accept() => _go(front ? _Step.back : _Step.review);

    return FormPage(
      padding: const EdgeInsets.all(Spacing.screen),
      children: [
        if (!_collect) _DemoNotice(l10n.cnicDemoNotice),
        Semantics(
          header: true,
          child: Text(
            front ? l10n.cnicFrontTitle : l10n.cnicBackTitle,
            style: AppTypography.title,
            textAlign: TextAlign.center,
          ),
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
                    : const Icon(
                        Icons.badge_outlined,
                        size: 72,
                        color: ZyvoColors.maroonSoft,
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
        if (photo == null && _collect)
          InfoNotice(l10n.cnicTips, icon: Icons.lightbulb_outline)
        else if (photo == null)
          const SizedBox.shrink()
        else
          _PhotoCheck(issues: issues),
        FormErrorText(_error),
        const SizedBox(height: Spacing.xl),
        if (photo == null && !_collect)
          FilledButton.icon(
            onPressed: _busy ? null : () => _useSample(front),
            icon: const Icon(Icons.badge_outlined),
            label: Text(l10n.cnicDemoUseSample),
          )
        else if (photo == null)
          FilledButton.icon(
            onPressed: _busy ? null : () => _capture(front),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(front ? l10n.cnicTakeFront : l10n.cnicTakeBack),
          )
        else if (issues.isEmpty) ...[
          FilledButton(onPressed: accept, child: Text(l10n.cnicUsePhoto)),
          const SizedBox(height: Spacing.s),
          if (_collect)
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
    return FormPage(
      padding: const EdgeInsets.all(Spacing.screen),
      children: [
        if (!_collect) _DemoNotice(l10n.cnicDemoNotice),
        StepIntro(
          icon: Icons.fact_check_outlined,
          title: l10n.cnicReviewTitle,
          body: l10n.cnicReviewBody,
        ),
        const SizedBox(height: Spacing.l),
        ZyvoCard(
          padding: const EdgeInsets.all(Spacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const IconBubble(Icons.badge_outlined, size: 40),
                  const SizedBox(width: Spacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.cnicNumberLabel,
                          style: AppTypography.caption,
                        ),
                        Text(_number.text, style: AppTypography.bodyStrong),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.l),
              Row(
                children: [
                  thumb(_front!, l10n.cnicFrontTitle),
                  const SizedBox(width: Spacing.m),
                  thumb(_back!, l10n.cnicBackTitle),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.m),
        Text(
          l10n.cnicAttemptsLeft(left, settings.maxCnicAttempts),
          style: AppTypography.support,
          textAlign: TextAlign.center,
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

/// Sage notice that identity checks run on sample data only.
class _DemoNotice extends StatelessWidget {
  const _DemoNotice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.l),
      padding: const EdgeInsets.all(Spacing.m),
      decoration: BoxDecoration(
        color: ZyvoColors.sage,
        borderRadius: BorderRadius.circular(AppRadius.m),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: ZyvoColors.maroon),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Text(
              text,
              style: AppTypography.support.copyWith(color: ZyvoColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card-shaped frame (ID-1 proportions, 85.6 x 54 mm) with corner marks.
class CardGuideFrame extends StatelessWidget {
  const CardGuideFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 85.6 / 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ZyvoColors.porcelain,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ZyvoColors.maroon, width: 2),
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
