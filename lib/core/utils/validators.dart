import 'currency_formatter.dart';

class Validators {
  Validators._();

  /// Validates optional Bangladesh mobile/phone numbers.
  /// Accepts:
  ///   01XXXXXXXXX (11 digits, operator prefix 3-9)
  ///   +8801XXXXXXXXX
  ///   8801XXXXXXXXX
  ///   or empty/null when optional.
  static bool isValidBdPhone(String? value, {bool required = false}) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return !required;

    final cleaned = CurrencyFormatter.toEnglishDigits(raw)
        .replaceAll(RegExp(r'[\s\-()]'), '');

    return RegExp(r'^(\+?88)?01[3-9]\d{8}$').hasMatch(cleaned);
  }

  /// Normalizes BD phone spacing while preserving optional +880 prefix.
  static String normalizePhone(String input) {
    return CurrencyFormatter.toEnglishDigits(input)
        .trim()
        .replaceAll(RegExp(r'\s+'), '');
  }

  static bool isValidEmail(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return true;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(raw);
  }
}
