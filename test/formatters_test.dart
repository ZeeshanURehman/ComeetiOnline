import 'package:comeeti_online/core/format/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatPkr', () {
    test('formats whole rupees with Western thousands grouping', () {
      expect(formatPkr(0), 'Rs 0');
      expect(formatPkr(500), 'Rs 500');
      expect(formatPkr(1000), 'Rs 1,000');
      expect(formatPkr(150000), 'Rs 150,000');
      expect(formatPkr(1000000), 'Rs 1,000,000');
    });

    test('keeps two decimals only when there is a fraction', () {
      expect(formatPkr(1250.5), 'Rs 1,250.50');
      expect(formatPkr(99.999), 'Rs 100');
      expect(formatPkr(0.05), 'Rs 0.05');
    });

    test('puts the sign before the currency', () {
      expect(formatPkr(-500), '-Rs 500');
      expect(formatPkr(-0.001), 'Rs 0');
    });
  });

  group('maskPakistaniPhone', () {
    test('masks all accepted input forms the same way', () {
      expect(maskPakistaniPhone('+923001234567'), '+92 3** ***4567');
      expect(maskPakistaniPhone('923001234567'), '+92 3** ***4567');
      expect(maskPakistaniPhone('03001234567'), '+92 3** ***4567');
      expect(maskPakistaniPhone('+92 300 1234567'), '+92 3** ***4567');
    });

    test('never reveals digits of numbers it does not recognise', () {
      expect(maskPakistaniPhone(''), '•••');
      expect(maskPakistaniPhone('12345'), '•••');
      expect(maskPakistaniPhone('+924212345678'), '•••');
    });
  });

  group('Pakistan time', () {
    test('formats in PKT (UTC+5) regardless of device time zone', () {
      final moment = DateTime.utc(2026, 12, 15, 16);
      expect(formatPktDate(moment), '15 Dec 2026');
      expect(formatPktDateTime(moment), '15 Dec 2026, 9:00 PM PKT');
      expect(formatPktShort(moment), '15 Dec');
    });

    test('handles midnight, noon and day changes', () {
      expect(
        formatPktDateTime(DateTime.utc(2026, 12, 31, 19)),
        '1 Jan 2027, 12:00 AM PKT',
      );
      expect(
        formatPktDateTime(DateTime.utc(2026, 6, 1, 7, 5)),
        '1 Jun 2026, 12:05 PM PKT',
      );
    });
  });
}
