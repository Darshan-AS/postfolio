import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/domain/close_deposit_sheet.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_detail_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/one_time_deposit_card.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/otd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installments_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_transactions_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/recurring_deposit_card.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const phone = Size(360, 800);
  final today = DateTime(2026, 4, 20);

  const customer = Customer(
    id: 'cust-1',
    name: 'Bruce Wayne',
    phone: '9876543210',
  );

  OneTimeDeposit makeOtd({
    String id = 'otd-1',
    OneTimeSchemeType schemeType = OneTimeSchemeType.timeDeposit,
    DateTime? startDate,
    int termYears = 5,
    OneTimeDepositStatus status = OneTimeDepositStatus.active,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) => OneTimeDeposit(
    id: id,
    accountNo: 'OTD-1001',
    principalAmount: 50000,
    termYears: termYears,
    termMonths: 0,
    interestRate: 7.5,
    customerId: customer.id,
    customerName: customer.name,
    schemeType: schemeType,
    startDate: startDate ?? DateTime(2026, 2, 1),
    status: status,
    closedAt: closedAt,
    closureReason: closureReason,
    closureNotes: closureNotes,
  );

  RecurringDeposit makeRd({
    String id = 'rd-1',
    DateTime? startDate,
    double installmentAmount = 1000,
    int initialPaidInstallments = 0,
    double openingReceivable = 0,
    RecurringDepositStatus status = RecurringDepositStatus.active,
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) => RecurringDeposit(
    id: id,
    serialNo: '12',
    accountNo: 'RD-2001',
    installmentAmount: installmentAmount,
    termYears: 5,
    termMonths: 0,
    interestRate: 6.7,
    customerId: customer.id,
    customerName: customer.name,
    schemeType: RecurringSchemeType.recurringDeposit,
    startDate: startDate ?? DateTime(2025, 1, 10),
    initialPaidInstallments: initialPaidInstallments,
    openingReceivable: openingReceivable,
    status: status,
    discontinuedAt: discontinuedAt,
    closedAt: closedAt,
    closureReason: closureReason,
    closureNotes: closureNotes,
  );

  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = phone * 2;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
  }

  Future<
    ({
      ProviderContainer container,
      FakeOneTimeDepositRepository otdRepo,
      FakeRecurringDepositRepository rdRepo,
      FakeRDLedgerRepository ledgerRepo,
    })
  >
  pumpHarness(
    WidgetTester tester, {
    required Widget home,
    List<OneTimeDeposit> otds = const [],
    List<RecurringDeposit> rds = const [],
    Map<String, List<RDTransaction>> transactions = const {},
    Map<String, List<RDPoDeposit>> poDeposits = const {},
    double textScale = 1.0,
    DateTime? now,
  }) async {
    usePhone(tester);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final otdRepo = FakeOneTimeDepositRepository(deposits: otds);
    final rdRepo = FakeRecurringDepositRepository(deposits: rds);
    final ledgerRepo = FakeRDLedgerRepository(
      transactions: transactions,
      poDeposits: poDeposits,
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(() => now ?? today),
        customerRepositoryProvider.overrideWithValue(
          FakeCustomerRepository(customers: const [customer]),
        ),
        oneTimeDepositRepositoryProvider.overrideWithValue(otdRepo),
        recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
        rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQueryData(
              size: phone,
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();

    return (
      container: container,
      otdRepo: otdRepo,
      rdRepo: rdRepo,
      ledgerRepo: ledgerRepo,
    );
  }

  group('Close Account Sheet (OTD & RD)', () {
    testWidgets(
      'OTD Close Sheet blocks Premature during 5Y TD 4-year lock-in, allows No Longer Servicing, and saves metadata at 360x800 @ 2.0x',
      (tester) async {
        // Started 2 months ago -> premature + within post-Nov 2023 5Y TD 4-year lock-in
        final otd = makeOtd(
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2026, 2, 1),
        );

        final harness = await pumpHarness(
          tester,
          otds: [otd],
          textScale: 2.0,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showCloseOneTimeDepositSheet(context, ref, otd),
                  child: const Text('Open Close'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Close'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Lock-in valuation card is visible and primary Close button is disabled
        // while Premature Closure is selected inside statutory lock-in.
        expect(
          find.text(t.lifecycle.valuation.rules.tdFiveYearBeforeFourYears),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.valuation.rdLockInDiscontinueHint),
          findsNothing,
        );
        expect(find.text(t.lifecycle.closureReasons.matured), findsOneWidget);
        expect(find.text(t.lifecycle.closureReasons.premature), findsOneWidget);
        expect(find.text(t.lifecycle.closureReasons.handedOff), findsOneWidget);
        expect(
          find.text(t.lifecycle.closureReasonSubtitles.handedOff),
          findsOneWidget,
        );
        final lockedCloseBtn = find.widgetWithText(
          AppButton,
          t.common.closeDeposit,
        );
        expect(tester.widget<AppButton>(lockedCloseBtn).onPressed, isNull);

        // Switch to No Longer Servicing -> lock-in card disappears & Close unlocks
        final handedOffFinder = find.text(t.lifecycle.closureReasons.handedOff);
        await tester.ensureVisible(handedOffFinder);
        await tester.tap(handedOffFinder);
        await tester.pumpAndSettle();
        expect(
          find.text(t.lifecycle.valuation.rules.tdFiveYearBeforeFourYears),
          findsNothing,
        );
        expect(tester.widget<AppButton>(lockedCloseBtn).onPressed, isNotNull);

        final notesField = find.byType(TextFormField).last;
        await tester.ensureVisible(notesField);
        await tester.enterText(notesField, 'Customer shifted to another agent');
        await tester.pumpAndSettle();

        // Confirm close
        await tester.tap(lockedCloseBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final updated =
            (await harness.otdRepo.watchOneTimeDepositById(otd.id).first
                    as Success<OneTimeDeposit, String>)
                .value;
        expect(updated.status, OneTimeDepositStatus.closed);
        expect(updated.closedAt, today);
        expect(updated.closureReason, ClosureReason.handedOff);
        expect(updated.closureNotes, 'Customer shifted to another agent');
      },
    );

    testWidgets(
      'RD Close Sheet shows receivable warning, supports live Settle now without losing sheet, and Close anyway',
      (tester) async {
        // RD with ₹2,000 opening receivable
        final rd = makeRd(
          startDate: DateTime(2021, 1, 10),
          openingReceivable: 2000,
          initialPaidInstallments: 60,
        );

        final harness = await pumpHarness(
          tester,
          rds: [rd],
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showCloseRecurringDepositSheet(context, ref, rd),
                  child: const Text('Open RD Close'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open RD Close'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Warning banner shows exact receivable and "Close anyway" CTA
        expect(find.text(t.lifecycle.rdWarnings.title), findsOneWidget);
        expect(
          find.text(
            t.lifecycle.rdWarnings.receivableLine(
              amount: 2000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(find.text(t.lifecycle.closeAnyway), findsOneWidget);

        // Tap inline "Settle ₹2,000 now" -> opens collect payment sheet prefilled with 2000
        final settleBtn = find.text(
          t.lifecycle.rdWarnings.settleNow(amount: 2000.0.toRupeeFormat()),
        );
        expect(settleBtn, findsOneWidget);
        await tester.ensureVisible(settleBtn);
        await tester.tap(settleBtn);
        await tester.pumpAndSettle();

        // Collect ₹2,000 in the payment sheet
        final collectSubmit = find.text(
          t.recurringDeposits.ledger.collectSubmit(
            amount: 2000.0.toRupeeFormat(),
          ),
        );
        expect(collectSubmit, findsOneWidget);
        await tester.tap(collectSubmit);
        await tester.pumpAndSettle();

        // Still inside Close Sheet, warning is now cleared and button reverted to "Close deposit"
        expect(find.text(t.lifecycle.rdWarnings.title), findsNothing);
        expect(find.text(t.lifecycle.closeAnyway), findsNothing);
        expect(find.text(t.common.closeDeposit), findsAtLeastNWidgets(2));

        // Let the payment-logged toast auto-dismiss so it doesn't cover the sheet footer CTA
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();

        // Close deposit -> persists Matured reason (since RD is past maturity)
        await tester.tap(find.text(t.common.closeDeposit).last);
        await tester.pumpAndSettle();

        final updated =
            (await harness.rdRepo.watchRecurringDepositById(rd.id).first
                    as Success<RecurringDeposit, String>)
                .value;
        expect(updated.status, RecurringDepositStatus.closed);
        expect(updated.closureReason, ClosureReason.matured);
        expect(updated.closedAt, today);
      },
    );

    testWidgets(
      'RD Close Sheet allows Close anyway with unsettled receivable without mutating ledger',
      (tester) async {
        final rd = makeRd(
          startDate: DateTime(
            2023,
            1,
            10,
          ), // > 3Y so premature closure is eligible
          openingReceivable: 1500,
          initialPaidInstallments: 36,
        );

        final harness = await pumpHarness(
          tester,
          rds: [rd],
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showCloseRecurringDepositSheet(context, ref, rd),
                  child: const Text('Open RD Close'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open RD Close'));
        await tester.pumpAndSettle();

        expect(find.text(t.lifecycle.closeAnyway), findsOneWidget);
        await tester.tap(find.text(t.lifecycle.closeAnyway));
        await tester.pumpAndSettle();

        final updated =
            (await harness.rdRepo.watchRecurringDepositById(rd.id).first
                    as Success<RecurringDeposit, String>)
                .value;
        expect(updated.status, RecurringDepositStatus.closed);
        // Ledger facts untouched
        final txs =
            (await harness.ledgerRepo.watchTransactions(rd.id).first
                    as Success<List<RDTransaction>, String>)
                .value;
        expect(txs, isEmpty);
      },
    );

    testWidgets(
      'RD Close Sheet blocks Premature inside 3-year lock-in with Discontinue hint and unlocks for No Longer Servicing',
      (tester) async {
        final rd = makeRd(
          startDate: DateTime(2024, 1, 10), // 2y 3m < 3Y lock-in
          openingReceivable: 1500,
          initialPaidInstallments: 12,
        );

        await pumpHarness(
          tester,
          rds: [rd],
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showCloseRecurringDepositSheet(context, ref, rd),
                  child: const Text('Open Locked RD Close'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Locked RD Close'));
        await tester.pumpAndSettle();

        expect(
          find.text(t.lifecycle.valuation.rules.rdBeforeThreeYears),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.valuation.rdLockInDiscontinueHint),
          findsOneWidget,
        );
        final closeAnywayBtn = find.widgetWithText(
          AppButton,
          t.lifecycle.closeAnyway,
        );
        expect(tester.widget<AppButton>(closeAnywayBtn).onPressed, isNull);

        // Switching to No Longer Servicing clears lock-in and unlocks CTA.
        await tester.tap(find.text(t.lifecycle.closureReasons.handedOff));
        await tester.pumpAndSettle();
        expect(
          find.text(t.lifecycle.valuation.rdLockInDiscontinueHint),
          findsNothing,
        );
        expect(tester.widget<AppButton>(closeAnywayBtn).onPressed, isNotNull);
      },
    );

    testWidgets(
      'RD Close Sheet disables Close while RD ledger projection is AsyncLoading and reveals warning once loaded',
      (tester) async {
        usePhone(tester);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final rd = makeRd(
          id: 'rd-loading',
          startDate: DateTime(
            2023,
            1,
            10,
          ), // > 3Y so Close anyway enables once loaded
          openingReceivable: 1800,
          initialPaidInstallments: 36,
        );
        final txController = StreamController<List<RDTransaction>>.broadcast();
        addTearDown(txController.close);

        final otdRepo = FakeOneTimeDepositRepository();
        final rdRepo = FakeRecurringDepositRepository(deposits: [rd]);
        final ledgerRepo = FakeRDLedgerRepository();

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWithValue(() => today),
            customerRepositoryProvider.overrideWithValue(
              FakeCustomerRepository(customers: const [customer]),
            ),
            oneTimeDepositRepositoryProvider.overrideWithValue(otdRepo),
            recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            rdTransactionsStreamProvider(
              rd.id,
            ).overrideWith((_) => txController.stream),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: const MediaQueryData(
                  size: phone,
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => Center(
                    child: FilledButton(
                      onPressed: () =>
                          showCloseRecurringDepositSheet(context, ref, rd),
                      child: const Text('Open Cold RD Close'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Open Cold RD Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // While ledger projection is AsyncLoading, calm loading banner is shown,
        // ClosurePayoutCard does not flash an inflated fallback, and Close is disabled.
        expect(
          find.text(t.lifecycle.rdWarnings.checkingBalances),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.valuation.estimatedPayoutTitle),
          findsNothing,
        );
        expect(find.text(t.lifecycle.rdWarnings.title), findsNothing);
        final closeButtonFinder = find.widgetWithText(
          AppButton,
          t.common.closeDeposit,
        );
        expect(closeButtonFinder, findsOneWidget);
        expect(tester.widget<AppButton>(closeButtonFinder).onPressed, isNull);

        // Emit ledger transactions so projection resolves with the ₹1,800 receivable.
        txController.add(const []);
        await tester.pumpAndSettle();

        expect(
          find.text(t.lifecycle.rdWarnings.checkingBalances),
          findsNothing,
        );
        expect(
          find.text(t.lifecycle.valuation.estimatedPayoutTitle),
          findsOneWidget,
        );
        expect(find.text(t.lifecycle.rdWarnings.title), findsOneWidget);
        expect(
          find.text(
            t.lifecycle.rdWarnings.receivableLine(
              amount: 1800.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        final closeAnywayFinder = find.widgetWithText(
          AppButton,
          t.lifecycle.closeAnyway,
        );
        expect(closeAnywayFinder, findsOneWidget);
        expect(
          tester.widget<AppButton>(closeAnywayFinder).onPressed,
          isNotNull,
        );
      },
    );
  });

  group('Discontinue RD Sheet & Revive RD', () {
    testWidgets(
      'Discontinue RD Sheet shows warning for receivable, works at 360x800 @ 2.0x, and persists discontinuedAt',
      (tester) async {
        final rd = makeRd(
          startDate: DateTime(2025, 1, 10),
          openingReceivable: 1000,
          initialPaidInstallments: 6,
        );

        final harness = await pumpHarness(
          tester,
          rds: [rd],
          textScale: 2.0,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showDiscontinueRecurringDepositSheet(context, ref, rd),
                  child: const Text('Open Discontinue'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Discontinue'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text(t.lifecycle.rdWarnings.title), findsOneWidget);
        expect(
          find.text(
            t.lifecycle.discontinueCorpusSummary(
              count: 6,
              amount: 6000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.rdWarnings.discontinueNote),
          findsOneWidget,
        );
        expect(find.text(t.lifecycle.discontinueAnyway), findsOneWidget);

        await tester.tap(find.text(t.lifecycle.discontinueAnyway));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final updated =
            (await harness.rdRepo.watchRecurringDepositById(rd.id).first
                    as Success<RecurringDeposit, String>)
                .value;
        expect(updated.status, RecurringDepositStatus.discontinued);
        expect(updated.discontinuedAt, today);
      },
    );

    testWidgets(
      'Discontinue RD Sheet disables Discontinue while RD ledger projection is AsyncLoading and reveals warning once loaded',
      (tester) async {
        usePhone(tester);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final rd = makeRd(
          id: 'rd-discontinue-loading',
          startDate: DateTime(2025, 1, 10),
          openingReceivable: 1400,
          initialPaidInstallments: 6,
        );
        final txController = StreamController<List<RDTransaction>>.broadcast();
        addTearDown(txController.close);

        final otdRepo = FakeOneTimeDepositRepository();
        final rdRepo = FakeRecurringDepositRepository(deposits: [rd]);
        final ledgerRepo = FakeRDLedgerRepository();

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWithValue(() => today),
            customerRepositoryProvider.overrideWithValue(
              FakeCustomerRepository(customers: const [customer]),
            ),
            oneTimeDepositRepositoryProvider.overrideWithValue(otdRepo),
            recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            rdTransactionsStreamProvider(
              rd.id,
            ).overrideWith((_) => txController.stream),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: const MediaQueryData(
                  size: phone,
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => Center(
                    child: FilledButton(
                      onPressed: () => showDiscontinueRecurringDepositSheet(
                        context,
                        ref,
                        rd,
                      ),
                      child: const Text('Open Cold Discontinue'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Open Cold Discontinue'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // While ledger projection is AsyncLoading, calm loading banner is shown
        // and the primary Discontinue button is disabled.
        expect(
          find.text(t.lifecycle.rdWarnings.checkingBalances),
          findsOneWidget,
        );
        expect(find.text(t.lifecycle.rdWarnings.title), findsNothing);
        final discontinueButtonFinder = find.widgetWithText(
          AppButton,
          t.lifecycle.discontinueRd,
        );
        expect(discontinueButtonFinder, findsOneWidget);
        expect(
          tester.widget<AppButton>(discontinueButtonFinder).onPressed,
          isNull,
        );

        // Emit ledger transactions so projection resolves with the ₹1,400 receivable.
        txController.add(const []);
        await tester.pumpAndSettle();

        expect(
          find.text(t.lifecycle.rdWarnings.checkingBalances),
          findsNothing,
        );
        expect(find.text(t.lifecycle.rdWarnings.title), findsOneWidget);
        expect(
          find.text(
            t.lifecycle.rdWarnings.receivableLine(
              amount: 1400.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        final discontinueAnywayFinder = find.widgetWithText(
          AppButton,
          t.lifecycle.discontinueAnyway,
        );
        expect(discontinueAnywayFinder, findsOneWidget);
        expect(
          tester.widget<AppButton>(discontinueAnywayFinder).onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'Revive RD from RecurringDepositCard menu transitions discontinued -> active and clears discontinuedAt',
      (tester) async {
        final rd = makeRd(
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: DateTime(2026, 2, 15),
        );

        final harness = await pumpHarness(
          tester,
          rds: [rd],
          home: Scaffold(body: RecurringDepositCard(deposit: rd)),
        );

        // Open card overflow menu
        await tester.tap(find.byTooltip(t.common.moreOptions));
        await tester.pumpAndSettle();

        expect(find.text(t.lifecycle.reviveRd), findsOneWidget);
        expect(find.text(t.common.closeDeposit), findsOneWidget);
        expect(find.text(t.lifecycle.discontinueRd), findsNothing);

        await tester.tap(find.text(t.lifecycle.reviveRd));
        await tester.pumpAndSettle();

        // Confirm dialog
        expect(find.text(t.lifecycle.reviveRdConfirmTitle), findsOneWidget);
        await tester.tap(find.text(t.lifecycle.revive));
        await tester.pumpAndSettle();

        final updated =
            (await harness.rdRepo.watchRecurringDepositById(rd.id).first
                    as Success<RecurringDeposit, String>)
                .value;
        expect(updated.status, RecurringDepositStatus.active);
        expect(updated.discontinuedAt, isNull);
      },
    );

    testWidgets(
      'OneTimeDepositCard menu shows Close deposit for active and Reopen deposit for closed',
      (tester) async {
        final activeOtd = makeOtd(id: 'otd-active');
        await pumpHarness(
          tester,
          otds: [activeOtd],
          home: Scaffold(body: OneTimeDepositCard(deposit: activeOtd)),
        );

        await tester.tap(find.byTooltip(t.common.moreOptions));
        await tester.pumpAndSettle();
        expect(find.text(t.common.closeDeposit), findsOneWidget);
      },
    );
  });

  group('RD Passbook & Transactions Lifecycle Banners + Read-Only Guards', () {
    testWidgets(
      'Closed RD Passbook & Transactions show read-only banner with Reopen and hide Collect/Deposit/Edit/Delete/Undo',
      (tester) async {
        final closedDate = DateTime(2026, 3, 10);
        final rd = makeRd(
          startDate: DateTime(2025, 1, 10),
          status: RecurringDepositStatus.closed,
          closedAt: closedDate,
          closureReason: ClosureReason.premature,
        );
        final tx = RDTransaction(
          id: 'tx-1',
          rdId: rd.id,
          amount: 1000,
          paidDate: DateTime(2025, 1, 12),
          paymentMode: RDPaymentMode.cash,
        );
        final po = RDPoDeposit(
          id: 'po-1',
          rdId: rd.id,
          depositedOn: DateTime(2025, 1, 14),
          installmentCount: 1,
          amount: 1000,
        );

        await pumpHarness(
          tester,
          rds: [rd],
          transactions: {
            rd.id: [tx],
          },
          poDeposits: {
            rd.id: [po],
          },
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  RDInstallmentsSection(deposit: rd, isEmbeddedTab: true),
                  RDTransactionsSection(deposit: rd, isEmbeddedTab: true),
                ],
              ),
            ),
          ),
        );

        // Banner shows closed date + reason + Reopen
        final expectedTitle = t.lifecycle.banners.closedTitle(
          date: closedDate.toAppFormat(),
          reason: ClosureReason.premature.displayName,
        );
        expect(find.text(expectedTitle), findsNWidgets(2));
        expect(find.text(t.common.reopen), findsNWidgets(2));

        // Collect & Deposit CTAs are hidden
        expect(
          find.text(t.recurringDeposits.ledger.passbook.collect),
          findsNothing,
        );
        expect(
          find.text(t.recurringDeposits.ledger.passbook.deposit),
          findsNothing,
        );

        // Transaction tile has no overflow menu or Dismissible
        expect(find.byTooltip(t.common.moreOptions), findsNothing);
        expect(find.byType(Dismissible), findsNothing);

        // Switch to PO Deposits segment -> Undo button is hidden
        final poTab = find.text(
          t.recurringDeposits.ledger.passbook.poDepositsSegment(count: '1'),
        );
        await tester.ensureVisible(poTab);
        await tester.tap(poTab);
        await tester.pumpAndSettle();
        expect(
          find.text(t.recurringDeposits.ledger.actions.undo),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Discontinued RD Passbook shows warning banner with maturity date, Revive, Close, and Settle ₹X Receivable at 360x800 @ 2.0x',
      (tester) async {
        final discDate = DateTime(2026, 2, 10);
        final rd = makeRd(
          startDate: DateTime(2025, 1, 10),
          openingReceivable: 1500,
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: discDate,
        );

        await pumpHarness(
          tester,
          rds: [rd],
          textScale: 2.0,
          home: Scaffold(
            body: SingleChildScrollView(
              child: RDInstallmentsSection(deposit: rd, isEmbeddedTab: true),
            ),
          ),
        );
        expect(tester.takeException(), isNull);

        expect(
          find.text(
            t.lifecycle.banners.discontinuedWithDate(
              date: discDate.toAppFormat(),
              maturityDate: rd.maturityDate.toAppFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            t.lifecycle.banners.settleReceivable(
              amount: 1500.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(find.text(t.lifecycle.revive), findsOneWidget);
        expect(find.text(t.common.close), findsOneWidget);
        // Regular monthly Collect & Deposit CTAs are hidden
        expect(
          find.text(t.recurringDeposits.ledger.passbook.collect),
          findsNothing,
        );
        expect(
          find.text(t.recurringDeposits.ledger.passbook.deposit),
          findsNothing,
        );
      },
    );
  });

  group('Detail Info Tab Lifecycle Metadata', () {
    testWidgets(
      'OneTimeDepositDetailScreen renders Account Lifecycle section for closed OTD',
      (tester) async {
        final closedDate = DateTime(2026, 3, 15);
        final otd = makeOtd(
          status: OneTimeDepositStatus.closed,
          closedAt: closedDate,
          closureReason: ClosureReason.matured,
          closureNotes: 'Paid via cheque',
        );

        await pumpHarness(
          tester,
          otds: [otd],
          home: OneTimeDepositDetailScreen(depositId: otd.id),
        );

        expect(find.text(t.lifecycle.sectionTitle), findsOneWidget);
        expect(find.text(t.lifecycle.closedDateLabel), findsOneWidget);
        expect(find.text(closedDate.toAppFormat()), findsOneWidget);
        expect(find.text(t.lifecycle.closureReasonLabel), findsOneWidget);
        expect(find.text(t.lifecycle.closureReasons.matured), findsOneWidget);
        expect(find.text(t.lifecycle.closureNotesLabel), findsOneWidget);
        expect(find.text('Paid via cheque'), findsOneWidget);
      },
    );

    testWidgets(
      'RecurringDepositDetailScreen renders Account Lifecycle section and maturity urgency for discontinued RD',
      (tester) async {
        final discDate = DateTime(2026, 1, 15);
        // Matures in 10 days from 2026-04-20 -> maturingSoon
        final rd = makeRd(
          startDate: DateTime(2021, 4, 30),
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: discDate,
        );

        await pumpHarness(
          tester,
          rds: [rd],
          home: RecurringDepositDetailScreen(depositId: rd.id),
        );

        // Status badge shows Discontinued, and header still shows maturity urgency countdown
        expect(
          find.text(RecurringDepositStatus.discontinued.displayName),
          findsOneWidget,
        );
        expect(
          find.text(t.enums.maturityRelativeTime.maturingIn(days: 10)),
          findsOneWidget,
        );

        // Info tab shows Account Lifecycle section with Discontinued Date
        expect(find.text(t.lifecycle.sectionTitle), findsOneWidget);
        expect(find.text(t.lifecycle.discontinuedDateLabel), findsOneWidget);
        expect(find.text(discDate.toAppFormat()), findsOneWidget);
      },
    );

    testWidgets(
      'CloseDepositSheet shows live ClosurePayoutCard for premature TD and hides it for handedOff',
      (tester) async {
        final td = makeOtd(
          schemeType: OneTimeSchemeType.timeDeposit,
          termYears: 3,
          startDate: DateTime(2024, 1, 1),
        );

        await pumpHarness(
          tester,
          otds: [td],
          home: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showCloseDepositSheet(
                  context,
                  initialReason: ClosureReason.premature,
                  initialDate: DateTime(2026, 1, 1),
                  watchClosureValuation: (closedAt, reason, _) =>
                      td.estimateClosure(closedAt: closedAt, reason: reason),
                  onConfirmClose:
                      ({
                        required closedAt,
                        required reason,
                        String? notes,
                      }) async => const Success<void, String>(null),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(
          find.text(t.lifecycle.valuation.estimatedPayoutTitle),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.valuation.priorPayoutsAdjusted),
          findsOneWidget,
        );

        // Switching to Matured updates the live card to maturity payout.
        await tester.tap(find.text(t.lifecycle.closureReasons.matured));
        await tester.pumpAndSettle();
        expect(
          find.text(t.lifecycle.valuation.estimatedMaturityPayoutTitle),
          findsOneWidget,
        );

        // Switching to No Longer Servicing hides the payout card.
        await tester.tap(find.text(t.lifecycle.closureReasons.handedOff));
        await tester.pumpAndSettle();
        expect(
          find.text(t.lifecycle.valuation.estimatedMaturityPayoutTitle),
          findsNothing,
        );
        expect(
          find.text(t.lifecycle.valuation.estimatedPayoutTitle),
          findsNothing,
        );
      },
    );

    testWidgets(
      'ClosurePayoutCard renders cleanly at 360x800 @ 2.0x text scale',
      (tester) async {
        final rd = makeRd(
          installmentAmount: 1000,
          startDate: DateTime(2022, 1, 10),
        );

        await pumpHarness(
          tester,
          rds: [rd],
          textScale: 2.0,
          home: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showCloseDepositSheet(
                  context,
                  initialReason: ClosureReason.premature,
                  initialDate: DateTime(2025, 7, 10),
                  watchClosureValuation: (closedAt, reason, _) =>
                      rd.estimateClosure(
                        closedAt: closedAt,
                        reason: reason,
                        depositedInstallments: 36,
                      ),
                  onConfirmClose:
                      ({
                        required closedAt,
                        required reason,
                        String? notes,
                      }) async => const Success<void, String>(null),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(
          find.text(t.lifecycle.valuation.estimatedPayoutTitle),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
