import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gift_box.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/zyvo_brand.dart';
import '../../l10n/gen/app_localizations.dart';

/// WhatsApp number input with a fixed +92 prefix.
class PhoneField extends StatelessWidget {
  const PhoneField({super.key, required this.controller, this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumberNational],
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
        LengthLimitingTextInputFormatter(13),
      ],
      decoration: InputDecoration(
        labelText: l10n.phoneLabel,
        hintText: l10n.phoneHint,
        prefixText: '+92 ',
        prefixIcon: const Icon(Icons.chat_outlined),
      ),
      validator: (value) => normalizePakistaniMobile(value ?? '') == null
          ? l10n.phoneInvalid
          : null,
      onFieldSubmitted: (_) => onSubmitted?.call(),
    );
  }
}

/// Error text shown under a form, announced to screen readers.
class FormErrorText extends StatelessWidget {
  const FormErrorText(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.m),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(Spacing.m),
          decoration: BoxDecoration(
            color: ZyvoColors.errorSoft,
            borderRadius: BorderRadius.circular(AppRadius.m),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline,
                color: ZyvoColors.error,
                size: 20,
              ),
              const SizedBox(width: Spacing.s),
              Expanded(
                child: Text(
                  message!,
                  style: AppTypography.support.copyWith(
                    color: ZyvoColors.error,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Checkbox row whose label is part of the tap target (48 dp minimum).
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.errorText,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget label;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onChanged(!value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Checkbox(
                    value: value,
                    onChanged: (v) => onChanged(v ?? false),
                  ),
                  Expanded(child: label),
                ],
              ),
            ),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(left: Spacing.xxl + Spacing.l),
            child: Text(
              errorText!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> showTermsSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.xl,
          0,
          Spacing.xl,
          Spacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.termsSheetTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Spacing.m),
            Text(l10n.termsSheetBody),
          ],
        ),
      ),
    ),
  );
}

/// Shared layout for sign-in, registration and code entry: a sage brand
/// panel, a large title, a short intro, then the form.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    this.intro,
    required this.children,
    this.art,
  });

  final String title;
  final String? intro;
  final List<Widget> children;

  /// Illustration on the panel; a closed gift when null.
  final Widget? art;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ZyvoColors.white,
      appBar: AppBar(
        backgroundColor: ZyvoColors.white,
        toolbarHeight: Navigator.of(context).canPop() ? kToolbarHeight : 8,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Spacing.screen,
            Spacing.s,
            Spacing.screen,
            Spacing.xxl,
          ),
          children: [
            _AuthPanel(art: art),
            const SizedBox(height: Spacing.xxl),
            Semantics(
              header: true,
              child: Text(
                title,
                style: AppTypography.display.copyWith(fontSize: 26),
              ),
            ),
            if (intro != null) ...[
              const SizedBox(height: Spacing.s),
              Text(
                intro!,
                style: AppTypography.body.copyWith(
                  color: ZyvoColors.inkSoft,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: Spacing.xl),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _AuthPanel extends StatelessWidget {
  const _AuthPanel({this.art});

  final Widget? art;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      padding: const EdgeInsets.only(left: Spacing.xl),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZyvoWordmark(size: 34),
                SizedBox(height: Spacing.xs),
                FittedBox(child: ZyvoTagline(fontSize: 14)),
              ],
            ),
          ),
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: 150,
              child: FloatingY(
                distance: 4,
                child: art ?? const GiftBox(size: 150, yaw: -0.55),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
