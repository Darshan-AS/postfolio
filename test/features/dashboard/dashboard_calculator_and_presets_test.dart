import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/features/dashboard/domain/dashboard_models.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('DoubleFormatExtension.toCompactRupeeFormat', () {
    test('formats sub-lakh, lakh, crore, and negative amounts cleanly', () {
      expect(0.0.toCompactRupeeFormat(), '₹0');
      expect(64500.0.toCompactRupeeFormat(), '₹64,500');
      expect(100000.0.toCompactRupeeFormat(), '₹1L');
      expect(1480000.0.toCompactRupeeFormat(), '₹14.8L');
      expect(4650000.0.toCompactRupeeFormat(), '₹46.5L');
      expect(12500000.0.toCompactRupeeFormat(), '₹1.25Cr');
      expect(20000000.0.toCompactRupeeFormat(), '₹2Cr');
      expect((-250000.0).toCompactRupeeFormat(), '-₹2.5L');
    });
  });

  group('DashboardCalculator RD progress & FY summary', () {
    final now = DateTime(2026, 11, 20);

    final lapseRiskRd = RecurringDeposit(
      id: 'rd-lapse',
      serialNo: '2',
      customerId: 'c2',
      schemeType: RecurringSchemeType.recurringDeposit,
      installmentAmount: 1000,
      interestRate: 6.7,
      termYears: 5,
      termMonths: 0,
      startDate: DateTime(2026, 7, 10),
      initialPaidInstallments: 0,
    );
    final settledRd = RecurringDeposit(
      id: 'rd-settled',
      serialNo: '3',
      customerId: 'c3',
      schemeType: RecurringSchemeType.recurringDeposit,
      installmentAmount: 5000,
      interestRate: 6.7,
      termYears: 5,
      termMonths: 0,
      startDate: DateTime(2026, 6, 10),
      initialPaidInstallments: 6,
    );

    test(
      'computeCurrentMonthRdProgress computes settled, in-hand, and overdue counts',
      () {
        final inHandRd = RecurringDeposit(
          id: 'rd-inhand',
          serialNo: '4',
          customerId: 'c4',
          schemeType: RecurringSchemeType.recurringDeposit,
          installmentAmount: 3000,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 10, 10),
          initialPaidInstallments: 1,
        );
        final inHandSummary = RDLedgerSummary(
          rdId: inHandRd.id,
          factsVersion: 1,
          projectedOn: now,
          paidThroughNo: 2,
          depositedThroughNo: 1,
          cashInHandCash: 3000,
          openItems: const [
            RDOpenItem(installmentNo: 2, paid: 3000, isSettled: true),
          ],
        );

        final progress = DashboardCalculator.computeCurrentMonthRdProgress(
          rds: [settledRd, lapseRiskRd, inHandRd],
          summaries: {inHandRd.id: inHandSummary},
          now: now,
        );

        expect(progress.month, DateTime(2026, 11, 1));
        expect(progress.totalCount, 3);
        expect(progress.settledCount, 1);
        expect(progress.progressPercent, 33);
        expect(progress.inHandAmount, 3000.0);
        expect(progress.overdueCount, 1);
      },
    );

    test(
      'computeCurrentMonthRdProgress includes partial cash-in-hand when readyForPoCount is 0',
      () {
        final partialRd = RecurringDeposit(
          id: 'rd-partial',
          serialNo: '5',
          customerId: 'c5',
          schemeType: RecurringSchemeType.recurringDeposit,
          installmentAmount: 2000,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 9, 5),
          initialPaidInstallments: 0,
        );
        final partialSummary = RDLedgerSummary(
          rdId: partialRd.id,
          factsVersion: 1,
          projectedOn: now,
          paidThroughNo: 0,
          depositedThroughNo: 0,
          cashInHandCash: 2000,
          openItems: const [
            RDOpenItem(
              installmentNo: 1,
              paid: 2000,
              customerFee: 40,
              isSettled: false,
            ),
          ],
        );

        final progress = DashboardCalculator.computeCurrentMonthRdProgress(
          rds: [partialRd],
          summaries: {partialRd.id: partialSummary},
          now: now,
        );

        expect(progress.inHandAmount, 2000.0);
      },
    );

    test(
      'computeCurrentMonthRdProgress includes cheque float and discontinued RD float without inflating totalCount',
      () {
        final discRd = RecurringDeposit(
          id: 'rd-disc-chq',
          serialNo: '6',
          customerId: 'c6',
          schemeType: RecurringSchemeType.recurringDeposit,
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: DateTime(2026, 10, 15),
          installmentAmount: 1500,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2026, 8, 5),
          initialPaidInstallments: 1,
        );
        final discSummary = RDLedgerSummary(
          rdId: discRd.id,
          factsVersion: 1,
          projectedOn: now,
          paidThroughNo: 2,
          depositedThroughNo: 1,
          cashInHandCheque: 1500,
        );

        final progress = DashboardCalculator.computeCurrentMonthRdProgress(
          rds: [settledRd, discRd],
          summaries: {discRd.id: discSummary},
          now: now,
        );

        expect(progress.totalCount, 1);
        expect(progress.settledCount, 1);
        expect(progress.inHandAmount, 1500.0);
        expect(progress.overdueCount, 0);
      },
    );

    test(
      'computeFySummary computes current vs previous FY totals and YoY % separately for OTD and RD',
      () {
        final otds = [
          OneTimeDeposit(
            id: 'prev-otd',
            customerId: 'c1',
            schemeType: OneTimeSchemeType.timeDeposit,
            principalAmount: 200000,
            interestRate: 7.5,
            termYears: 5,
            termMonths: 0,
            startDate: DateTime(2025, 5, 1), // FY 25-26
          ),
          OneTimeDeposit(
            id: 'curr-otd',
            customerId: 'c1',
            schemeType: OneTimeSchemeType.timeDeposit,
            principalAmount: 300000,
            interestRate: 7.5,
            termYears: 5,
            termMonths: 0,
            startDate: DateTime(2026, 6, 1), // FY 26-27
          ),
        ];
        final prevFyRd = RecurringDeposit(
          id: 'rd-prev',
          serialNo: '1',
          customerId: 'c1',
          schemeType: RecurringSchemeType.recurringDeposit,
          installmentAmount: 2500,
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          startDate: DateTime(2025, 6, 10), // FY 25-26
          initialPaidInstallments: 12,
        );

        final otdSummary = DashboardCalculator.computeFySummary(
          otds: otds,
          rds: [prevFyRd, settledRd],
          scope: DashboardChartScope.otd,
          now: now,
        );
        expect(otdSummary.currentFyStart, 2026);
        expect(otdSummary.currentFyLabel, 'FY 26-27');
        expect(otdSummary.previousFyLabel, 'FY 25-26');
        expect(otdSummary.currentFyAmount, 300000.0);
        expect(otdSummary.currentFyCount, 1);
        expect(otdSummary.previousFyAmount, 200000.0);
        expect(otdSummary.previousFyCount, 1);
        expect(otdSummary.amountDeltaPercent, closeTo(50.0, 0.01));
        expect(otdSummary.countDelta, 0);

        // RD chart tracks monthly installment inflow added per FY (not 5-year committed).
        final rdSummary = DashboardCalculator.computeFySummary(
          otds: otds,
          rds: [prevFyRd, settledRd],
          scope: DashboardChartScope.rd,
          now: now,
        );
        expect(rdSummary.currentFyAmount, 5000.0);
        expect(rdSummary.currentFyCount, 1);
        expect(rdSummary.previousFyAmount, 2500.0);
        expect(rdSummary.previousFyCount, 1);
        expect(rdSummary.amountDeltaPercent, closeTo(100.0, 0.01));
        expect(rdSummary.countDelta, 0);
      },
    );
  });

  group('List criteria applyPreset helpers', () {
    test(
      'apply presets in memory without overwriting saved SharedPreferences filters',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);
        await storage.setOTDSchemeFilters(const [
          OneTimeSchemeType.timeDeposit,
        ]);
        await storage.setRDUrgencyFilters(const [MaturityUrgency.matured]);

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        container
            .read(oneTimeListCriteriaProvider.notifier)
            .applyPreset(
              urgencyFilters: const [MaturityUrgency.matured],
              schemeFilters: const [OneTimeSchemeType.monthlyIncomeScheme],
            );
        final otdCriteria = container.read(oneTimeListCriteriaProvider);
        expect(otdCriteria.statusFilters, [OneTimeDepositStatus.active]);
        expect(otdCriteria.urgencyFilters, [MaturityUrgency.matured]);
        expect(otdCriteria.schemeFilters, [
          OneTimeSchemeType.monthlyIncomeScheme,
        ]);

        container
            .read(recurringListCriteriaProvider.notifier)
            .applyPreset(urgencyFilters: const [MaturityUrgency.maturingSoon]);
        final rdCriteria = container.read(recurringListCriteriaProvider);
        expect(rdCriteria.statusFilters, [
          RecurringDepositStatus.active,
          RecurringDepositStatus.discontinued,
        ]);
        expect(rdCriteria.urgencyFilters, [MaturityUrgency.maturingSoon]);

        container
            .read(rDHubFiltersProvider.notifier)
            .applyPreset(
              status: RDMonthlyFilter.overdue,
              sortField: RDHubSortField.overdueFirst,
              sortDirection: SortDirection.asc,
            );
        final hubCriteria = container.read(rDHubFiltersProvider);
        expect(hubCriteria.status, RDMonthlyFilter.overdue);
        expect(hubCriteria.sortField, RDHubSortField.overdueFirst);
        expect(hubCriteria.dueWindow, RDDueWindowFilter.all);

        // Simulated app restart: a fresh container restores saved SharedPreferences filters.
        final restarted = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(restarted.dispose);
        expect(restarted.read(oneTimeListCriteriaProvider).schemeFilters, [
          OneTimeSchemeType.timeDeposit,
        ]);
        expect(
          restarted.read(oneTimeListCriteriaProvider).urgencyFilters,
          isEmpty,
        );
        expect(restarted.read(recurringListCriteriaProvider).urgencyFilters, [
          MaturityUrgency.matured,
        ]);
      },
    );
  });
}
