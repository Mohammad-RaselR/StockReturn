import '../constants/app_constants.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static const Map<String, String> _bnDigits = {
    '0': '০',
    '1': '১',
    '2': '২',
    '3': '৩',
    '4': '৪',
    '5': '৫',
    '6': '৬',
    '7': '৭',
    '8': '৮',
    '9': '৯',
  };

  static const Map<String, String> _enDigits = {
    '০': '0',
    '১': '1',
    '২': '2',
    '৩': '3',
    '৪': '4',
    '৫': '5',
    '৬': '6',
    '৭': '7',
    '৮': '8',
    '৯': '9',
  };

  static String toBanglaDigits(String input) {
    final buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_bnDigits[ch] ?? ch);
    }
    return buffer.toString();
  }

  static String toEnglishDigits(String input) {
    final buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_enDigits[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Formats integer poisha (100 poisha = 1 BDT) in South Asian numbering style.
  /// Examples:
  ///   150000 -> ৳1,500
  ///   1250000 -> ৳12,500
  ///   12500000 -> ৳1,25,000
  ///   100000000 -> ৳10,00,000
  static String formatPoisha(
    int poisha, {
    bool isBangla = false,
    bool showSymbol = true,
    bool showZeroDecimal = false,
  }) {
    final isNegative = poisha < 0;
    final absPoisha = poisha.abs();
    final taka = absPoisha ~/ 100;
    final remPoisha = absPoisha % 100;

    final formattedInt = _formatSouthAsianInt(taka);
    final decimalPart = (remPoisha > 0 || showZeroDecimal)
        ? '.${remPoisha.toString().padLeft(2, '0')}'
        : '';

    final raw =
        '${isNegative ? '-' : ''}${showSymbol ? AppConstants.currencySymbol : ''}$formattedInt$decimalPart';
    return isBangla ? toBanglaDigits(raw) : raw;
  }

  /// Formats a double quantity cleanly without trailing .0 when whole.
  static String formatQuantity(double qty, {bool isBangla = false}) {
    final String raw;
    if ((qty - qty.roundToDouble()).abs() < 0.0001) {
      raw = _formatSouthAsianInt(qty.round());
    } else {
      raw = qty.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return isBangla ? toBanglaDigits(raw) : raw;
  }

  static String formatNumber(num value, {bool isBangla = false}) {
    final raw = value is int
        ? _formatSouthAsianInt(value)
        : formatQuantity(value.toDouble());
    return isBangla ? toBanglaDigits(raw) : raw;
  }

  /// Converts user-entered BDT string (supports English/Bangla digits and commas)
  /// to integer poisha safely without floating-point rounding drift.
  static int? parseTakaToPoisha(String input) {
    final normalized = toEnglishDigits(input)
        .replaceAll(',', '')
        .replaceAll(AppConstants.currencySymbol, '')
        .trim();
    if (normalized.isEmpty) return null;

    final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch(normalized);
    if (match == null) return null;

    final sign = match.group(1) == '-' ? -1 : 1;
    final wholePart = int.tryParse(match.group(2) ?? '0');
    if (wholePart == null) return null;

    final fracRaw = match.group(3) ?? '';
    int fracPoisha = 0;
    if (fracRaw.isNotEmpty) {
      final padded = '${fracRaw}00'.substring(0, 2);
      fracPoisha = int.tryParse(padded) ?? 0;
      if (fracRaw.length > 2 && int.parse(fracRaw[2]) >= 5) {
        fracPoisha += 1;
      }
    }

    return sign * (wholePart * 100 + fracPoisha);
  }

  /// Formats poisha into an editable decimal string (no currency symbol or commas).
  static String poishaToInputString(int poisha) {
    if (poisha == 0) return '0';
    final taka = poisha ~/ 100;
    final rem = (poisha % 100).abs();
    if (rem == 0) return '$taka';
    return '$taka.${rem.toString().padLeft(2, '0')}';
  }

  static String _formatSouthAsianInt(int value) {
    if (value < 0) return '-${_formatSouthAsianInt(-value)}';
    final str = value.toString();
    if (str.length <= 3) return str;

    final lastThree = str.substring(str.length - 3);
    var remaining = str.substring(0, str.length - 3);
    final groups = <String>[];
    while (remaining.length > 2) {
      groups.insert(0, remaining.substring(remaining.length - 2));
      remaining = remaining.substring(0, remaining.length - 2);
    }
    if (remaining.isNotEmpty) {
      groups.insert(0, remaining);
    }
    return '${groups.join(',')},$lastThree';
  }
}
