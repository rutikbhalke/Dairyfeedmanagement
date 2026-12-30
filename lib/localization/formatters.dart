import 'package:intl/intl.dart';

import '../models/app_preferences.dart';
import '../models/muster_models.dart';

class AppFormatters {
  static final NumberFormat _inrWhole =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  static final NumberFormat _inrDecimal =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  static final DateFormat _enDate = DateFormat('dd MMM yyyy', 'en');
  static final DateFormat _enMonthYear = DateFormat('MMM yyyy', 'en');

  static const Map<int, String> _marathiMonths = {
    1: 'जाने',
    2: 'फेब्रु',
    3: 'मार्च',
    4: 'एप्रिल',
    5: 'मे',
    6: 'जून',
    7: 'जुलै',
    8: 'ऑग',
    9: 'सप्टें',
    10: 'ऑक्टो',
    11: 'नोव्हें',
    12: 'डिसें',
  };

  static String formatInr(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.01) {
      return _inrWhole.format(amount);
    }
    return _inrDecimal.format(amount);
  }

  static String formatQty(double qty) {
    if ((qty - qty.roundToDouble()).abs() < 0.001) {
      return qty.round().toString();
    }
    return qty.toStringAsFixed(1);
  }

  static String formatDate(DateTime date, AppLanguage language) {
    if (language == AppLanguage.english) {
      return _enDate.format(date);
    }
    final month = _marathiMonths[date.month] ?? '';
    return '${date.day} $month ${date.year}';
  }

  static String formatMusterRange(MusterCycle cycle, AppLanguage language) {
    if (language == AppLanguage.english) {
      final monthYear = _enMonthYear.format(cycle.endDate);
      return '${cycle.startDate.day}–${cycle.endDate.day} $monthYear';
    }
    final month = _marathiMonths[cycle.endDate.month] ?? '';
    return '${cycle.startDate.day}–${cycle.endDate.day} $month ${cycle.endDate.year}';
  }

  static String formatMonthYear(DateTime date, AppLanguage language) {
    if (language == AppLanguage.english) {
      return _enMonthYear.format(date);
    }
    final month = _marathiMonths[date.month] ?? '';
    return '$month ${date.year}';
  }

  static String formatDateRange(
    DateTime start,
    DateTime end,
    AppLanguage language,
  ) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    if (s == e) {
      return formatDate(s, language);
    }
    return '${formatDate(s, language)} – ${formatDate(e, language)}';
  }

  static String formatCycleDaysBadge(MusterCycle cycle, AppLanguage language) {
    if (language == AppLanguage.english) {
      return '${cycle.startDate.day}–${cycle.endDate.day}';
    }
    return '${cycle.startDate.day} ते ${cycle.endDate.day}';
  }
}
