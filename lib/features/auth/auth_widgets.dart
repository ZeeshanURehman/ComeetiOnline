import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../core/format/formatters.dart';
import '../../core/theme/app_theme.dart';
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

/// Which side of the Log in / Sign up toggle a screen is on.
enum AuthTab { signIn, register }

/// Shared layout for sign-in, registration and code entry (approved
/// storyboard): centred wordmark and tagline with a soft sage wave, the
/// Log in / Sign up toggle, then the form. Sign-in stays WhatsApp code only.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    this.intro,
    required this.children,
    this.tab,
    this.art,
  });

  final String title;
  final String? intro;
  final List<Widget> children;

  /// Shows the toggle with this side selected; none when null.
  final AuthTab? tab;

  /// Optional illustration under the brand (code entry).
  final Widget? art;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: ZyvoColors.white,
      body: Stack(
        children: [
          const Positioned(top: 0, right: 0, child: _SageWave()),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Spacing.screen,
                Spacing.s,
                Spacing.screen,
                Spacing.xxl,
              ),
              children: [
                SizedBox(
                  height: 48,
                  child: canPop
                      ? const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BackButton(),
                        )
                      : null,
                ),
                const SizedBox(height: Spacing.l),
                const Center(child: ZyvoWordmark(size: 52)),
                const SizedBox(height: Spacing.s),
                const Center(child: ZyvoTagline(fontSize: 16)),
                if (art != null) ...[
                  const SizedBox(height: Spacing.xl),
                  ExcludeSemantics(child: Center(child: art)),
                ],
                const SizedBox(height: Spacing.xxl),
                if (tab != null) ...[
                  _AuthToggle(
                    selected: tab!,
                    signInLabel: l10n.authTabSignIn,
                    registerLabel: l10n.authTabRegister,
                  ),
                  const SizedBox(height: Spacing.xl),
                ],
                Semantics(
                  header: true,
                  child: Text(title, style: AppTypography.title),
                ),
                if (intro != null) ...[
                  const SizedBox(height: Spacing.xs),
                  Text(
                    intro!,
                    style: AppTypography.support.copyWith(height: 1.5),
                  ),
                ],
                const SizedBox(height: Spacing.l),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill toggle between signing in and creating an account.
class _AuthToggle extends StatelessWidget {
  const _AuthToggle({
    required this.selected,
    required this.signInLabel,
    required this.registerLabel,
  });

  final AuthTab selected;
  final String signInLabel;
  final String registerLabel;

  @override
  Widget build(BuildContext context) {
    Widget side(AuthTab tab, String label, String route) {
      final on = tab == selected;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: on ? null : () => context.go(route),
            child: AnimatedContainer(
              duration: AppDurations.fast,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? ZyvoColors.maroon : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: on ? AppShadows.button : null,
              ),
              child: Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 15,
                  color: on ? ZyvoColors.white : ZyvoColors.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ZyvoColors.blush,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          side(AuthTab.signIn, signInLabel, AppRoutes.signIn),
          side(AuthTab.register, registerLabel, AppRoutes.register),
        ],
      ),
    );
  }
}

/// Soft sage wave in the top corner of the auth screens.
class _SageWave extends StatelessWidget {
  const _SageWave();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: CustomPaint(size: Size(240, 200), painter: _SageWavePainter()),
  );
}

class _SageWavePainter extends CustomPainter {
  const _SageWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.15, 0)
        ..cubicTo(w * 0.35, h * 0.45, w * 0.7, h * 0.2, w, h * 0.75)
        ..lineTo(w, 0)
        ..close(),
      Paint()..color = ZyvoColors.sage.withValues(alpha: 0.75),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.45, 0)
        ..cubicTo(w * 0.55, h * 0.3, w * 0.85, h * 0.15, w, h * 0.5)
        ..lineTo(w, 0)
        ..close(),
      Paint()..color = ZyvoColors.sageDeep.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_SageWavePainter old) => false;
}
