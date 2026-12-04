import 'package:postfolio/core/models/deposit_closure_warning.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projection.dart';

/// Result of checking an RD's projected ledger balances before closing or discontinuing.
typedef RDClosureCheckResult = DepositClosureFinancialWarning;

/// Evaluates whether an RD still has unsettled agent float (receivable or cash in hand)
/// prior to closing or discontinuing.
abstract final class RDClosureCheck {
  static RDClosureCheckResult evaluate(RDLedgerProjection projection) {
    final receivableAmount = Money.round(projection.summary.receivable);
    final inHandAmount = Money.round(projection.summary.cashInHand);
    final hasWarnings =
        Money.toPaise(receivableAmount) > 0 || Money.toPaise(inHandAmount) > 0;
    return (
      receivableAmount: receivableAmount,
      inHandAmount: inHandAmount,
      hasWarnings: hasWarnings,
    );
  }
}
