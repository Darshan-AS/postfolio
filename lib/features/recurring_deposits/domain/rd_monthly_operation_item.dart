import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_rules.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_step_track.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';

export 'package:postfolio/features/recurring_deposits/domain/rd_step_track.dart';

part 'rd_monthly_operation_item.freezed.dart';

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

    /// Trimmed customer phone number when available on the customer record.
    String? customerPhone,
  }) = _RDMonthlyOperationItem;

  bool get hasCustomerPhone => customerPhone.isUsable;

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
  /// payments and advances).
  bool get hasCashInHand =>
      Money.toPaise(summary.cashInHand) > 0 || isReadyForPo;

  bool get hasReceivable =>
      isPaidFromPocket || Money.toPaise(summary.receivable) > 0;

  /// Prior unpaid months that have NOT been deposited at the PO (excludes from-pocket
  /// months already counted in [receivableAmount] so Overdue and Receivable never overlap).
  Iterable<RDInstallment> get priorUndepositedOpen =>
      priorOpen.where((p) => !p.isPoDeposited);

  int get priorUndepositedCount => priorUndepositedOpen.length;

  double get priorUndepositedAmount => Money.round(
    priorUndepositedOpen.fold(0.0, (s, p) => s + p.outstandingAmount),
  );

  /// Whether this row represents an active collecting RD scheduled for [now]'s calendar month.
  bool isCurrentMonthScheduled(DateTime now) =>
      deposit.isCollectingMonthly &&
      installment.installmentDate.year == now.year &&
      installment.installmentDate.month == now.month;

  /// Whether this account belongs on the live operational desk (excludes settled past-maturity
  /// or zero-float discontinued accounts that are only present for a historical PO month).
  bool isInLiveDesk(DateTime now) =>
      isCurrentMonthScheduled(now) ||
      summary.hasAgentFloat ||
      (deposit.isCollectingMonthly &&
          summary.hasUnresolvedObligations(deposit));

  /// Builds a live operational row for [deposit] anchored to [now]'s calendar month, or returns
  /// `null` when [deposit] is closed or has no current/float/unresolved obligation (unless
  /// [includePoMonth] is supplied and [deposit] had a PO deposit in that month).
  static RDMonthlyOperationItem? buildLive({
    required RecurringDeposit deposit,
    required RDLedgerSummary summary,
    required DateTime now,
    bool hasSummary = false,
    DateTime? includePoMonth,
    String? customerPhone,
  }) {
    if (deposit.isClosed || deposit.totalMonths < 1) return null;
    final currentMonth = DateTime(now.year, now.month);
    final rawNo = RDScheduleFactory.installmentNoFor(
      deposit.startDate,
      currentMonth,
    );
    final hasPoInMonth =
        includePoMonth != null &&
        summary.poDepositsInMonth(deposit, includePoMonth).installmentCount > 0;

    if (rawNo < 1 && !summary.hasAgentFloat && !hasPoInMonth) return null;

    final int no;
    if (!deposit.isCollectingMonthly) {
      if (!summary.hasAgentFloat && !hasPoInMonth) return null;
      final anchor = summary.readyForPoCount > 0
          ? summary.paidThroughNo
          : (summary.depositedThroughNo > deposit.initialPaidInstallments
                ? summary.depositedThroughNo
                : deposit.initialPaidInstallments + 1);
      no = anchor.clamp(1, deposit.totalMonths);
    } else if (rawNo > deposit.totalMonths) {
      if (!summary.hasUnresolvedObligations(deposit) && !hasPoInMonth) {
        return null;
      }
      no = deposit.totalMonths;
    } else if (rawNo < 1) {
      no = 1;
    } else {
      no = rawNo;
    }

    return RDMonthlyOperationItem(
      deposit: deposit,
      installment: summary.installmentFor(deposit, no, now),
      summary: summary,
      priorOpen: summary.priorOpenInstallments(deposit, no, now),
      hasSummary: hasSummary,
      customerPhone: customerPhone.usableOrNull,
    );
  }

  /// Live `In hand` (`✓ | ○`): any undeposited customer money, optionally narrowed to [mode].
  bool matchesLiveInHand({RDPaymentMode? mode}) {
    if (!hasCashInHand) return false;
    if (mode == null) return true;
    return summary.hasInHandMode(mode);
  }

  /// Live `Receivable` (`○ | ✓`): unrecovered from-pocket PO deposits + opening receivable.
  bool get matchesLiveReceivable => hasReceivable;

  /// Live `Overdue` (`○ | ○` late): at least one past-due unpaid undeposited installment as of [now]
  /// (includes missed 1–15th accounts starting on the 16th and matured unpaid accounts; excludes
  /// discontinued and `withoutDeposits`-extended accounts which stopped monthly collection).
  bool matchesLiveOverdue(DateTime now) {
    if (!deposit.isCollectingMonthly) return false;
    return priorUndepositedCount > 0 ||
        (installment.isOverdueAt(now) &&
            isCustomerPending &&
            !installment.isPoDeposited);
  }

  /// Past-due undeposited installment count on this account as of [now].
  int liveOverdueMonthsAt(DateTime now) {
    if (!matchesLiveOverdue(now)) return 0;
    return priorUndepositedCount +
        (installment.isOverdueAt(now) &&
                isCustomerPending &&
                !installment.isPoDeposited
            ? 1
            : 0);
  }

  /// Full undeposited unpaid balance through the current month for an overdue account
  /// (grouped by account so `Overdue` and `Due` have zero account or rupee overlap).
  double liveOverdueAmountAt(DateTime now) {
    if (!matchesLiveOverdue(now)) return 0.0;
    final currentUnpaid =
        isCustomerPending &&
            !installment.isPoDeposited &&
            !installment.isStopped
        ? installment.outstandingAmount
        : 0.0;
    return Money.round(priorUndepositedAmount + currentUnpaid);
  }

  /// Live `Due` (`○ | ○` on-time): clean active account needing the current month with no overdue.
  bool matchesLiveDue(DateTime now) =>
      !matchesLiveOverdue(now) &&
      isCurrentMonthScheduled(now) &&
      isCustomerPending &&
      !installment.isPoDeposited &&
      !installment.isStopped &&
      Money.toPaise(installment.outstandingAmount) > 0;

  double liveDueAmountAt(DateTime now) =>
      matchesLiveDue(now) ? installment.outstandingAmount : 0.0;

  /// Live `Settled` (`✓ | ✓` up to date): current month paid & deposited, with zero overdue,
  /// zero due, and zero receivable.
  bool matchesLiveSettled(DateTime now) =>
      isCurrentMonthScheduled(now) &&
      isSettled &&
      !matchesLiveOverdue(now) &&
      !matchesLiveDue(now) &&
      !matchesLiveReceivable;

  /// Actual Post Office counter deposits (`installment + PO fee`) recorded during [month].
  ({double amount, int installmentCount}) poDepositsInMonth(DateTime month) =>
      summary.poDepositsInMonth(deposit, month);

  bool matchesPoDepositedInMonth(DateTime month) =>
      poDepositsInMonth(month).installmentCount > 0;

  bool get canDepositFromPocket => canDepositToPo && isCustomerPending;

  /// Primary headline figure, base installment comparison, and semantic tone for a row.
  RDHeadlineMoney headlineMoneyAt(DateTime now) {
    final baseAmount = deposit.installmentAmount;
    if (isCustomerPending && Money.toPaise(totalOutstanding) > 0) {
      return (
        amount: totalOutstanding,
        baseAmount: baseAmount,
        tone: matchesLiveOverdue(now)
            ? RDHeadlineMoneyTone.overdue
            : RDHeadlineMoneyTone.neutral,
      );
    }
    if (!isCustomerPending && hasCashInHand) {
      return (
        amount: readyForPoAmount,
        baseAmount: baseAmount,
        tone: RDHeadlineMoneyTone.neutral,
      );
    }
    final paid = installment.customerPaidAmount > 0
        ? installment.customerPaidAmount
        : baseAmount;
    final settled = displayStatus(now) == RDInstallmentDisplayStatus.settled;
    return (
      amount: paid,
      baseAmount: baseAmount,
      tone: settled ? RDHeadlineMoneyTone.settled : RDHeadlineMoneyTone.muted,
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
