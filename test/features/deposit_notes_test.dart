import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/one_time_deposit_card.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_form_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_account_identity.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_monthly_operation_card.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/recurring_deposit_card.dart';
import 'package:postfolio/i18n/strings.g.dart';

void main() {
  final today = DateTime(2026, 4, 20);
  final customer = Customer(
    id: 'cust-ramesh',
    name: 'Ramesh Kumar',
    phone: '9876543210',
  );

  group('Deposit Account Notes (RD & OTD)', () {
    test(
      'RecurringDeposit.create/update and OneTimeDeposit.create trim notes and allow note edits when ledger-locked',
      () {
        final createdRd = RecurringDeposit.create(
          id: 'rd-1',
          customerId: customer.id,
          schemeType: RecurringSchemeType.recurringDeposit,
          installmentAmount: 1000,
          startDate: DateTime(2026, 1, 5),
          notes: '  Bakery MG Road  ',
        );
        expect(createdRd, isA<Success<RecurringDeposit, String>>());
        final rd = (createdRd as Success<RecurringDeposit, String>).value;
        expect(rd.notes, 'Bakery MG Road');

        final updatedRd = RecurringDeposit.update(
          existing: rd,
          customerId: rd.customerId,
          schemeType: rd.schemeType,
          installmentAmount: rd.installmentAmount,
          termYears: rd.termYears,
          termMonths: rd.termMonths,
          interestRate: rd.interestRate,
          startDate: rd.startDate,
          hasPayments: true,
          notes: 'Daughter RD',
        );
        expect(updatedRd, isA<Success<RecurringDeposit, String>>());
        expect(
          (updatedRd as Success<RecurringDeposit, String>).value.notes,
          'Daughter RD',
        );

        final blankOtd = OneTimeDeposit.create(
          id: 'otd-1',
          customerId: customer.id,
          schemeType: OneTimeSchemeType.timeDeposit,
          principalAmount: 25000,
          startDate: DateTime(2026, 1, 5),
          notes: '   ',
        );
        expect(blankOtd, isA<Success<OneTimeDeposit, String>>());
        expect(
          (blankOtd as Success<OneTimeDeposit, String>).value.notes,
          isNull,
        );

        // Domain note clamping & sheet identity inclusion.
        final longNote = 'x' * (BaseDeposit.maxNoteLength + 20);
        expect(
          BaseDeposit.normalizeNote(longNote)?.length,
          BaseDeposit.maxNoteLength,
        );
        expect(
          rdAccountIdentity(
            rd.copyWith(serialNo: '10', accountNo: '0200010010'),
          ),
          'Sl 10 · A/c …0010 · Bakery MG Road',
        );

        // Domain onboarding preview & owed breakdown helpers.
        expect(
          RDScheduleFactory.formatOnboardingPreview(
            startDate: DateTime(2026, 1, 5),
            totalMonths: 60,
            rawPaidCount: '12',
          ),
          t.recurringDeposits.fields.initialPaidPreview(
            through: 'Dec 2026',
            next: 'Jan 2027',
          ),
        );
        expect(
          RDLedgerSummary(
            rdId: rd.id,
            factsVersion: 1,
            projectedOn: today,
            owedByCustomer: 1000,
            receivable: 1000,
          ).owedBreakdown,
          isA<RDOwedAllFromPocket>(),
        );
        expect(
          RDLedgerSummary(
            rdId: rd.id,
            factsVersion: 1,
            projectedOn: today,
            owedByCustomer: 2000,
            receivable: 1000,
          ).owedBreakdown,
          isA<RDOwedMixed>(),
        );
      },
    );

    test(
      'RD list, OTD list, and Monthly Hub search match deposit notes',
      () async {
        final rd1 = RecurringDeposit(
          id: 'rd-1',
          serialNo: '1',
          accountNo: '0200010001',
          customerId: customer.id,
          customerName: customer.name,
          schemeType: RecurringSchemeType.recurringDeposit,
          status: RecurringDepositStatus.active,
          installmentAmount: 1000,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 1, 5),
          notes: 'Bakery MG Road',
        );
        final rd2 = rd1.copyWith(
          id: 'rd-2',
          serialNo: '2',
          accountNo: '0200010002',
          notes: 'S/o Basavaraj',
        );
        final otd1 = OneTimeDeposit(
          id: 'otd-1',
          accountNo: '0300010001',
          customerId: customer.id,
          customerName: customer.name,
          schemeType: OneTimeSchemeType.timeDeposit,
          status: OneTimeDepositStatus.active,
          principalAmount: 50000,
          interestRate: 7.5,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 1, 5),
          notes: 'Shop FD',
        );
        final otd2 = otd1.copyWith(
          id: 'otd-2',
          accountNo: '0300010002',
          notes: null,
        );

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final ledgerRepo = FakeRDLedgerRepository();
        addTearDown(ledgerRepo.dispose);
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWithValue(() => today),
            customerRepositoryProvider.overrideWithValue(
              FakeCustomerRepository(customers: [customer]),
            ),
            recurringDepositRepositoryProvider.overrideWithValue(
              FakeRecurringDepositRepository(deposits: [rd1, rd2]),
            ),
            oneTimeDepositRepositoryProvider.overrideWithValue(
              FakeOneTimeDepositRepository(deposits: [otd1, otd2]),
            ),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
          ],
        );
        addTearDown(container.dispose);

        final sub1 = container.listen(
          recurringDepositsControllerProvider,
          (_, _) {},
        );
        final sub2 = container.listen(
          oneTimeDepositsControllerProvider,
          (_, _) {},
        );
        final sub3 = container.listen(monthlyOperationItemsProvider, (_, _) {});
        addTearDown(() {
          sub1.close();
          sub2.close();
          sub3.close();
        });

        await container.read(recurringDepositsControllerProvider.future);
        await container.read(oneTimeDepositsControllerProvider.future);
        await container.read(monthlyOperationItemsProvider.future);

        container
            .read(recurringListCriteriaProvider.notifier)
            .updateSearch('bakery');
        final rdMatches = await container.read(
          filteredRecurringDepositsProvider.future,
        );
        expect(rdMatches.map((d) => d.id), ['rd-1']);

        container
            .read(oneTimeListCriteriaProvider.notifier)
            .updateSearch('shop fd');
        final otdMatches = await container.read(
          filteredOneTimeDepositsProvider.future,
        );
        expect(otdMatches.map((d) => d.id), ['otd-1']);

        container
            .read(rDHubFiltersProvider.notifier)
            .setSearchQuery('basavaraj');
        final hubMatches = await container.read(
          filteredMonthlyOperationsProvider.future,
        );
        expect(hubMatches.map((i) => i.deposit.id), ['rd-2']);
      },
    );

    testWidgets(
      'Monthly Hub card, RD/OTD list tiles, RD Detail, and RD Form display Account Note cleanly',
      (tester) async {
        final rd = RecurringDeposit(
          id: 'rd-note-1',
          serialNo: '10',
          accountNo: '0200010010',
          customerId: customer.id,
          customerName: customer.name,
          schemeType: RecurringSchemeType.recurringDeposit,
          status: RecurringDepositStatus.active,
          installmentAmount: 1000,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 1, 5),
          notes: 'Bakery MG Road',
        );
        final otd = OneTimeDeposit(
          id: 'otd-note-1',
          accountNo: '0300010010',
          customerId: customer.id,
          customerName: customer.name,
          schemeType: OneTimeSchemeType.timeDeposit,
          status: OneTimeDepositStatus.active,
          principalAmount: 50000,
          interestRate: 7.5,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 1, 5),
          notes: 'Shop FD',
        );
        final item = RDMonthlyOperationItem(
          deposit: rd,
          installment: RDInstallment(
            id: 'inst-4',
            rdId: rd.id,
            installmentNo: 4,
            installmentDate: DateTime(2026, 4, 5),
            dueDate: DateTime(2026, 4, 15),
            installmentAmount: 1000,
          ),
          summary: RDLedgerSummary.pristine(rd, today),
        );

        final ledgerRepo = FakeRDLedgerRepository();
        addTearDown(ledgerRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(
                FakeCustomerRepository(customers: [customer]),
              ),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [rd]),
              ),
              oneTimeDepositRepositoryProvider.overrideWithValue(
                FakeOneTimeDepositRepository(deposits: [otd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      RDMonthlyOperationCard(
                        item: item,
                        evaluationDate: today,
                        onCollect: () {},
                        onDeposit: () {},
                        onTap: () {},
                      ),
                      RecurringDepositCard(deposit: rd),
                      OneTimeDepositCard(deposit: otd),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bakery MG Road'), findsNWidgets(2));
        expect(find.text('Shop FD'), findsOneWidget);

        // Detail screen Account Info displays Account Note.
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('detail_scope'),
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(
                FakeCustomerRepository(customers: [customer]),
              ),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [rd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositDetailScreen(depositId: rd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text(t.recurringDeposits.fields.notes),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text(t.recurringDeposits.fields.notes), findsOneWidget);
        expect(find.text('Bakery MG Road'), findsOneWidget);

        // Form screen populates Account Note.
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('form_scope'),
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(
                FakeCustomerRepository(customers: [customer]),
              ),
              recurringDepositRepositoryProvider.overrideWithValue(
                FakeRecurringDepositRepository(deposits: [rd]),
              ),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: RecurringDepositFormScreen(depositId: rd.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final noteField = find.widgetWithText(
          TextFormField,
          t.recurringDeposits.fields.notes,
        );
        expect(noteField, findsOneWidget);
        expect(find.text('Bakery MG Road'), findsOneWidget);
      },
    );

    test(
      'editing notes succeeds on extended 10-year RD with >60 initial paid installments while raw 10-year tenure remains rejected',
      () async {
        final extended10YrRd = RecurringDeposit(
          id: 'rd-ext-10y',
          serialNo: '352',
          accountNo: '0200010352',
          customerId: customer.id,
          customerName: customer.name,
          schemeType: RecurringSchemeType.recurringDeposit,
          status: RecurringDepositStatus.active,
          installmentAmount: 1000,
          interestRate: 7.3,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2017, 2, 22),
          initialPaidInstallments: 118,
          extensions: [
            DepositExtension(
              id: 'ext-1',
              extensionNo: 1,
              extendedFromDate: DateTime(2022, 2, 22),
              addedYears: 5,
              addedMonths: 0,
              interestRate: 7.3,
              rdMode: RDExtensionMode.withDeposits,
            ),
          ],
        );

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final rdRepo = FakeRecurringDepositRepository(
          deposits: [extended10YrRd],
        );
        final ledgerRepo = FakeRDLedgerRepository();
        addTearDown(ledgerRepo.dispose);
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWithValue(() => today),
            customerRepositoryProvider.overrideWithValue(
              FakeCustomerRepository(customers: [customer]),
            ),
            recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
            rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
          ],
        );
        addTearDown(container.dispose);

        final rdSub = container.listen(
          recurringDepositsControllerProvider,
          (_, _) {},
        );
        addTearDown(rdSub.close);
        await container.read(recurringDepositsControllerProvider.future);

        // 1. Extended 10-year RD with 118 initial paid (>60 base): saving note succeeds.
        final extRes = await container
            .read(recurringDepositsControllerProvider.notifier)
            .saveRecurringDeposit(
              id: extended10YrRd.id,
              serialNo: extended10YrRd.serialNo,
              accountNo: extended10YrRd.accountNo,
              installmentAmount: extended10YrRd.installmentAmount.toString(),
              customerId: extended10YrRd.customerId,
              schemeType: extended10YrRd.schemeType,
              startDate: extended10YrRd.startDate,
              termYears: extended10YrRd.termYears,
              termMonths: extended10YrRd.termMonths,
              interestRate: extended10YrRd.interestRate.toString(),
              initialPaidInstallments: extended10YrRd.initialPaidInstallments
                  .toString(),
              notes: 'Extended 10Y note',
            );
        expect(extRes, isA<Success<void, String>>());
        final savedExt =
            (await rdRepo.watchRecurringDepositById(extended10YrRd.id).first
                    as Success<RecurringDeposit, String>)
                .value;
        expect(savedExt.notes, 'Extended 10Y note');
        expect(savedExt.extensions.length, 1);
        expect(savedExt.initialPaidInstallments, 118);

        // 2. Non-canonical 10-year base tenure remains strictly rejected.
        final raw10YrRes = await container
            .read(recurringDepositsControllerProvider.notifier)
            .saveRecurringDeposit(
              installmentAmount: '1000',
              customerId: customer.id,
              schemeType: RecurringSchemeType.recurringDeposit,
              startDate: today,
              termYears: 10,
              termMonths: 0,
              interestRate: '6.7',
            );
        expect(raw10YrRes, isA<Failure<void, String>>());
      },
    );

    testWidgets(
      'RecurringDepositFormScreen lets user edit and save notes on an extended 10-year RD with >60 initial paid installments',
      (tester) async {
        final extended10YrRd = RecurringDeposit(
          id: 'rd-ext-form-10y',
          serialNo: '105',
          accountNo: '0200010105',
          customerId: customer.id,
          customerName: customer.name,
          schemeType: RecurringSchemeType.recurringDeposit,
          status: RecurringDepositStatus.active,
          installmentAmount: 1000,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2019, 1, 5),
          initialPaidInstallments: 80,
          extensions: [
            DepositExtension(
              id: 'ext-1',
              extensionNo: 1,
              extendedFromDate: DateTime(2024, 1, 5),
              addedYears: 5,
              addedMonths: 0,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withDeposits,
            ),
          ],
        );
        final rdRepo = FakeRecurringDepositRepository(
          deposits: [extended10YrRd],
        );
        final ledgerRepo = FakeRDLedgerRepository();
        addTearDown(ledgerRepo.dispose);

        final router = GoRouter(
          initialLocation: '/edit',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const Scaffold(body: Text('home')),
              routes: [
                GoRoute(
                  path: 'edit',
                  builder: (context, state) =>
                      RecurringDepositFormScreen(depositId: extended10YrRd.id),
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(() => today),
              customerRepositoryProvider.overrideWithValue(
                FakeCustomerRepository(customers: [customer]),
              ),
              recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
              rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final noteField = find.widgetWithText(
          TextFormField,
          t.recurringDeposits.fields.notes,
        );
        await tester.enterText(noteField, 'Shop extended RD');
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.common.saveChanges));
        await tester.pumpAndSettle();

        final saved =
            (await rdRepo.watchRecurringDepositById(extended10YrRd.id).first
                    as Success<RecurringDeposit, String>)
                .value;
        expect(saved.notes, 'Shop extended RD');
        expect(saved.initialPaidInstallments, 80);
      },
    );
  });
}
