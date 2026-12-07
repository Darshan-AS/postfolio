import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_rules.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_step_track.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';

export 'package:postfolio/features/recurring_deposits/domain/rd_step_track.dart';

part 'rd_monthly_operation_item.freezed.dart';

/// Temporal relationship between the Monthly Hub's selected month and today's month.
enum RDHubMonthScope {
  past,
  current,
  future;

  factory RDHubMonthScope.from({
    required DateTime month,
    required DateTime now,
  }) {
    final selected = month.toMonthStart();
    final today = now.toMonthStart();
    if (selected.isBefore(today)) return RDHubMonthScope.past;
    if (selected.isAfter(today)) return RDHubMonthScope.future;
    return RDHubMonthScope.current;
  }

  bool get isPast => this == RDHubMonthScope.past;
  bool get isCurrent => this == RDHubMonthScope.current;
  bool get isFuture => this == RDHubMonthScope.future;
}

/// Color emphasis for the primary figure shown on a Monthly Hub card.
enum RDHeadlineMoneyTone { overdue, neutral, settled, muted }

/// Resolved primary figure and base comparison amount for a Monthly Hub card.
typedef RDHeadlineMoney = ({
  double amount,
  double baseAmount,
  RDHeadlineMoneyTone tone,
});

/// Optional contextual caption below a Monthly Hub row's action footer.
sealed class RDHubRowCaption {
  const RDHubRowCaption();
}

final class RDHubPendingChargesCaption extends RDHubRowCaption {
  const RDHubPendingChargesCaption({
    required this.feeDue,
    required this.priorOverdueCount,
    this.readyForPoCount = 0,
    this.partialCashInHand = 0.0,
    this.hasReceivable = false,
  });

  final double feeDue;
  final int priorOverdueCount;
  final int readyForPoCount;
  final double partialCashInHand;
  final bool hasReceivable;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RDHubPendingChargesCaption &&
          feeDue == other.feeDue &&
          priorOverdueCount == other.priorOverdueCount &&
          readyForPoCount == other.readyForPoCount &&
          partialCashInHand == other.partialCashInHand &&
          hasReceivable == other.hasReceivable;

  @override
  int get hashCode => Object.hash(
    feeDue,
    priorOverdueCount,
    readyForPoCount,
    partialCashInHand,
    hasReceivable,
  );
}

final class RDHubPartialCaption extends RDHubRowCaption {
  const RDHubPartialCaption({required this.paid, required this.due});
  final double paid;
  final double due;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RDHubPartialCaption && paid == other.paid && due == other.due;

  @override
  int get hashCode => Object.hash(paid, due);
}

final class RDHubFromPocketCaption extends RDHubRowCaption {
  const RDHubFromPocketCaption();

  @override
  bool operator ==(Object other) => other is RDHubFromPocketCaption;

  @override
  int get hashCode => (RDHubFromPocketCaption).hashCode;
}

final class RDHubReadyForPoCaption extends RDHubRowCaption {
  const RDHubReadyForPoCaption({required this.count});
  final int count;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RDHubReadyForPoCaption && count == other.count;

  @override
  int get hashCode => count.hashCode;
}

/// One row of the Monthly Hub: an account's installment for the selected month plus the
/// account-level counters the agent needs to act on it. Built from `RDLedgerSummary`.
@freezed
sealed class RDMonthlyOperationItem with _$RDMonthlyOperationItem {
  const RDMonthlyOperationItem._();

  const factory RDMonthlyOperationItem({
    required RecurringDeposit deposit,
    required RDInstallment installment,
    required RDLedgerSummary summary,

    /// Months before this one the customer still owes on (arrears carried into this month).
    @Default(<RDInstallment>[]) List<RDInstallment> priorOpen,
    @Default(true) bool hasSummary,
  }) = _RDMonthlyOperationItem;

  int get installmentNumber => installment.installmentNo;

  /// Month-year label for the Hub row subtitle: `"Dec 2026 (#14)"` normally, or the full
  /// unpaid range `"Sep–Dec 2026 (#11–14)"` when prior arrears are carried into this row.
  String get periodLabel {
    if (!hasPriorArrears || !isCustomerPending) {
      return installment.monthYearLabel;
    }
    final earliest = priorOpen.first;
    return t.recurringDeposits.ledger.format.rangeWithNos(
      range: earliest.installmentDate.toShortMonthYearRangeTo(
        installment.installmentDate,
      ),
      from: earliest.installmentNo.toString(),
      to: installment.installmentNo.toString(),
    );
  }

  RDInstallmentDisplayStatus displayStatus(DateTime now) =>
      installment.displayStatusAt(now);

  bool get isSettled => installment.isFullySettled;
  bool get isReadyForPo => installment.isReadyForPo;
  bool get isPaidFromPocket => installment.isPaidFromPocket;
  bool get isCustomerPending =>
      !installment.isCustomerSettled && !installment.isOpeningBaseline;
  bool isOverdue(DateTime now) => installment.isOverdueAt(now);

  int get priorOverdueCount => priorOpen.length;
  double get priorOverdueAmount =>
      priorOpen.fold(0.0, (s, p) => s + p.outstandingAmount);
  bool get hasPriorArrears => priorOpen.isNotEmpty;

  /// What the customer must pay to bring the account up to date through this month.
  double get totalOutstanding =>
      priorOverdueAmount +
      installment.outstandingAmount +
      summary.openingReceivableLeft;

  /// Fee component of [totalOutstanding] (informational).
  double get totalFeeDue =>
      priorOpen.fold(0.0, (s, p) => s + p.customerFeeDue) +
      installment.customerFeeDue;

  bool hasOverdueDebt(DateTime now) =>
      hasPriorArrears || (installment.isOverdueAt(now) && isCustomerPending);

  bool isUpcoming(DateTime now) {
    final m = DateTime(now.year, now.month);
    final t = DateTime(
      installment.installmentDate.year,
      installment.installmentDate.month,
    );
    return t.isAfter(m);
  }

  /// Whether this account falls into the 1st-to-15th India Post statutory deadline window.
  bool get isFirstHalfDue =>
      installment.dueDate.day <= RDLedgerRules.standard.dueDayCutoff;

  /// Number of contiguous months that can be deposited on the next PO visit.
  int get readyForPoCount => summary.readyForPoCount;

  /// Total cash in hand awaiting deposit for this account, falling back to this month's due.
  double get readyForPoAmount => Money.toPaise(summary.cashInHand) > 0
      ? summary.cashInHand
      : installment.dueAmount;

  /// Total agent receivable for this account, falling back to this month's due.
  double get receivableAmount => Money.toPaise(summary.receivable) > 0
      ? summary.receivable
      : installment.dueAmount;

  /// Can deposit something at the PO: ready months, or pay this month from pocket.
  bool get canDepositToPo =>
      !installment.isOpeningBaseline && !installment.isPoDeposited;

  /// Can undo the latest PO event only if this month is the most recently deposited one.
  bool get isLatestDeposited =>
      installment.isPoDeposited &&
      !installment.isOpeningBaseline &&
      installment.installmentNo == summary.depositedThroughNo;

  /// Prefilled payment amount when logging a customer payment from the Monthly Hub.
  double get initialPaymentAmount => totalOutstanding;

  /// Total unpaid overdue months counting carried priors plus this month if overdue.
  int arrearsMonthsAt(DateTime now) =>
      priorOverdueCount + (isOverdue(now) && isCustomerPending ? 1 : 0);

  /// Earliest due date among unresolved overdue obligations for [now], if any.
  DateTime? oldestOverdueDueDateAt(DateTime now) => hasPriorArrears
      ? priorOpen.first.dueDate
      : (isOverdue(now) && isCustomerPending ? installment.dueDate : null);

  /// Number of contiguous installments needed at PO to include this month.
  int get fromPocketInstallmentCount =>
      summary.depositedThroughNo < installment.installmentNo
      ? installment.installmentNo - summary.depositedThroughNo
      : 1;

  bool get hasReadyForPo => isReadyForPo || readyForPoCount > 0;

  /// Whether this account holds any undeposited customer money (including partial
  /// payments that have not yet finished settling a full installment for PO).
  bool get hasCashInHand =>
      Money.toPaise(summary.cashInHand) > 0 || isReadyForPo;

  /// Undeposited customer money collected on this specific month's installment.
  double get monthCashInHand =>
      !installment.isPoDeposited && !installment.isOpeningBaseline
      ? installment.customerPaidAmount
      : 0.0;

  /// Whether this specific month's installment holds undeposited customer money.
  bool get hasMonthCashInHand => Money.toPaise(monthCashInHand) > 0;

  bool get hasReceivable =>
      isPaidFromPocket || Money.toPaise(summary.receivable) > 0;

  /// Whether this row belongs in the "In hand" KPI / filter for [scope].
  /// Current month reflects live account cash in hand (including partials); past and
  /// future months stay strictly scoped to that month's installment.
  bool matchesInHand(RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.current => hasCashInHand,
    RDHubMonthScope.past || RDHubMonthScope.future => hasMonthCashInHand,
  };

  /// Amount contributed to the "In hand" KPI for [scope].
  double inHandAmountFor(RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.current => readyForPoAmount,
    RDHubMonthScope.past || RDHubMonthScope.future => monthCashInHand,
  };

  /// Whether this row belongs in the "Receivable" KPI / filter for [scope].
  bool matchesReceivable(RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.current => hasReceivable,
    RDHubMonthScope.past || RDHubMonthScope.future => isPaidFromPocket,
  };

  /// Amount contributed to the "Receivable" KPI for [scope].
  double receivableAmountFor(RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.current => receivableAmount,
    RDHubMonthScope.past ||
    RDHubMonthScope.future => installment.outstandingAmount,
  };

  /// Amount contributed to the "To collect" KPI for [scope].
  double toCollectAmountFor(RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.current => totalOutstanding,
    RDHubMonthScope.past ||
    RDHubMonthScope.future => installment.outstandingAmount,
  };

  /// Whether this row counts toward the overdue badge / total for [scope].
  bool matchesOverdue(DateTime now, RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.future => false,
    RDHubMonthScope.current => hasOverdueDebt(now),
    RDHubMonthScope.past => installment.isOverdueAt(now) && isCustomerPending,
  };

  /// Amount contributed to the overdue total for [scope].
  double overdueAmountFor(RDHubMonthScope scope) => switch (scope) {
    RDHubMonthScope.current => totalOutstanding,
    RDHubMonthScope.past ||
    RDHubMonthScope.future => installment.outstandingAmount,
  };

  bool get canDepositFromPocket => canDepositToPo && isCustomerPending;

  /// Primary headline figure, base installment comparison, and semantic tone for a row.
  RDHeadlineMoney headlineMoneyAt(
    DateTime now, {
    RDHubMonthScope scope = RDHubMonthScope.current,
  }) {
    final baseAmount = deposit.installmentAmount;
    final pendingAmount = toCollectAmountFor(scope);
    if (isCustomerPending && Money.toPaise(pendingAmount) > 0) {
      return (
        amount: pendingAmount,
        baseAmount: baseAmount,
        tone: matchesOverdue(now, scope)
            ? RDHeadlineMoneyTone.overdue
            : RDHeadlineMoneyTone.neutral,
      );
    }
    if (!isCustomerPending && matchesInHand(scope)) {
      return (
        amount: inHandAmountFor(scope),
        baseAmount: baseAmount,
        tone: RDHeadlineMoneyTone.neutral,
      );
    }
    final paid = installment.customerPaidAmount > 0
        ? installment.customerPaidAmount
        : baseAmount;
    final isSettled = displayStatus(now) == RDInstallmentDisplayStatus.settled;
    return (
      amount: paid,
      baseAmount: baseAmount,
      tone: isSettled ? RDHeadlineMoneyTone.settled : RDHeadlineMoneyTone.muted,
    );
  }

  /// Unified flipbook track (`Baseline` or `Customer | PO`) derived cleanly in domain.
  RDHubStepTrack stepTrackAt(DateTime now) {
    final status = displayStatus(now);
    if (status == RDInstallmentDisplayStatus.baseline) {
      return const RDHubBaselineTrack();
    }

    final inArrears = hasPriorArrears && status.isCustomerPending;
    final overdueMonths = arrearsMonthsAt(now);

    final customer = inArrears
        ? RDCustomerOverdue(months: overdueMonths < 1 ? 1 : overdueMonths)
        : switch (status) {
            RDInstallmentDisplayStatus.baseline => throw StateError(
              'Baseline handled above',
            ),
            RDInstallmentDisplayStatus.overdue => RDCustomerOverdue(
              months: overdueMonths < 1 ? 1 : overdueMonths,
            ),
            RDInstallmentDisplayStatus.dueToday => const RDCustomerDueToday(),
            RDInstallmentDisplayStatus.upcoming => const RDCustomerUpcoming(),
            RDInstallmentDisplayStatus.stopped => const RDCustomerStopped(),
            RDInstallmentDisplayStatus.partiallyPaid =>
              const RDCustomerPartial(),
            RDInstallmentDisplayStatus.paidFromPocket =>
              const RDCustomerReceivable(),
            RDInstallmentDisplayStatus.collectedPendingPo ||
            RDInstallmentDisplayStatus.settled => const RDCustomerPaid(),
          };

    final po = switch (status) {
      RDInstallmentDisplayStatus.settled ||
      RDInstallmentDisplayStatus.paidFromPocket => RDPoStep.deposited,
      _ => RDPoStep.pending,
    };

    return RDHubTwoStepTrack(customer: customer, po: po);
  }

  /// Contextual caption descriptor below the card's footer actions, or `null` when calm.
  RDHubRowCaption? captionAt(DateTime now) {
    if (isCustomerPending) {
      if (totalFeeDue > 0 || hasPriorArrears) {
        final partialCash =
            readyForPoCount == 0 && Money.toPaise(summary.cashInHand) > 0
            ? summary.cashInHand
            : 0.0;
        return RDHubPendingChargesCaption(
          feeDue: totalFeeDue,
          priorOverdueCount: priorOverdueCount,
          readyForPoCount: readyForPoCount,
          partialCashInHand: partialCash,
          hasReceivable: hasReceivable,
        );
      }
      final status = displayStatus(now);
      if (status == RDInstallmentDisplayStatus.partiallyPaid) {
        return RDHubPartialCaption(
          paid: installment.customerPaidAmount,
          due: installment.dueAmount,
        );
      }
      if (status == RDInstallmentDisplayStatus.paidFromPocket) {
        return const RDHubFromPocketCaption();
      }
      if (readyForPoCount > 0) {
        return RDHubReadyForPoCaption(count: readyForPoCount);
      }
      return null;
    }
    if (readyForPoCount > 0) {
      return RDHubReadyForPoCaption(count: readyForPoCount);
    }
    return null;
  }
}
