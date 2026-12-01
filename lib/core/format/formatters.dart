/// Formats a Pakistani Rupee amount for display, e.g. `Rs 150,000`.
///
/// Whole rupees are shown without decimals. Fractional amounts are rounded to
/// two decimal places (`Rs 1,250.50`). Negative amounts keep their sign in
/// front of the currency (`-Rs 500`).
String formatPkr(num amount) {
  final negative = amount < 0;
  final abs = amount.abs();

  // Work in paisa so rounding happens once.
  final paisa = (abs * 100).round();
  final rupees = paisa ~/ 100;
  final fraction = paisa % 100;

  final digits = rupees.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }

  final decimals = fraction == 0
      ? ''
      : '.${fraction.toString().padLeft(2, '0')}';
  return '${negative && paisa != 0 ? '-' : ''}Rs $grouped$decimals';
}

/// Masks a Pakistani mobile number for display, e.g. `+92 3** ***4567`.
///
/// Accepts `+923001234567`, `923001234567` or `03001234567`. Anything else is
/// fully masked rather than shown.
String maskPakistaniPhone(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  final String national;
  if (digits.length == 12 && digits.startsWith('92')) {
    national = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    national = digits.substring(1);
  } else {
    return '•••';
  }
  if (!national.startsWith('3')) return '•••';
  return '+92 3** ***${national.substring(6)}';
}

/// Normalises what a user types into E.164 (`+923001234567`), or returns
/// null if it is not a Pakistani mobile number. Accepts `0300 1234567`,
/// `300-1234567`, `92 300 1234567` and `+92 300 1234567`.
String? normalizePakistaniMobile(String input) {
  final digits = input.replaceAll(RegExp(r'[\s\-()]'), '');
  final match = RegExp(r'^(?:\+?92|0)?(3\d{9})$').firstMatch(digits);
  return match == null ? null : '+92${match.group(1)}';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Pakistan time (UTC+5, no seasonal clock change) for a moment in time.
DateTime toPkt(DateTime moment) => moment.toUtc().add(const Duration(hours: 5));

/// "15 Dec 2026" in Pakistan time.
String formatPktDate(DateTime moment) {
  final t = toPkt(moment);
  return '${t.day} ${_months[t.month - 1]} ${t.year}';
}

/// "15 Dec 2026, 9:00 PM PKT".
String formatPktDateTime(DateTime moment) {
  final t = toPkt(moment);
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = t.minute.toString().padLeft(2, '0');
  final period = t.hour < 12 ? 'AM' : 'PM';
  return '${formatPktDate(moment)}, $hour:$minute $period PKT';
}

/// "1 Dec" (short, for card date lines) in Pakistan time.
String formatPktShort(DateTime moment) {
  final t = toPkt(moment);
  return '${t.day} ${_months[t.month - 1]}';
}
