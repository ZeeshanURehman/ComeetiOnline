import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Success confirmation with the Lottie tick. Respects "reduce motion".
Future<void> showSuccessDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      final reduceMotion = MediaQuery.of(context).disableAnimations;
      return AlertDialog(
        icon: SizedBox(
          height: 96,
          child: Lottie.asset(
            'assets/animations/success.json',
            repeat: false,
            animate: !reduceMotion,
          ),
        ),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message, textAlign: TextAlign.center),
        actionsPadding: const EdgeInsets.all(Spacing.l),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(actionLabel),
          ),
        ],
      );
    },
  );
}
