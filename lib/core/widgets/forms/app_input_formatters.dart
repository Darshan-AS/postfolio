import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart'
    show UpperCaseTextFormatter;

/// Strips pasted country/trunk prefixes (`+91`, `91`, `0`) from Indian mobile
/// numbers and formats live as `XXXXX XXXXX` (up to 10 digits) while keeping
/// the text cursor aligned to the user's logical digit position.
class IndianPhoneInputFormatter extends TextInputFormatter {
  const IndianPhoneInputFormatter();

  static String formatDigits(String raw) {
    final digits = normalizeDigits(raw);
    if (digits.length <= 5) return digits;
    return '${digits.substring(0, 5)} ${digits.substring(5)}';
  }

  /// Extracts up to 10 national digits, stripping leading `91` (12-digit paste)
  /// or `0` (11-digit paste).
  static String normalizeDigits(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }
    return digits;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    final rawDigits = raw.replaceAll(RegExp(r'\D'), '');
    final strippedPrefix =
        (rawDigits.length == 12 && rawDigits.startsWith('91')) ||
        (rawDigits.length == 11 && rawDigits.startsWith('0'));
    final digits = normalizeDigits(raw);
    final formatted = formatDigits(digits);

    final int targetOffset;
    if (strippedPrefix || newValue.selection.end < 0) {
      targetOffset = formatted.length;
    } else {
      final beforeCursor = raw.substring(
        0,
        newValue.selection.end.clamp(0, raw.length),
      );
      final digitsBefore = beforeCursor
          .replaceAll(RegExp(r'\D'), '')
          .length
          .clamp(0, digits.length);
      targetOffset = digitsBefore <= 5 ? digitsBefore : digitsBefore + 1;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: targetOffset.clamp(0, formatted.length),
      ),
    );
  }
}

/// Formats 12-digit Aadhaar numbers live as `XXXX XXXX XXXX` while preserving
/// cursor position.
class AadhaarInputFormatter extends TextInputFormatter {
  const AadhaarInputFormatter();

  static String formatDigits(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 12) digits = digits.substring(0, 12);
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 12) digits = digits.substring(0, 12);
    final formatted = formatDigits(digits);

    final int targetOffset;
    if (newValue.selection.end < 0) {
      targetOffset = formatted.length;
    } else {
      final beforeCursor = raw.substring(
        0,
        newValue.selection.end.clamp(0, raw.length),
      );
      final digitsBefore = beforeCursor
          .replaceAll(RegExp(r'\D'), '')
          .length
          .clamp(0, digits.length);
      final spaces = digitsBefore == 0 ? 0 : (digitsBefore - 1) ~/ 4;
      targetOffset = digitsBefore + spaces;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: targetOffset.clamp(0, formatted.length),
      ),
    );
  }
}

/// Shared formatters for human names: blocks digits, leading spaces, and double
/// spaces while preserving full Unicode letters, dots (`K. S. Rao`), hyphens,
/// and apostrophes (`O'Brien`).
abstract final class NameInputFormatters {
  static final List<TextInputFormatter> list = [
    FilteringTextInputFormatter.deny(RegExp('[0-9]')),
    FilteringTextInputFormatter.deny(RegExp(r'^\s+')),
    FilteringTextInputFormatter.deny(RegExp(r'\s\s'), replacementString: ' '),
    LengthLimitingTextInputFormatter(80),
  ];
}

/// Shared formatters for Indian PAN numbers (`ABCDE1234F`): 10 uppercase
/// alphanumeric characters.
abstract final class PanInputFormatters {
  static final List<TextInputFormatter> list = [
    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
    LengthLimitingTextInputFormatter(10),
    const UpperCaseTextFormatter(),
  ];
}

/// Prevents users from typing numeric values above [max] or with more than
/// [maxDecimals] decimal places, avoiding needless post-submit validation errors.
class MaxNumericInputFormatter extends TextInputFormatter {
  const MaxNumericInputFormatter({required this.max, this.maxDecimals = 2});

  final double max;
  final int maxDecimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final pattern = maxDecimals <= 0
        ? RegExp(r'^\d+$')
        : RegExp('^\\d*(?:\\.\\d{0,${math.max(0, maxDecimals)}})?\$');
    if (!pattern.hasMatch(text)) return oldValue;

    if (text == '.') return newValue;
    final parsed = double.tryParse(text);
    if (parsed == null || parsed > max) return oldValue;

    return newValue;
  }
}
