import 'package:intl/intl.dart';
import 'package:postfolio/i18n/strings.g.dart';

String resolvedDateLocale() {
  final locale = LocaleSettings.currentLocale.languageTag;
  try {
    return DateFormat.localeExists(locale) ? locale : 'en_US';
  } catch (_) {
    return 'en_US';
  }
}

extension DateTimeFormatting on DateTime {
  /// Returns date formatted according to slang's `format.date` key
  String toAppFormat() {
    return DateFormat(t.format.date, resolvedDateLocale()).format(this);
  }

  /// Returns `"Today"`, `"Yesterday"`, or [toAppFormat] relative to [now].
  String toRelativeOrAppFormat(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(year, month, day);
    final diffDays = today.difference(date).inDays;
    if (diffDays == 0) return t.common.today;
    if (diffDays == 1) return t.common.yesterday;
    return toAppFormat();
  }

  /// Returns date formatted according to slang's `format.dateCompact` key
  String toCompactFormat() {
    return DateFormat(t.format.dateCompact, resolvedDateLocale()).format(this);
  }

  /// Returns short day-and-month label e.g. "15 Oct"
  String toDayMonthFormat() {
    return DateFormat('d MMM', resolvedDateLocale()).format(this);
  }

  /// Returns date formatted according to slang's `format.dateTime` key
  String toDateTimeFormat() {
    return DateFormat(t.format.dateTime, resolvedDateLocale()).format(this);
  }

  /// Returns month and year formatted e.g. "September 2026"
  String toMonthYearFormat() {
    return DateFormat.yMMMM(resolvedDateLocale()).format(this);
  }

  /// Returns short month and year formatted e.g. "Sep 2026"
  String toShortMonthYearFormat() {
    return DateFormat.yMMM(resolvedDateLocale()).format(this);
  }

  /// Returns compact month-year range e.g. "Oct 2026", "Oct–Nov 2026",
  /// or "Dec 2026 – Jan 2027".
  String toShortMonthYearRangeTo(DateTime end) {
    if (year == end.year && month == end.month) {
      return toShortMonthYearFormat();
    }
    if (year == end.year) {
      final startMonth = DateFormat.MMM(resolvedDateLocale()).format(this);
      return '$startMonth–${end.toShortMonthYearFormat()}';
    }
    return '${toShortMonthYearFormat()} – ${end.toShortMonthYearFormat()}';
  }

  /// The financial year starts in April.
  /// Returns the start year of the financial year for this date.
  int get financialYearStart {
    return month >= 4 ? year : year - 1;
  }

  /// Returns the financial year label in the format "FY 23-24"
  String get financialYearLabel {
    final start = financialYearStart;
    final end = start + 1;
    final startStr = start.toString().substring(2);
    final endStr = end.toString().substring(2);
    return 'FY $startStr-$endStr';
  }
}
