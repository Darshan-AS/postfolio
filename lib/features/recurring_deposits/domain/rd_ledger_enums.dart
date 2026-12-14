import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// How the customer handed money to the agent — used consistently across payment logging,
/// transaction history, and the Monthly Hub `In hand` breakdown.
@JsonEnum()
enum RDPaymentMode {
  cash,
  upi,
  cheque,
  bankTransfer;

  bool get isCash => this == RDPaymentMode.cash;

  String get displayName => t.enums.rdPaymentMode[name] ?? name;
}
