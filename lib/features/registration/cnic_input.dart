import 'package:flutter/services.dart';

/// Formats CNIC digits as 12345-1234567-1 while typing.
class CnicInputFormatter extends TextInputFormatter {
  const CnicInputFormatter();

  static String format(String digits) {
    final d = digits.length > 13 ? digits.substring(0, 13) : digits;
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 5 || i == 12) b.write('-');
      b.write(d[i]);
    }
    return b.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final text = format(digits);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// The 13 digits of a CNIC number, or null if it is not one.
String? cnicDigits(String input) {
  final digits = input.replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^\d{13}$').hasMatch(digits)) return null;
  if (RegExp(r'^(\d)\1{12}$').hasMatch(digits)) return null;
  return digits;
}
