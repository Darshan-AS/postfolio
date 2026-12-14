import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_detail_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/otd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installments_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_transactions_section.dart';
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
    double interestRate = 7.5,
    OneTimeDepositStatus status = OneTimeDepositStatus.active,
    List<DepositExtension> extensions = const [],
  }) => OneTimeDeposit(
    id: id,
    accountNo: 'OTD-1001',
    principalAmount: 100000,
    termYears: termYears,
    termMonths: 0,
    interestRate: interestRate,
    customerId: customer.id,
    customerName: customer.name,
    schemeType: schemeType,
    startDate: startDate ?? DateTime(2021, 1, 10),
    status: status,
    extensions: extensions,
  );

  RecurringDeposit makeRd({
    String id = 'rd-1',
    DateTime? startDate,
    double installmentAmount = 1000,
    double interestRate = 6.7,
    int initialPaidInstallments = 0,
    RecurringDepositStatus status = RecurringDepositStatus.active,
    List<DepositExtension> extensions = const [],
  }) => RecurringDeposit(
    id: id,
    serialNo: '12',
    accountNo: 'RD-2001',
    installmentAmount: installmentAmount,
    termYears: 5,
    termMonths: 0,
    interestRate: interestRate,
    customerId: customer.id,
    customerName: customer.name,
    schemeType: RecurringSchemeType.recurringDeposit,
    startDate: startDate ?? DateTime(2021, 1, 10),
    initialPaidInstallments: initialPaidInstallments,
    status: status,
    extensions: extensions,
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
    double textScale = 1.0,
    DateTime? now,
  }) async {
    usePhone(tester);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final otdRepo = FakeOneTimeDepositRepository(deposits: otds);
    final rdRepo = FakeRecurringDepositRepository(deposits: rds);
    final ledgerRepo = FakeRDLedgerRepository();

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

  group('Extend Deposit Sheet (RD & TD)', () {
    testWidgets(
      'RD Extend Sheet locks opening rate, live-updates preview between withDeposits and withoutDeposits, and saves at 360x800 @ 2.0x',
      (tester) async {
        final rd = makeRd(startDate: DateTime(2021, 1, 10), interestRate: 6.7);

        final withDepositsPreview = ProjectionCalculator.calculateRD(
          monthlyInstallment: rd.installmentAmount,
          startDate: rd.startDate,
          interestRate: rd.interestRate,
          termYears: rd.termYears,
          termMonths: rd.termMonths,
          extensions: [
            DepositExtension(
              id: 'draft',
              extensionNo: 1,
              extendedFromDate: rd.maturityDate,
              addedYears: 5,
              interestRate: rd.interestRate,
              rdMode: RDExtensionMode.withDeposits,
            ),
          ],
        );
        final withoutDepositsPreview = ProjectionCalculator.calculateRD(
          monthlyInstallment: rd.installmentAmount,
          startDate: rd.startDate,
          interestRate: rd.interestRate,
          termYears: rd.termYears,
          termMonths: rd.termMonths,
          extensions: [
            DepositExtension(
              id: 'draft',
              extensionNo: 1,
              extendedFromDate: rd.maturityDate,
              addedYears: 5,
              interestRate: rd.interestRate,
              rdMode: RDExtensionMode.withoutDeposits,
            ),
          ],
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
                      showExtendRecurringDepositSheet(context, ref, rd),
                  child: const Text('Open Extend'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Extend'));
        await tester.pumpAndSettle();

        expect(find.text(t.lifecycle.extensions.extendTitle), findsOneWidget);
        expect(
          find.text(t.lifecycle.extensions.addedYearsSummary(years: 5)),
          findsOneWidget,
        );
        // RD rate is locked to original opening rate (read-only DetailItem, not editable).
        expect(
          find.text(t.lifecycle.extensions.rdOriginalRateValue(rate: '6.70')),
          findsOneWidget,
        );
        expect(
          find.text(withDepositsPreview.maturityDate.toAppFormat()),
          findsOneWidget,
        );
        expect(
          find.text(withDepositsPreview.maturityAmount.toRupeeFormat()),
          findsOneWidget,
        );

        // Toggle to "Without deposits" and confirm live preview recalculates.
        final withoutOption = find.text(
          RDExtensionMode.withoutDeposits.displayName,
        );
        await tester.ensureVisible(withoutOption);
        await tester.tap(withoutOption);
        await tester.pumpAndSettle();

        expect(
          find.text(withoutDepositsPreview.maturityAmount.toRupeeFormat()),
          findsOneWidget,
        );

        // Add notes and save.
        final notesField = find.widgetWithText(
          TextFormField,
          t.lifecycle.extensions.notesHint,
        );
        await tester.ensureVisible(notesField);
        await tester.enterText(notesField, 'Customer requested 5Y retention');
        await tester.pumpAndSettle();

        await tester.tap(find.text(t.lifecycle.extendDeposit));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final saved = harness.rdRepo.deposits.single;
        expect(saved.extensions, hasLength(1));
        final ext = saved.extensions.single;
        expect(ext.id, isNotEmpty);
        expect(ext.extensionNo, 1);
        expect(ext.addedYears, 5);
        expect(ext.interestRate, 6.7);
        expect(ext.rdMode, RDExtensionMode.withoutDeposits);
        expect(ext.notes, 'Customer requested 5Y retention');
      },
    );

    testWidgets(
      'TD Extend Sheet pre-fills maturity-date rate, live-updates Annual Payout on rate edit, and saves at 360x800 @ 2.0x',
      (tester) async {
        final td = makeOtd(
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2021, 1, 10),
          termYears: 5,
          interestRate: 6.7,
        );

        final expected78Projection =
            ProjectionCalculator.calculateTD(
                  principal: td.principalAmount,
                  startDate: td.startDate,
                  termYears: td.termYears,
                  interestRate: td.interestRate,
                  extensions: [
                    DepositExtension(
                      id: 'draft',
                      extensionNo: 1,
                      extendedFromDate: td.maturityDate,
                      addedYears: 5,
                      interestRate: 7.8,
                    ),
                  ],
                )
                as IncomeGeneration;

        final harness = await pumpHarness(
          tester,
          otds: [td],
          textScale: 2.0,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Center(
                child: FilledButton(
                  onPressed: () =>
                      showExtendOneTimeDepositSheet(context, ref, td),
                  child: const Text('Open TD Extend'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open TD Extend'));
        await tester.pumpAndSettle();

        expect(find.text(t.lifecycle.extensions.extendTitle), findsOneWidget);
        expect(
          find.text(t.lifecycle.extensions.addedYearsSummary(years: 5)),
          findsOneWidget,
        );
        // Maturity-date 5Y TD rate on 2026-01-10 is 7.5% (even though opening rate was 6.7%).
        final rateField = find.byType(TextFormField).at(1);
        expect(tester.widget<TextFormField>(rateField).controller?.text, '7.5');

        // Edit rate to 7.8% and verify Annual Payout preview updates live.
        await tester.ensureVisible(rateField);
        await tester.enterText(rateField, '7.8');
        await tester.pumpAndSettle();

        expect(
          find.text(expected78Projection.maturityDate.toAppFormat()),
          findsOneWidget,
        );
        expect(
          find.text(expected78Projection.periodicPayoutAmount.toRupeeFormat()),
          findsOneWidget,
        );

        await tester.tap(find.text(t.lifecycle.extendDeposit));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final saved = harness.otdRepo.deposits.single;
        expect(saved.extensions, hasLength(1));
        final ext = saved.extensions.single;
        expect(ext.id, isNotEmpty);
        expect(ext.extensionNo, 1);
        expect(ext.addedYears, 5);
        expect(ext.interestRate, 7.8);
        expect(ext.rdMode, isNull);
      },
    );
  });

  group('Extend deposit menu action eligibility', () {
    Future<void> openOverflowMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip(t.common.moreOptions));
      await tester.pumpAndSettle();
    }

    testWidgets('shows Extend deposit on active TD', (tester) async {
      final activeTd = makeOtd(
        id: 'td-active',
        schemeType: OneTimeSchemeType.timeDeposit,
        status: OneTimeDepositStatus.active,
      );
      await pumpHarness(
        tester,
        otds: [activeTd],
        home: const OneTimeDepositDetailScreen(depositId: 'td-active'),
      );
      await openOverflowMenu(tester);
      expect(find.text(t.lifecycle.extendDeposit), findsOneWidget);
    });

    testWidgets('hides Extend deposit on closed TD', (tester) async {
      final closedTd = makeOtd(
        id: 'td-closed',
        schemeType: OneTimeSchemeType.timeDeposit,
        status: OneTimeDepositStatus.closed,
      );
      await pumpHarness(
        tester,
        otds: [closedTd],
        home: const OneTimeDepositDetailScreen(depositId: 'td-closed'),
      );
      await openOverflowMenu(tester);
      expect(find.text(t.lifecycle.extendDeposit), findsNothing);
    });

    for (final scheme in const [
      OneTimeSchemeType.monthlyIncomeScheme,
      OneTimeSchemeType.nationalSavingsCertificate,
      OneTimeSchemeType.kisanVikasPatra,
    ]) {
      testWidgets('hides Extend deposit on ${scheme.name}', (tester) async {
        final otd = makeOtd(id: 'otd-${scheme.name}', schemeType: scheme);
        await pumpHarness(
          tester,
          otds: [otd],
          home: OneTimeDepositDetailScreen(depositId: otd.id),
        );
        await openOverflowMenu(tester);
        expect(find.text(t.lifecycle.extendDeposit), findsNothing);
      });
    }

    testWidgets('shows Extend deposit on active RD', (tester) async {
      final activeRd = makeRd(
        id: 'rd-active',
        status: RecurringDepositStatus.active,
      );
      await pumpHarness(
        tester,
        rds: [activeRd],
        home: const RecurringDepositDetailScreen(depositId: 'rd-active'),
      );
      await openOverflowMenu(tester);
      expect(find.text(t.lifecycle.extendDeposit), findsOneWidget);
    });

    for (final status in const [
      RecurringDepositStatus.discontinued,
      RecurringDepositStatus.closed,
    ]) {
      testWidgets('hides Extend deposit on ${status.name} RD', (tester) async {
        final rd = makeRd(id: 'rd-${status.name}', status: status);
        await pumpHarness(
          tester,
          rds: [rd],
          home: RecurringDepositDetailScreen(depositId: rd.id),
        );
        await openOverflowMenu(tester);
        expect(find.text(t.lifecycle.extendDeposit), findsNothing);
      });
    }
  });

  group('Extensions History section & removing latest extension', () {
    testWidgets(
      'shows Extensions timeline on RD Info tab, exposes Remove only on latest, and deletes on confirmation at 360x800 @ 2.0x',
      (tester) async {
        final ext1 = DepositExtension(
          id: 'ext-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2026, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
          notes: 'First 5Y block',
        );
        final ext2 = DepositExtension(
          id: 'ext-2',
          extensionNo: 2,
          extendedFromDate: DateTime(2031, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withoutDeposits,
          notes: 'Retention block',
        );
        final rd = makeRd(id: 'rd-hist', extensions: [ext1, ext2]);

        final harness = await pumpHarness(
          tester,
          rds: [rd],
          textScale: 2.0,
          home: const RecurringDepositDetailScreen(depositId: 'rd-hist'),
        );

        final sectionTitle = find.text(t.lifecycle.extensions.title);
        await tester.scrollUntilVisible(
          sectionTitle,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(sectionTitle, findsOneWidget);
        expect(
          find.text(t.lifecycle.extensions.extensionNumber(number: 1)),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.extensions.extensionNumber(number: 2)),
          findsOneWidget,
        );
        expect(find.text('First 5Y block'), findsOneWidget);
        expect(find.text('Retention block'), findsOneWidget);

        // Remove button is shown ONLY on the latest extension (#2).
        final removeFinder = find.text(t.lifecycle.extensions.removeAction);
        await tester.scrollUntilVisible(
          removeFinder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(removeFinder, findsOneWidget);

        await tester.tap(removeFinder);
        await tester.pumpAndSettle();

        expect(
          find.text(t.lifecycle.extensions.deleteConfirmTitle),
          findsOneWidget,
        );
        expect(
          find.text(t.lifecycle.extensions.deleteConfirmContent(number: 2)),
          findsOneWidget,
        );

        // Confirm destructive delete inside dialog.
        await tester.tap(find.text(t.lifecycle.extensions.removeAction).last);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final updated = harness.rdRepo.deposits.single;
        expect(updated.extensions.map((e) => e.id).toList(), ['ext-1']);
      },
    );

    testWidgets('shows Extensions timeline on TD Info tab and removes latest', (
      tester,
    ) async {
      final ext1 = DepositExtension(
        id: 'td-ext-1',
        extensionNo: 1,
        extendedFromDate: DateTime(2026, 1, 10),
        addedYears: 5,
        interestRate: 7.5,
        notes: 'Renewed at maturity',
      );
      final td = makeOtd(id: 'td-hist', extensions: [ext1]);

      final harness = await pumpHarness(
        tester,
        otds: [td],
        home: const OneTimeDepositDetailScreen(depositId: 'td-hist'),
      );

      final removeFinder = find.text(t.lifecycle.extensions.removeAction);
      await tester.scrollUntilVisible(
        removeFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text(t.lifecycle.extensions.title), findsOneWidget);
      expect(find.text('Renewed at maturity'), findsOneWidget);
      expect(removeFinder, findsOneWidget);

      await tester.tap(removeFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.lifecycle.extensions.removeAction).last);
      await tester.pumpAndSettle();

      expect(harness.otdRepo.deposits.single.extensions, isEmpty);
    });

    testWidgets('hides Remove action on closed TD extension history', (
      tester,
    ) async {
      final ext1 = DepositExtension(
        id: 'td-ext-closed',
        extensionNo: 1,
        extendedFromDate: DateTime(2026, 1, 10),
        addedYears: 5,
        interestRate: 7.5,
      );
      final td = makeOtd(
        id: 'td-closed-hist',
        status: OneTimeDepositStatus.closed,
        extensions: [ext1],
      );

      await pumpHarness(
        tester,
        otds: [td],
        home: const OneTimeDepositDetailScreen(depositId: 'td-closed-hist'),
      );

      final sectionTitle = find.text(t.lifecycle.extensions.title);
      await tester.scrollUntilVisible(
        sectionTitle,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(sectionTitle, findsOneWidget);
      expect(find.text(t.lifecycle.extensions.removeAction), findsNothing);
    });

    testWidgets('hides Remove action on discontinued RD extension history', (
      tester,
    ) async {
      final ext1 = DepositExtension(
        id: 'rd-ext-disc',
        extensionNo: 1,
        extendedFromDate: DateTime(2026, 1, 10),
        addedYears: 5,
        interestRate: 6.7,
        rdMode: RDExtensionMode.withDeposits,
      );
      final rd = makeRd(
        id: 'rd-disc-hist',
        status: RecurringDepositStatus.discontinued,
        extensions: [ext1],
      );

      await pumpHarness(
        tester,
        rds: [rd],
        home: const RecurringDepositDetailScreen(depositId: 'rd-disc-hist'),
      );

      final sectionTitle = find.text(t.lifecycle.extensions.title);
      await tester.scrollUntilVisible(
        sectionTitle,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(sectionTitle, findsOneWidget);
      expect(find.text(t.lifecycle.extensions.removeAction), findsNothing);
    });
  });

  group('Extended RD Passbook & Transactions support', () {
    testWidgets(
      '10-year (120-month) withDeposits RD displays Years 1 through 10 cleanly in Passbook',
      (tester) async {
        final rd = makeRd(
          id: 'rd-10y',
          startDate: DateTime(2021, 1, 10),
          initialPaidInstallments: 60,
          extensions: [
            DepositExtension(
              id: 'ext-1',
              extensionNo: 1,
              extendedFromDate: DateTime(2026, 1, 10),
              addedYears: 5,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withDeposits,
            ),
          ],
        );

        await pumpHarness(
          tester,
          rds: [rd],
          home: Scaffold(
            body: SingleChildScrollView(
              child: RDInstallmentsSection(deposit: rd, isEmbeddedTab: true),
            ),
          ),
        );

        final schedule = t.recurringDeposits.ledger.schedule;
        final openingLabel = schedule.openingBalanceTitle(n: 60);
        final year6Label = schedule.yearSummary(
          year: '6',
          span: 'Jan–Dec 2026',
          settled: '0',
          total: '12',
        );
        final year10Label = schedule.yearSummary(
          year: '10',
          span: 'Jan–Dec 2030',
          settled: '0',
          total: '12',
        );
        expect(find.text(openingLabel), findsOneWidget);
        expect(find.text(year6Label), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(year10Label),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text(year10Label), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'withoutDeposits extended RD shows calm info banner on Passbook at 360x800 @ 2.0x',
      (tester) async {
        final rd = makeRd(
          id: 'rd-retention',
          startDate: DateTime(2021, 1, 10),
          initialPaidInstallments: 60,
          extensions: [
            DepositExtension(
              id: 'ext-ret',
              extensionNo: 1,
              extendedFromDate: DateTime(2026, 1, 10),
              addedYears: 5,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withoutDeposits,
            ),
          ],
        );
        final expectedBannerTitle = t.lifecycle.banners
            .extendedWithoutDepositsTitle(
              maturityDate: rd.maturityDate.toAppFormat(),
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
        expect(find.text(expectedBannerTitle), findsOneWidget);
        expect(
          find.text(t.lifecycle.banners.extendedWithoutDepositsSubtitle),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'withoutDeposits extended RD shows calm info banner on Transactions at 360x800 @ 2.0x',
      (tester) async {
        final rd = makeRd(
          id: 'rd-retention-tx',
          startDate: DateTime(2021, 1, 10),
          initialPaidInstallments: 60,
          extensions: [
            DepositExtension(
              id: 'ext-ret',
              extensionNo: 1,
              extendedFromDate: DateTime(2026, 1, 10),
              addedYears: 5,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withoutDeposits,
            ),
          ],
        );
        final expectedBannerTitle = t.lifecycle.banners
            .extendedWithoutDepositsTitle(
              maturityDate: rd.maturityDate.toAppFormat(),
            );

        await pumpHarness(
          tester,
          rds: [rd],
          textScale: 2.0,
          home: Scaffold(
            body: SingleChildScrollView(
              child: RDTransactionsSection(deposit: rd, isEmbeddedTab: true),
            ),
          ),
        );
        expect(find.text(expectedBannerTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
