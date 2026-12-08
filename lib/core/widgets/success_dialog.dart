import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Success confirmation with the Lottie tick. Respects "reduce motion".
/// Returns true when the optional [secondaryLabel] action was chosen.
Future<bool> showSuccessDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  String? secondaryLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      final reduceMotion = MediaQuery.of(context).disableAnimations;
      return AlertDialog(
        backgroundColor: ZyvoColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        icon: Container(
          width: 104,
          height: 104,
          decoration: const BoxDecoration(
            color: ZyvoColors.sage,
            shape: BoxShape.circle,
          ),
          // With reduced motion the animation would stay on its empty first
          // frame, so a still tick is shown instead.
          child: reduceMotion
              ? const Icon(
                  Icons.check_rounded,
                  size: 60,
                  color: ZyvoColors.success,
                )
              : Lottie.asset(AppAssets.successAnimation, repeat: false),
        ),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.display.copyWith(fontSize: 26),
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTypography.support.copyWith(color: ZyvoColors.ink),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(
          Spacing.l,
          0,
          Spacing.l,
          Spacing.l,
        ),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(actionLabel),
              ),
              if (secondaryLabel != null) ...[
                const SizedBox(height: Spacing.s),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(secondaryLabel),
                ),
              ],
            ],
          ),
        ],
      );
    },
  );
  return result ?? false;
}
