import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Physical custody bucket holding undeposited RD customer funds.
///
/// Distinct from [RDPaymentMode] ("how the customer paid"): UPI and bank transfers both land
/// in the agent's [bank] bucket, while physical currency sits in the [cash] bag and paper
/// instruments sit in [cheque].
@JsonEnum()
enum RDCustodyBucket {
  cash,
  bank,
  cheque;

  String get displayName => t.enums.rdCustodyBucket[name] ?? name;
}

extension RDPaymentModeCustodyX on RDPaymentMode {
  RDCustodyBucket get custodyBucket => switch (this) {
    RDPaymentMode.cash => RDCustodyBucket.cash,
    RDPaymentMode.upi || RDPaymentMode.bankTransfer => RDCustodyBucket.bank,
    RDPaymentMode.cheque => RDCustodyBucket.cheque,
  };
}
