import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_rules.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_step_track.dart';
import 'package:postfolio/i18n/strings.g.dart';

part 'rd_installment_model.freezed.dart';
part 'rd_installment_model.g.dart';

/// A single month of an RD schedule **as projected from facts** — a passbook line.
///
/// Read model only: every field is derived by `RDLedgerProjector`; nothing here is written
/// to the database. The customer owes one number per month, [dueAmount] =
/// installment + default fee − fee absorbed by the agent.
@freezed
sealed class RDInstallment with _$RDInstallment {
  const RDInstallment._();

  const factory RDInstallment({
    required String id,
    required String rdId,
    required int installmentNo,
    @TimestampConverter() required DateTime installmentDate,
    @TimestampConverter() required DateTime dueDate,
    required double installmentAmount,
    @Default(false) bool isOpeningBaseline,

    /// Default fee the **customer** owes for this month: fixed on the day they finished
    /// paying it (or the PO deposit date if that came first); accrues until then.
    @Default(0.0) double lateFee,

    /// Default fee the **Post Office** charges for this month: fixed at the deposit date once
    /// deposited, otherwise estimated as of the projection date. May exceed [lateFee] when the
    /// agent deposits later than the customer paid — that gap is the agent's delay cost.
    @Default(0.0) double poLateFee,

    /// Portion of [lateFee] the agent chose to pay from pocket.
    @Default(0.0) double absorbedFee,

    /// Customer money applied to this month (toward [dueAmount]).
    @Default(0.0) double customerPaidAmount,

    /// Date the customer finished paying (or last paid toward) this month; `null` for
    /// untouched/upcoming or opening-baseline months.
    @NullableDateOnlyConverter() DateTime? customerPaidOn,

    /// Set when the month has been deposited at the Post Office.
    @NullableDateOnlyConverter() DateTime? poDepositedOn,
    String? poBatchId,

    /// Set when the parent RD is discontinued or closed, freezing evaluation at this date.
    @NullableDateOnlyConverter() DateTime? frozenAt,
  }) = _RDInstallment;

  factory RDInstallment.fromJson(Map<String, dynamic> json) =>
      _$RDInstallmentFromJson(json);

  static const _rules = RDLedgerRules.standard;

  /// Compact calendar label with installment number, e.g. `"Nov 2026 (#14)"`.
  String get monthYearLabel => t.recurringDeposits.ledger.format.monthWithNo(
    month: installmentDate.toShortMonthYearFormat(),
    no: installmentNo.toString(),
  );

  /// Full month-name calendar label with installment number, e.g. `"November 2026 (#14)"`.
  String get fullMonthYearLabel =>
      t.recurringDeposits.ledger.format.monthWithNo(
        month: installmentDate.toMonthYearFormat(),
        no: installmentNo.toString(),
      );

  /// What the customer must pay for this month.
  double get dueAmount =>
      Money.round(installmentAmount + lateFee - absorbedFee);

  /// Fee the agent bears because they deposited later than the customer paid.
  double get agentDelayCost =>
      Money.round((poLateFee - lateFee).clamp(0.0, double.infinity));

  /// Total the PO charges/will charge for this month.
  double get poDueAmount => Money.round(installmentAmount + poLateFee);

  /// Customer-side fee still owed on this month.
  double get customerFeeDue =>
      Money.round((lateFee - absorbedFee).clamp(0.0, double.infinity));

  /// How much fee the agent could absorb right now to close this month: the remaining
  /// balance, but only when it is small enough to be fee (never principal), and only on a
  /// month the customer has started paying. `0` when absorbing would not settle the month.
  double get absorbableFee {
    if (isOpeningBaseline || isCustomerSettled || !isPartiallyPaid) return 0.0;
    final remaining = outstandingAmount;
    return Money.toPaise(remaining) <= Money.toPaise(customerFeeDue)
        ? remaining
        : 0.0;
  }

  /// Remaining customer balance on this month.
  double get outstandingAmount =>
      Money.round((dueAmount - customerPaidAmount).clamp(0.0, double.infinity));

  /// Customer has covered the full due amount.
  bool get isCustomerSettled =>
      Money.toPaise(customerPaidAmount) >= Money.toPaise(dueAmount);

  /// Some, but not all, of the due amount has been paid.
  bool get isPartiallyPaid =>
      !isCustomerSettled && Money.toPaise(customerPaidAmount) > 0;

  bool get isPoDeposited => poDepositedOn != null;

  /// Cumulative principal deposited at the Post Office through this installment, matching
  /// a physical India Post RD passbook (principal only; default fees do not add to balance).
  /// Returns `null` while the month has not yet been deposited at the Post Office.
  double? get poRunningBalance => isPoDeposited
      ? Money.toRupees(installmentNo * Money.toPaise(installmentAmount))
      : null;

  /// The agent paid this month at the PO from pocket and the customer still owes on it.
  bool get isPaidFromPocket =>
      isPoDeposited && !isCustomerSettled && !isOpeningBaseline;

  /// Completely done: customer paid and PO deposited.
  bool get isFullySettled => isCustomerSettled && isPoDeposited;

  /// Collected in full but not yet at the PO.
  bool get isReadyForPo => isCustomerSettled && !isPoDeposited;

  /// Effective evaluation day, clamped to [frozenAt] for discontinued/closed RDs.
  DateTime _effectiveDate(DateTime evaluationDate) {
    final day = evaluationDate.toDateOnly();
    final frozen = frozenAt?.toDateOnly();
    if (frozen != null && day.isAfter(frozen)) return frozen;
    return day;
  }

  /// Whether this month is stopped because the account was discontinued/closed on or before
  /// its due date and no payment or PO deposit occurred on it.
  bool get isStopped =>
      frozenAt != null &&
      !isOpeningBaseline &&
      !isPoDeposited &&
      !isCustomerSettled &&
      !isPartiallyPaid &&
      !dueDate.toDateOnly().isBefore(frozenAt!.toDateOnly());

  /// Whether this month is in default on calendar day [evaluationDate].
  /// Deposited or stopped months are never overdue; paying on the due date itself is never late.
  bool isOverdueAt(DateTime evaluationDate) {
    if (isPoDeposited || isCustomerSettled || isStopped) return false;
    return _rules.isInDefault(dueDate, _effectiveDate(evaluationDate));
  }

  bool isDueOn(DateTime evaluationDate) =>
      _effectiveDate(evaluationDate) == dueDate.toDateOnly();

  int overdueDaysAt(DateTime evaluationDate) {
    if (isStopped) return 0;
    final diff = _effectiveDate(evaluationDate)
        .difference(dueDate.toDateOnly())
        .inDays;
    return diff > 0 ? diff : 0;
  }

  int daysUntilDueAt(DateTime evaluationDate) {
    final diff = dueDate
        .toDateOnly()
        .difference(_effectiveDate(evaluationDate))
        .inDays;
    return diff > 0 ? diff : 0;
  }

  int defaultedMonthsAt(DateTime evaluationDate) => isStopped
      ? 0
      : _rules.defaultedMonths(dueDate, _effectiveDate(evaluationDate));

  /// The single source of truth for how this month is labelled and coloured.
  RDInstallmentDisplayStatus displayStatusAt(DateTime evaluationDate) {
    if (isOpeningBaseline) return RDInstallmentDisplayStatus.baseline;
    if (isPoDeposited) {
      return isCustomerSettled
          ? RDInstallmentDisplayStatus.settled
          : RDInstallmentDisplayStatus.paidFromPocket;
    }
    if (isCustomerSettled) return RDInstallmentDisplayStatus.collectedPendingPo;
    if (isPartiallyPaid) return RDInstallmentDisplayStatus.partiallyPaid;
    if (isStopped) return RDInstallmentDisplayStatus.stopped;
    if (isOverdueAt(evaluationDate)) return RDInstallmentDisplayStatus.overdue;
    if (isDueOn(evaluationDate)) return RDInstallmentDisplayStatus.dueToday;
    return RDInstallmentDisplayStatus.upcoming;
  }

  /// Single-month 2-step track (`Baseline` or `Customer | PO`) matching the Monthly Hub.
  RDHubStepTrack stepTrackAt(DateTime evaluationDate) {
    final status = displayStatusAt(evaluationDate);
    return switch (status) {
      RDInstallmentDisplayStatus.baseline => const RDHubBaselineTrack(),
      RDInstallmentDisplayStatus.overdue => RDHubTwoStepTrack(
        customer: RDCustomerOverdue(
          months: defaultedMonthsAt(evaluationDate) < 1
              ? 1
              : defaultedMonthsAt(evaluationDate),
        ),
        po: RDPoStep.pending,
      ),
      RDInstallmentDisplayStatus.dueToday => const RDHubTwoStepTrack(
        customer: RDCustomerDueToday(),
        po: RDPoStep.pending,
      ),
      RDInstallmentDisplayStatus.upcoming => const RDHubTwoStepTrack(
        customer: RDCustomerUpcoming(),
        po: RDPoStep.pending,
      ),
      RDInstallmentDisplayStatus.stopped => const RDHubTwoStepTrack(
        customer: RDCustomerStopped(),
        po: RDPoStep.pending,
      ),
      RDInstallmentDisplayStatus.partiallyPaid => const RDHubTwoStepTrack(
        customer: RDCustomerPartial(),
        po: RDPoStep.pending,
      ),
      RDInstallmentDisplayStatus.paidFromPocket => const RDHubTwoStepTrack(
        customer: RDCustomerReceivable(),
        po: RDPoStep.deposited,
      ),
      RDInstallmentDisplayStatus.collectedPendingPo => const RDHubTwoStepTrack(
        customer: RDCustomerPaid(),
        po: RDPoStep.pending,
      ),
      RDInstallmentDisplayStatus.settled => const RDHubTwoStepTrack(
        customer: RDCustomerPaid(),
        po: RDPoStep.deposited,
      ),
    };
  }
}
