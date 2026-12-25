import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projector.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_rules.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';

part 'rd_ledger_summary.freezed.dart';
part 'rd_ledger_summary.g.dart';

/// A post-onboarding month with any activity (payment, PO deposit or absorbed fee).
/// Untouched months are reconstructed from the baseline + a dynamic fee.
@freezed
sealed class RDOpenItem with _$RDOpenItem {
  const RDOpenItem._();

  const factory RDOpenItem({
    required int installmentNo,
    @Default(0.0) double paid,

    /// Customer fee; authoritative once [isSettled], otherwise recomputed dynamically.
    @Default(0.0) double customerFee,
    @Default(false) bool isSettled,

    /// PO fee fixed at the deposit date; `0` while undeposited (computed dynamically).
    @Default(0.0) double poFee,
    @Default(0.0) double absorbedFee,
    @NullableDateOnlyConverter()
    @JsonKey(includeIfNull: false)
    DateTime? customerPaidOn,
    @NullableDateOnlyConverter()
    @JsonKey(includeIfNull: false)
    DateTime? poDepositedOn,
    @JsonKey(includeIfNull: false) String? poBatchId,
  }) = _RDOpenItem;

  factory RDOpenItem.fromJson(Map<String, dynamic> json) =>
      _$RDOpenItemFromJson(json);
}

/// Per-RD cache of the projection, sized for the Monthly Hub (one row per RD).
///
/// Not truth — rebuilt from facts after every write. Anything that can go wrong with it is
/// "stale badge until the next write", never wrong money.
@freezed
sealed class RDLedgerSummary with _$RDLedgerSummary {
  const RDLedgerSummary._();

  const factory RDLedgerSummary({
    required String rdId,
    required int factsVersion,
    @DateOnlyConverter() required DateTime projectedOn,

    /// Last month (1-based) the customer has fully paid, counting consecutively from #1.
    @Default(0) int paidThroughNo,

    /// Last month deposited at the Post Office (always consecutive from #1).
    @Default(0) int depositedThroughNo,
    int? nextDueNo,
    @Default(0.0) double customerCredit,
    @Default(0.0) double openingReceivableLeft,

    /// Everything the customer currently owes the agent (opening receivable + paid-from-pocket months
    /// + overdue undeposited months), net of credit.
    @Default(0.0) double owedByCustomer,

    /// Money the agent has paid from pocket at the PO and not yet recovered from the customer.
    @Default(0.0) double receivable,
    @Default(0.0) double cashInHandCash,
    @Default(0.0) double cashInHandDigital,
    @Default(0.0) double cashInHandBank,
    @Default(0.0) double cashInHandCheque,

    /// Signed per-RD custody cross-funding offsets across cash/bank/cheque (always sum to 0).
    @Default(0.0) double custodyDeltaCash,
    @Default(0.0) double custodyDeltaBank,
    @Default(0.0) double custodyDeltaCheque,
    @Default(0.0) double absorbedTotal,

    /// Extra PO fee the agent bears for depositing later than the customer paid.
    @Default(0.0) double delayCostTotal,

    /// Months past their due date on which the customer has not settled.
    @Default(0) int arrearsCount,

    /// Fee component of [owedByCustomer] (informational).
    @Default(0.0) double feeDue,
    @Default(<RDOpenItem>[]) List<RDOpenItem> openItems,

    /// Set by Postgres when the parent RD or its extensions change while ledger facts exist,
    /// signalling the Hub to re-project without flashing a pristine fallback.
    @Default(false) bool isStale,
    @TimestampConverter() DateTime? updatedAt,
  }) = _RDLedgerSummary;

  factory RDLedgerSummary.fromJson(Map<String, dynamic> json) =>
      _$RDLedgerSummaryFromJson(json);

  /// Untouched summary for an RD with no ledger activity.
  factory RDLedgerSummary.pristine(RecurringDeposit deposit, DateTime asOf) =>
      RDLedgerSummary(
        rdId: deposit.id,
        factsVersion: 0,
        projectedOn: asOf.toDateOnly(),
        paidThroughNo: deposit.initialPaidInstallments,
        depositedThroughNo: deposit.initialPaidInstallments,
        nextDueNo: deposit.initialPaidInstallments < deposit.totalMonths
            ? deposit.initialPaidInstallments + 1
            : null,
        openingReceivableLeft: deposit.openingReceivable,
        owedByCustomer: deposit.openingReceivable,
        receivable: deposit.openingReceivable,
      );

  /// Undeposited customer money received via UPI (persisted in `cash_in_hand_digital`).
  double get cashInHandUpi => cashInHandDigital;

  double get cashInHand => Money.round(
    cashInHandCash + cashInHandDigital + cashInHandBank + cashInHandCheque,
  );

  /// Amount of undeposited customer money currently held for [mode].
  double cashInHandFor(RDPaymentMode mode) => switch (mode) {
    RDPaymentMode.cash => cashInHandCash,
    RDPaymentMode.upi => cashInHandUpi,
    RDPaymentMode.bankTransfer => cashInHandBank,
    RDPaymentMode.cheque => cashInHandCheque,
  };

  bool hasInHandMode(RDPaymentMode mode) =>
      Money.toPaise(cashInHandFor(mode)) > 0;

  /// Actual Post Office counter deposits (`installment + PO fee`) recorded on this account
  /// during calendar [month], based on each deposited installment's `poDepositedOn` date.
  ({double amount, int installmentCount}) poDepositsInMonth(
    RecurringDeposit deposit,
    DateTime month,
  ) {
    var totalP = 0;
    var count = 0;
    final installmentP = Money.toPaise(deposit.installmentAmount);
    for (final item in openItems) {
      final depositedOn = item.poDepositedOn;
      if (depositedOn == null) continue;
      if (depositedOn.year == month.year && depositedOn.month == month.month) {
        totalP += installmentP + Money.toPaise(item.poFee);
        count++;
      }
    }
    return (amount: Money.toRupees(totalP), installmentCount: count);
  }

  /// Classifies [owedByCustomer] relative to [receivable] so UI headers never duplicate
  /// total debt alongside its from-pocket subset.
  RDOwedBreakdown get owedBreakdown {
    if (owedByCustomer <= 0) return const RDOwedNone();
    if (receivable > 0 && Money.equals(owedByCustomer, receivable)) {
      return RDOwedAllFromPocket(amount: owedByCustomer, feeDue: feeDue);
    }
    if (receivable > 0) {
      return RDOwedMixed(
        amount: owedByCustomer,
        fromPocket: receivable,
        feeDue: feeDue,
      );
    }
    return RDOwedStandard(amount: owedByCustomer, feeDue: feeDue);
  }

  /// Date of the most recent Post Office visit recorded after onboarding, if any.
  DateTime? get lastPoVisitOn {
    DateTime? latest;
    for (final item in openItems) {
      final d = item.poDepositedOn;
      if (d != null && (latest == null || d.isAfter(latest))) latest = d;
    }
    return latest;
  }

  /// Months collected in full but not yet deposited (contiguous after [depositedThroughNo]).
  int get readyForPoCount => paidThroughNo > depositedThroughNo
      ? paidThroughNo - depositedThroughNo
      : 0;

  /// Months deposited at the Post Office ahead of customer collection (paid from pocket).
  int get fromPocketMonths => depositedThroughNo > paidThroughNo
      ? depositedThroughNo - paidThroughNo
      : 0;

  RDOpenItem? openItemFor(int installmentNo) {
    for (final item in openItems) {
      if (item.installmentNo == installmentNo) return item;
    }
    return null;
  }

  /// Reconstructs the projected month [installmentNo] as of [asOf] from this summary,
  /// using the same baseline factory and fee rule as the full projector.
  RDInstallment installmentFor(
    RecurringDeposit deposit,
    int installmentNo,
    DateTime asOf, {
    RDLedgerRules rules = RDLedgerRules.standard,
  }) {
    final base = RDScheduleFactory.baselineInstallment(
      deposit: deposit,
      installmentNo: installmentNo,
      rules: rules,
    );
    if (base.isOpeningBaseline) return base;

    final effectiveAsOf = RDLedgerProjector.effectiveAsOfFor(deposit, asOf);
    final frozenAt = deposit.isActive ? null : effectiveAsOf;
    final item = openItemFor(installmentNo);
    final deposited = item?.poDepositedOn;
    double feeAt(DateTime d) => rules.defaultFeeFor(
      base.installmentAmount,
      rules.defaultedMonths(base.dueDate, d),
    );

    final poFee = deposited != null ? item!.poFee : feeAt(effectiveAsOf);
    final customerFee = (item?.isSettled ?? false)
        ? item!.customerFee
        : (deposited != null ? item!.poFee : feeAt(effectiveAsOf));

    return base.copyWith(
      lateFee: customerFee,
      poLateFee: poFee,
      absorbedFee: item?.absorbedFee ?? 0.0,
      customerPaidAmount: item?.paid ?? 0.0,
      customerPaidOn: item?.customerPaidOn,
      poDepositedOn: deposited,
      poBatchId: item?.poBatchId,
      frozenAt: frozenAt,
    );
  }

  /// Effective consecutive paid-through month verified against [deposit.initialPaidInstallments]
  /// and [openItems]. Guards against a stale cached `paidThroughNo` that exceeds the deposit's
  /// baseline without matching settled `openItems` (for example after `initialPaidInstallments`
  /// was lowered).
  int effectivePaidThroughNo(RecurringDeposit deposit) {
    var through = deposit.initialPaidInstallments;
    if (paidThroughNo <= through) return through;
    for (var no = through + 1; no <= paidThroughNo; no++) {
      final item = openItemFor(no);
      if (item == null || !item.isSettled) break;
      through = no;
    }
    return through;
  }

  /// Unsettled months whose due date has passed by [asOf], evaluated now rather than at
  /// [projectedOn] — the stored [arrearsCount] goes stale across month boundaries for
  /// accounts with no recent writes.
  int arrearsCountAsOf(
    RecurringDeposit deposit,
    DateTime asOf, {
    RDLedgerRules rules = RDLedgerRules.standard,
  }) {
    final day = RDLedgerProjector.effectiveAsOfFor(deposit, asOf);
    var count = 0;
    for (
      var no = effectivePaidThroughNo(deposit) + 1;
      no <= deposit.totalMonths;
      no++
    ) {
      if (no <= deposit.initialPaidInstallments) continue;
      final inst = installmentFor(deposit, no, day, rules: rules);
      if (!inst.dueDate.isBefore(day)) break;
      if (!inst.isCustomerSettled) count++;
    }
    return count;
  }

  /// Months strictly before [installmentNo] that the customer still owes on at [asOf].
  List<RDInstallment> priorOpenInstallments(
    RecurringDeposit deposit,
    int installmentNo,
    DateTime asOf, {
    RDLedgerRules rules = RDLedgerRules.standard,
  }) {
    final result = <RDInstallment>[];
    for (
      var no = effectivePaidThroughNo(deposit) + 1;
      no < installmentNo;
      no++
    ) {
      if (no <= deposit.initialPaidInstallments) continue;
      final inst = installmentFor(deposit, no, asOf, rules: rules);
      if (!inst.isCustomerSettled) result.add(inst);
    }
    return result;
  }

  /// Whether the agent still has unresolved money on this account (cash in hand
  /// awaiting PO deposit or unrecovered from-pocket receivable).
  bool get hasAgentFloat =>
      readyForPoCount > 0 ||
      cashInHand > 0 ||
      receivable > 0 ||
      openingReceivableLeft > 0;

  /// Whether [deposit] still has any unresolved obligation after its final scheduled month:
  /// unpaid installments, cash in hand awaiting PO deposit, or an unrecovered receivable.
  bool hasUnresolvedObligations(RecurringDeposit deposit) =>
      effectivePaidThroughNo(deposit) < deposit.totalMonths || hasAgentFloat;
}

/// Pure domain classification of a customer's current debt relative to the agent's
/// from-pocket receivable so presentation headers render one clear line via `switch`.
sealed class RDOwedBreakdown {
  const RDOwedBreakdown();
}

final class RDOwedNone extends RDOwedBreakdown {
  const RDOwedNone();
}

final class RDOwedAllFromPocket extends RDOwedBreakdown {
  final double amount;
  final double feeDue;
  const RDOwedAllFromPocket({required this.amount, required this.feeDue});
}

final class RDOwedMixed extends RDOwedBreakdown {
  final double amount;
  final double fromPocket;
  final double feeDue;
  const RDOwedMixed({
    required this.amount,
    required this.fromPocket,
    required this.feeDue,
  });
}

final class RDOwedStandard extends RDOwedBreakdown {
  final double amount;
  final double feeDue;
  const RDOwedStandard({required this.amount, required this.feeDue});
}
