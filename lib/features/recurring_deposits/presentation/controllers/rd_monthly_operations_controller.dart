import 'dart:async';
import 'dart:collection';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_rules.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rd_monthly_operations_controller.freezed.dart';
part 'rd_monthly_operations_controller.g.dart';

enum RDViewMode {
  accounts,
  monthlyHub;

  String get queryValue => switch (this) {
    RDViewMode.accounts => 'accounts',
    RDViewMode.monthlyHub => 'hub',
  };
}

enum RDMonthlyFilter {
  all,
  inHand,
  due,
  overdue,
  receivable,
  settled,
  paidToPo,
}

enum RDDueWindowFilter { all, firstHalf, secondHalf }

enum RDHubSortField { serialNo, overdueFirst, customerName }

// =============================================================================================
// State — three small notifiers so a keystroke in search never rebuilds the Hub's rows.
// =============================================================================================

@riverpod
class RDViewModeController extends _$RDViewModeController {
  @override
  RDViewMode build() => RDViewMode.accounts;

  void setMode(RDViewMode mode) => state = mode;
}

/// Which calendar month the inline `Paid to PO` counter is inspecting (always the 1st of the month).
@Riverpod(keepAlive: true)
class RDHubMonth extends _$RDHubMonth {
  @override
  DateTime build() {
    ref.watch(activeSessionKeyProvider);
    return ref.watch(clockProvider)().toMonthStart();
  }

  void setMonth(DateTime month) {
    state = month.toMonthStart();
  }

  void previousMonth() => setMonth(DateTime(state.year, state.month - 1));
  void nextMonth() => setMonth(DateTime(state.year, state.month + 1));
  void resetToCurrentMonth() => setMonth(ref.read(clockProvider)());
}

@freezed
sealed class RDHubFiltersState with _$RDHubFiltersState {
  const factory RDHubFiltersState({
    @Default(RDMonthlyFilter.all) RDMonthlyFilter status,
    RDPaymentMode? inHandMode,
    @Default(RDDueWindowFilter.all) RDDueWindowFilter dueWindow,
    @Default(RDHubSortField.serialNo) RDHubSortField sortField,
    @Default(SortDirection.asc) SortDirection sortDirection,
    @Default('') String searchQuery,
  }) = _RDHubFiltersState;

  const RDHubFiltersState._();

  bool get hasActiveFilters =>
      status != RDMonthlyFilter.all ||
      inHandMode != null ||
      dueWindow != RDDueWindowFilter.all ||
      searchQuery.isNotEmpty;
}

@Riverpod(keepAlive: true)
class RDHubFilters extends _$RDHubFilters {
  @override
  RDHubFiltersState build() {
    ref.watch(activeSessionKeyProvider);
    return const RDHubFiltersState();
  }

  void setStatus(RDMonthlyFilter filter) => state = state.copyWith(
    status: filter,
    inHandMode: filter == RDMonthlyFilter.inHand ? state.inHandMode : null,
  );

  void setInHandMode(RDPaymentMode? mode) =>
      state = state.copyWith(inHandMode: mode);

  /// Tapping the active window again clears it.
  void toggleDueWindow(RDDueWindowFilter filter) => state = state.copyWith(
    dueWindow: state.dueWindow == filter ? RDDueWindowFilter.all : filter,
  );

  void setSort(RDHubSortField field, SortDirection direction) =>
      state = state.copyWith(sortField: field, sortDirection: direction);

  void resetSort() => state = state.copyWith(
    sortField: RDHubSortField.serialNo,
    sortDirection: SortDirection.asc,
  );

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void clear() => state = RDHubFiltersState(
    sortField: state.sortField,
    sortDirection: state.sortDirection,
  );

  /// Atomically applies a filter/sort preset (clearing search, bucket, and due window) for Dashboard jumps.
  void applyPreset({
    RDMonthlyFilter status = RDMonthlyFilter.all,
    RDHubSortField sortField = RDHubSortField.serialNo,
    SortDirection sortDirection = SortDirection.asc,
  }) => state = RDHubFiltersState(
    status: status,
    sortField: sortField,
    sortDirection: sortDirection,
  );
}

// =============================================================================================
// Derived data
// =============================================================================================

/// Live operation rows for the Hub (anchored to today's calendar month), built from per-RD
/// summaries (one row per RD) — no schedule hydration, no fact streams, no network.
///
/// Also includes non-closed accounts that had a PO deposit in [rDHubMonthProvider] so the
/// `Paid to PO` filter keeps exact 1-to-1 parity across past/current months without polluting
/// the live desk.
@riverpod
Future<UnmodifiableListView<RDMonthlyOperationItem>> monthlyOperationItems(
  Ref ref,
) async {
  final now = ref.watch(currentDateProvider);
  final depositsFuture = ref.watch(recurringDepositsControllerProvider.future);
  final summariesFuture = ref.watch(rdLedgerSummariesProvider.future);
  // Overlay live customer names whenever CustomersController has loaded (so renaming a customer
  // propagates immediately), and only block-await CustomersController when a deposit lacks a name.
  final liveCustomers = ref.watch(customersControllerProvider).value;

  final deposits = await depositsFuture;
  final summaries = await summariesFuture;
  if (!ref.mounted) return UnmodifiableListView(const []);

  final Map<String, String> customerNames;
  if (liveCustomers != null) {
    customerNames = {for (final c in liveCustomers) c.id: c.name};
  } else if (deposits.any((d) => d.customerName == null)) {
    final customers = await ref.watch(customersControllerProvider.future);
    if (!ref.mounted) return UnmodifiableListView(const []);
    customerNames = {for (final c in customers) c.id: c.name};
  } else {
    customerNames = const {};
  }

  final items = <RDMonthlyOperationItem>[];
  for (var deposit in deposits) {
    final liveName = customerNames[deposit.customerId];
    if (liveName != null && liveName != deposit.customerName) {
      deposit = deposit.copyWith(customerName: liveName);
    }
    final summary =
        summaries[deposit.id] ?? RDLedgerSummary.pristine(deposit, now);
    final item = RDMonthlyOperationItem.buildLive(
      deposit: deposit,
      summary: summary,
      now: now,
      hasSummary:
          summaries.containsKey(deposit.id) &&
          !(summaries[deposit.id]?.isStale ?? false),
    );
    if (item != null) items.add(item);
  }
  return UnmodifiableListView(items);
}

/// RDs visible in the hub that have no cached summary yet (first run after migration).
@riverpod
Future<List<String>> rdIdsMissingSummary(Ref ref) async {
  final items = await ref.watch(monthlyOperationItemsProvider.future);
  return [
    for (final i in items)
      if (!i.hasSummary) i.deposit.id,
  ];
}

typedef RDInHandModeTotal = ({double amount, int count});

@freezed
sealed class RDMonthlyKpiSummary with _$RDMonthlyKpiSummary {
  const factory RDMonthlyKpiSummary({
    // Live In hand (✓ | ○) + per-RDPaymentMode breakdown
    @Default(0.0) double inHandAmount,
    @Default(0) int inHandCount,
    @Default(<RDPaymentMode, RDInHandModeTotal>{})
    Map<RDPaymentMode, RDInHandModeTotal> inHandByMode,

    // Live Due (○ | ○ on-time)
    @Default(0.0) double dueAmount,
    @Default(0) int dueCount,

    // Live Overdue (○ | ○ late, grouped by account through current month)
    @Default(0.0) double overdueAmount,
    @Default(0) int overdueCount,
    @Default(0) int overdueMonths,

    // Live Receivable (○ | ✓ from pocket + opening receivable)
    @Default(0.0) double receivableAmount,
    @Default(0) int receivableCount,

    // Live Settled (✓ | ✓ up to date)
    @Default(0) int settledCount,
    @Default(0) int totalCollectingCount,

    // Toolbar window counts & total live desk count
    @Default(0) int firstHalfCount,
    @Default(0) int secondHalfCount,
    @Default(0) int totalCount,
  }) = _RDMonthlyKpiSummary;

  const RDMonthlyKpiSummary._();

  double inHandAmountFor(RDPaymentMode mode) => inHandByMode[mode]?.amount ?? 0;
  int inHandCountFor(RDPaymentMode mode) => inHandByMode[mode]?.count ?? 0;
}

/// Purely live KPI aggregation for the Monthly Hub (100% invariant to `rDHubMonthProvider`).
@riverpod
RDMonthlyKpiSummary monthlyOperationsKpi(Ref ref) {
  final items =
      ref.watch(monthlyOperationItemsProvider).value ??
      const <RDMonthlyOperationItem>[];
  final now = ref.watch(currentDateProvider);

  var inHandAmount = 0.0;
  var inHandCount = 0;
  final modeAmounts = <RDPaymentMode, double>{
    for (final mode in RDPaymentMode.values) mode: 0.0,
  };
  final modeCounts = <RDPaymentMode, int>{
    for (final mode in RDPaymentMode.values) mode: 0,
  };
  var dueAmount = 0.0;
  var dueCount = 0;
  var overdueAmount = 0.0;
  var overdueCount = 0;
  var overdueMonths = 0;
  var receivableAmount = 0.0;
  var receivableCount = 0;
  var settledCount = 0;
  var totalCollectingCount = 0;
  var firstHalfCount = 0;
  var secondHalfCount = 0;
  var totalCount = 0;

  for (final item in items) {
    if (!item.isInLiveDesk(now)) continue;
    totalCount++;

    if (item.isFirstHalfDue) {
      firstHalfCount++;
    } else {
      secondHalfCount++;
    }

    if (item.isCurrentMonthScheduled(now)) {
      totalCollectingCount++;
    }

    if (item.matchesLiveInHand()) {
      inHandAmount += item.readyForPoAmount;
      inHandCount++;
      for (final mode in RDPaymentMode.values) {
        final modeAmount = item.summary.cashInHandFor(mode);
        if (Money.toPaise(modeAmount) > 0) {
          modeAmounts[mode] = modeAmounts[mode]! + modeAmount;
          modeCounts[mode] = modeCounts[mode]! + 1;
        }
      }
    }

    if (item.matchesLiveOverdue(now)) {
      overdueAmount += item.liveOverdueAmountAt(now);
      overdueCount++;
      overdueMonths += item.liveOverdueMonthsAt(now);
    } else if (item.matchesLiveDue(now)) {
      dueAmount += item.liveDueAmountAt(now);
      dueCount++;
    }

    if (item.matchesLiveReceivable) {
      receivableAmount += item.receivableAmount;
      receivableCount++;
    }

    if (item.matchesLiveSettled(now)) {
      settledCount++;
    }
  }

  return RDMonthlyKpiSummary(
    inHandAmount: Money.round(inHandAmount),
    inHandCount: inHandCount,
    inHandByMode: {
      for (final mode in RDPaymentMode.values)
        mode: (
          amount: Money.round(modeAmounts[mode]!),
          count: modeCounts[mode]!,
        ),
    },
    dueAmount: Money.round(dueAmount),
    dueCount: dueCount,
    overdueAmount: Money.round(overdueAmount),
    overdueCount: overdueCount,
    overdueMonths: overdueMonths,
    receivableAmount: Money.round(receivableAmount),
    receivableCount: receivableCount,
    settledCount: settledCount,
    totalCollectingCount: totalCollectingCount,
    firstHalfCount: firstHalfCount,
    secondHalfCount: secondHalfCount,
    totalCount: totalCount,
  );
}

typedef RDPaidToPoMonthSummary = ({
  double amount,
  int accountCount,
  int installmentCount,
});

/// Actual Post Office counter deposits (`installment + PO fee`) recorded in `rDHubMonthProvider`.
/// Isolated from `monthlyOperationsKpi` so stepping months only rebuilds the `Paid to PO` strip.
@riverpod
RDPaidToPoMonthSummary paidToPoMonthSummary(Ref ref) {
  final poMonth = ref.watch(rDHubMonthProvider);
  final deposits =
      ref.watch(recurringDepositsControllerProvider).value ??
      const <RecurringDeposit>[];
  final summaries = ref.watch(rdLedgerSummariesProvider).value ?? const {};
  final now = ref.watch(currentDateProvider);

  var amount = 0.0;
  var accountCount = 0;
  var installmentCount = 0;

  for (final deposit in deposits) {
    if (deposit.isClosed || deposit.totalMonths < 1) continue;
    final summary =
        summaries[deposit.id] ?? RDLedgerSummary.pristine(deposit, now);
    final po = summary.poDepositsInMonth(deposit, poMonth);
    if (po.installmentCount > 0) {
      amount += po.amount;
      accountCount++;
      installmentCount += po.installmentCount;
    }
  }

  return (
    amount: Money.round(amount),
    accountCount: accountCount,
    installmentCount: installmentCount,
  );
}

@freezed
sealed class RDAgentFloatSummary with _$RDAgentFloatSummary {
  const factory RDAgentFloatSummary({
    /// Collected but not yet deposited — physical cash.
    @Default(0.0) double cashInHandCash,

    /// Collected but not yet deposited — UPI.
    @Default(0.0) double cashInHandDigital,

    /// Collected but not yet deposited — bank transfer.
    @Default(0.0) double cashInHandBank,

    /// Collected but not yet deposited — cheque.
    @Default(0.0) double cashInHandCheque,
    @Default(0) int cashInHandAccounts,

    /// Paid from pocket at the PO and not yet recovered from customers.
    @Default(0.0) double receivableAmount,
    @Default(0) int receivableAccounts,
    @Default(0.0) double absorbedFeesTotal,

    /// Accounts with 2+ unsettled past-due months.
    @Default(0) int arrearsAccounts,
  }) = _RDAgentFloatSummary;

  const RDAgentFloatSummary._();

  double get cashInHandUpi => cashInHandDigital;
  double get cashInHandTotal => Money.round(
    cashInHandCash + cashInHandDigital + cashInHandBank + cashInHandCheque,
  );
  bool get hasFloat => cashInHandAccounts > 0 || receivableAccounts > 0;
}

/// Cross-month agent float straight from the summary cache.
@riverpod
RDAgentFloatSummary globalAgentFloat(Ref ref) {
  final summaries = ref.watch(rdLedgerSummariesProvider).value ?? const {};
  final deposits =
      ref.watch(recurringDepositsControllerProvider).value ??
      const <RecurringDeposit>[];
  final now = ref.watch(currentDateProvider);

  var cashInHandCash = 0.0;
  var cashInHandDigital = 0.0;
  var cashInHandBank = 0.0;
  var cashInHandCheque = 0.0;
  var cashInHandAccounts = 0;
  var receivableAmount = 0.0;
  var receivableAccounts = 0;
  var absorbedFeesTotal = 0.0;
  var arrearsAccounts = 0;

  for (final deposit in deposits) {
    if (deposit.isClosed) continue;
    final summary =
        summaries[deposit.id] ?? RDLedgerSummary.pristine(deposit, now);
    if (Money.toPaise(summary.cashInHand) > 0) {
      cashInHandCash += summary.cashInHandCash;
      cashInHandDigital += summary.cashInHandDigital;
      cashInHandBank += summary.cashInHandBank;
      cashInHandCheque += summary.cashInHandCheque;
      cashInHandAccounts++;
    }
    if (Money.toPaise(summary.receivable) > 0) {
      receivableAmount += summary.receivable;
      receivableAccounts++;
    }
    absorbedFeesTotal += summary.absorbedTotal;
    // Evaluate arrears as of today for collecting RDs only: discontinued and
    // `withoutDeposits` RDs do not accrue new monthly arrears.
    if (deposit.isCollectingMonthly &&
        summary.arrearsCountAsOf(deposit, now) >=
            RDLedgerRules.standard.arrearsAlertThresholdMonths) {
      arrearsAccounts++;
    }
  }
  return RDAgentFloatSummary(
    cashInHandCash: Money.round(cashInHandCash),
    cashInHandDigital: Money.round(cashInHandDigital),
    cashInHandBank: Money.round(cashInHandBank),
    cashInHandCheque: Money.round(cashInHandCheque),
    cashInHandAccounts: cashInHandAccounts,
    receivableAmount: Money.round(receivableAmount),
    receivableAccounts: receivableAccounts,
    absorbedFeesTotal: Money.round(absorbedFeesTotal),
    arrearsAccounts: arrearsAccounts,
  );
}

@riverpod
Future<UnmodifiableListView<RDMonthlyOperationItem>> filteredMonthlyOperations(
  Ref ref,
) async {
  final filters = ref.watch(rDHubFiltersProvider);
  final now = ref.watch(currentDateProvider);

  final Iterable<RDMonthlyOperationItem> sourceItems;
  if (filters.status == RDMonthlyFilter.paidToPo) {
    final poMonth = ref.watch(rDHubMonthProvider);
    final depositsFuture = ref.watch(
      recurringDepositsControllerProvider.future,
    );
    final summariesFuture = ref.watch(rdLedgerSummariesProvider.future);
    final liveCustomers = ref.watch(customersControllerProvider).value;
    final deposits = await depositsFuture;
    final summaries = await summariesFuture;
    if (!ref.mounted) return UnmodifiableListView(const []);
    final Map<String, String> customerNames;
    if (liveCustomers != null) {
      customerNames = {for (final c in liveCustomers) c.id: c.name};
    } else if (deposits.any((d) => d.customerName == null)) {
      final customers = await ref.watch(customersControllerProvider.future);
      if (!ref.mounted) return UnmodifiableListView(const []);
      customerNames = {for (final c in customers) c.id: c.name};
    } else {
      customerNames = const {};
    }
    final matched = <RDMonthlyOperationItem>[];
    for (var deposit in deposits) {
      final liveName = customerNames[deposit.customerId];
      if (liveName != null && liveName != deposit.customerName) {
        deposit = deposit.copyWith(customerName: liveName);
      }
      final summary =
          summaries[deposit.id] ?? RDLedgerSummary.pristine(deposit, now);
      final item = RDMonthlyOperationItem.buildLive(
        deposit: deposit,
        summary: summary,
        now: now,
        hasSummary:
            summaries.containsKey(deposit.id) &&
            !(summaries[deposit.id]?.isStale ?? false),
        includePoMonth: poMonth,
      );
      if (item != null && item.matchesPoDepositedInMonth(poMonth)) {
        matched.add(item);
      }
    }
    sourceItems = matched;
  } else {
    sourceItems = await ref.watch(monthlyOperationItemsProvider.future);
  }

  Iterable<RDMonthlyOperationItem> filtered = sourceItems.where((item) {
    final matchesStatus = switch (filters.status) {
      RDMonthlyFilter.all => item.isInLiveDesk(now),
      RDMonthlyFilter.inHand =>
        item.isInLiveDesk(now) &&
            item.matchesLiveInHand(mode: filters.inHandMode),
      RDMonthlyFilter.due => item.isInLiveDesk(now) && item.matchesLiveDue(now),
      RDMonthlyFilter.overdue =>
        item.isInLiveDesk(now) && item.matchesLiveOverdue(now),
      RDMonthlyFilter.receivable =>
        item.isInLiveDesk(now) && item.matchesLiveReceivable,
      RDMonthlyFilter.settled =>
        item.isInLiveDesk(now) && item.matchesLiveSettled(now),
      RDMonthlyFilter.paidToPo => true,
    };
    if (!matchesStatus) return false;
    if (filters.status == RDMonthlyFilter.inHand) return true;
    return switch (filters.dueWindow) {
      RDDueWindowFilter.all => true,
      RDDueWindowFilter.firstHalf => item.isFirstHalfDue,
      RDDueWindowFilter.secondHalf => !item.isFirstHalfDue,
    };
  });

  final q = filters.searchQuery.toLowerCase().trim();
  if (q.isNotEmpty) {
    // Serial first (cheapest, most common at the counter), then account digits, then name.
    filtered = filtered.where((item) {
      final d = item.deposit;
      return (d.serialNo?.toLowerCase().contains(q) ?? false) ||
          (d.accountNo?.toLowerCase().contains(q) ?? false) ||
          (d.customerName?.toLowerCase().contains(q) ?? false) ||
          (d.notes?.toLowerCase().contains(q) ?? false);
    });
  }

  final sign = filters.sortDirection == SortDirection.asc ? 1 : -1;
  final list = filtered.toList()
    ..sort((a, b) {
      int compareSerial() {
        final cmp = RecurringDeposit.defaultCompare(a.deposit, b.deposit);
        if (cmp != 0) return cmp * sign;
        return a.deposit.id.compareTo(b.deposit.id) * sign;
      }

      switch (filters.sortField) {
        case RDHubSortField.serialNo:
          return compareSerial();
        case RDHubSortField.overdueFirst:
          final aMonths = a.arrearsMonthsAt(now);
          final bMonths = b.arrearsMonthsAt(now);
          if (aMonths != bMonths) return bMonths.compareTo(aMonths) * sign;
          if (aMonths > 0) {
            final aOldest = a.oldestOverdueDueDateAt(now)!;
            final bOldest = b.oldestOverdueDueDateAt(now)!;
            final byDue = aOldest.compareTo(bOldest);
            if (byDue != 0) return byDue * sign;
          }
          return compareSerial();
        case RDHubSortField.customerName:
          final byName = (a.deposit.customerName ?? a.deposit.customerId)
              .toLowerCase()
              .compareTo(
                (b.deposit.customerName ?? b.deposit.customerId).toLowerCase(),
              );
          if (byName != 0) return byName * sign;
          return compareSerial();
      }
    });

  return UnmodifiableListView(list);
}

// =============================================================================================
// Actions
// =============================================================================================

/// Hub-level orchestration over `RDLedgerController`.
@Riverpod(keepAlive: true)
class RDMonthlyOperationsActions extends _$RDMonthlyOperationsActions {
  @override
  void build() {}

  RDLedgerController get _ledger =>
      ref.read(rDLedgerControllerProvider.notifier);

  Future<Result<void, String>> undoLatestDeposit(RDMonthlyOperationItem item) =>
      _ledger.undoLatestPoDeposit(item.deposit.id);

  /// Agent pays the remaining fee of [item]'s month from pocket (only when that closes the month).
  Future<Result<void, String>> absorbRemainingFee(RDMonthlyOperationItem item) {
    final amount = item.installment.absorbableFee;
    if (amount <= 0) {
      return Future.value(
        Failure(t.recurringDeposits.monthlyOperations.card.nothingToAbsorb),
      );
    }
    return _ledger.absorbFee(
      rdId: item.deposit.id,
      installmentNo: item.installment.installmentNo,
      amount: amount,
    );
  }

  /// Builds summaries for RDs active in [month] (defaults to the current month)
  /// that have none yet, or re-projects every visible RD in a single batch read +
  /// bulk upsert (pull-to-refresh).
  ///
  /// Reads `recurringDepositsControllerProvider` and `rdLedgerSummariesProvider`
  /// directly rather than depending on the `autoDispose` Hub UI projection
  /// (`monthlyOperationItemsProvider`), so callers like `DashboardScreen` never
  /// trigger `UnmountedRefException` or couple to `rDHubMonthProvider`.
  Future<Result<void, String>> ensureSummaries({
    bool rebuildAll = false,
    DateTime? month,
  }) async {
    final targetMonth = month != null
        ? month.toMonthStart()
        : ref.read(currentDateProvider).toMonthStart();
    final depositsSub = ref.listen(
      recurringDepositsControllerProvider,
      (_, _) {},
    );
    final summariesSub = ref.listen(rdLedgerSummariesProvider, (_, _) {});
    final List<RecurringDeposit> allDeposits;
    final Map<String, RDLedgerSummary> summaries;
    try {
      final depositsFuture = ref.read(
        recurringDepositsControllerProvider.future,
      );
      final summariesFuture = ref.read(rdLedgerSummariesProvider.future);
      allDeposits = await depositsFuture;
      summaries = await summariesFuture;
    } finally {
      depositsSub.close();
      summariesSub.close();
    }
    if (!ref.mounted) return const Success(null);

    final deposits = <RecurringDeposit>[
      for (final d in allDeposits)
        if (!d.isClosed)
          if (_isEligibleForMonth(d, targetMonth, summaries[d.id]) &&
              (rebuildAll ||
                  !summaries.containsKey(d.id) ||
                  (summaries[d.id]?.isStale ?? false)))
            d,
    ];
    if (deposits.isEmpty) return const Success(null);
    return ref
        .read(rDLedgerControllerProvider.notifier)
        .rebuildSummaries(deposits);
  }

  static bool _isEligibleForMonth(
    RecurringDeposit deposit,
    DateTime month,
    RDLedgerSummary? summary,
  ) {
    final no = RDScheduleFactory.installmentNoFor(deposit.startDate, month);
    if (no < 1 || deposit.totalMonths < 1) return false;
    if (!deposit.isCollectingMonthly) {
      if (summary != null) return summary.hasAgentFloat;
      return deposit.openingReceivable > 0;
    }
    if (no <= deposit.totalMonths) return true;
    if (summary != null) return summary.hasUnresolvedObligations(deposit);
    return deposit.initialPaidInstallments < deposit.totalMonths ||
        deposit.openingReceivable > 0;
  }
}

// =============================================================================================
// Post-action KPI pulse feedback (shown on the pinned dock after a sheet closes or Undo runs)
// =============================================================================================

/// Transient delta badge & pulse trigger displayed on affected Monthly Hub KPI tiles.
@freezed
sealed class RDHubKpiPulseState with _$RDHubKpiPulseState {
  const factory RDHubKpiPulseState({
    required int sequence,
    required Map<RDMonthlyFilter, String> deltas,
  }) = _RDHubKpiPulseState;
}

/// Pure diff between two [RDMonthlyKpiSummary] snapshots, returning formatted delta labels
/// (e.g. `+₹2,500`, `-₹2,500`, `+1`) for every live KPI tile that moved.
Map<RDMonthlyFilter, String> computeRDHubKpiDeltas(
  RDMonthlyKpiSummary before,
  RDMonthlyKpiSummary after,
) {
  final deltas = <RDMonthlyFilter, String>{};

  void addMoneyDelta(RDMonthlyFilter filter, double oldValue, double newValue) {
    final diffPaise = Money.toPaise(newValue) - Money.toPaise(oldValue);
    if (diffPaise == 0) return;
    final formatted = (diffPaise.abs() / 100.0).toRupeeFormat();
    deltas[filter] = diffPaise > 0 ? '+$formatted' : '-$formatted';
  }

  addMoneyDelta(
    RDMonthlyFilter.inHand,
    before.inHandAmount,
    after.inHandAmount,
  );
  addMoneyDelta(RDMonthlyFilter.due, before.dueAmount, after.dueAmount);
  addMoneyDelta(
    RDMonthlyFilter.overdue,
    before.overdueAmount,
    after.overdueAmount,
  );
  addMoneyDelta(
    RDMonthlyFilter.receivable,
    before.receivableAmount,
    after.receivableAmount,
  );

  final settledDiff = after.settledCount - before.settledCount;
  if (settledDiff != 0) {
    deltas[RDMonthlyFilter.settled] = settledDiff > 0
        ? '+$settledDiff'
        : '$settledDiff';
  }

  return Map<RDMonthlyFilter, String>.unmodifiable(deltas);
}

/// Coordinates transient KPI pulse badges on the Monthly Hub dock after Collect, Deposit,
/// Undo, or Fee Absorption actions settle.
@riverpod
class RDHubKpiPulse extends _$RDHubKpiPulse {
  Timer? _clearTimer;
  int _sequence = 0;

  @override
  RDHubKpiPulseState? build() {
    ref.onDispose(() {
      _clearTimer?.cancel();
      _clearTimer = null;
    });
    return null;
  }

  /// Emits a pulse for every live KPI that changed between [before] and [after], then
  /// auto-clears after [AppMotion.kpiPulseDuration]. When [animate] is false (reduced
  /// motion), clears immediately so no timer remains active.
  void trigger({
    required RDMonthlyKpiSummary before,
    required RDMonthlyKpiSummary after,
    bool animate = true,
  }) {
    _clearTimer?.cancel();
    _clearTimer = null;
    if (!animate) {
      state = null;
      return;
    }
    final deltas = computeRDHubKpiDeltas(before, after);
    if (deltas.isEmpty) {
      state = null;
      return;
    }
    _sequence++;
    state = RDHubKpiPulseState(sequence: _sequence, deltas: deltas);
    _clearTimer = Timer(AppMotion.kpiPulseDuration, () {
      _clearTimer = null;
      if (ref.mounted) state = null;
    });
  }

  void clear() {
    _clearTimer?.cancel();
    _clearTimer = null;
    state = null;
  }
}
