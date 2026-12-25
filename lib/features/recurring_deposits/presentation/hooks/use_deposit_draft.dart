import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_facts.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projection.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:uuid/uuid.dart';

/// Everything the "Deposit next N at the Post Office" sheet needs. The sheet is a pure
/// layout over this object; every number comes from the projector.
class DepositDraftState {
  const DepositDraftState({
    required this.rdId,
    required this.facts,
    required this.projection,
    required this.count,
    required this.depositedOn,
    required this.feeOverride,
    required this.paymentMode,
    required this.statutoryFee,
    required this.depositedThroughNo,
    required this.readyCount,
    required this.remaining,
    required this.quote,
    required this.fromPocket,
    required this.firstDate,
    required this.lastDate,
    required this.isSubmitting,
    this.isDirty = false,
    required this.setCount,
    required this.setFeeOverride,
    required this.setPaymentMode,
    required this.submit,
    required this.undo,
  });

  final String rdId;
  final AsyncValue<RDLedgerFacts> facts;
  final AsyncValue<RDLedgerProjection> projection;

  /// Effective installment count (already clamped to `1..remaining`).
  final int count;
  final ValueNotifier<DateTime> depositedOn;

  /// Optional explicit counter fee override (`null` uses statutory formula quote).
  final double? feeOverride;

  /// How the agent is paying the Post Office counter (defaults to `RDPaymentMode.cash`).
  final RDPaymentMode paymentMode;

  /// Statutory formula fee before any counter override.
  final double statutoryFee;

  /// Last month already at the Post Office (baseline + all events).
  final int depositedThroughNo;

  /// Months collected in full and waiting for the PO.
  final int readyCount;

  /// Months not yet deposited on this account.
  final int remaining;

  /// What the counter will charge for [count] months on [depositedOn].
  final ({double amount, double fee})? quote;

  /// Portion of [quote] the customer has not paid yet — deposited from the agent's pocket.
  final double fromPocket;

  final DateTime firstDate;
  final DateTime lastDate;
  final bool isSubmitting;
  final bool isDirty;

  final void Function(int value) setCount;
  final void Function(double? value) setFeeOverride;
  final void Function(RDPaymentMode value) setPaymentMode;

  /// Records the deposit and returns it as stored. Calling it again re-sends the same
  /// deposit; it never records a second one.
  final Future<Result<RDPoDeposit, String>> Function() submit;
  final Future<Result<void, String>> Function() undo;

  bool get isLoaded => facts.hasValue && projection.hasValue;
  bool get isAllDeposited => isLoaded && remaining == 0;
  bool get canSubmit =>
      isLoaded && !isSubmitting && count >= 1 && count <= remaining;
  bool get canDecrement => count > 1;
  bool get canIncrement => count < remaining;
  bool get isDepositingFromPocket => fromPocket > 0;

  int get fromNo => depositedThroughNo + 1;
  int get toNo => depositedThroughNo + count;
}

/// Owns the count / date / counter-fee / payment-mode state of the deposit sheet and derives the live quote.
DepositDraftState useDepositDraft(
  WidgetRef ref, {
  required String rdId,
  int? initialCount,
}) {
  final today = ref.watch(clockProvider)().toDateOnly();
  final facts = ref.watch(rdLedgerFactsProvider(rdId));
  final projection = ref.watch(rdLedgerProjectionProvider(rdId));
  final projector = ref.watch(rdLedgerProjectorProvider);
  final isSubmitting = ref.watch(rDLedgerControllerProvider).isLoading;

  final countInput = useState<int?>(initialCount);
  final depositedOn = useState<DateTime>(today);
  final feeOverrideState = useState<double?>(null);
  final paymentModeState = useState<RDPaymentMode>(RDPaymentMode.cash);

  final factsValue = facts.value;
  final projectionValue = projection.value;

  final depositedThroughNo = projectionValue?.summary.depositedThroughNo ?? 0;
  final readyCount = projectionValue?.poReadiness.readyCount ?? 0;
  final totalMonths = factsValue?.deposit.totalMonths ?? 0;
  final remaining = (totalMonths - depositedThroughNo).clamp(0, totalMonths);

  final requested = countInput.value ?? (readyCount > 0 ? readyCount : 1);
  final count = remaining == 0 ? 0 : requested.clamp(1, remaining);

  final baseQuote = useMemoized<({double amount, double fee})?>(() {
    if (factsValue == null || count == 0) return null;
    return projector.quoteNextDeposit(
      factsValue,
      count: count,
      depositedOn: depositedOn.value,
    );
  }, [factsValue, projector, count, depositedOn.value]);

  final quote = useMemoized<({double amount, double fee})?>(
    () {
      if (factsValue == null || baseQuote == null || count == 0) return null;
      final override = feeOverrideState.value;
      if (override == null) return baseQuote;
      return projector.quoteNextDeposit(
        factsValue,
        count: count,
        depositedOn: depositedOn.value,
        feeOverride: override,
      );
    },
    [
      factsValue,
      projector,
      baseQuote,
      count,
      depositedOn.value,
      feeOverrideState.value,
    ],
  );

  final fromPocket = useMemoized<double>(() {
    if (projectionValue == null || quote == null || count == 0) return 0.0;
    var customerPaidPaise = 0;
    for (
      var no = depositedThroughNo + 1;
      no <= depositedThroughNo + count;
      no++
    ) {
      customerPaidPaise += Money.toPaise(
        projectionValue.byNo(no)?.customerPaidAmount ?? 0.0,
      );
    }
    final pocketPaise = math.max(
      0,
      Money.toPaise(quote.amount) - customerPaidPaise,
    );
    return Money.toRupees(pocketPaise);
  }, [projectionValue, depositedThroughNo, count, quote]);

  // Date range: never before the last PO visit (sequential ledger), never after today.
  final startDate = factsValue?.deposit.startDate.toDateOnly();
  final lastVisit = factsValue?.latestPoDeposit?.depositedOn.toDateOnly();
  var firstDate = lastVisit ?? startDate ?? today;
  if (firstDate.isAfter(today)) firstDate = today;

  void setCount(int value) => countInput.value = value;
  void setFeeOverride(double? value) => feeOverrideState.value = value;
  void setPaymentMode(RDPaymentMode value) => paymentModeState.value = value;

  final ledger = ref.read(rDLedgerControllerProvider.notifier);

  // One id for the one deposit this sheet records. A retry after a failed or lost response
  // sends the same id, so it can never deposit a second set of months. The sheet closes on
  // success, so the id is never reused for another deposit.
  final eventId = useMemoized(() => const Uuid().v7());

  Future<Result<RDPoDeposit, String>> submit() => ledger.depositNextToPo(
    rdId: rdId,
    count: count,
    depositedOn: depositedOn.value,
    feeOverride: feeOverrideState.value,
    eventId: eventId,
    paymentMode: paymentModeState.value,
  );

  Future<Result<void, String>> undo() => ledger.undoLatestPoDeposit(rdId);

  final defaultRequested = initialCount ?? (readyCount > 0 ? readyCount : 1);
  final defaultCount = remaining == 0
      ? 0
      : defaultRequested.clamp(1, remaining);
  final isDirty =
      factsValue != null &&
      projectionValue != null &&
      (feeOverrideState.value != null ||
          depositedOn.value != today ||
          paymentModeState.value != RDPaymentMode.cash ||
          count != defaultCount);

  return DepositDraftState(
    rdId: rdId,
    facts: facts,
    projection: projection,
    count: count,
    depositedOn: depositedOn,
    feeOverride: feeOverrideState.value,
    paymentMode: paymentModeState.value,
    statutoryFee: baseQuote?.fee ?? 0.0,
    depositedThroughNo: depositedThroughNo,
    readyCount: readyCount,
    remaining: remaining,
    quote: quote,
    fromPocket: fromPocket,
    firstDate: firstDate,
    lastDate: today,
    isSubmitting: isSubmitting,
    isDirty: isDirty,
    setCount: setCount,
    setFeeOverride: setFeeOverride,
    setPaymentMode: setPaymentMode,
    submit: submit,
    undo: undo,
  );
}
