import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One field for the WhatsApp verification code. Supports the platform's
/// one-time-code autofill and screen readers; calls [onCompleted] once the
/// last digit is entered. The caller guards against double submission.
class OtpInput extends StatelessWidget {
  const OtpInput({
    super.key,
    required this.controller,
    required this.onCompleted,
    this.length = 6,
    this.enabled = true,
    this.label = 'Verification code',
  });

  final TextEditingController controller;
  final ValueChanged<String> onCompleted;
  final int length;
  final bool enabled;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      textAlign: TextAlign.center,
      maxLength: length,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(length),
      ],
      style: theme.textTheme.headlineSmall?.copyWith(
        letterSpacing: 12,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: '•' * length,
        counterText: '',
      ),
      onChanged: (value) {
        if (value.length == length) onCompleted(value);
      },
    );
  }
}
