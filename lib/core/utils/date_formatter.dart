import 'package:intl/intl.dart';

import '../constants/app_constants.dart';
import 'currency_formatter.dart';

class DateFormatter {
  DateFormatter._();

  static String toIsoDate(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  static DateTime parseIsoDate(String iso) {
    return DateTime.parse(iso);
  }

  static String formatDisplay(
    String isoDate, {
    String pattern = AppConstants.dateFormatDMY,
    bool isBangla = false,
  }) {
    try {
      final date = DateTime.parse(isoDate);
      return formatDateTime(date, pattern: pattern, isBangla: isBangla);
    } catch (_) {
      return isoDate;
    }
  }

  static String formatDateTime(
    DateTime date, {
    String pattern = AppConstants.dateFormatDMY,
    bool isBangla = false,
  }) {
    final formatted = DateFormat(pattern, 'en').format(date);
    if (!isBangla) return formatted;
    if (pattern == AppConstants.dateFormatMedium) {
      const monthBn = {
        'Jan': 'জানু',
        'Feb': 'ফেব্রু',
        'Mar': 'মার্চ',
        'Apr': 'এপ্রিল',
        'May': 'মে',
        'Jun': 'জুন',
        'Jul': 'জুলাই',
        'Aug': 'আগস্ট',
        'Sep': 'সেপ্টে',
        'Oct': 'অক্টো',
        'Nov': 'নভে',
        'Dec': 'ডিসে',
      };
      var localized = formatted;
      monthBn.forEach((en, bn) {
        localized = localized.replaceAll(en, bn);
      });
      return CurrencyFormatter.toBanglaDigits(localized);
    }
    return CurrencyFormatter.toBanglaDigits(formatted);
  }

  static int daysBetween(String fromIso, DateTime toDate) {
    try {
      final from = DateTime.parse(fromIso);
      final fromDay = DateTime(from.year, from.month, from.day);
      final toDay = DateTime(toDate.year, toDate.month, toDate.day);
      return toDay.difference(fromDay).inDays.clamp(0, 999999);
    } catch (_) {
      return 0;
    }
  }

  static ({DateTime start, DateTime end}) rangeForPreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case 'today':
        return (start: today, end: today);
      case 'this_week':
        // Bangladesh week commonly starts Saturday or Monday; use last 7 days / Saturday-based week
        final daysSinceSat = (today.weekday + 1) % 7;
        final start = today.subtract(Duration(days: daysSinceSat));
        return (start: start, end: today);
      case 'this_month':
        return (start: DateTime(now.year, now.month, 1), end: today);
      case 'last_month':
        final firstThisMonth = DateTime(now.year, now.month, 1);
        final lastPrevMonth = firstThisMonth.subtract(const Duration(days: 1));
        final firstPrevMonth = DateTime(
          lastPrevMonth.year,
          lastPrevMonth.month,
          1,
        );
        return (start: firstPrevMonth, end: lastPrevMonth);
      default:
        return (start: DateTime(now.year, now.month, 1), end: today);
    }
  }
}
