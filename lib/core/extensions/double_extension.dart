import 'package:intl/intl.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/i18n/strings.g.dart';

extension DoubleFormatExtension on double {
  static final _wholeRupees = NumberFormat.currency(
    symbol: t.format.currencySymbol,
    locale: AppConstants.defaultLocale,
    decimalDigits: 0,
  );

  static final _exactPaise = NumberFormat.currency(
    symbol: t.format.currencySymbol,
    locale: AppConstants.defaultLocale,
    decimalDigits: 2,
  );

  /// Formats an amount in Indian Rupees (`en_IN`):
  /// - Whole rupees render compactly (`₹5,000`, `₹1,00,000`).
  /// - Amounts with non-zero paise preserve exact 2-decimal paise (`₹2.50`, `₹616.67`).
  String toRupeeFormat() {
    final paise = Paise.fromRupees(this);
    if (paise.hasSubRupeePaise) {
      return _exactPaise.format(paise.toRupees());
    }
    return _wholeRupees.format(paise.value ~/ Paise.perRupee);
  }

  /// Formats an amount compactly using Indian Lakh (`L`) and Crore (`Cr`) units:
  /// - `>= 1 Cr`: `₹1.25Cr`, `₹2Cr`
  /// - `>= 1 L`: `₹46.5L`, `₹21L`, `₹14.85L`
  /// - `< 1 L`: delegates to [toRupeeFormat] (`₹64,500`, `₹0`)
  String toCompactRupeeFormat() {
    final absVal = abs();
    if (absVal < 100000) return toRupeeFormat();

    final sign = this < 0 ? '-' : '';
    final symbol = t.format.currencySymbol;
    final double scaled;
    final String suffix;
    if (absVal >= 10000000) {
      scaled = absVal / 10000000;
      suffix = 'Cr';
    } else {
      scaled = absVal / 100000;
      suffix = 'L';
    }

    var formatted = scaled.toStringAsFixed(2);
    if (formatted.contains('.')) {
      formatted = formatted.replaceFirst(RegExp(r'0+$'), '');
      formatted = formatted.replaceFirst(RegExp(r'\.$'), '');
    }
    return '$sign$symbol$formatted$suffix';
  }
}

extension IntFormatExtension on int {
  static final _indianCount = NumberFormat.decimalPattern(
    AppConstants.defaultLocale,
  );

  /// Formats integer counts using Indian grouping (`1,234`, `1,00,000`).
  String toIndianCount() => _indianCount.format(this);
}
