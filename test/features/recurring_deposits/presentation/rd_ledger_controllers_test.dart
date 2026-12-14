import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

// ---------------------------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------------------------

final _today = DateTime(2026, 4, 20, 10, 30); // wall-clock time on purpose

RecurringDeposit _deposit(
  String id, {
  String? serial,
  DateTime? start,
  String customer = 'c1',
  int initialPaid = 0,
}) => RecurringDeposit(
  id: id,
  serialNo: serial,
  customerId: customer,
  customerName: 'Customer $customer',
  schemeType: RecurringSchemeType.recurringDeposit,
  status: RecurringDepositStatus.active,
  installmentAmount: 1000,
  interestRate: 6.7,
  termYears: 1,
  termMonths: 0,
  startDate: start ?? DateTime(2026, 1, 10),
  initialPaidInstallments: initialPaid,
);

RDTransaction _tx(String rdId, String id, double amount, DateTime on) =>
    RDTransaction(
      id: id,
      rdId: rdId,
      paidDate: on,
      amount: amount,
      paymentMode: RDPaymentMode.cash,
    );

({
  ProviderContainer container,
  FakeRDLedgerRepository ledger,
  FakeRecurringDepositRepository deposits,
})
_harness({
  required List<RecurringDeposit> deposits,
  Map<String, List<RDTransaction>>? transactions,
  Map<String, List<RDPoDeposit>>? poDeposits,
  bool retryFailedProviders = true,
}) {
  final ledger = FakeRDLedgerRepository(
    transactions: transactions,
    poDeposits: poDeposits,
  );
  final depositRepo = FakeRecurringDepositRepository(deposits: deposits);
  final container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(() => _today),
      rdLedgerRepositoryProvider.overrideWithValue(ledger),
      recurringDepositRepositoryProvider.overrideWithValue(depositRepo),
    ],
    // Riverpod retries a failed provider with backoff for ~38s before `.future` rejects.
    // Tests that exercise read failures turn that off to reach the end state at once.
    retry: retryFailedProviders ? null : (_, _) => null,
  );
  addTearDown(container.dispose);
  addTearDown(ledger.dispose);
  addTearDown(depositRepo.dispose);
  return (container: container, ledger: ledger, deposits: depositRepo);
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

/// Riverpod 3 disposes unlistened autoDispose providers between reads; pin the ones a test
/// depends on for the duration of the test (mirrors a mounted widget).
void _keep(ProviderContainer c, String rdId) {
  c.listen(rdLedgerFactsProvider(rdId), (_, _) {});
  c.listen(rdLedgerProjectionProvider(rdId), (_, _) {});
  c.listen(rdIsFinancialTermsLockedProvider(rdId), (_, _) {});
}

void _keepHub(ProviderContainer c) {
  c.listen(monthlyOperationItemsProvider, (_, _) {});
  c.listen(filteredMonthlyOperationsProvider, (_, _) {});
  c.listen(monthlyOperationsKpiProvider, (_, _) {});
  c.listen(paidToPoMonthSummaryProvider, (_, _) {});
  c.listen(globalAgentFloatProvider, (_, _) {});
  c.listen(rdIdsMissingSummaryProvider, (_, _) {});
  c.listen(rDHubFiltersProvider, (_, _) {});
}

void main() {
  group('RDLedgerController', () {
    test('recordPayment writes the fact and refreshes the hub summary', () async {
      final h = _harness(deposits: [_deposit('rd1')]);
      final c = h.container;
      _keep(c, 'rd1');
      // Warm the facts provider so the summary refresh has a base to apply to.
      await c.read(rdLedgerFactsProvider('rd1').future);

      final result = await c
          .read(rDLedgerControllerProvider.notifier)
          .recordPayment((
            rdId: 'rd1',
            transactionId: null,
            amount: 2000,
            paidDate: DateTime(2026, 2, 10, 15, 45),
            paymentMode: RDPaymentMode.upi,
          ));
      expect(result, isA<Success<void, String>>());
      await _settle();

      final stored = h.ledger.transactionsOf('rd1').single;
      expect(
        stored.paidDate,
        DateTime(2026, 2, 10),
        reason: 'paidDate is a calendar day',
      );

      final summary = h.ledger.summaryOf('rd1');
      expect(summary, isNotNull);
      // 10 Feb: #1 (due 15 Jan) is 1 month late → ₹1,010; #2 (due 15 Feb) on time → ₹1,000 → ₹10 short.
      expect(summary!.paidThroughNo, 1);
      expect(summary.cashInHandDigital, 2000);
      expect(summary.cashInHandCash, 0);

      final projection = await c.read(rdLedgerProjectionProvider('rd1').future);
      expect(
        projection.byNo(1)!.displayStatusAt(_today),
        RDInstallmentDisplayStatus.collectedPendingPo,
      );
      expect(
        projection.byNo(2)!.displayStatusAt(_today),
        RDInstallmentDisplayStatus.partiallyPaid,
      );
      expect(
        projection.byNo(3)!.displayStatusAt(_today),
        RDInstallmentDisplayStatus.overdue,
      );
      expect(c.read(rDLedgerControllerProvider).isLoading, isFalse);
    });

    test('a non-positive amount is rejected before any write', () async {
      final h = _harness(deposits: [_deposit('rd1')]);
      _keep(h.container, 'rd1');
      final result = await h.container
          .read(rDLedgerControllerProvider.notifier)
          .recordPayment((
            rdId: 'rd1',
            transactionId: null,
            amount: 0,
            paidDate: DateTime(2026, 2, 10),
            paymentMode: RDPaymentMode.cash,
          ));
      expect(result, isA<Failure<void, String>>());
      expect(h.ledger.transactionsOf('rd1'), isEmpty);
    });

    test(
      'repository failures surface as Failure and clear the busy flag',
      () async {
        final h = _harness(deposits: [_deposit('rd1')]);
        _keep(h.container, 'rd1');
        h.ledger.failWith = 'offline';
        await h.container.read(rdLedgerFactsProvider('rd1').future);
        final r = await h.container
            .read(rDLedgerControllerProvider.notifier)
            .depositNextToPo(rdId: 'rd1', count: 1);
        expect((r as Failure).error, 'offline');
        expect(h.container.read(rDLedgerControllerProvider).isLoading, isFalse);
      },
    );

    test(
      'depositNextToPo quotes the counter amount and undoLatest reverts it',
      () async {
        final h = _harness(
          deposits: [_deposit('rd1')],
          transactions: {
            'rd1': [_tx('rd1', 't', 1000, DateTime(2026, 1, 12))],
          },
        );
        _keep(h.container, 'rd1');
        final n = h.container.read(rDLedgerControllerProvider.notifier);
        await h.container.read(rdLedgerFactsProvider('rd1').future);

        // Deposit the next 2 months on 20 Apr: #1 paid on time (fee at PO: 3 months late = 30),
        // #2 unpaid (fronted; 2 months late = 20).
        expect(
          await n.depositNextToPo(rdId: 'rd1', count: 2),
          isA<Success<void, String>>(),
        );
        await _settle();
        final event = h.ledger.poDepositsOf('rd1').single;
        expect(event.depositedOn, DateTime(2026, 4, 20));
        expect(event.installmentCount, 2);
        expect(event.feePaid, 50);
        expect(event.amount, 2050);

        var p = await h.container.read(
          rdLedgerProjectionProvider('rd1').future,
        );
        expect(
          p.byNo(1)!.displayStatusAt(_today),
          RDInstallmentDisplayStatus.settled,
        );
        expect(
          p.byNo(1)!.agentDelayCost,
          30,
          reason: 'customer paid on time; agent deposited late',
        );
        expect(
          p.byNo(2)!.displayStatusAt(_today),
          RDInstallmentDisplayStatus.paidFromPocket,
        );
        expect(p.summary.receivable, 1020);

        expect(
          await n.undoLatestPoDeposit('rd1'),
          isA<Success<void, String>>(),
        );
        await _settle();
        p = await h.container.read(rdLedgerProjectionProvider('rd1').future);
        expect(
          p.byNo(1)!.displayStatusAt(_today),
          RDInstallmentDisplayStatus.collectedPendingPo,
        );
        expect(h.ledger.poDepositsOf('rd1'), isEmpty);
        expect(
          await n.undoLatestPoDeposit('rd1'),
          isA<Failure<void, String>>(),
        );
      },
    );

    test('a PO visit cannot be dated before the last recorded visit', () async {
      final h = _harness(
        deposits: [_deposit('rd1')],
        transactions: {
          'rd1': [_tx('rd1', 't', 3000, DateTime(2026, 1, 12))],
        },
        poDeposits: {
          'rd1': [
            RDPoDeposit(
              id: 'e1',
              rdId: 'rd1',
              depositedOn: DateTime(2026, 3, 10),
              installmentCount: 1,
            ),
          ],
        },
      );
      _keep(h.container, 'rd1');
      final n = h.container.read(rDLedgerControllerProvider.notifier);
      final back = await n.depositNextToPo(
        rdId: 'rd1',
        count: 1,
        depositedOn: DateTime(2026, 2, 1),
      );
      expect(back, isA<Failure<void, String>>());
      expect(h.ledger.poDepositsOf('rd1'), hasLength(1));
      final same = await n.depositNextToPo(
        rdId: 'rd1',
        count: 1,
        depositedOn: DateTime(2026, 3, 10),
      );
      expect(
        same,
        isA<Success<void, String>>(),
        reason: 'same day as the last visit is fine',
      );
    });

    test(
      'a deposit re-sent under the same id after a lost response is stored once and reported as saved',
      () async {
        final h = _harness(
          deposits: [_deposit('rd1')],
          transactions: {
            'rd1': [_tx('rd1', 't', 3000, DateTime(2026, 1, 12))],
          },
        );
        final n = h.container.read(rDLedgerControllerProvider.notifier);
        h.ledger.failApplyAfterCommitOnce = 'response lost';

        final first = await n.depositNextToPo(
          rdId: 'rd1',
          count: 2,
          eventId: 'attempt-1',
        );
        expect(first, isA<Failure<RDPoDeposit, String>>());
        expect(
          h.ledger.poDepositsOf('rd1'),
          hasLength(1),
          reason: 'the write itself went through',
        );

        // By the time of the retry the sheet has refreshed and may ask for something else.
        final retry = await n.depositNextToPo(
          rdId: 'rd1',
          count: 1,
          eventId: 'attempt-1',
        );

        final reported = (retry as Success<RDPoDeposit, String>).value;
        expect(
          reported.installmentCount,
          2,
          reason: 'the caller is told what is actually stored',
        );
        expect(
          h.ledger.poDepositsOf('rd1'),
          hasLength(1),
          reason: 'the retry must not deposit month 3',
        );
        expect(h.ledger.summaryOf('rd1')!.depositedThroughNo, 2);

        final another = await n.depositNextToPo(
          rdId: 'rd1',
          count: 1,
          eventId: 'attempt-2',
        );
        expect(another, isA<Success<RDPoDeposit, String>>());
        expect(
          h.ledger.poDepositsOf('rd1'),
          hasLength(2),
          reason: 'a new id is a new deposit',
        );
      },
    );

    test(
      'recordPayment with cold rdLedgerFactsProvider does not double-count hub summary',
      () async {
        final h = _harness(deposits: [_deposit('rd1')]);
        final c = h.container;
        // Intentionally do NOT call _keep(c, 'rd1') or read rdLedgerFactsProvider beforehand —
        // mirrors collecting a payment from the Monthly Hub when detail screen was never opened.
        final result = await c
            .read(rDLedgerControllerProvider.notifier)
            .recordPayment((
              rdId: 'rd1',
              transactionId: null,
              amount: 1000,
              paidDate: DateTime(2026, 1, 12),
              paymentMode: RDPaymentMode.cash,
            ));
        expect(result, isA<Success<void, String>>());

        final summary = h.ledger.summaryOf('rd1');
        expect(summary, isNotNull);
        expect(summary!.paidThroughNo, 1);
        expect(
          summary.cashInHandCash,
          1000,
          reason: 'must be 1x 1000, never 2x 2000',
        );
      },
    );

    test(
      'sequential recordPayment + absorbFee preserves both in summary without race',
      () async {
        final h = _harness(deposits: [_deposit('rd1')]);
        final n = h.container.read(rDLedgerControllerProvider.notifier);

        // Paid ₹1,000 on 10 Feb for #1 (due 15 Jan, 1 month late → ₹10 fee gap), then immediately absorb ₹10.
        expect(
          await n.recordPayment((
            rdId: 'rd1',
            transactionId: null,
            amount: 1000,
            paidDate: DateTime(2026, 2, 10),
            paymentMode: RDPaymentMode.cash,
          )),
          isA<Success<void, String>>(),
        );
        expect(
          await n.absorbFee(rdId: 'rd1', installmentNo: 1, amount: 10),
          isA<Success<void, String>>(),
        );

        final summary = h.ledger.summaryOf('rd1')!;
        expect(summary.paidThroughNo, 1);
        expect(summary.absorbedTotal, 10);
        expect(summary.cashInHandCash, 1000);
      },
    );

    test(
      'undoBatch rejects out-of-order batch undo and refreshes only touched RDs',
      () async {
        final h = _harness(
          deposits: [
            _deposit('rd1'),
            _deposit('rd2', customer: 'c2'),
            _deposit('rd3', customer: 'c3'),
          ],
          transactions: {
            'rd1': [_tx('rd1', 't1', 1000, DateTime(2026, 1, 12))],
            'rd2': [_tx('rd2', 't2', 2000, DateTime(2026, 1, 12))],
          },
        );
        final n = h.container.read(rDLedgerControllerProvider.notifier);
        await n.rebuildSummary('rd3');
        final untouchedSummaryBefore = h.ledger.summaryOf('rd3');

        const batchId = 'batch-visit-1';
        expect(
          await n.depositNextToPo(
            rdId: 'rd1',
            count: 1,
            depositedOn: DateTime(2026, 3, 10),
            batchId: batchId,
          ),
          isA<Success<void, String>>(),
        );
        expect(
          await n.depositNextToPo(
            rdId: 'rd2',
            count: 1,
            depositedOn: DateTime(2026, 3, 10),
            batchId: batchId,
          ),
          isA<Success<void, String>>(),
        );
        // Newer standalone PO visit on rd2 makes batch-visit-1 non-latest on rd2.
        expect(
          await n.depositNextToPo(
            rdId: 'rd2',
            count: 1,
            depositedOn: DateTime(2026, 3, 20),
          ),
          isA<Success<void, String>>(),
        );

        expect(await n.undoBatch(batchId), isA<Failure<void, String>>());
        expect(h.ledger.poDepositsOf('rd1'), hasLength(1));
        expect(h.ledger.poDepositsOf('rd2'), hasLength(2));

        // Undo the newer visit on rd2 first; now batch-visit-1 is latest across all its RDs.
        expect(
          await n.undoLatestPoDeposit('rd2'),
          isA<Success<void, String>>(),
        );
        expect(await n.undoBatch(batchId), isA<Success<void, String>>());
        expect(h.ledger.poDepositsOf('rd1'), isEmpty);
        expect(h.ledger.poDepositsOf('rd2'), isEmpty);
        expect(h.ledger.summaryOf('rd1')!.depositedThroughNo, 0);
        expect(h.ledger.summaryOf('rd2')!.depositedThroughNo, 0);
        expect(
          identical(h.ledger.summaryOf('rd3'), untouchedSummaryBefore),
          isTrue,
          reason: 'untouched RD summary must not be rewritten during undoBatch',
        );
      },
    );

    test(
      'financial terms lock follows facts (including fee absorptions and tenure/baseline)',
      () async {
        final h = _harness(deposits: [_deposit('rd1')]);
        _keep(h.container, 'rd1');
        expect(
          await h.container.read(
            rdIsFinancialTermsLockedProvider('rd1').future,
          ),
          isFalse,
        );
        await h.container
            .read(rDLedgerControllerProvider.notifier)
            .absorbFee(rdId: 'rd1', installmentNo: 1, amount: 10);
        await _settle();
        expect(
          await h.container.read(
            rdIsFinancialTermsLockedProvider('rd1').future,
          ),
          isTrue,
        );

        final existing = _deposit('rd1', initialPaid: 2);
        expect(
          RecurringDeposit.validateUpdate(
            existing: existing,
            updated: existing.copyWith(initialPaidInstallments: 3),
            hasPayments: true,
          ),
          isA<Failure<void, String>>(),
        );
        expect(
          RecurringDeposit.validateUpdate(
            existing: existing,
            updated: existing.copyWith(termYears: 5),
            hasPayments: true,
          ),
          isA<Failure<void, String>>(),
        );
      },
    );
  });

  group('Monthly Hub providers', () {
    test(
      'rows come from summaries; RDs without a summary are flagged for backfill',
      () async {
        final h = _harness(
          deposits: [
            _deposit('rd1'),
            _deposit('rd2', customer: 'c2'),
            _deposit('closed'),
          ],
          transactions: {
            'rd1': [_tx('rd1', 't', 4000, DateTime(2026, 1, 12))],
          },
        );
        final c = h.container;
        _keepHub(c);
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));

        // No summaries yet: everything is pristine and all three are "missing".
        var items = await c.read(monthlyOperationItemsProvider.future);
        expect(items, hasLength(3));
        expect(await c.read(rdIdsMissingSummaryProvider.future), hasLength(3));

        // Backfill builds summaries from facts; rd1 now shows April (#4) paid and arrears none.
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();
        items = await c.read(monthlyOperationItemsProvider.future);
        final rd1 = items.firstWhere((i) => i.deposit.id == 'rd1');
        expect(rd1.installment.installmentNo, 4);
        expect(rd1.installment.isCustomerSettled, isTrue);
        expect(rd1.priorOverdueCount, 0);
        expect(rd1.readyForPoCount, 4);

        final rd2 = items.firstWhere((i) => i.deposit.id == 'rd2');
        expect(rd2.installment.isCustomerSettled, isFalse);
        // #1..#3 are unpaid and overdue as of 20 Apr.
        expect(rd2.priorOverdueCount, 3);
        expect(rd2.priorOverdueAmount, greaterThan(3000));
        expect(await c.read(rdIdsMissingSummaryProvider.future), isEmpty);
      },
    );

    test('KPI partition and agent float derive from the same rows', () async {
      final h = _harness(
        deposits: [
          _deposit('rd1'),
          _deposit('rd2', customer: 'c2'),
        ],
        transactions: {
          'rd1': [_tx('rd1', 't', 4000, DateTime(2026, 1, 12))],
        },
        poDeposits: {
          'rd1': [
            RDPoDeposit(
              id: 'e1',
              rdId: 'rd1',
              depositedOn: DateTime(2026, 1, 13),
              installmentCount: 1,
            ),
          ],
        },
      );
      final c = h.container;
      _keepHub(c);
      c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));
      await c
          .read(rDMonthlyOperationsActionsProvider.notifier)
          .ensureSummaries();
      await _settle();
      await c.read(monthlyOperationItemsProvider.future);

      final kpi = c.read(monthlyOperationsKpiProvider);
      expect(kpi.totalCount, 2);
      expect(kpi.inHandCount, 1, reason: 'rd1 #2..#4 collected, not deposited');
      expect(kpi.inHandAmount, 3000);
      expect(kpi.dueCount, 0);
      expect(kpi.overdueCount, 1, reason: 'rd2 #1..#4 unpaid and overdue');

      final float = c.read(globalAgentFloatProvider);
      expect(float.cashInHandAccounts, 1);
      expect(
        float.cashInHandCash,
        3000,
        reason: '#2,#3,#4 collected; #1 deposited',
      );
      expect(float.receivableAccounts, 0);
      expect(
        float.arrearsAccounts,
        1,
        reason: 'rd2 has 4 unpaid past-due months',
      );
    });

    test('filters: search by name, status, and due window', () async {
      final h = _harness(
        deposits: [
          _deposit('rd1'),
          _deposit('rd2', customer: 'c2', start: DateTime(2026, 1, 20)),
        ],
      );
      final c = h.container;
      _keepHub(c);
      c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));
      await c.read(monthlyOperationItemsProvider.future);

      final f = c.read(rDHubFiltersProvider.notifier);
      f.setSearchQuery('c2');
      expect(
        (await c.read(
          filteredMonthlyOperationsProvider.future,
        )).single.deposit.id,
        'rd2',
      );
      f.clear();
      f.toggleDueWindow(RDDueWindowFilter.secondHalf);
      expect(
        (await c.read(
          filteredMonthlyOperationsProvider.future,
        )).single.deposit.id,
        'rd2',
        reason: 'start on the 20th → due at end of month',
      );
      f.clear();
      f.setStatus(RDMonthlyFilter.settled);
      expect(await c.read(filteredMonthlyOperationsProvider.future), isEmpty);

      c.read(rDHubMonthProvider.notifier).nextMonth();
      expect(c.read(rDHubMonthProvider), DateTime(2026, 5, 1));
    });

    test(
      'default serialNo sort keeps fixed order when overdue; overdueFirst ranks multi-month arrears ahead of 1-month overdue; customerName sorts cleanly',
      () async {
        final h = _harness(
          deposits: [
            // rd1: Serial 1, paid through Apr -> current & up to date.
            _deposit('rd1', serial: '1', start: DateTime(2026, 1, 20)),
            // rd2: Serial 2, paid through Feb -> 2 months overdue in Apr (#3, #4).
            _deposit(
              'rd2',
              serial: '2',
              customer: 'c2',
              start: DateTime(2026, 1, 5),
            ),
            // rd3: Serial 3, paid through Mar -> 1 month overdue in Apr (#4).
            _deposit(
              'rd3',
              serial: '3',
              customer: 'c3',
              start: DateTime(2026, 1, 5),
            ),
          ],
          transactions: {
            'rd1': [_tx('rd1', 't1', 4000, DateTime(2026, 4, 1))],
            'rd2': [_tx('rd2', 't2', 2000, DateTime(2026, 2, 1))],
            'rd3': [_tx('rd3', 't3', 3000, DateTime(2026, 3, 1))],
          },
        );
        final c = h.container;
        _keepHub(c);
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));
        await c.read(monthlyOperationItemsProvider.future);

        // Default: Serial # ascending keeps fixed flipbook order.
        var list = await c.read(filteredMonthlyOperationsProvider.future);
        expect(list.map((e) => e.deposit.id).toList(), ['rd1', 'rd2', 'rd3']);

        // Overdue first: 2-month arrears (rd2) before 1-month overdue (rd3) before current (rd1).
        final f = c.read(rDHubFiltersProvider.notifier);
        f.setSort(RDHubSortField.overdueFirst, SortDirection.asc);
        list = await c.read(filteredMonthlyOperationsProvider.future);
        expect(list.map((e) => e.deposit.id).toList(), ['rd2', 'rd3', 'rd1']);

        // Overdue reversed: least urgent first.
        f.setSort(RDHubSortField.overdueFirst, SortDirection.desc);
        list = await c.read(filteredMonthlyOperationsProvider.future);
        expect(list.map((e) => e.deposit.id).toList(), ['rd1', 'rd3', 'rd2']);

        // Customer name descending: c3 -> c2 -> c1.
        f.setSort(RDHubSortField.customerName, SortDirection.desc);
        list = await c.read(filteredMonthlyOperationsProvider.future);
        expect(list.map((e) => e.deposit.id).toList(), ['rd3', 'rd2', 'rd1']);

        // Reset restores fixed Serial # order.
        f.resetSort();
        list = await c.read(filteredMonthlyOperationsProvider.future);
        expect(list.map((e) => e.deposit.id).toList(), ['rd1', 'rd2', 'rd3']);
      },
    );

    test(
      'KPI tile counts match filteredMonthlyOperations across all 6 filters with zero Due/Overdue/Receivable overlap',
      () async {
        final h = _harness(
          deposits: [
            // rd1: Jan..Mar paid by customer (#1..#3 collected), #4 overdue on Apr 20
            // -> matches BOTH inHand (prior collected) and overdue (Apr unpaid)!
            _deposit('rd1', serial: '1', start: DateTime(2026, 1, 5)),
            // rd2: Jan..Apr paid + deposited at PO in Apr -> settled & paidToPo.
            _deposit('rd2', serial: '2', start: DateTime(2026, 1, 5)),
            // rd3: #1..#4 paid from pocket at PO in Apr without customer payment -> receivable & paidToPo (NOT overdue!).
            _deposit('rd3', serial: '3', start: DateTime(2026, 1, 5)),
            // rd4: Jan..Mar settled, Apr due 30 Apr (on-time on Apr 20) -> due only.
            _deposit('rd4', serial: '4', start: DateTime(2026, 1, 25)),
          ],
          transactions: {
            'rd1': [_tx('rd1', 't1', 3000, DateTime(2026, 1, 5))],
            'rd2': [_tx('rd2', 't2', 4000, DateTime(2026, 1, 5))],
            'rd4': [_tx('rd4', 't4', 3000, DateTime(2026, 1, 25))],
          },
          poDeposits: {
            'rd2': [
              RDPoDeposit(
                id: 'p2',
                rdId: 'rd2',
                depositedOn: DateTime(2026, 4, 6),
                installmentCount: 4,
              ),
            ],
            'rd3': [
              RDPoDeposit(
                id: 'p3',
                rdId: 'rd3',
                depositedOn: DateTime(2026, 4, 6),
                installmentCount: 4,
              ),
            ],
            'rd4': [
              RDPoDeposit(
                id: 'p4',
                rdId: 'rd4',
                depositedOn: DateTime(2026, 3, 26),
                installmentCount: 3,
              ),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();
        c.invalidate(monthlyOperationItemsProvider);
        await c.read(monthlyOperationItemsProvider.future);
        final kpi = c.read(monthlyOperationsKpiProvider);
        final f = c.read(rDHubFiltersProvider.notifier);

        Future<int> countFor(RDMonthlyFilter filter) async {
          f.setStatus(filter);
          return (await c.read(
            filteredMonthlyOperationsProvider.future,
          )).length;
        }

        final paidToPo = c.read(paidToPoMonthSummaryProvider);
        expect(await countFor(RDMonthlyFilter.inHand), kpi.inHandCount);
        expect(await countFor(RDMonthlyFilter.due), kpi.dueCount);
        expect(await countFor(RDMonthlyFilter.overdue), kpi.overdueCount);
        expect(await countFor(RDMonthlyFilter.receivable), kpi.receivableCount);
        expect(await countFor(RDMonthlyFilter.settled), kpi.settledCount);
        expect(await countFor(RDMonthlyFilter.paidToPo), paidToPo.accountCount);

        expect(kpi.inHandCount, 1);
        expect(kpi.dueCount, 1);
        expect(
          kpi.overdueCount,
          1,
          reason: 'rd3 (from pocket) must NOT overlap with Overdue',
        );
        expect(kpi.receivableCount, 1);
        expect(kpi.settledCount, 1);
        expect(
          paidToPo.accountCount,
          2,
          reason: 'rd2 and rd3 deposited in Apr',
        );
      },
    );

    test(
      'RDMonthlyOperationItem domain helpers cover all 7 step tracks, captions, money fallbacks, and value equality',
      () async {
        final h = _harness(
          deposits: [
            // baseline (#1 initialPaid = 4 -> Apr #4 is baseline)
            _deposit(
              'rd_base',
              serial: '0',
              initialPaid: 4,
              start: DateTime(2026, 1, 5),
            ),
            // settled (#1..#4 paid & deposited)
            _deposit('rd_settled', serial: '1', start: DateTime(2026, 1, 5)),
            // collectedPendingPo (#1..#4 customer paid, #1..#3 deposited, #4 ready for PO)
            _deposit('rd_inhand', serial: '2', start: DateTime(2026, 1, 5)),
            // paidFromPocket (#1..#4 deposited, #1..#3 paid by customer, #4 paid from pocket)
            _deposit('rd_pocket', serial: '3', start: DateTime(2026, 1, 5)),
            // partiallyPaid (#1..#3 settled, #4 due 30 Apr partially paid ₹400 on 20 Apr -> 0 fee)
            _deposit('rd_partial', serial: '4', start: DateTime(2026, 1, 25)),
            // dueToday (#1..#3 settled, #4 due on 20th = _today.day -> Apr 20)
            _deposit('rd_due', serial: '5', start: DateTime(2026, 1, 20)),
            // upcoming (#1..#3 settled, #4 due 25 Apr -> upcoming on 20 Apr)
            _deposit('rd_upcoming', serial: '6', start: DateTime(2026, 1, 25)),
            // 1 month overdue (#1..#3 settled, #4 unpaid due 15 Apr -> 1 mo overdue on 20 Apr)
            _deposit('rd_overdue1', serial: '7', start: DateTime(2026, 1, 5)),
            // multi-month overdue (#1 paid, #2..#4 unpaid -> 3 mo overdue)
            _deposit('rd_overdue3', serial: '8', start: DateTime(2026, 1, 5)),
          ],
          transactions: {
            'rd_settled': [_tx('rd_settled', 't1', 4000, DateTime(2026, 1, 5))],
            'rd_inhand': [_tx('rd_inhand', 't2', 4000, DateTime(2026, 1, 5))],
            'rd_pocket': [_tx('rd_pocket', 't3', 3000, DateTime(2026, 1, 5))],
            'rd_partial': [_tx('rd_partial', 't4', 3400, DateTime(2026, 1, 5))],
            'rd_due': [_tx('rd_due', 't5', 3000, DateTime(2026, 1, 20))],
            'rd_upcoming': [
              _tx('rd_upcoming', 't6', 3000, DateTime(2026, 1, 25)),
            ],
            'rd_overdue1': [
              _tx('rd_overdue1', 't7', 3000, DateTime(2026, 1, 5)),
            ],
            'rd_overdue3': [
              _tx('rd_overdue3', 't8', 1000, DateTime(2026, 1, 5)),
            ],
          },
          poDeposits: {
            'rd_settled': [
              RDPoDeposit(
                id: 'p1',
                rdId: 'rd_settled',
                depositedOn: DateTime(2026, 4, 2),
                installmentCount: 4,
              ),
            ],
            'rd_inhand': [
              RDPoDeposit(
                id: 'p2',
                rdId: 'rd_inhand',
                depositedOn: DateTime(2026, 3, 2),
                installmentCount: 3,
              ),
            ],
            'rd_pocket': [
              RDPoDeposit(
                id: 'p3',
                rdId: 'rd_pocket',
                depositedOn: DateTime(2026, 4, 2),
                installmentCount: 4,
              ),
            ],
            'rd_partial': [
              RDPoDeposit(
                id: 'p4',
                rdId: 'rd_partial',
                depositedOn: DateTime(2026, 3, 2),
                installmentCount: 3,
              ),
            ],
            'rd_due': [
              RDPoDeposit(
                id: 'p5',
                rdId: 'rd_due',
                depositedOn: DateTime(2026, 3, 2),
                installmentCount: 3,
              ),
            ],
            'rd_upcoming': [
              RDPoDeposit(
                id: 'p6',
                rdId: 'rd_upcoming',
                depositedOn: DateTime(2026, 3, 2),
                installmentCount: 3,
              ),
            ],
            'rd_overdue1': [
              RDPoDeposit(
                id: 'p7',
                rdId: 'rd_overdue1',
                depositedOn: DateTime(2026, 3, 2),
                installmentCount: 3,
              ),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();
        c.invalidate(monthlyOperationItemsProvider);
        final items = await c.read(monthlyOperationItemsProvider.future);
        final byId = {for (final i in items) i.deposit.id: i};
        final now = DateTime(2026, 4, 20);

        // baseline
        final base = byId['rd_base']!;
        expect(base.stepTrackAt(now), const RDHubBaselineTrack());
        expect(base.captionAt(now), isNull);

        // settled
        final settled = byId['rd_settled']!;
        expect(settled.headlineMoneyAt(now).tone, RDHeadlineMoneyTone.settled);
        expect(
          settled.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerPaid(),
            po: RDPoStep.deposited,
          ),
        );
        expect(settled.captionAt(now), isNull);
        expect(settled.arrearsMonthsAt(now), 0);

        // collectedPendingPo
        final inHand = byId['rd_inhand']!;
        expect(
          inHand.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerPaid(),
            po: RDPoStep.pending,
          ),
        );
        expect(inHand.readyForPoAmount, 1000);
        expect(inHand.headlineMoneyAt(now).amount, 1000);
        expect(inHand.captionAt(now), const RDHubReadyForPoCaption(count: 1));

        // paidFromPocket
        final pocket = byId['rd_pocket']!;
        expect(
          pocket.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerReceivable(),
            po: RDPoStep.deposited,
          ),
        );
        expect(pocket.receivableAmount, 1000);
        expect(pocket.hasReceivable, isTrue);
        expect(pocket.captionAt(now), const RDHubFromPocketCaption());

        // partiallyPaid (#4 due Apr 30, paid 400 on Apr 20 -> 0 fee -> paid-of-due caption)
        final partial = byId['rd_partial']!;
        expect(
          partial.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerPartial(),
            po: RDPoStep.pending,
          ),
        );
        expect(
          partial.captionAt(now),
          const RDHubPartialCaption(paid: 400, due: 1000),
        );

        // dueToday (start Jan 20 -> EOM Apr 30)
        final apr30 = DateTime(2026, 4, 30);
        final due = byId['rd_due']!;
        expect(
          due.stepTrackAt(apr30),
          const RDHubTwoStepTrack(
            customer: RDCustomerDueToday(),
            po: RDPoStep.pending,
          ),
        );
        expect(due.captionAt(apr30), isNull);

        // upcoming (rd_upcoming: due 30 Apr, evaluated on Apr 20)
        final upcoming = byId['rd_upcoming']!;
        expect(
          upcoming.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerUpcoming(),
            po: RDPoStep.pending,
          ),
        );
        expect(upcoming.captionAt(now), isNull);
        expect(upcoming.isFirstHalfDue, isFalse);

        // 1-month overdue (due Apr 15 -> ₹10 fee accrued on Apr 20 -> pending charges caption)
        final overdue1 = byId['rd_overdue1']!;
        expect(overdue1.arrearsMonthsAt(now), 1);
        expect(overdue1.isFirstHalfDue, isTrue);
        expect(
          overdue1.captionAt(now),
          const RDHubPendingChargesCaption(feeDue: 10, priorOverdueCount: 0),
        );
        expect(
          overdue1.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerOverdue(months: 1),
            po: RDPoStep.pending,
          ),
        );

        // 3-month overdue
        final overdue3 = byId['rd_overdue3']!;
        expect(overdue3.arrearsMonthsAt(now), 3);
        expect(overdue3.oldestOverdueDueDateAt(now), DateTime(2026, 2, 15));
        expect(overdue3.fromPocketInstallmentCount, 4);
        expect(overdue3.headlineMoneyAt(now).tone, RDHeadlineMoneyTone.overdue);
        expect(
          overdue3.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerOverdue(months: 3),
            po: RDPoStep.pending,
          ),
        );
        expect(overdue3.canDepositFromPocket, isTrue);

        // Value equality via @freezed
        expect(overdue3.copyWith(), equals(overdue3));

        // Single-month RDInstallment.stepTrackAt(now) matches all 8 statuses.
        expect(base.installment.stepTrackAt(now), const RDHubBaselineTrack());
        expect(
          settled.installment.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerPaid(),
            po: RDPoStep.deposited,
          ),
        );
        expect(
          inHand.installment.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerPaid(),
            po: RDPoStep.pending,
          ),
        );
        expect(
          pocket.installment.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerReceivable(),
            po: RDPoStep.deposited,
          ),
        );
        expect(
          partial.installment.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerPartial(),
            po: RDPoStep.pending,
          ),
        );
        expect(
          due.installment.stepTrackAt(apr30),
          const RDHubTwoStepTrack(
            customer: RDCustomerDueToday(),
            po: RDPoStep.pending,
          ),
        );
        expect(
          upcoming.installment.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerUpcoming(),
            po: RDPoStep.pending,
          ),
        );
        expect(
          overdue1.installment.stepTrackAt(now),
          const RDHubTwoStepTrack(
            customer: RDCustomerOverdue(months: 1),
            po: RDPoStep.pending,
          ),
        );
      },
    );

    test(
      'depositNextToPo fronts through a month; absorbRemainingFee closes a fee-only gap',
      () async {
        final h = _harness(
          deposits: [_deposit('rd1', start: DateTime(2026, 4, 5))],
          transactions: {
            // Paid ₹1,000 on 20 Apr for #1 due 15 Apr (1 month late → ₹10 fee gap).
            'rd1': [_tx('rd1', 't', 1000, DateTime(2026, 4, 20))],
          },
        );
        final c = h.container;
        _keepHub(c);
        _keep(c, 'rd1');
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();
        var item = (await c.read(monthlyOperationItemsProvider.future)).single;
        expect(item.installment.isPartiallyPaid, isTrue);
        expect(item.installment.outstandingAmount, 10);

        final actions = c.read(rDMonthlyOperationsActionsProvider.notifier);
        expect(
          await actions.absorbRemainingFee(item),
          isA<Success<void, String>>(),
        );
        await _settle();
        c.invalidate(monthlyOperationItemsProvider);
        item = (await c.read(monthlyOperationItemsProvider.future)).single;
        expect(item.installment.isCustomerSettled, isTrue);
        expect(item.installment.lateFee, 10);
        expect(item.installment.absorbedFee, 10);
        expect(item.readyForPoCount, 1);

        // Deposit through #3 from pocket (deposits #1 ready + #2, #3 unpaid) via the deposit sheet path.
        expect(
          await c
              .read(rDLedgerControllerProvider.notifier)
              .depositNextToPo(rdId: 'rd1', count: 3),
          isA<Success<void, String>>(),
        );
        await _settle();
        final event = h.ledger.poDepositsOf('rd1').single;
        expect(event.installmentCount, 3);
        final p = await c.read(rdLedgerProjectionProvider('rd1').future);
        expect(p.summary.depositedThroughNo, 3);
        expect(p.byNo(2)!.isPaidFromPocket, isTrue);
        expect(
          p.summary.receivable,
          p.byNo(2)!.outstandingAmount + p.byNo(3)!.outstandingAmount,
        );
      },
    );

    test(
      'depositBatchToPo validates upfront, writes batch atomically, and undoBatch reverts it',
      () async {
        final h = _harness(
          deposits: [
            _deposit('rd1'),
            _deposit('rd2', customer: 'c2'),
          ],
          transactions: {
            'rd1': [_tx('rd1', 't1', 2000, DateTime(2026, 1, 10))],
          },
          poDeposits: {
            'rd2': [
              RDPoDeposit(
                id: 'e-rd2',
                rdId: 'rd2',
                depositedOn: DateTime(2026, 4, 20),
                installmentCount: 1,
                feePaid: 30,
                amount: 1030,
              ),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        final n = c.read(rDLedgerControllerProvider.notifier);

        // Backdated batch before rd2's existing 20 Apr PO visit fails upfront without writing rd1.
        final rejected = await n.depositBatchToPo(
          lines: [
            (rdId: 'rd1', count: 2, feeOverride: 0.0),
            (rdId: 'rd2', count: 1, feeOverride: null),
          ],
          depositedOn: DateTime(2026, 4, 18),
        );
        expect(rejected, isA<Failure<String, String>>());
        expect(h.ledger.poDepositsOf('rd1'), isEmpty);

        // Valid atomic batch across both accounts records and undoes cleanly.
        final saved = await n.depositBatchToPo(
          lines: [
            (rdId: 'rd1', count: 2, feeOverride: 0.0),
            (rdId: 'rd2', count: 1, feeOverride: null),
          ],
          depositedOn: DateTime(2026, 4, 21),
        );
        expect(saved, isA<Success<String, String>>());
        final batchId = (saved as Success<String, String>).value;
        expect(h.ledger.poDepositsOf('rd1').single.feePaid, 0);
        expect(h.ledger.poDepositsOf('rd2'), hasLength(2));

        expect(await n.undoBatch(batchId), isA<Success<void, String>>());
        expect(h.ledger.poDepositsOf('rd1'), isEmpty);
        expect(h.ledger.poDepositsOf('rd2'), hasLength(1));
      },
    );

    test(
      'live Hub surfaces genuine past-due arrears while keeping healthy accounts calm even when Paid to PO is stepped to a future month',
      () async {
        // now is 20 Apr 2026 (_today).
        // rdArrears: unpaid since Jan (#1 due 15 Jan, #2 due 15 Feb, #3 due 15 Mar, #4 due 15 Apr — all 4 past due!).
        // rdHealthy: opened 25 Jan (due EOM!), paid #1..#3 (Jan..Mar); #4 (Apr) is due 30 Apr (NOT yet past due on 20 Apr!).
        final rdArrears = _deposit('rd-arrears');
        final rdHealthy = _deposit('rd-healthy', start: DateTime(2026, 1, 25));
        final h = _harness(
          deposits: [rdArrears, rdHealthy],
          transactions: {
            'rd-healthy': [
              _tx('rd-healthy', 't-ok', 3000, DateTime(2026, 1, 26)),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        c
            .read(rDHubMonthProvider.notifier)
            .setMonth(DateTime(2026, 5, 1)); // Paid to PO stepped to May 2026
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();

        final items = await c.read(monthlyOperationItemsProvider.future);
        final arrearsItem = items.firstWhere(
          (i) => i.deposit.id == 'rd-arrears',
        );
        final healthyItem = items.firstWhere(
          (i) => i.deposit.id == 'rd-healthy',
        );

        expect(
          arrearsItem.priorOverdueCount,
          3,
          reason: 'Jan..Mar are carried priors before current Apr (#4)',
        );
        expect(
          arrearsItem.liveOverdueMonthsAt(_today),
          4,
          reason: 'Jan..Apr are all genuinely past due on 20 Apr',
        );
        expect(arrearsItem.hasPriorArrears, isTrue);
        expect(
          healthyItem.priorOverdueCount,
          0,
          reason: 'Apr due 30 Apr is not overdue on 20 Apr',
        );
        expect(healthyItem.hasOverdueDebt(_today), isFalse);
      },
    );

    test(
      'RecurringDepositsController enforces financial-terms lock in Dart; a payment and its summary are stored together or not at all',
      () async {
        final h = _harness(
          deposits: [_deposit('rd1')],
          transactions: {
            'rd1': [_tx('rd1', 't1', 1000, DateTime(2026, 1, 10))],
          },
        );
        // Intentionally leave h.deposits.hasLedgerActivity = (_) => false AND keep
        // recurringDepositsControllerProvider cold/unlistened (like editing from a deep link).
        final c = h.container;

        final lockedEdit = await c
            .read(recurringDepositsControllerProvider.notifier)
            .saveRecurringDeposit(
              id: 'rd1',
              installmentAmount:
                  '2000', // Attempt to change financial term while locked!
              customerId: 'cust-1',
              schemeType: RecurringSchemeType.recurringDeposit,
              startDate: DateTime(2026, 1, 10),
            );
        expect(lockedEdit, isA<Failure<void, String>>());

        // The summary cannot be stored: the payment must not be stored on its own, or the
        // Monthly Hub would keep showing the customer as owing money already collected.
        h.ledger.failSummaryWith = 'summary rejected';
        final ledger = c.read(rDLedgerControllerProvider.notifier);
        RDPaymentDraft payment() => (
          rdId: 'rd1',
          transactionId: 'pay-2',
          amount: 1000.0,
          paidDate: DateTime(2026, 2, 10),
          paymentMode: RDPaymentMode.cash,
        );
        expect(
          await ledger.recordPayment(payment()),
          isA<Failure<void, String>>(),
        );
        expect(h.ledger.transactionsOf('rd1').map((t) => t.id), [
          't1',
        ], reason: 'nothing from the failed write is stored');
        expect(h.ledger.summaryOf('rd1'), isNull);
        expect(c.read(rDLedgerControllerProvider).isLoading, isFalse);

        // The same payment sent again once the server accepts it is stored exactly once.
        h.ledger.failSummaryWith = null;
        expect(
          await ledger.recordPayment(payment()),
          isA<Success<void, String>>(),
        );
        expect(
          await ledger.recordPayment(payment()),
          isA<Success<void, String>>(),
        );
        expect(h.ledger.transactionsOf('rd1').map((t) => t.id), [
          't1',
          'pay-2',
        ]);
        expect(h.ledger.summaryOf('rd1')!.paidThroughNo, 2);
      },
    );
  });

  group('Financial-terms lock on edit', () {
    // Five-year accounts (the only tenure `RecurringDeposit.create` accepts for an RD).
    // rd1 has a recorded payment (locked); rd2 has no ledger activity.
    ({
      ProviderContainer c,
      FakeRDLedgerRepository ledger,
      FakeRecurringDepositRepository deposits,
    })
    harness() {
      final h = _harness(
        deposits: [
          _deposit('rd1').copyWith(termYears: 5),
          _deposit('rd2', customer: 'c2').copyWith(termYears: 5),
        ],
        transactions: {
          'rd1': [_tx('rd1', 't1', 1000, DateTime(2026, 1, 10))],
        },
        retryFailedProviders: false,
      );
      return (c: h.container, ledger: h.ledger, deposits: h.deposits);
    }

    Future<Result<void, String>> save(
      ProviderContainer c,
      String id, {
      String amount = '1000',
      String? serialNo,
      String customerId = 'c1',
    }) => c
        .read(recurringDepositsControllerProvider.notifier)
        .saveRecurringDeposit(
          id: id,
          serialNo: serialNo,
          installmentAmount: amount,
          customerId: customerId,
          schemeType: RecurringSchemeType.recurringDeposit,
          startDate: DateTime(2026, 1, 10),
          termYears: 5,
          termMonths: 0,
          interestRate: '6.7',
        );

    RecurringDeposit stored(FakeRecurringDepositRepository repo, String id) =>
        repo.deposits.firstWhere((d) => d.id == id);

    String errorOf(Result<void, String> r) =>
        (r as Failure<void, String>).error;

    test(
      'a terms change is refused when the ledger cannot be checked',
      () async {
        final h = harness();
        h.ledger.failReadsWith = 'offline';

        final r = await save(h.c, 'rd1', amount: '2000');

        expect(
          r,
          isA<Failure<void, String>>(),
          reason:
              'not knowing whether the account has history must not unlock it',
        );
        expect(errorOf(r), t.recurringDeposits.fields.financialTermsUnverified);
        expect(stored(h.deposits, 'rd1').installmentAmount, 1000);
      },
    );

    test(
      'a locked account refuses a terms change and an unlocked one accepts it',
      () async {
        final h = harness();

        final locked = await save(h.c, 'rd1', amount: '2000');
        expect(locked, isA<Failure<void, String>>());
        expect(
          errorOf(locked),
          t.recurringDeposits.fields.financialTermsLocked,
        );
        expect(stored(h.deposits, 'rd1').installmentAmount, 1000);

        expect(
          await save(h.c, 'rd2', amount: '2000', customerId: 'c2'),
          isA<Success<void, String>>(),
        );
        expect(stored(h.deposits, 'rd2').installmentAmount, 2000);
      },
    );

    test(
      'an edit that leaves the terms alone does not depend on the ledger being readable',
      () async {
        final h = harness();
        h.ledger.failReadsWith = 'offline';

        final r = await save(h.c, 'rd1', serialNo: '77');

        expect(r, isA<Success<void, String>>());
        expect(stored(h.deposits, 'rd1').serialNo, '77');
        expect(stored(h.deposits, 'rd1').installmentAmount, 1000);
      },
    );

    test(
      'editing an account that cannot be loaded is refused instead of saved blind',
      () async {
        final h = harness();

        final r = await save(h.c, 'no-such-account', amount: '2000');

        expect(r, isA<Failure<void, String>>());
        expect(errorOf(r), 'Recurring Deposit not found');
        expect(h.deposits.deposits.map((d) => d.id), [
          'rd1',
          'rd2',
        ], reason: 'an edit must never create a new account');
      },
    );
  });

  group('RDLedgerProjection.poVisitEntries', () {
    test(
      'orders visits newest-first after opening baseline and flags from-pocket & latest',
      () async {
        final rd = _deposit(
          'rd-visits',
          start: DateTime(2025, 11, 5),
          initialPaid: 2,
        );
        final visits = [
          RDPoDeposit(
            id: 'po-1',
            rdId: rd.id,
            depositedOn: DateTime(2026, 2, 18),
            installmentCount: 1,
            feePaid: 0,
            amount: 1000,
          ),
          RDPoDeposit(
            id: 'po-2',
            rdId: rd.id,
            depositedOn: DateTime(2026, 4, 18),
            installmentCount: 2,
            feePaid: 20,
            amount: 2020,
          ),
        ];
        final ledger = FakeRDLedgerRepository(
          transactions: {
            rd.id: [
              RDTransaction(
                id: 'tx-1',
                rdId: rd.id,
                amount: 2000,
                paidDate: DateTime(2026, 1, 10),
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
          poDeposits: {rd.id: visits},
        );
        addTearDown(ledger.dispose);

        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => _today),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [rd]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(ledger),
          ],
        );
        addTearDown(container.dispose);
        _keep(container, rd.id);
        final sub = container.listen(
          rdLedgerProjectionProvider(rd.id),
          (_, _) {},
        );
        addTearDown(sub.close);

        await container.read(recurringDepositByIdProvider(rd.id).future);
        final projection = await container.read(
          rdLedgerProjectionProvider(rd.id).future,
        );
        final entries = projection.poVisitEntries(visits);

        expect(entries, hasLength(2));
        expect(entries.first.deposit.id, 'po-2');
        expect(entries.first.startInstallmentNo, 4);
        expect(entries.first.endInstallmentNo, 5);
        expect(entries.first.unpaidFromPocketCount, 1);
        expect(entries.first.isLatest, isTrue);

        expect(entries.last.deposit.id, 'po-1');
        expect(entries.last.startInstallmentNo, 3);
        expect(entries.last.endInstallmentNo, 3);
        expect(entries.last.unpaidFromPocketCount, 0);
        expect(entries.last.isLatest, isFalse);
      },
    );

    test(
      'stale paidThroughNo in cached summary self-heals so prior arrears still stack',
      () {
        // Account started Jan 2026, initialPaidInstallments lowered to 0, but cached summary
        // still carries a stale paidThroughNo = 4 with no matching settled openItems.
        final deposit = _deposit('rd-stale', initialPaid: 0);
        final staleSummary = RDLedgerSummary(
          rdId: deposit.id,
          factsVersion: 0,
          projectedOn: _today,
          paidThroughNo: 4,
          depositedThroughNo: 4,
        );

        expect(staleSummary.effectivePaidThroughNo(deposit), 0);
        final priors = staleSummary.priorOpenInstallments(deposit, 4, _today);
        expect(priors.map((i) => i.installmentNo).toList(), [1, 2, 3]);
        expect(staleSummary.arrearsCountAsOf(deposit, _today), 4);

        final inst4 = staleSummary.installmentFor(deposit, 4, _today);
        final item = RDMonthlyOperationItem(
          deposit: deposit,
          installment: inst4,
          summary: staleSummary,
          priorOpen: priors,
        );
        expect(item.priorOverdueCount, 3);
        expect(item.arrearsMonthsAt(_today), 4);
        expect(
          item.stepTrackAt(_today),
          const RDHubTwoStepTrack(
            customer: RDCustomerOverdue(months: 4),
            po: RDPoStep.pending,
          ),
        );
        expect(
          item.captionAt(_today),
          isA<RDHubPendingChargesCaption>().having(
            (c) => c.priorOverdueCount,
            'priorOverdueCount',
            3,
          ),
        );
      },
    );

    test(
      'lowering initialPaidInstallments rebuilds summary from the saved deposit rather than stale stream state',
      () async {
        final rd = _deposit('rd-edit', initialPaid: 3).copyWith(termYears: 5);
        final h = _harness(deposits: [rd]);
        final c = h.container;
        _keepHub(c);
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();
        expect(h.ledger.summaryOf('rd-edit')?.paidThroughNo, 3);

        final res = await c
            .read(recurringDepositsControllerProvider.notifier)
            .saveRecurringDeposit(
              id: rd.id,
              serialNo: rd.serialNo,
              accountNo: rd.accountNo,
              installmentAmount: rd.installmentAmount.toString(),
              termYears: rd.termYears,
              termMonths: rd.termMonths,
              interestRate: rd.interestRate.toString(),
              customerId: rd.customerId,
              schemeType: rd.schemeType,
              startDate: rd.startDate,
              initialPaidInstallments: '0',
            );
        expect(res, isA<Success<void, String>>());
        await _settle();

        final updatedSummary = h.ledger.summaryOf('rd-edit');
        expect(updatedSummary?.paidThroughNo, 0);
        final updatedDeposit = rd.copyWith(initialPaidInstallments: 0);
        expect(
          updatedSummary?.priorOpenInstallments(updatedDeposit, 4, _today),
          hasLength(3),
        );
        expect(updatedSummary?.arrearsCountAsOf(updatedDeposit, _today), 4);
      },
    );

    test(
      'past-maturity active RDs stay visible on the live Hub while obligations remain, and hide when settled',
      () async {
        // _today is 20 Apr 2026. Both 60-month RDs started Mar 2021 (last installment #60 = Feb 2026;
        // Apr 2026 is rawNo = 62 > 60).
        final maturedPending = _deposit(
          'rd-matured-pending',
          start: DateTime(2021, 3, 10),
          initialPaid: 56, // #57..#60 unpaid (4 months pending)
        ).copyWith(termYears: 5);
        final maturedSettled = _deposit(
          'rd-matured-settled',
          start: DateTime(2021, 3, 10),
          initialPaid: 60, // fully settled
        ).copyWith(termYears: 5);
        final h = _harness(deposits: [maturedPending, maturedSettled]);
        final c = h.container;
        _keepHub(c);
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();

        final currentItems = await c.read(monthlyOperationItemsProvider.future);
        expect(currentItems.map((i) => i.deposit.id).toList(), [
          'rd-matured-pending',
        ]);
        final pendingItem = currentItems.single;
        expect(pendingItem.installmentNumber, 60);
        expect(pendingItem.priorOverdueCount, 3);
        expect(pendingItem.arrearsMonthsAt(_today), 4);
        expect(pendingItem.matchesLiveOverdue(_today), isTrue);

        // Stepping Paid to PO to a future month keeps the live desk invariant.
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 5, 1));
        await _settle();
        final afterStep = await c.read(monthlyOperationItemsProvider.future);
        expect(afterStep.map((i) => i.deposit.id).toList(), [
          'rd-matured-pending',
        ]);
      },
    );

    test(
      'prior in-hand PO deposits remain surfaced in captionAt when current month is unpaid',
      () async {
        // Customer paid #1..#3 (collected in hand, not deposited at PO yet); #4 is upcoming (due 30 Apr on 20 Apr).
        final rdInHand = _deposit('rd-in-hand', start: DateTime(2026, 1, 25));
        // Customer paid #1 (in hand, not deposited), missed #2..#3, and #4 is due 30 Apr.
        final rdMixed = _deposit('rd-mixed', start: DateTime(2026, 1, 25));
        final h = _harness(
          deposits: [rdInHand, rdMixed],
          transactions: {
            'rd-in-hand': [
              _tx('rd-in-hand', 't-in-hand', 3000, DateTime(2026, 1, 26)),
            ],
            'rd-mixed': [
              _tx('rd-mixed', 't-mixed', 1000, DateTime(2026, 1, 26)),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();

        final items = await c.read(monthlyOperationItemsProvider.future);
        final inHandItem = items.singleWhere(
          (i) => i.deposit.id == 'rd-in-hand',
        );
        expect(inHandItem.isCustomerPending, isTrue);
        expect(inHandItem.readyForPoCount, 3);
        expect(
          inHandItem.captionAt(_today),
          const RDHubReadyForPoCaption(count: 3),
        );

        final mixedItem = items.singleWhere((i) => i.deposit.id == 'rd-mixed');
        expect(mixedItem.isCustomerPending, isTrue);
        expect(mixedItem.readyForPoCount, 1);
        expect(mixedItem.priorOverdueCount, 2);
        expect(
          mixedItem.captionAt(_today),
          isA<RDHubPendingChargesCaption>()
              .having((c) => c.priorOverdueCount, 'priorOverdueCount', 2)
              .having((c) => c.readyForPoCount, 'readyForPoCount', 1),
        );
      },
    );

    test(
      'stale rd_ledger_summary triggers automatic ensureSummaries rebuild and globalAgentFloat falls back to pristine',
      () async {
        final rdStale = _deposit('rd-stale-flag', initialPaid: 0);
        final rdNew = _deposit(
          'rd-new-unbaked',
          initialPaid: 0,
        ).copyWith(openingReceivable: 1500);
        final h = _harness(deposits: [rdStale, rdNew]);
        final c = h.container;
        _keepHub(c);

        // Seed a stale summary for rdStale; leave rdNew with no summary at all.
        await h.ledger.upsertSummaries([
          RDLedgerSummary(
            rdId: rdStale.id,
            factsVersion: 0,
            projectedOn: _today,
            paidThroughNo: 3,
            depositedThroughNo: 3,
            isStale: true,
          ),
        ]);
        await _settle();

        // Even before ensureSummaries, globalAgentFloat includes rdNew via pristine fallback.
        final floatBefore = c.read(globalAgentFloatProvider);
        expect(floatBefore.receivableAmount, 1500);
        expect(floatBefore.arrearsAccounts, 2);

        // Missing-summary detector flags both the stale row and the absent row.
        final missing = await c.read(rdIdsMissingSummaryProvider.future);
        expect(missing, containsAll(['rd-stale-flag', 'rd-new-unbaked']));

        // ensureSummaries rebuilds both and clears isStale.
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();
        expect(h.ledger.summaryOf('rd-stale-flag')?.isStale, isFalse);
        expect(h.ledger.summaryOf('rd-stale-flag')?.paidThroughNo, 0);
        expect(
          h.ledger.summaryOf('rd-new-unbaked')?.openingReceivableLeft,
          1500,
        );
      },
    );

    test(
      'extension-coupled base terms are locked on both RD and OTD while extensions exist',
      () {
        final rdExt = DepositExtension(
          id: 'ext-rd-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2031, 1, 10),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        final rd = _deposit(
          'rd-ext',
        ).copyWith(termYears: 5, extensions: [rdExt]);
        expect(
          RecurringDeposit.validateUpdate(
            existing: rd,
            updated: rd.copyWith(startDate: DateTime(2026, 2, 10)),
            hasPayments: false,
          ),
          isA<Failure<void, String>>(),
        );
        expect(
          RecurringDeposit.validateUpdate(
            existing: rd,
            updated: rd.copyWith(accountNo: '0200011111'),
            hasPayments: false,
          ),
          isA<Success<void, String>>(),
        );

        final otdExt = DepositExtension(
          id: 'ext-otd-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2031, 1, 10),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 7.5,
        );
        final otd = OneTimeDeposit(
          id: 'otd-ext',
          principalAmount: 50000,
          termYears: 5,
          termMonths: 0,
          interestRate: 7.5,
          customerId: 'c1',
          schemeType: OneTimeSchemeType.timeDeposit,
          status: OneTimeDepositStatus.active,
          startDate: DateTime(2026, 1, 10),
          extensions: [otdExt],
        );
        expect(
          OneTimeDeposit.validateUpdate(
            existing: otd,
            updated: otd.copyWith(
              schemeType: OneTimeSchemeType.monthlyIncomeScheme,
            ),
          ),
          isA<Failure<void, String>>(),
        );
        expect(
          OneTimeDeposit.validateUpdate(
            existing: otd,
            updated: otd.copyWith(startDate: DateTime(2026, 2, 10)),
          ),
          isA<Failure<void, String>>(),
        );
        expect(
          OneTimeDeposit.validateUpdate(
            existing: otd,
            updated: otd.copyWith(accountNo: '0300011111'),
          ),
          isA<Success<void, String>>(),
        );
      },
    );

    test(
      'discontinued and withoutDeposits RDs surface agent float in Hub and globalAgentFloat without inflating arrears',
      () async {
        final discReceivable = _deposit('rd-disc-rec', initialPaid: 1).copyWith(
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: DateTime(2026, 3, 20),
        );
        final discClean = _deposit('rd-disc-clean', initialPaid: 2).copyWith(
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: DateTime(2026, 3, 20),
        );
        final noDepInHand = _deposit('rd-nodep-hand', initialPaid: 1).copyWith(
          extensions: [
            DepositExtension(
              id: 'ext-nodep',
              extensionNo: 1,
              extendedFromDate: DateTime(2027, 1, 10),
              addedYears: 5,
              addedMonths: 0,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withoutDeposits,
            ),
          ],
        );

        final h = _harness(
          deposits: [discReceivable, discClean, noDepInHand],
          poDeposits: {
            // Agent paid month #2 from pocket before discontinuation -> ₹1,000 receivable.
            'rd-disc-rec': [
              RDPoDeposit(
                id: 'po-disc-rec',
                rdId: 'rd-disc-rec',
                depositedOn: DateTime(2026, 2, 10),
                installmentCount: 1,
                amount: 1000,
              ),
            ],
          },
          transactions: {
            // Customer paid month #2 in cash, not deposited at PO yet -> ₹1,000 in hand.
            'rd-nodep-hand': [
              _tx('rd-nodep-hand', 'tx-nodep', 1000, DateTime(2026, 2, 10)),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        await c.read(recurringDepositsControllerProvider.future);
        await c.read(rdLedgerSummariesProvider.future);
        await c.read(rDLedgerControllerProvider.notifier).rebuildSummaries([
          discReceivable,
          discClean,
          noDepInHand,
        ]);
        await _settle();

        final float = c.read(globalAgentFloatProvider);
        expect(float.receivableAmount, 1000);
        expect(float.receivableAccounts, 1);
        expect(float.cashInHandTotal, 1000);
        expect(float.cashInHandAccounts, 1);
        expect(
          float.arrearsAccounts,
          0,
          reason:
              'discontinued and withoutDeposits RDs must not inflate arrears badge',
        );

        final items = await c.read(monthlyOperationItemsProvider.future);
        expect(
          items.map((i) => i.deposit.id).toSet(),
          {'rd-disc-rec', 'rd-nodep-hand'},
          reason:
              'discontinued RD without float stays hidden; float-bearing ones stay visible',
        );
        final recItem = items.singleWhere((i) => i.deposit.id == 'rd-disc-rec');
        expect(recItem.hasReceivable, isTrue);
        expect(recItem.installmentNumber, 2);

        final handItem = items.singleWhere(
          (i) => i.deposit.id == 'rd-nodep-hand',
        );
        expect(handItem.hasReadyForPo, isTrue);
        expect(handItem.installmentNumber, 2);
      },
    );

    test(
      'discontinued RD with openingReceivable anchors past baseline so Collect remains available',
      () async {
        final discOpeningRec = _deposit('rd-disc-open-rec', initialPaid: 2)
            .copyWith(
              openingReceivable: 2500,
              status: RecurringDepositStatus.discontinued,
              discontinuedAt: DateTime(2026, 3, 20),
            );
        final h = _harness(deposits: [discOpeningRec]);
        final c = h.container;
        _keepHub(c);

        final items = await c.read(monthlyOperationItemsProvider.future);
        final item = items.single;
        expect(item.installmentNumber, 3);
        expect(item.installment.isOpeningBaseline, isFalse);
        expect(item.isCustomerPending, isTrue);
        expect(item.hasReceivable, isTrue);
        expect(item.receivableAmount, 2500);
      },
    );

    test(
      'prior from-pocket receivable is flagged in RDHubPendingChargesCaption when current month is unpaid',
      () async {
        final rd = _deposit('rd-prior-rec', start: DateTime(2026, 1, 25));
        final h = _harness(
          deposits: [rd],
          poDeposits: {
            'rd-prior-rec': [
              RDPoDeposit(
                id: 'po-prior-rec',
                rdId: 'rd-prior-rec',
                depositedOn: DateTime(2026, 3, 10),
                installmentCount: 3,
                amount: 3000,
              ),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();

        final item = (await c.read(
          monthlyOperationItemsProvider.future,
        )).single;
        expect(item.hasReceivable, isTrue);
        expect(item.priorOverdueCount, 3);
        expect(
          item.captionAt(_today),
          isA<RDHubPendingChargesCaption>()
              .having((cap) => cap.priorOverdueCount, 'priorOverdueCount', 3)
              .having((cap) => cap.hasReceivable, 'hasReceivable', isTrue),
        );
      },
    );

    test(
      'partial collection on an arrear account (e.g. ₹2,000 of ₹2,040) increments current-month In hand KPI and filter even when readyForPoCount is 0',
      () async {
        // ₹2,000/mo RD started Jan 5, #1 deposited; on Apr 20, #2 (Feb, 2 mos late -> ₹40 fee,
        // due ₹2,040), #3 (Mar, 1 mo late -> ₹20 fee, due ₹2,020), #4 (Apr, 1 mo late -> ₹20 fee,
        // due ₹2,020). Collecting ₹2,000 leaves ₹40 unpaid on #2 so readyForPoCount == 0 while
        // summary.cashInHand == 2000.
        final rd = _deposit(
          'rd-partial-arrear',
          start: DateTime(2026, 1, 5),
          initialPaid: 1,
        ).copyWith(installmentAmount: 2000);
        final h = _harness(deposits: [rd]);
        final c = h.container;
        _keepHub(c);
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 4, 1));
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();

        final beforeKpi = c.read(monthlyOperationsKpiProvider);
        expect(beforeKpi.inHandAmount, 0);
        expect(beforeKpi.inHandCount, 0);
        expect(beforeKpi.overdueAmount, 6080);

        final res = await c
            .read(rDLedgerControllerProvider.notifier)
            .recordPayment((
              rdId: rd.id,
              transactionId: null,
              amount: 2000,
              paidDate: _today,
              paymentMode: RDPaymentMode.cash,
            ));
        expect(res, isA<Success<void, String>>());
        await _settle();
        c.invalidate(monthlyOperationItemsProvider);
        await c.read(monthlyOperationItemsProvider.future);

        final item = (await c.read(
          monthlyOperationItemsProvider.future,
        )).single;
        expect(item.readyForPoCount, 0);
        expect(item.summary.cashInHand, 2000);
        expect(item.hasCashInHand, isTrue);
        expect(
          item.captionAt(_today),
          isA<RDHubPendingChargesCaption>().having(
            (cap) => cap.partialCashInHand,
            'partialCashInHand',
            2000,
          ),
        );

        final afterKpi = c.read(monthlyOperationsKpiProvider);
        expect(afterKpi.inHandAmount, 2000);
        expect(afterKpi.inHandCount, 1);
        expect(afterKpi.overdueAmount, 4080);

        c.read(rDHubFiltersProvider.notifier).setStatus(RDMonthlyFilter.inHand);
        final filtered = await c.read(filteredMonthlyOperationsProvider.future);
        expect(filtered.map((i) => i.deposit.id).toList(), [rd.id]);
      },
    );

    test(
      'stepping Paid to PO month updates only Paid to PO (resets to ₹0 on quiet months) while all 5 Live KPIs stay invariant and In hand buckets filter 1-to-1',
      () async {
        // rd1: Jan..Mar deposited in Mar (₹3,000); Apr collected in Cash (₹1,000 in hand).
        final rd1 = _deposit('rd-cash-apr', serial: '1');
        // rd2: Jan..Mar deposited in Mar; Apr deposited from pocket in Apr (₹1,000 receivable, ₹1,000 Paid to PO in Apr).
        final rd2 = _deposit('rd-rec-apr', serial: '2');
        // rd3: Unpaid Jan..Apr + ₹500 opening receivable (overdue + receivable).
        final rd3 = _deposit(
          'rd-arrears-open',
          serial: '3',
        ).copyWith(openingReceivable: 500);
        // rd4: Paid in advance through May (#1..#5) via UPI (#1..#4 deposited in Apr, #5 ₹1,000 in UPI).
        final rd4 = _deposit('rd-upi-adv', serial: '4');
        // rd5: Paid #1..#4 via Cheque (not deposited yet -> ₹4,000 in Cheque).
        final rd5 = _deposit('rd-chq-hand', serial: '5');
        // rd6: Paid #1..#4 via Bank Transfer (not deposited yet -> ₹4,000 in Bank).
        final rd6 = _deposit('rd-bank-hand', serial: '6');

        final h = _harness(
          deposits: [rd1, rd2, rd3, rd4, rd5, rd6],
          transactions: {
            rd1.id: [_tx(rd1.id, 't1', 4000, DateTime(2026, 1, 5))],
            rd2.id: [_tx(rd2.id, 't2', 3000, DateTime(2026, 1, 5))],
            rd4.id: [
              RDTransaction(
                id: 't4',
                rdId: rd4.id,
                paidDate: DateTime(2026, 1, 5),
                amount: 5000,
                paymentMode: RDPaymentMode.upi,
              ),
            ],
            rd5.id: [
              RDTransaction(
                id: 't5',
                rdId: rd5.id,
                paidDate: DateTime(2026, 1, 5),
                amount: 4000,
                paymentMode: RDPaymentMode.cheque,
              ),
            ],
            rd6.id: [
              RDTransaction(
                id: 't6',
                rdId: rd6.id,
                paidDate: DateTime(2026, 1, 5),
                amount: 4000,
                paymentMode: RDPaymentMode.bankTransfer,
              ),
            ],
          },
          poDeposits: {
            rd1.id: [
              RDPoDeposit(
                id: 'p1',
                rdId: rd1.id,
                depositedOn: DateTime(2026, 3, 10),
                installmentCount: 3,
              ),
            ],
            rd2.id: [
              RDPoDeposit(
                id: 'p2-mar',
                rdId: rd2.id,
                depositedOn: DateTime(2026, 3, 10),
                installmentCount: 3,
              ),
              RDPoDeposit(
                id: 'p2-apr',
                rdId: rd2.id,
                depositedOn: DateTime(2026, 4, 10),
                installmentCount: 1,
              ),
            ],
            rd4.id: [
              RDPoDeposit(
                id: 'p4-apr',
                rdId: rd4.id,
                depositedOn: DateTime(2026, 4, 10),
                installmentCount: 4,
              ),
            ],
          },
        );
        final c = h.container;
        _keepHub(c);
        await c
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries();
        await _settle();

        // Apr 2026: Paid to PO = rd2 (₹1,000) + rd4 (₹4,060) = ₹5,060 across 2 accounts.
        await c.read(monthlyOperationItemsProvider.future);
        final aprKpi = c.read(monthlyOperationsKpiProvider);
        final aprPo = c.read(paidToPoMonthSummaryProvider);
        expect(aprKpi.inHandCount, 4);
        expect(aprKpi.inHandAmountFor(RDPaymentMode.cash), 1000);
        expect(aprKpi.inHandCountFor(RDPaymentMode.cash), 1);
        expect(aprKpi.inHandAmountFor(RDPaymentMode.upi), 1000);
        expect(aprKpi.inHandCountFor(RDPaymentMode.upi), 1);
        expect(aprKpi.inHandAmountFor(RDPaymentMode.bankTransfer), 4000);
        expect(aprKpi.inHandCountFor(RDPaymentMode.bankTransfer), 1);
        expect(aprKpi.inHandAmountFor(RDPaymentMode.cheque), 4000);
        expect(aprKpi.inHandCountFor(RDPaymentMode.cheque), 1);
        expect(aprKpi.inHandAmount, 10000);
        expect(aprPo.accountCount, 2);
        // rd2 #4 (₹1,000) + rd4 #1..#4 deposited Apr 10 (₹4,000 + ₹30 + ₹20 + ₹10 PO fees = ₹4,060).
        expect(aprPo.amount, 5060);

        // Verify In hand mode filters match 1-to-1 and auto-clear when leaving In hand.
        final f = c.read(rDHubFiltersProvider.notifier);
        f.setStatus(RDMonthlyFilter.inHand);
        f.setInHandMode(RDPaymentMode.cash);
        expect(
          (await c.read(
            filteredMonthlyOperationsProvider.future,
          )).map((i) => i.deposit.id),
          [rd1.id],
        );
        f.setInHandMode(RDPaymentMode.upi);
        expect(
          (await c.read(
            filteredMonthlyOperationsProvider.future,
          )).map((i) => i.deposit.id),
          [rd4.id],
        );
        f.setInHandMode(RDPaymentMode.bankTransfer);
        expect(
          (await c.read(
            filteredMonthlyOperationsProvider.future,
          )).map((i) => i.deposit.id),
          [rd6.id],
        );
        f.setInHandMode(RDPaymentMode.cheque);
        expect(
          (await c.read(
            filteredMonthlyOperationsProvider.future,
          )).map((i) => i.deposit.id),
          [rd5.id],
        );
        f.setStatus(RDMonthlyFilter.all);
        expect(c.read(rDHubFiltersProvider).inHandMode, isNull);

        // Step Paid to PO to Mar 2026: rd1 (₹3,000 + ₹30 PO fees) + rd2 (₹3,000 + ₹30 PO fees) = ₹6,060.
        // All 5 Live KPIs must remain 100% identical to Apr!
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 3, 1));
        final marKpi = c.read(monthlyOperationsKpiProvider);
        final marPo = c.read(paidToPoMonthSummaryProvider);
        expect(marPo.accountCount, 2);
        expect(marPo.amount, 6060);
        expect(marKpi, aprKpi);

        // Step Paid to PO to May 2026 (no PO visits): Paid to PO resets cleanly to ₹0 / 0 accounts.
        c.read(rDHubMonthProvider.notifier).setMonth(DateTime(2026, 5, 1));
        final mayKpi = c.read(monthlyOperationsKpiProvider);
        final mayPo = c.read(paidToPoMonthSummaryProvider);
        expect(mayPo.accountCount, 0);
        expect(mayPo.amount, 0);
        expect(mayKpi, aprKpi);
      },
    );
  });
}
