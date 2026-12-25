import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_facts.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projector.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposits_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_cash_transfer_sheet.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_deposit_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ControllableTransferRepo implements AgentCashTransferRepository {
  _ControllableTransferRepo(this._inner);

  final FakeAgentCashTransferRepository _inner;
  bool failNextSave = false;
  bool failNextDelete = false;
  final List<String> savedIds = [];

  @override
  Stream<Result<List<AgentCashTransfer>, String>> watchTransfers() =>
      _inner.watchTransfers();

  @override
  Future<Result<void, String>> saveTransfer(AgentCashTransfer transfer) async {
    savedIds.add(transfer.id);
    if (failNextSave) {
      failNextSave = false;
      return const Failure('Temporary network error');
    }
    return _inner.saveTransfer(transfer);
  }

  @override
  Future<Result<void, String>> deleteTransfer(String id) async {
    if (failNextDelete) {
      failNextDelete = false;
      return const Failure('Offline');
    }
    return _inner.deleteTransfer(id);
  }
}

RecurringDeposit _rd({
  required String id,
  required double amount,
  required DateTime startDate,
}) => RecurringDeposit(
  id: id,
  customerId: 'c-$id',
  schemeType: RecurringSchemeType.recurringDeposit,
  installmentAmount: amount,
  termYears: 5,
  termMonths: 0,
  interestRate: 6.7,
  startDate: startDate,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  final today = DateTime(2026, 12, 20);
  final start = DateTime(2026, 12, 5);

  group('AgentCashTransfer.create', () {
    test('rejects same source and destination bucket', () {
      final result = AgentCashTransfer.create(
        id: 't1',
        fromBucket: RDCustodyBucket.cash,
        toBucket: RDCustodyBucket.cash,
        amount: 500,
        transferredOn: today,
      );
      expect(result, isA<Failure<AgentCashTransfer, String>>());
    });

    test('rejects zero or negative amount', () {
      final zero = AgentCashTransfer.create(
        id: 't1',
        fromBucket: RDCustodyBucket.bank,
        toBucket: RDCustodyBucket.cash,
        amount: 0,
        transferredOn: today,
      );
      final neg = AgentCashTransfer.create(
        id: 't2',
        fromBucket: RDCustodyBucket.bank,
        toBucket: RDCustodyBucket.cash,
        amount: -100,
        transferredOn: today,
      );
      expect(zero, isA<Failure<AgentCashTransfer, String>>());
      expect(neg, isA<Failure<AgentCashTransfer, String>>());
    });

    test('trims blank notes to null and normalizes date', () {
      final result = AgentCashTransfer.create(
        id: 't1',
        fromBucket: RDCustodyBucket.bank,
        toBucket: RDCustodyBucket.cash,
        amount: 2500,
        transferredOn: DateTime(2026, 12, 20, 15, 30),
        notes: '   ',
      );
      expect(result, isA<Success<AgentCashTransfer, String>>());
      final tr = (result as Success<AgentCashTransfer, String>).value;
      expect(tr.notes, isNull);
      expect(tr.transferredOn, DateTime(2026, 12, 20));
      expect(tr.deltaPaiseFor(RDCustodyBucket.cash), 250000);
      expect(tr.deltaPaiseFor(RDCustodyBucket.bank), -250000);
      expect(tr.deltaPaiseFor(RDCustodyBucket.cheque), 0);
    });
  });

  group('RDLedgerProjector + RDCustodySummary cross-funding & transfers', () {
    const projector = RDLedgerProjector.standard;

    test(
      '5-day walkthrough: Cash + UPI, PO cross-funding from bag, rounded ATM withdrawal',
      () {
        final rdA = _rd(id: 'rd-a', amount: 2000, startDate: start);
        final rdB = _rd(id: 'rd-b', amount: 1250, startDate: start);
        final rdC = _rd(id: 'rd-c', amount: 1500, startDate: start);

        // Day 1: Cust A pays 2000 Cash, Cust B pays 1250 UPI.
        final sumA = projector
            .project(
              RDLedgerFacts(
                deposit: rdA,
                transactions: [
                  RDTransaction(
                    id: 'tx-a1',
                    rdId: rdA.id,
                    paidDate: DateTime(2026, 12, 10),
                    amount: 2000,
                    paymentMode: RDPaymentMode.cash,
                  ),
                ],
              ),
              asOf: today,
            )
            .summary;

        // Day 2: Cust B (UPI) is deposited at PO using Cash from the bag (cross-funding).
        final sumB = projector
            .project(
              RDLedgerFacts(
                deposit: rdB,
                transactions: [
                  RDTransaction(
                    id: 'tx-b1',
                    rdId: rdB.id,
                    paidDate: DateTime(2026, 12, 10),
                    amount: 1250,
                    paymentMode: RDPaymentMode.upi,
                  ),
                ],
                poDeposits: [
                  RDPoDeposit(
                    id: 'po-b1',
                    rdId: rdB.id,
                    depositedOn: DateTime(2026, 12, 11),
                    installmentCount: 1,
                    amount: 1250,
                    paymentMode: RDPaymentMode.cash,
                  ),
                ],
              ),
              asOf: today,
            )
            .summary;

        expect(sumB.cashInHand, 0);
        expect(sumB.custodyDeltaCash, -1250);
        expect(sumB.custodyDeltaBank, 1250);
        expect(sumB.custodyDeltaCheque, 0);

        // Day 3: Cust C pays 1500 UPI.
        final sumC = projector
            .project(
              RDLedgerFacts(
                deposit: rdC,
                transactions: [
                  RDTransaction(
                    id: 'tx-c1',
                    rdId: rdC.id,
                    paidDate: DateTime(2026, 12, 12),
                    amount: 1500,
                    paymentMode: RDPaymentMode.upi,
                  ),
                ],
              ),
              asOf: today,
            )
            .summary;

        final beforeAtm = RDCustodySummary.compute(
          summaries: [sumA, sumB, sumC],
          transfers: const [],
        );
        expect(beforeAtm.cashBag, 750);
        expect(beforeAtm.inBank, 2750);
        expect(beforeAtm.cheques, 0);
        expect(beforeAtm.total, 3500);
        expect(RDCustodySummary.roundDownAtmSuggestion(beforeAtm.inBank), 2500);

        // Day 5: Agent withdraws 2500 (₹500 ATM multiple) from Bank -> Cash bag.
        final withdrawal = AgentCashTransfer(
          id: 'tr-1',
          fromBucket: RDCustodyBucket.bank,
          toBucket: RDCustodyBucket.cash,
          amount: 2500,
          transferredOn: DateTime(2026, 12, 14),
          notes: 'ATM',
        );

        final afterAtm = RDCustodySummary.compute(
          summaries: [sumA, sumB, sumC],
          transfers: [withdrawal],
        );
        expect(afterAtm.cashBag, 3250);
        expect(afterAtm.inBank, 250);
        expect(afterAtm.total, 3500);

        // Bidirectional swap: friend asks for 1000 cash and sends UPI (Cash -> Bank).
        final swap = AgentCashTransfer(
          id: 'tr-2',
          fromBucket: RDCustodyBucket.cash,
          toBucket: RDCustodyBucket.bank,
          amount: 1000,
          transferredOn: DateTime(2026, 12, 15),
        );
        final afterSwap = RDCustodySummary.compute(
          summaries: [sumA, sumB, sumC],
          transfers: [withdrawal, swap],
        );
        expect(afterSwap.cashBag, 2250);
        expect(afterSwap.inBank, 1250);
        expect(afterSwap.total, 3500);
      },
    );

    test(
      'legacy PO deposit with null paymentMode creates zero custody drift',
      () {
        final rd = _rd(id: 'rd-legacy', amount: 1000, startDate: start);
        final sum = projector
            .project(
              RDLedgerFacts(
                deposit: rd,
                transactions: [
                  RDTransaction(
                    id: 'tx-1',
                    rdId: rd.id,
                    paidDate: DateTime(2026, 12, 10),
                    amount: 1000,
                    paymentMode: RDPaymentMode.upi,
                  ),
                ],
                poDeposits: [
                  RDPoDeposit(
                    id: 'po-1',
                    rdId: rd.id,
                    depositedOn: DateTime(2026, 12, 11),
                    installmentCount: 1,
                    amount: 1000,
                  ),
                ],
              ),
              asOf: today,
            )
            .summary;

        expect(sum.custodyDeltaCash, 0);
        expect(sum.custodyDeltaBank, 0);
        expect(sum.custodyDeltaCheque, 0);
      },
    );

    test(
      'repayment of fronted-from-pocket month after PO deposit does not alter custody',
      () {
        final rd = _rd(id: 'rd-front', amount: 1000, startDate: start);
        final sum = projector
            .project(
              RDLedgerFacts(
                deposit: rd,
                poDeposits: [
                  RDPoDeposit(
                    id: 'po-front',
                    rdId: rd.id,
                    depositedOn: DateTime(2026, 12, 10),
                    installmentCount: 1,
                    amount: 1000,
                    paymentMode: RDPaymentMode.cash,
                  ),
                ],
                transactions: [
                  RDTransaction(
                    id: 'tx-repay',
                    rdId: rd.id,
                    paidDate: DateTime(2026, 12, 15),
                    amount: 1000,
                    paymentMode: RDPaymentMode.upi,
                  ),
                ],
              ),
              asOf: today,
            )
            .summary;

        expect(sum.custodyDeltaCash, 0);
        expect(sum.custodyDeltaBank, 0);
        expect(sum.custodyDeltaCheque, 0);
      },
    );

    test(
      'over-withdrawal produces signed negative inBank while preserving total',
      () {
        final sum = RDLedgerSummary(
          rdId: 'r1',
          factsVersion: 1,
          projectedOn: today,
          cashInHandCash: 1000,
          cashInHandDigital: 1750,
        );
        final overWithdrawal = AgentCashTransfer(
          id: 'tr-over',
          fromBucket: RDCustodyBucket.bank,
          toBucket: RDCustodyBucket.cash,
          amount: 2000,
          transferredOn: today,
        );
        final custody = RDCustodySummary.compute(
          summaries: [sum],
          transfers: [overWithdrawal],
        );
        expect(custody.cashBag, 3000);
        expect(custody.inBank, -250);
        expect(custody.total, 2750);
      },
    );

    test(
      'roundDownAtmSuggestion handles exact multiples and small amounts',
      () {
        expect(RDCustodySummary.roundDownAtmSuggestion(2500), isNull);
        expect(RDCustodySummary.roundDownAtmSuggestion(450), isNull);
        expect(RDCustodySummary.roundDownAtmSuggestion(500), isNull);
        expect(RDCustodySummary.roundDownAtmSuggestion(1750), 1500);
      },
    );
  });

  group('RDCashTransferSheet widget', () {
    testWidgets(
      'prefills In bank, offers ₹500 ATM chip, saves transfer, and renders at 2.0x text without overflow',
      (tester) async {
        final fakeRepo = FakeAgentCashTransferRepository();
        addTearDown(fakeRepo.dispose);

        final summaries = <String, RDLedgerSummary>{
          'rd-1': RDLedgerSummary(
            rdId: 'rd-1',
            factsVersion: 1,
            projectedOn: today,
            cashInHandCash: 750,
            cashInHandDigital: 2750,
          ),
        };

        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              agentCashTransferRepositoryProvider.overrideWithValue(fakeRepo),
              rdLedgerSummariesProvider.overrideWith(
                (_) => Stream.value(summaries),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(2.0)),
                  child: AppExpressiveTheme(child: child!),
                ),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: ElevatedButton(
                        onPressed: () => showRDCashTransferSheet(context),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        // Prefilled with 2750 and offers ₹2,500 (ATM) suggestion chip.
        expect(find.text('2750'), findsOneWidget);
        expect(find.text('₹2,500 (ATM)'), findsOneWidget);

        await tester.ensureVisible(find.text('₹2,500 (ATM)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('₹2,500 (ATM)'));
        await tester.pumpAndSettle();
        expect(find.text('2500'), findsOneWidget);

        // Contextual primary action shows target bucket and amount.
        final submitLabel = t.recurringDeposits.custody.moveAmountTo(
          amount: '₹2,500',
          bucket: t.enums.rdCustodyBucket['cash']!,
        );
        expect(find.text(submitLabel), findsOneWidget);

        // Submit the transfer.
        await tester.tap(find.text(submitLabel));
        await tester.pumpAndSettle();

        final saved = await fakeRepo.watchTransfers().first;
        expect(saved, isA<Success<List<AgentCashTransfer>, String>>());
        final list = (saved as Success<List<AgentCashTransfer>, String>).value;
        expect(list, hasLength(1));
        expect(list.first.fromBucket, RDCustodyBucket.bank);
        expect(list.first.toBucket, RDCustodyBucket.cash);
        expect(list.first.amount, 2500);
      },
    );

    testWidgets('swap button flips From/To baskets bidirectionally', (
      tester,
    ) async {
      final fakeRepo = FakeAgentCashTransferRepository();
      addTearDown(fakeRepo.dispose);

      final summaries = <String, RDLedgerSummary>{
        'rd-1': RDLedgerSummary(
          rdId: 'rd-1',
          factsVersion: 1,
          projectedOn: today,
          cashInHandCash: 3000,
          cashInHandDigital: 1500,
        ),
      };

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            agentCashTransferRepositoryProvider.overrideWithValue(fakeRepo),
            rdLedgerSummariesProvider.overrideWith(
              (_) => Stream.value(summaries),
            ),
          ],
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => AppExpressiveTheme(child: child!),
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () => showRDCashTransferSheet(context),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          t.recurringDeposits.custody.fromBucket(
            bucket: t.enums.rdCustodyBucket['bank']!,
          ),
        ),
        findsOneWidget,
      );

      // Tap swap -> flips to Cash bag -> In bank.
      await tester.tap(find.byKey(const ValueKey('cash_transfer_swap_button')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          t.recurringDeposits.custody.fromBucket(
            bucket: t.enums.rdCustodyBucket['cash']!,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          t.recurringDeposits.custody.toBucket(
            bucket: t.enums.rdCustodyBucket['bank']!,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'supports editing, Cancel edit, idempotent retry ID, and preserves edit state when delete fails',
      (tester) async {
        final inner = FakeAgentCashTransferRepository(
          initial: [
            AgentCashTransfer(
              id: 'tr-existing',
              fromBucket: RDCustodyBucket.bank,
              toBucket: RDCustodyBucket.cash,
              amount: 1500,
              transferredOn: today,
              notes: 'SBI ATM',
            ),
          ],
        );
        addTearDown(inner.dispose);
        final repo = _ControllableTransferRepo(inner);

        final summaries = <String, RDLedgerSummary>{
          'rd-1': RDLedgerSummary(
            rdId: 'rd-1',
            factsVersion: 1,
            projectedOn: today,
            cashInHandCash: 500,
            cashInHandDigital: 3000,
          ),
        };

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              agentCashTransferRepositoryProvider.overrideWithValue(repo),
              rdLedgerSummariesProvider.overrideWith(
                (_) => Stream.value(summaries),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => AppExpressiveTheme(child: child!),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: ElevatedButton(
                        onPressed: () => showRDCashTransferSheet(context),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        // 1. Idempotent retry on new transfer: fail first save, retry succeeds with same UUID.
        repo.failNextSave = true;
        final submitLabel = t.recurringDeposits.custody.moveAmountTo(
          amount: '₹1,500',
          bucket: t.enums.rdCustodyBucket['cash']!,
        );
        await tester.tap(find.text(submitLabel));
        await tester.pumpAndSettle();
        expect(repo.savedIds, hasLength(1));

        // Sheet stays open after Failure; tapping submit again reuses the exact same UUID.
        await tester.tap(find.text(submitLabel));
        await tester.pumpAndSettle();
        expect(repo.savedIds, hasLength(2));
        expect(repo.savedIds[0], repo.savedIds[1]);

        // Allow the success SnackBar to clear before reopening the sheet.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Reopen sheet to test Edit, Cancel edit, and Delete (failure then success).
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final editBtn = find.byTooltip(t.common.edit).first;
        await tester.ensureVisible(editBtn);
        await tester.pumpAndSettle();
        await tester.tap(editBtn);
        await tester.pumpAndSettle();

        expect(
          find.text(t.recurringDeposits.custody.editTitle),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('cash_transfer_cancel_edit_button')),
          findsOneWidget,
        );

        // Cancel edit exits edit mode without closing the sheet.
        await tester.tap(
          find.byKey(const ValueKey('cash_transfer_cancel_edit_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.recurringDeposits.custody.title), findsOneWidget);

        // Re-enter edit mode on the existing transfer and attempt a failing delete.
        await tester.ensureVisible(find.byTooltip(t.common.edit).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(t.common.edit).first);
        await tester.pumpAndSettle();

        repo.failNextDelete = true;
        final deleteBtn = find.byTooltip(t.common.delete).first;
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.common.delete));
        await tester.pumpAndSettle();

        // Failed delete must preserve edit mode.
        expect(
          find.text(t.recurringDeposits.custody.editTitle),
          findsOneWidget,
        );

        // Retry delete (now succeeds) -> exits edit mode cleanly.
        await tester.ensureVisible(find.byTooltip(t.common.delete).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(t.common.delete).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.common.delete));
        await tester.pumpAndSettle();

        expect(find.text(t.recurringDeposits.custody.title), findsOneWidget);
      },
    );

    testWidgets(
      'manual typing guards against Realtime prefill clobber and blocks multi-dot decimals',
      (tester) async {
        final fakeRepo = FakeAgentCashTransferRepository();
        addTearDown(fakeRepo.dispose);
        final summaryController =
            StreamController<Map<String, RDLedgerSummary>>.broadcast();
        addTearDown(summaryController.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              agentCashTransferRepositoryProvider.overrideWithValue(fakeRepo),
              rdLedgerSummariesProvider.overrideWith(
                (_) => summaryController.stream,
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => AppExpressiveTheme(child: child!),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: ElevatedButton(
                        onPressed: () => showRDCashTransferSheet(context),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        summaryController.add({
          'rd-1': RDLedgerSummary(
            rdId: 'rd-1',
            factsVersion: 1,
            projectedOn: today,
            cashInHandCash: 3000,
          ),
        });
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        // Starts in Cash bag -> Bank since inBank is 0.
        final amountField = find.byKey(
          const ValueKey('cash_transfer_amount_field'),
        );
        await tester.enterText(amountField, '12.34');
        await tester.pumpAndSettle();

        // Trying to type a second dot is rejected by the currency input formatter.
        await tester.enterText(amountField, '12.34.56');
        await tester.pumpAndSettle();
        expect(find.text('12.34'), findsOneWidget);

        // Background Realtime update brings inBank > 0: must NOT clobber user input or direction.
        summaryController.add({
          'rd-1': RDLedgerSummary(
            rdId: 'rd-1',
            factsVersion: 2,
            projectedOn: today,
            cashInHandCash: 3000,
            cashInHandDigital: 2500,
          ),
        });
        await tester.pumpAndSettle();

        expect(find.text('12.34'), findsOneWidget);
        expect(
          find.text(
            t.recurringDeposits.custody.fromBucket(
              bucket: t.enums.rdCustodyBucket['cash']!,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'cheque transfer swaps symmetrically between Cheque and Bank without silent fallback',
      (tester) async {
        final fakeRepo = FakeAgentCashTransferRepository();
        addTearDown(fakeRepo.dispose);

        final summaries = <String, RDLedgerSummary>{
          'rd-1': RDLedgerSummary(
            rdId: 'rd-1',
            factsVersion: 1,
            projectedOn: today,
            cashInHandCash: 1000,
            cashInHandDigital: 2000,
            cashInHandCheque: 1500,
          ),
        };

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              agentCashTransferRepositoryProvider.overrideWithValue(fakeRepo),
              rdLedgerSummariesProvider.overrideWith(
                (_) => Stream.value(summaries),
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => AppExpressiveTheme(child: child!),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: ElevatedButton(
                        onPressed: () => showRDCashTransferSheet(context),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final chequeToBank = t.recurringDeposits.custody.direction(
          from: t.enums.rdCustodyBucket['cheque']!,
          to: t.enums.rdCustodyBucket['bank']!,
        );
        await tester.tap(find.text(chequeToBank));
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.custody.fromBucket(
              bucket: t.enums.rdCustodyBucket['cheque']!,
            ),
          ),
          findsOneWidget,
        );

        // Tapping swap flips Cheque -> Bank symmetrically to Bank -> Cheque.
        await tester.tap(
          find.byKey(const ValueKey('cash_transfer_swap_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.custody.fromBucket(
              bucket: t.enums.rdCustodyBucket['bank']!,
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            t.recurringDeposits.custody.toBucket(
              bucket: t.enums.rdCustodyBucket['cheque']!,
            ),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('RDDepositSheet PO payment mode & cross-funding', () {
    testWidgets(
      'defaults Paid at PO via to Cash and persists selected PO payment mode',
      (tester) async {
        final rd = _rd(id: 'rd-po-mode', amount: 1000, startDate: start);
        final ledgerRepo = FakeRDLedgerRepository(
          transactions: {
            rd.id: [
              RDTransaction(
                id: 'tx-upi-1',
                rdId: rd.id,
                paidDate: DateTime(2026, 12, 10),
                amount: 1000,
                paymentMode: RDPaymentMode.upi,
              ),
            ],
          },
        );
        addTearDown(ledgerRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [rd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => AppExpressiveTheme(child: child!),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: ElevatedButton(
                        onPressed: () => showRDDepositSheet(
                          context,
                          rdId: rd.id,
                          initialCount: 1,
                        ),
                        child: const Text('Deposit'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Deposit'));
        await tester.pumpAndSettle();

        expect(
          find.text(t.recurringDeposits.custody.depositPaidVia),
          findsOneWidget,
        );

        // Submit with default Cash mode (cross-funding UPI collection from Cash bag).
        await tester.tap(
          find.text(t.recurringDeposits.ledger.depositSubmit(n: '1')).last,
        );
        await tester.pumpAndSettle();

        final deposits = ledgerRepo.poDepositsOf(rd.id);
        expect(deposits, hasLength(1));
        expect(deposits.first.paymentMode, RDPaymentMode.cash);

        final summary = ledgerRepo.summaryOf(rd.id);
        expect(summary?.custodyDeltaCash, -1000);
        expect(summary?.custodyDeltaBank, 1000);
      },
    );
  });

  group('Monthly Hub ShellAppBar & Custody strip integration', () {
    testWidgets(
      'ShellAppBar Transfer button shows only in Monthly Hub, opens Transfer sheet, and Custody strip renders Cheques without overflow at 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 800 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final source = FakeDataSource();
        final firstRdId = source.recurringDeposits.first.id;
        final chequeTx = RDTransaction(
          id: 'tx-cheque-hub',
          rdId: firstRdId,
          paidDate: FakeDataSource.defaultReferenceDate,
          amount: 1000,
          paymentMode: RDPaymentMode.cheque,
        );
        final txMap = <String, List<RDTransaction>>{
          for (final e in source.rdTransactions.entries) e.key: [...e.value],
        };
        txMap[firstRdId] = [...(txMap[firstRdId] ?? const []), chequeTx];
        final ledger = FakeRDLedgerRepository(
          transactions: txMap,
          poDeposits: source.rdPoDeposits,
          absorptions: source.rdFeeAbsorptions,
        );
        final deposits = FakeRecurringDepositRepository(
          deposits: source.recurringDeposits,
        );
        final fakeTransfers = FakeAgentCashTransferRepository();
        addTearDown(ledger.dispose);
        addTearDown(deposits.dispose);
        addTearDown(fakeTransfers.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              clockProvider.overrideWithValue(
                () => FakeDataSource.defaultReferenceDate,
              ),
              customerRepositoryProvider.overrideWithValue(
                FakeCustomerRepository(customers: source.customers),
              ),
              recurringDepositRepositoryProvider.overrideWithValue(deposits),
              rdLedgerRepositoryProvider.overrideWithValue(ledger),
              agentCashTransferRepositoryProvider.overrideWithValue(
                fakeTransfers,
              ),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => AppExpressiveTheme(child: child!),
                home: const RecurringDepositsScreen(initialView: 'accounts'),
              ),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        // Hidden in Accounts view.
        final appBarBtn = find.byKey(
          const ValueKey('rd_appbar_transfer_funds_button'),
        );
        expect(appBarBtn, findsNothing);

        // Switch to Monthly Hub -> button appears with >= 44dp tap target and tooltip.
        await tester.tap(find.text(t.recurringDeposits.views.monthlyHub));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(appBarBtn, findsOneWidget);
        final btnSize = tester.getSize(appBarBtn);
        expect(btnSize.width, greaterThanOrEqualTo(44));
        expect(btnSize.height, greaterThanOrEqualTo(44));

        // Conditional Cheques bucket renders cleanly in the Custody strip at 360dp.
        expect(find.text(t.enums.rdCustodyBucket['cheque']!), findsOneWidget);

        // Tapping the ShellAppBar Transfer button opens Transfer funds sheet.
        await tester.tap(appBarBtn);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(find.text(t.recurringDeposits.custody.title), findsOneWidget);

        // Close sheet, then verify tapping the Custody strip also opens it.
        await tester.tap(find.byTooltip(t.common.close));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(find.text(t.recurringDeposits.custody.title), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('rd_hub_transfer_funds_button')),
        );
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(find.text(t.recurringDeposits.custody.title), findsOneWidget);
      },
    );
  });
}
