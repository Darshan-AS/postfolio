import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';

part 'rd_custody_summary.freezed.dart';

/// Agent-wide physical custody breakdown of undeposited RD funds across [cashBag],
/// [inBank], and [cheques].
///
/// Conservation invariant: `cashBag + inBank + cheques == sum(summary.cashInHand)`
/// because every transfer and cross-funding delta cancels to zero across buckets.
@freezed
sealed class RDCustodySummary with _$RDCustodySummary {
  const RDCustodySummary._();

  const factory RDCustodySummary({
    @Default(0.0) double cashBag,
    @Default(0.0) double inBank,
    @Default(0.0) double cheques,
  }) = _RDCustodySummary;

  double amountFor(RDCustodyBucket bucket) => switch (bucket) {
    RDCustodyBucket.cash => cashBag,
    RDCustodyBucket.bank => inBank,
    RDCustodyBucket.cheque => cheques,
  };

  double get total => Money.round(cashBag + inBank + cheques);

  bool get hasAny =>
      Money.toPaise(cashBag) != 0 ||
      Money.toPaise(inBank) != 0 ||
      Money.toPaise(cheques) != 0;

  /// Pure fold from per-RD summaries and agent-level custody transfers.
  static RDCustodySummary compute({
    required Iterable<RDLedgerSummary> summaries,
    required Iterable<AgentCashTransfer> transfers,
  }) {
    var cashP = 0;
    var bankP = 0;
    var chequeP = 0;

    for (final s in summaries) {
      cashP +=
          Money.toPaise(s.cashInHandCash) + Money.toPaise(s.custodyDeltaCash);
      bankP +=
          Money.toPaise(s.cashInHandUpi) +
          Money.toPaise(s.cashInHandBank) +
          Money.toPaise(s.custodyDeltaBank);
      chequeP +=
          Money.toPaise(s.cashInHandCheque) +
          Money.toPaise(s.custodyDeltaCheque);
    }

    for (final tr in transfers) {
      cashP += tr.deltaPaiseFor(RDCustodyBucket.cash);
      bankP += tr.deltaPaiseFor(RDCustodyBucket.bank);
      chequeP += tr.deltaPaiseFor(RDCustodyBucket.cheque);
    }

    return RDCustodySummary(
      cashBag: Money.toRupees(cashP),
      inBank: Money.toRupees(bankP),
      cheques: Money.toRupees(chequeP),
    );
  }

  /// Returns the projected custody summary after applying a hypothetical transfer.
  RDCustodySummary previewTransfer({
    required RDCustodyBucket fromBucket,
    required RDCustodyBucket toBucket,
    required double amount,
  }) {
    final p = Money.toPaise(amount);
    if (p <= 0 || fromBucket == toBucket) return this;
    var cashP = Money.toPaise(cashBag);
    var bankP = Money.toPaise(inBank);
    var chequeP = Money.toPaise(cheques);

    void add(RDCustodyBucket bucket, int delta) {
      switch (bucket) {
        case RDCustodyBucket.cash:
          cashP += delta;
        case RDCustodyBucket.bank:
          bankP += delta;
        case RDCustodyBucket.cheque:
          chequeP += delta;
      }
    }

    add(fromBucket, -p);
    add(toBucket, p);
    return RDCustodySummary(
      cashBag: Money.toRupees(cashP),
      inBank: Money.toRupees(bankP),
      cheques: Money.toRupees(chequeP),
    );
  }

  /// Returns the nearest lower ATM-denomination multiple (default ₹500) when [amount]
  /// exceeds [denomination] and is not already an exact multiple; otherwise `null`.
  static double? roundDownAtmSuggestion(
    double amount, {
    int denomination = 500,
  }) {
    final p = Money.toPaise(amount);
    final denomP = denomination * 100;
    if (p <= denomP) return null;
    final rem = p % denomP;
    if (rem == 0) return null;
    return Money.toRupees(p - rem);
  }
}
