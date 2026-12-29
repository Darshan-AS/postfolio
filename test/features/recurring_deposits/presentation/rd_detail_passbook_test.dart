import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_facts.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projection.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projector.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_form_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_deposit_sheet.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_detail_balance_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_capsule.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installment_tile.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_month_inspector_card.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_passbook_next_due_line.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_passbook_po_strip.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_status_pill.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_transactions_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_yearly_accordion.dart';
import 'package:postfolio/i18n/strings.g.dart';

void main() {
  final today = DateTime(2026, 4, 20);
  final rd = RecurringDeposit(
    id: 'rd-detail-1',
    customerId: 'cust-1',
    customerName: 'Bruce Wayne',
    serialNo: '10',
    accountNo: '1002030405',
    schemeType: RecurringSchemeType.recurringDeposit,
    status: RecurringDepositStatus.active,
    installmentAmount: 1000,
    interestRate: 6.7,
    termYears: 5,
    termMonths: 0,
    startDate: DateTime(2026, 1, 5),
  );

  RDInstallment openInst() => RDInstallment(
    id: 'inst-4',
    rdId: rd.id,
    installmentNo: 4,
    installmentDate: DateTime(2026, 4, 1),
    dueDate: DateTime(2026, 4, 15),
    installmentAmount: 1000,
    lateFee: 10,
  );

  group('RDPassbookNextDueLine', () {
    testWidgets(
      'shows Amber "All months collected" banner when nextDue is null and hasReadyForPo is true, and Green settled banner when false',
      (tester) async {
        final passbook = t.recurringDeposits.ledger.passbook;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Column(
                children: [
                  RDPassbookNextDueLine(
                    key: const ValueKey('inhand_banner'),
                    nextDue: null,
                    now: today,
                    isBusy: false,
                    hasReadyForPo: true,
                    onCollect: () {},
                  ),
                  RDPassbookNextDueLine(
                    key: const ValueKey('settled_banner'),
                    nextDue: null,
                    now: today,
                    isBusy: false,
                    hasReadyForPo: false,
                    onCollect: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text(passbook.allCollected), findsOneWidget);
        expect(find.text(passbook.allCollectedHint), findsOneWidget);
        expect(find.text(passbook.allSettled), findsOneWidget);

        final inHandMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(const ValueKey('inhand_banner')),
                matching: find.byType(Material),
              )
              .first,
        );
        final settledMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(const ValueKey('settled_banner')),
                matching: find.byType(Material),
              )
              .first,
        );
        final financial = AppFinancialColors.light;
        expect(inHandMaterial.color, financial.inHand.container);
        expect(settledMaterial.color, financial.settled.container);
      },
    );

    testWidgets(
      'displays collectAmount and totalOwedNote when multi-month total differs from single month outstanding',
      (tester) async {
        final passbook = t.recurringDeposits.ledger.passbook;
        final inst = openInst();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: RDPassbookNextDueLine(
                nextDue: inst,
                now: today,
                isBusy: false,
                collectAmount: 3030,
                onCollect: () {},
              ),
            ),
          ),
        );

        expect(find.text(3030.0.toRupeeFormat()), findsOneWidget);
        expect(
          find.text(
            passbook.totalOwedNote(
              month: 'Apr 2026',
              amount: inst.outstandingAmount.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            '${passbook.toCollectLabel} · ${passbook.nextDueLine(month: 'Apr 2026 (#4)', date: '15 Apr')}',
          ),
          findsOneWidget,
        );
        final collectButton = tester.widget<AppButton>(
          find.ancestor(
            of: find.text(passbook.collect),
            matching: find.byType(AppButton),
          ),
        );
        expect(collectButton.variant, AppButtonVariant.filled);
        expect(collectButton.icon, isNull);
        expect(find.byType(RDStatusPill), findsNothing);
      },
    );
  });

  group('RDPassbookPoStrip', () {
    testWidgets(
      'shows In hand 2-line copy and tonal Deposit when ready, and hides Deposit when nothing ready',
      (tester) async {
        final passbook = t.recurringDeposits.ledger.passbook;

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Column(
                  children: [
                    RDPassbookPoStrip(
                      key: const Key('po-ready'),
                      rdId: rd.id,
                      readiness: const RDPoReadiness(
                        readyCount: 2,
                        readyAmount: 2020,
                        readyFee: 20,
                        nextInstallmentNo: 1,
                      ),
                      latestPoDeposit: null,
                      canDepositFromPocket: true,
                      isBusy: false,
                    ),
                    RDPassbookPoStrip(
                      key: const Key('po-empty'),
                      rdId: rd.id,
                      readiness: const RDPoReadiness(),
                      latestPoDeposit: null,
                      canDepositFromPocket: true,
                      isBusy: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text(passbook.inHandTitle(n: 2)), findsOneWidget);
        expect(
          find.text(
            passbook.inHandSubtitleWithFee(
              amount: 2020.0.toRupeeFormat(),
              fee: 20.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );

        final readyDepositButton = find.descendant(
          of: find.byKey(const Key('po-ready')),
          matching: find.ancestor(
            of: find.text(passbook.deposit),
            matching: find.byType(AppButton),
          ),
        );
        expect(readyDepositButton, findsOneWidget);
        expect(
          tester.widget<AppButton>(readyDepositButton).variant,
          AppButtonVariant.tonal,
        );

        expect(find.text(passbook.nothingReady), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('po-empty')),
            matching: find.text(passbook.deposit),
          ),
          findsNothing,
        );
      },
    );
  });

  group('RDInstallmentTile', () {
    testWidgets(
      'renders 2-step RDHubStageCapsule without RDStatusPill and shows left accent only for active states',
      (tester) async {
        final passbook = t.recurringDeposits.ledger.passbook;
        final overdueInst = openInst();
        final upcomingInst = RDInstallment(
          id: 'inst-5',
          rdId: rd.id,
          installmentNo: 5,
          installmentDate: DateTime(2026, 5, 1),
          dueDate: DateTime(2026, 5, 15),
          installmentAmount: 1000,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Column(
                children: [
                  RDInstallmentTile(
                    key: const Key('tile-overdue'),
                    installment: overdueInst,
                    now: today,
                  ),
                  RDInstallmentTile(
                    key: const Key('tile-upcoming'),
                    installment: upcomingInst,
                    now: today,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(RDHubStageCapsule), findsNWidgets(2));
        expect(find.byType(RDStatusPill), findsNothing);
        expect(find.text(passbook.dueOn(date: '15 Apr')), findsOneWidget);
        expect(find.text(passbook.dueOn(date: '15 May')), findsOneWidget);

        final overdueStripe = tester.widget<PositionedDirectional>(
          find.descendant(
            of: find.byKey(const Key('tile-overdue')),
            matching: find.byType(PositionedDirectional),
          ),
        );
        expect(overdueStripe.width, AppDimensions.borderLg);

        expect(
          find.descendant(
            of: find.byKey(const Key('tile-upcoming')),
            matching: find.byType(PositionedDirectional),
          ),
          findsNothing,
        );
      },
    );
  });

  group('RDMonthInspectorSheet & RDTransactionsSection', () {
    testWidgets(
      'inspector uses 2-step RDHubStageCapsule, omits Not provided placeholders, and uses tonal absorb fee CTA',
      (tester) async {
        final ledgerRepo = FakeRDLedgerRepository(
          transactions: {
            rd.id: [
              RDTransaction(
                id: 'tx-1',
                rdId: rd.id,
                amount: 1000,
                paidDate: DateTime(2026, 2, 20),
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
          poDeposits: {
            rd.id: [
              RDPoDeposit(
                id: 'po-1',
                rdId: rd.id,
                depositedOn: DateTime(2026, 4, 20),
                installmentCount: 1,
                feePaid: 30,
                amount: 1030,
              ),
            ],
          },
        );
        addTearDown(ledgerRepo.dispose);

        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [rd]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RDMonthInspectorSheet(
                    rdId: rd.id,
                    installmentNo: 1,
                    onCollect: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RDHubStageCapsule), findsOneWidget);
        expect(find.byType(RDStatusPill), findsNothing);
        expect(find.text(t.common.notProvided), findsNothing);

        final absorbButton = tester.widget<AppButton>(
          find.ancestor(
            of: find.textContaining('Absorb remaining fee'),
            matching: find.byType(AppButton),
          ),
        );
        expect(absorbButton.variant, AppButtonVariant.tonal);
      },
    );

    testWidgets(
      'embedded Receipts tab opens directly into Payments/PO switcher without duplicating header Collect CTA',
      (tester) async {
        final ledgerRepo = FakeRDLedgerRepository(
          transactions: {
            rd.id: [
              RDTransaction(
                id: 'tx-1',
                rdId: rd.id,
                amount: 1000,
                paidDate: DateTime(2026, 1, 10),
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
        );
        addTearDown(ledgerRepo.dispose);

        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [rd]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RDTransactionsSection(
                    deposit: rd,
                    isEmbeddedTab: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppButtonGroup<RDTransactionsTab>), findsOneWidget);
        expect(
          find.text(t.recurringDeposits.ledger.passbook.collect),
          findsNothing,
        );
      },
    );

    testWidgets(
      'segments Payments and PO Deposits, groups visits newest-first with Inst range, shows from-pocket chip and Undo only on latest, without overflow at 2.0x text scale',
      (tester) async {
        final passbook = t.recurringDeposits.ledger.passbook;
        final ledgerRepo = FakeRDLedgerRepository(
          transactions: {
            rd.id: [
              RDTransaction(
                id: 'tx-1',
                rdId: rd.id,
                amount: 1000,
                paidDate: DateTime(2026, 1, 10),
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
          poDeposits: {
            rd.id: [
              RDPoDeposit(
                id: 'po-1',
                rdId: rd.id,
                depositedOn: DateTime(2025, 12, 15),
                installmentCount: 1,
                feePaid: 0,
                amount: 1000,
              ),
              RDPoDeposit(
                id: 'po-2',
                rdId: rd.id,
                depositedOn: DateTime(2026, 2, 18),
                installmentCount: 2,
                feePaid: 20,
                amount: 2020,
              ),
            ],
          },
        );
        addTearDown(ledgerRepo.dispose);

        final oldRd = rd.copyWith(startDate: DateTime(2025, 12, 5));
        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [oldRd]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: RDTransactionsSection(
                      deposit: oldRd,
                      isEmbeddedTab: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppButtonGroup<RDTransactionsTab>), findsOneWidget);
        expect(find.text(passbook.paymentsSegment(count: '1')), findsOneWidget);
        expect(
          find.text(passbook.poDepositsSegment(count: '2')),
          findsOneWidget,
        );
        expect(find.byType(RDTransactionTile), findsOneWidget);

        await tester.tap(find.text(passbook.poDepositsSegment(count: '2')));
        await tester.pumpAndSettle();

        expect(find.byType(RDTransactionTile), findsNothing);
        expect(find.text('2026'), findsOneWidget);
        expect(find.text('2025'), findsOneWidget);
        expect(
          find.text(passbook.poDepositTitle(amount: 2020.0.toRupeeFormat())),
          findsOneWidget,
        );
        expect(find.textContaining('Jan–Feb 2026 (#2–3)'), findsOneWidget);
        expect(find.textContaining('Dec 2025 (#1)'), findsOneWidget);
        expect(
          find.text(passbook.poDepositFromPocketCount(count: '2')),
          findsOneWidget,
        );
        expect(
          find.text(t.recurringDeposits.ledger.actions.undo),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Installment calendar month-year formatting', () {
    test('toShortMonthYearRangeTo formats same-month, same-year, and cross-year spans', () {
      expect(
        DateTime(2026, 10, 1).toShortMonthYearRangeTo(DateTime(2026, 10, 15)),
        'Oct 2026',
      );
      expect(
        DateTime(2026, 10, 1).toShortMonthYearRangeTo(DateTime(2026, 11, 1)),
        'Oct–Nov 2026',
      );
      expect(
        DateTime(2026, 12, 1).toShortMonthYearRangeTo(DateTime(2027, 1, 1)),
        'Dec 2026 – Jan 2027',
      );
    });

    test('RDLedgerProjection formats single installments, ranges, and out-of-range fallbacks', () {
      final projection = const RDLedgerProjector().project(
        RDLedgerFacts(deposit: rd.copyWith(startDate: DateTime(2025, 11, 5))),
        asOf: today,
      );

      expect(projection.formatInstallment(1), 'Nov 2025 (#1)');
      expect(projection.formatInstallmentRange(1, 1), 'Nov 2025 (#1)');
      expect(projection.formatInstallmentRange(1, 2), 'Nov–Dec 2025 (#1–2)');
      expect(
        projection.formatInstallmentRange(2, 3),
        'Dec 2025 – Jan 2026 (#2–3)',
      );
      expect(projection.formatInstallment(999), '#999');
      expect(projection.formatInstallmentRange(998, 999), '#998–999');
      const RDLedgerProjection? missing = null;
      expect(missing.formatInstallmentOrNo(4), '#4');
      expect(missing.formatInstallmentRangeOrNos(4, 4), '#4');
      expect(missing.formatInstallmentRangeOrNos(4, 6), '#4–6');
    });

    testWidgets(
      'RecurringDepositDetailScreen header shows zero-state labels when unpaid and month-year labels when paid',
      (tester) async {
        final ledgerRepo = FakeRDLedgerRepository();
        addTearDown(ledgerRepo.dispose);
        final customerRepo = FakeCustomerRepository(
          customers: [
            Customer(
              id: rd.customerId,
              name: rd.customerName ?? 'Bruce Wayne',
              phone: '9876543210',
            ),
          ],
        );

        Future<void> pumpDetail(RecurringDeposit deposit) async {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                clockProvider.overrideWithValue(() => today),
                customerRepositoryProvider.overrideWithValue(customerRepo),
                recurringDepositRepositoryProvider.overrideWithValue(
                  FakeRecurringDepositRepository(deposits: [deposit]),
                ),
                rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: RecurringDepositDetailScreen(depositId: deposit.id),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpDetail(rd);
        expect(
          find.text(t.recurringDeposits.detailTabs.notStartedYet),
          findsOneWidget,
        );

        await pumpDetail(rd.copyWith(initialPaidInstallments: 2));
        expect(
          find.text(
            t.recurringDeposits.detailTabs.throughMonth(month: 'Feb 2026 (#2)'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'RDDepositSheet single-month stepper shows single month-year label instead of a range',
      (tester) async {
        final ledgerRepo = FakeRDLedgerRepository();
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
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () => showRDDepositSheet(
                      context,
                      rdId: rd.id,
                      initialCount: 1,
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Jan 2026 (#1)'), findsOneWidget);
        expect(
          find.textContaining(t.recurringDeposits.ledger.depositNothingYet),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'RecurringDepositFormScreen shows live calendar preview for initialPaidInstallments and month-year when locked',
      (tester) async {
        final customerRepo = FakeCustomerRepository(
          customers: [
            Customer(
              id: rd.customerId,
              name: rd.customerName ?? 'Bruce Wayne',
              phone: '9876543210',
            ),
          ],
        );
        final editableRd = rd.copyWith(
          startDate: DateTime(2026, 1, 5),
          initialPaidInstallments: 12,
        );
        final emptyLedgerRepo = FakeRDLedgerRepository();
        addTearDown(emptyLedgerRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(customerRepo),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [editableRd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(emptyLedgerRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositFormScreen(depositId: editableRd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.fields.initialPaidPreview(
              through: 'Dec 2026',
              next: 'Jan 2027',
            ),
          ),
          findsOneWidget,
        );

        final paidField = find.widgetWithText(
          TextFormField,
          t.recurringDeposits.fields.initialPaidInstallments,
        );
        await tester.ensureVisible(paidField);
        await tester.enterText(paidField, '60');
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.fields.initialPaidAllSettled(
              count: '60',
              through: 'Dec 2030',
            ),
          ),
          findsOneWidget,
        );

        final lockedLedgerRepo = FakeRDLedgerRepository(
          transactions: {
            editableRd.id: [
              RDTransaction(
                id: 'tx-lock',
                rdId: editableRd.id,
                amount: 1000,
                paidDate: DateTime(2026, 4, 10),
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
        );
        addTearDown(lockedLedgerRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(customerRepo),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [editableRd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(lockedLedgerRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositFormScreen(depositId: editableRd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.fields.initialPaidThrough(
              count: '12',
              month: 'Dec 2026',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    test('RDMonthlyOperationItem.periodLabel shows single month normally and full unpaid range with arrears', () {
      final summary = RDLedgerSummary.pristine(rd, today);
      final dec = RDInstallment(
        id: 'i-1',
        rdId: rd.id,
        installmentNo: 1,
        installmentDate: DateTime(2025, 12, 5),
        dueDate: DateTime(2025, 12, 15),
        installmentAmount: 1000,
      );
      final feb = RDInstallment(
        id: 'i-3',
        rdId: rd.id,
        installmentNo: 3,
        installmentDate: DateTime(2026, 2, 5),
        dueDate: DateTime(2026, 2, 15),
        installmentAmount: 1000,
      );

      final single = RDMonthlyOperationItem(
        deposit: rd,
        installment: feb,
        summary: summary,
      );
      expect(single.periodLabel, 'Feb 2026 (#3)');

      final arrears = RDMonthlyOperationItem(
        deposit: rd,
        installment: feb,
        summary: summary,
        priorOpen: [dec],
      );
      expect(arrears.periodLabel, 'Dec 2025 – Feb 2026 (#1–3)');
    });

    testWidgets(
      'RecurringDepositDetailScreen header merges Owes and from-pocket into a single line',
      (tester) async {
        final customerRepo = FakeCustomerRepository(
          customers: [
            Customer(
              id: rd.customerId,
              name: rd.customerName ?? 'Bruce Wayne',
              phone: '9876543210',
            ),
          ],
        );

        // Case 1: owed == receivable (only opening receivable, no overdue installments).
        final allFromPocketRd = rd.copyWith(
          initialPaidInstallments: 4,
          openingReceivable: 10000,
        );
        final ledgerRepo1 = FakeRDLedgerRepository();
        addTearDown(ledgerRepo1.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(customerRepo),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [allFromPocketRd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo1),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositDetailScreen(depositId: allFromPocketRd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.detailTabs.owesFromPocket(
              amount: 10000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Receivable'), findsNothing);

        // Case 2: owed > receivable > 0 (opening receivable + 1 overdue month with fee).
        final mixedRd = rd.copyWith(
          initialPaidInstallments: 3,
          openingReceivable: 1000,
        );
        final ledgerRepo2 = FakeRDLedgerRepository();
        addTearDown(ledgerRepo2.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(customerRepo),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [mixedRd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo2),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositDetailScreen(depositId: mixedRd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.recurringDeposits.detailTabs.owesWithFeeAndFromPocket(
              amount: 2010.0.toRupeeFormat(),
              fee: 10.0.toRupeeFormat(),
              fromPocket: 1000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Receivable'), findsNothing);
      },
    );
  });

  group('Physical passbook redesign', () {
    test('RDLedgerProjector derives customerPaidOn, poRunningBalance (principal only), and PO visit running balances', () {
      final seededRd = rd.copyWith(
        startDate: DateTime(2025, 1, 5),
        initialPaidInstallments: 12,
      );
      final facts = RDLedgerFacts(
        deposit: seededRd,
        transactions: [
          RDTransaction(
            id: 'tx-13',
            rdId: seededRd.id,
            amount: 1000,
            paidDate: DateTime(2026, 1, 10),
            paymentMode: RDPaymentMode.cash,
          ),
          RDTransaction(
            id: 'tx-14',
            rdId: seededRd.id,
            amount: 1020,
            paidDate: DateTime(2026, 3, 20),
            paymentMode: RDPaymentMode.upi,
          ),
          RDTransaction(
            id: 'tx-15',
            rdId: seededRd.id,
            amount: 1000,
            paidDate: DateTime(2026, 4, 5),
            paymentMode: RDPaymentMode.cash,
          ),
        ],
        poDeposits: [
          RDPoDeposit(
            id: 'po-1',
            rdId: seededRd.id,
            depositedOn: DateTime(2026, 1, 12),
            installmentCount: 1,
            feePaid: 0,
            amount: 1000,
          ),
          RDPoDeposit(
            id: 'po-2',
            rdId: seededRd.id,
            depositedOn: DateTime(2026, 3, 20),
            installmentCount: 1,
            feePaid: 20,
            amount: 1020,
          ),
        ],
      );

      final projection = const RDLedgerProjector().project(facts, asOf: today);

      // Baseline #12 carries opening balance ₹12,000, no customerPaidOn.
      final inst12 = projection.byNo(12)!;
      expect(inst12.poRunningBalance, 12000.0);
      expect(inst12.customerPaidOn, isNull);

      // #13 collected 10 Jan, deposited 12 Jan -> Bal ₹13,000.
      final inst13 = projection.byNo(13)!;
      expect(inst13.customerPaidOn, DateTime(2026, 1, 10));
      expect(inst13.poDepositedOn, DateTime(2026, 1, 12));
      expect(inst13.poRunningBalance, 13000.0);

      // #14 had ₹20 default fee, but PO running balance is principal-only (₹14,000).
      final inst14 = projection.byNo(14)!;
      expect(inst14.customerPaidOn, DateTime(2026, 3, 20));
      expect(inst14.poDepositedOn, DateTime(2026, 3, 20));
      expect(inst14.poRunningBalance, 14000.0);

      // #15 collected in hand, not yet at PO -> no poRunningBalance yet.
      final inst15 = projection.byNo(15)!;
      expect(inst15.customerPaidOn, DateTime(2026, 4, 5));
      expect(inst15.poRunningBalance, isNull);

      expect(projection.poDepositedPrincipal, 14000.0);
      expect(projection.totalScheduledPrincipal, 60000.0);

      final visits = projection.poVisitEntries(facts.poDeposits);
      expect(visits.length, 2);
      // Newest first: po-2 (#14) -> ₹14,000, po-1 (#13) -> ₹13,000.
      expect(visits[0].runningBalance, 14000.0);
      expect(visits[1].runningBalance, 13000.0);
    });

    testWidgets(
      'RDInstallmentTile shows PO/collected dates, running balance, and Prior to app without overflow at 2.0x text',
      (tester) async {
        final passbook = t.recurringDeposits.ledger.passbook;
        final diffDayDeposited = RDInstallment(
          id: 'i-13',
          rdId: rd.id,
          installmentNo: 13,
          installmentDate: DateTime(2026, 1, 1),
          dueDate: DateTime(2026, 1, 15),
          installmentAmount: 1000,
          customerPaidAmount: 1000,
          customerPaidOn: DateTime(2026, 1, 10),
          poDepositedOn: DateTime(2026, 1, 12),
        );
        final sameDayDeposited = RDInstallment(
          id: 'i-14',
          rdId: rd.id,
          installmentNo: 14,
          installmentDate: DateTime(2026, 2, 1),
          dueDate: DateTime(2026, 2, 15),
          installmentAmount: 1000,
          customerPaidAmount: 1000,
          customerPaidOn: DateTime(2026, 2, 12),
          poDepositedOn: DateTime(2026, 2, 12),
        );
        final inHand = RDInstallment(
          id: 'i-15',
          rdId: rd.id,
          installmentNo: 15,
          installmentDate: DateTime(2026, 3, 1),
          dueDate: DateTime(2026, 3, 15),
          installmentAmount: 1000,
          customerPaidAmount: 1000,
          customerPaidOn: DateTime(2026, 3, 11),
        );
        final baseline = RDInstallment(
          id: 'i-12',
          rdId: rd.id,
          installmentNo: 12,
          installmentDate: DateTime(2025, 12, 1),
          dueDate: DateTime(2025, 12, 15),
          installmentAmount: 1000,
          isOpeningBaseline: true,
          customerPaidAmount: 1000,
          poDepositedOn: DateTime(2025, 12, 15),
        );

        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      RDInstallmentTile(installment: baseline, now: today),
                      RDInstallmentTile(
                        installment: diffDayDeposited,
                        now: today,
                      ),
                      RDInstallmentTile(
                        installment: sameDayDeposited,
                        now: today,
                      ),
                      RDInstallmentTile(installment: inHand, now: today),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        final card = t.recurringDeposits.monthlyOperations.card;
        expect(
          find.text(t.recurringDeposits.ledger.statuses.baseline),
          findsOneWidget,
        );
        expect(
          find.text(passbook.balanceShort(amount: 12000.0.toRupeeFormat())),
          findsOneWidget,
        );
        expect(
          find.text(passbook.stepWithDate(step: card.stepPaid, date: '10 Jan')),
          findsOneWidget,
        );
        expect(
          find.text(passbook.stepWithDate(step: card.stepPo, date: '12 Jan')),
          findsOneWidget,
        );
        expect(
          find.text(passbook.balanceShort(amount: 13000.0.toRupeeFormat())),
          findsOneWidget,
        );
        expect(
          find.text(passbook.stepWithDate(step: card.stepPaid, date: '12 Feb')),
          findsOneWidget,
        );
        expect(
          find.text(passbook.stepWithDate(step: card.stepPo, date: '12 Feb')),
          findsOneWidget,
        );
        expect(
          find.text(passbook.balanceShort(amount: 14000.0.toRupeeFormat())),
          findsOneWidget,
        );
        expect(
          find.text(passbook.stepWithDate(step: card.stepPaid, date: '11 Mar')),
          findsOneWidget,
        );
        expect(find.text(passbook.dueOn(date: '15 Mar')), findsOneWidget);
        expect(
          find.text(passbook.balanceShort(amount: 15000.0.toRupeeFormat())),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RDYearlyAccordion collapses baseline into expandable Opening balance row and shows ending PO balance on year header',
      (tester) async {
        final schedule = t.recurringDeposits.ledger.schedule;
        final seededRd = rd.copyWith(
          startDate: DateTime(2025, 1, 5),
          initialPaidInstallments: 14,
        );
        final facts = RDLedgerFacts(
          deposit: seededRd,
          transactions: [
            RDTransaction(
              id: 'tx-15',
              rdId: seededRd.id,
              amount: 1000,
              paidDate: DateTime(2026, 3, 10),
              paymentMode: RDPaymentMode.cash,
            ),
          ],
          poDeposits: [
            RDPoDeposit(
              id: 'po-15',
              rdId: seededRd.id,
              depositedOn: DateTime(2026, 3, 12),
              installmentCount: 1,
              feePaid: 0,
              amount: 1000,
            ),
          ],
        );
        final projection = const RDLedgerProjector().project(
          facts,
          asOf: today,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: RDYearlyAccordion(
                  rdId: seededRd.id,
                  installments: projection.installments,
                  now: today,
                  nextDueNo: projection.summary.nextDueNo,
                  onTapMonth: (_) {},
                ),
              ),
            ),
          ),
        );

        // Opening balance row summarizes #1–#14 and starts collapsed.
        expect(find.text(schedule.openingBalanceTitle(n: 14)), findsOneWidget);
        expect(find.text(14000.0.toRupeeFormat()), findsOneWidget);
        expect(find.text('January 2025 (#1)'), findsNothing);

        // Year 1 (#1–12) is fully baseline so it is omitted; Year 2 (#15–24) carries Bal ₹15,000.
        expect(find.textContaining('Year 1'), findsNothing);
        expect(
          find.text(
            schedule.yearSummaryWithBalance(
              year: '2',
              span: 'Mar–Dec 2026',
              settled: '1',
              total: '10',
              balance: 15000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );

        // Tapping Opening balance expands to reveal baseline months.
        await tester.tap(find.text(schedule.openingBalanceTitle(n: 14)));
        await tester.pumpAndSettle();
        expect(find.text('January 2025 (#1)'), findsOneWidget);
      },
    );

    testWidgets(
      'Detail header shows paid-to-date total, inspector shows Collected on and Passbook balance, and PO visits show running balance',
      (tester) async {
        final ledgerRepo = FakeRDLedgerRepository(
          transactions: {
            rd.id: [
              RDTransaction(
                id: 'tx-1',
                rdId: rd.id,
                amount: 1000,
                paidDate: DateTime(2026, 1, 10),
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
          poDeposits: {
            rd.id: [
              RDPoDeposit(
                id: 'po-1',
                rdId: rd.id,
                depositedOn: DateTime(2026, 1, 12),
                installmentCount: 1,
                feePaid: 0,
                amount: 1000,
              ),
            ],
          },
        );
        addTearDown(ledgerRepo.dispose);

        final customerRepo = FakeCustomerRepository(
          customers: [
            Customer(
              id: rd.customerId,
              name: rd.customerName ?? 'Bruce Wayne',
              phone: '9876543210',
            ),
          ],
        );

        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            customerRepositoryProvider.overrideWithValue(customerRepo),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [rd]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositDetailScreen(depositId: rd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Header balance card shows ₹1,000 of ₹60,000 and 1/60 mo alongside the progress bar.
        expect(find.text(1000.0.toRupeeFormat()), findsWidgets);
        expect(
          find.text(
            t.recurringDeposits.detailTabs.ofTotal(
              total: 60000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            t.recurringDeposits.detailTabs.monthsProgress(
              done: '1',
              total: '60',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            t.recurringDeposits.detailTabs.throughMonth(month: 'Jan 2026 (#1)'),
          ),
          findsOneWidget,
        );

        // Switch to Transactions -> PO Deposits and verify Bal ₹1,000 appears.
        await tester.tap(
          find.text(t.recurringDeposits.detailTabs.transactions),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(
            t.recurringDeposits.ledger.passbook.poDepositsSegment(count: '1'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            t.recurringDeposits.ledger.passbook.balanceShort(
              amount: 1000.0.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );

        // Inspector for #1 shows Collected on, Deposited on, and Passbook balance.
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RDMonthInspectorSheet(
                    rdId: rd.id,
                    installmentNo: 1,
                    onCollect: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(t.recurringDeposits.ledger.inspector.collectedOn),
          findsOneWidget,
        );
        expect(find.text(DateTime(2026, 1, 10).toAppFormat()), findsOneWidget);
        expect(
          find.text(t.recurringDeposits.ledger.inspector.depositedOn),
          findsOneWidget,
        );
        expect(find.text(DateTime(2026, 1, 12).toAppFormat()), findsOneWidget);
        expect(
          find.text(t.recurringDeposits.ledger.inspector.passbookBalance),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'showRDMonthInspectorSheet opens as 380dp trailing side sheet with >=48dp close button on desktop (including not-found fallback) and keeps close button on compact phone',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            customerRepositoryProvider.overrideWithValue(
              FakeCustomerRepository(customers: const []),
            ),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [rd]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(
              FakeRDLedgerRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        Future<void> pumpTrigger(
          Size size, {
          required int installmentNo,
        }) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showRDMonthInspectorSheet(
                        context,
                        rdId: rd.id,
                        installmentNo: installmentNo,
                      ),
                      child: const Text('Inspect'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Inspect'));
          await tester.pumpAndSettle();
        }

        // 1. Desktop (1440x900) -> 380dp trailing side sheet with >=48dp close button.
        await pumpTrigger(const Size(1440, 900), installmentNo: 1);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        final sheetRect = tester.getRect(
          find
              .ancestor(
                of: find.byType(RDMonthInspectorSheet),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(sheetRect.right, closeTo(1440, 1.0));
        expect(sheetRect.width, closeTo(AppDimensions.sideSheetWidth, 1.0));

        final closeFinder = find.byTooltip(t.common.close);
        expect(closeFinder, findsOneWidget);
        final closeButtonFinder = find.ancestor(
          of: closeFinder,
          matching: find.byType(IconButton),
        );
        expect(
          tester.getSize(closeButtonFinder).width,
          greaterThanOrEqualTo(AppDimensions.minTapTarget),
        );
        expect(
          tester.getSize(closeButtonFinder).height,
          greaterThanOrEqualTo(AppDimensions.minTapTarget),
        );
        await tester.tap(closeFinder);
        await tester.pumpAndSettle();
        expect(find.byType(RDMonthInspectorSheet), findsNothing);

        // 2. Desktop not-found state still exposes the close button.
        await pumpTrigger(const Size(1440, 900), installmentNo: 999);
        expect(find.byTooltip(t.common.close), findsOneWidget);
        await tester.tap(find.byTooltip(t.common.close));
        await tester.pumpAndSettle();
        expect(find.byType(RDMonthInspectorSheet), findsNothing);

        // 3. Compact phone (360x800) -> BottomSheet keeps close button matching AppSheetHeader.
        await pumpTrigger(const Size(360, 800), installmentNo: 1);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.byTooltip(t.common.close), findsOneWidget);
        await tester.tap(find.byTooltip(t.common.close));
        await tester.pumpAndSettle();
        expect(find.byType(RDMonthInspectorSheet), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RDDetailBalanceHeader shows skeletonized summary with flat LinearProgressIndicator on first load and settles without vertical jump',
      (tester) async {
        final projection = const RDLedgerProjector().project(
          RDLedgerFacts(deposit: rd.copyWith(initialPaidInstallments: 12)),
          asOf: today,
        );

        Widget buildHeader(
          AsyncValue<RDLedgerProjection> projectionAsync, {
          RecurringDeposit? customDeposit,
          ThemeData? theme,
          double textScale = 1.0,
          double width = 412,
        }) {
          final effectiveTheme = theme ?? AppTheme.lightTheme;
          return ProviderScope(
            child: MaterialApp(
              theme: effectiveTheme,
              home: SkeletonizerConfig(
                data: AppTheme.skeletonizerConfig(effectiveTheme.colorScheme),
                child: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 800),
                    textScaler: TextScaler.linear(textScale),
                  ),
                  child: Scaffold(
                    body: SizedBox(
                      width: width,
                      child: RDDetailBalanceHeader(
                        deposit:
                            customDeposit ??
                            rd.copyWith(initialPaidInstallments: 12),
                        projectionAsync: projectionAsync,
                        poDeposits: const [],
                        isBusy: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final skeletonizerFinder = find.bySubtype<Skeletonizer>();
        final progressShadeFinder = find.ancestor(
          of: find.byType(AppLinearProgress),
          matching: find.bySubtype<Skeleton>(),
        );
        final allSkeletonWrappersFinder = find.bySubtype<Skeleton>();

        await tester.pumpWidget(buildHeader(const AsyncLoading()));
        await tester.pump(const Duration(milliseconds: 50));
        final loadingProgress = tester.widget<AppLinearProgress>(
          find.byType(AppLinearProgress),
        );
        expect(loadingProgress.wavy, isFalse);
        expect(loadingProgress.value, 0.0);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        final loadingSkeletonizers = tester
            .widgetList<Skeletonizer>(skeletonizerFinder)
            .toList();
        expect(loadingSkeletonizers, hasLength(1));
        expect(loadingSkeletonizers.single.enabled, isTrue);

        // Progress bar uses Skeleton.shade (not Skeleton.leaf) so CustomPaint
        // track and stop dot both shimmer cleanly; pill uses Skeleton.leaf.
        final loadingProgressShade = tester.widget<Skeleton>(
          progressShadeFinder,
        );
        expect(loadingProgressShade.enabled, isTrue);
        expect(loadingProgressShade.runtimeType.toString(), contains('Shade'));
        final loadingWrappers = tester
            .widgetList<Skeleton>(allSkeletonWrappersFinder)
            .toList();
        expect(loadingWrappers, hasLength(2));
        expect(loadingWrappers.every((s) => s.enabled), isTrue);

        expect(find.bySemanticsLabel(t.common.loading), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            t.recurringDeposits.detailTabs.passbookBalanceLabel,
          ),
          findsNothing,
        );

        final loadingTileHeight = tester
            .getSize(find.byType(AppGroupTile).first)
            .height;

        await tester.pumpWidget(buildHeader(AsyncData(projection)));
        await tester.pumpAndSettle();
        final loadedProgress = tester.widget<AppLinearProgress>(
          find.byType(AppLinearProgress),
        );
        expect(loadedProgress.wavy, isFalse);
        expect(loadedProgress.value, greaterThan(0.0));
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        final loadedSkeletonizers = tester
            .widgetList<Skeletonizer>(skeletonizerFinder)
            .toList();
        expect(loadedSkeletonizers, hasLength(1));
        expect(loadedSkeletonizers.single.enabled, isFalse);

        final loadedWrappers = tester
            .widgetList<Skeleton>(allSkeletonWrappersFinder)
            .toList();
        expect(loadedWrappers, hasLength(2));
        expect(loadedWrappers.every((s) => !s.enabled), isTrue);
        expect(find.bySemanticsLabel(t.common.loading), findsNothing);
        expect(
          find.bySemanticsLabel(
            t.recurringDeposits.detailTabs.passbookBalanceLabel,
          ),
          findsOneWidget,
        );

        final loadedTileHeight = tester
            .getSize(find.byType(AppGroupTile).first)
            .height;
        expect(loadedTileHeight, closeTo(loadingTileHeight, 2.0));

        // Large-text stacked mode (360dp @ 2.0x) holds height cleanly without overflow.
        await tester.pumpWidget(
          buildHeader(
            const AsyncLoading(),
            theme: AppTheme.darkTheme,
            textScale: 2.0,
            width: 360,
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        final stackedLoadingHeight = tester
            .getSize(find.byType(AppGroupTile).first)
            .height;

        await tester.pumpWidget(
          buildHeader(
            AsyncData(projection),
            theme: AppTheme.darkTheme,
            textScale: 2.0,
            width: 360,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(AppGroupTile).first).height,
          closeTo(stackedLoadingHeight, 16.0),
        );

        // Edge case: zero-tenure deposit during first load under Accessible Light theme.
        await tester.pumpWidget(
          buildHeader(
            const AsyncLoading(),
            customDeposit: rd.copyWith(termYears: 0, termMonths: 0),
            theme: AppTheme.accessibleLightTheme,
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(
          tester.widgetList<Skeletonizer>(skeletonizerFinder),
          hasLength(1),
        );
      },
    );
  });
}
