import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/dashboard/domain/dashboard_models.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_closure_check.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_facts.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projector.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_search_criteria.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

RecurringDeposit _rd({
  String id = 'rd-1',
  String customerId = 'c-1',
  DateTime? startDate,
  double installmentAmount = 1000,
  int initialPaid = 0,
  RecurringDepositStatus status = RecurringDepositStatus.active,
  DateTime? discontinuedAt,
  DateTime? closedAt,
  ClosureReason? closureReason,
  String? closureNotes,
}) => RecurringDeposit(
  id: id,
  customerId: customerId,
  installmentAmount: installmentAmount,
  termYears: 5,
  termMonths: 0,
  interestRate: 6.7,
  schemeType: RecurringSchemeType.recurringDeposit,
  startDate: startDate ?? DateTime(2024, 1, 10),
  initialPaidInstallments: initialPaid,
  status: status,
  discontinuedAt: discontinuedAt,
  closedAt: closedAt,
  closureReason: closureReason,
  closureNotes: closureNotes,
);

OneTimeDeposit _otd({
  String id = 'otd-1',
  String customerId = 'c-1',
  required OneTimeSchemeType scheme,
  DateTime? startDate,
  int termYears = 5,
  int termMonths = 0,
  double principal = 100000,
  OneTimeDepositStatus status = OneTimeDepositStatus.active,
}) => OneTimeDeposit(
  id: id,
  customerId: customerId,
  principalAmount: principal,
  termYears: termYears,
  termMonths: termMonths,
  interestRate: 7.5,
  schemeType: scheme,
  startDate: startDate ?? DateTime(2024, 1, 10),
  status: status,
);

void main() {
  group('BaseDeposit lifecycle getters & maturityUrgencyAt', () {
    test('discontinued RD keeps live maturingSoon and matured urgency', () {
      final rdMaturingSoon = _rd(
        startDate: DateTime(2021, 5, 1),
        status: RecurringDepositStatus.discontinued,
        discontinuedAt: DateTime(2025, 6, 1),
      );
      expect(rdMaturingSoon.isActive, isFalse);
      expect(rdMaturingSoon.isDiscontinued, isTrue);
      expect(rdMaturingSoon.isClosed, isFalse);
      expect(
        rdMaturingSoon.maturityUrgencyAt(DateTime(2026, 4, 20)),
        MaturityUrgency.maturingSoon,
      );
      expect(
        rdMaturingSoon.maturityUrgencyAt(DateTime(2026, 5, 10)),
        MaturityUrgency.matured,
      );

      final rdClosed = rdMaturingSoon.copyWith(
        status: RecurringDepositStatus.closed,
        closedAt: DateTime(2026, 4, 20),
      );
      expect(rdClosed.isClosed, isTrue);
      expect(
        rdClosed.maturityUrgencyAt(DateTime(2026, 5, 10)),
        MaturityUrgency.closed,
      );
    });
  });

  group('DepositLifecyclePolicy', () {
    test(
      'suggestedClosureReason returns matured at/after maturity or full RD',
      () {
        final rd = _rd(startDate: DateTime(2021, 1, 10)); // matures 2026-01-10
        expect(
          DepositLifecyclePolicy.suggestedClosureReason(
            rd,
            asOf: DateTime(2025, 6, 1),
            paidInstallments: 40,
          ),
          ClosureReason.premature,
        );
        expect(
          DepositLifecyclePolicy.suggestedClosureReason(
            rd,
            asOf: DateTime(2026, 1, 10),
            paidInstallments: 40,
          ),
          ClosureReason.matured,
        );
        expect(
          DepositLifecyclePolicy.suggestedClosureReason(
            rd,
            asOf: DateTime(2025, 12, 1),
            paidInstallments: 60,
          ),
          ClosureReason.matured,
        );
      },
    );

    test('prematureAdvisory enforces statutory lock-in windows per scheme', () {
      final start = DateTime(2024, 1, 10);

      // RD: < 3 years
      final rd = _rd(startDate: start);
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          rd,
          asOf: DateTime(2027, 1, 9),
        ),
        PrematureClosureAdvisory.rdBeforeThreeYears,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          rd,
          asOf: DateTime(2027, 1, 10),
        ),
        isNull,
      );

      // Standard TD (1Y/2Y/3Y): < 6 months
      final td3y = _otd(
        scheme: OneTimeSchemeType.timeDeposit,
        startDate: start,
        termYears: 3,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          td3y,
          asOf: DateTime(2024, 7, 9),
        ),
        PrematureClosureAdvisory.tdBeforeSixMonths,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          td3y,
          asOf: DateTime(2024, 7, 10),
        ),
        isNull,
      );

      // 5Y TD opened on/after 9 Nov 2023: < 4 years
      final td5y = _otd(
        scheme: OneTimeSchemeType.timeDeposit,
        startDate: start,
        termYears: 5,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          td5y,
          asOf: DateTime(2028, 1, 9),
        ),
        PrematureClosureAdvisory.tdFiveYearBeforeFourYears,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          td5y,
          asOf: DateTime(2028, 1, 10),
        ),
        isNull,
      );

      // MIS: < 1 year
      final mis = _otd(
        scheme: OneTimeSchemeType.monthlyIncomeScheme,
        startDate: start,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          mis,
          asOf: DateTime(2025, 1, 9),
        ),
        PrematureClosureAdvisory.misBeforeOneYear,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          mis,
          asOf: DateTime(2025, 1, 10),
        ),
        isNull,
      );

      // KVP: < 2.5 years (30 months)
      final kvp = _otd(
        scheme: OneTimeSchemeType.kisanVikasPatra,
        startDate: start,
        termYears: 9,
        termMonths: 7,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          kvp,
          asOf: DateTime(2026, 7, 9),
        ),
        PrematureClosureAdvisory.kvpBeforeThirtyMonths,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          kvp,
          asOf: DateTime(2026, 7, 10),
        ),
        isNull,
      );

      // NSC: voluntary premature closure not permitted before maturity
      final nsc = _otd(
        scheme: OneTimeSchemeType.nationalSavingsCertificate,
        startDate: start,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          nsc,
          asOf: DateTime(2028, 12, 31),
        ),
        PrematureClosureAdvisory.nscNotPermittedVoluntarily,
      );
      expect(
        DepositLifecyclePolicy.prematureAdvisory(
          nsc,
          asOf: DateTime(2029, 1, 10),
        ),
        isNull,
      );
    });
  });

  group('RDClosureCheck', () {
    test('detects receivable and cash-in-hand warnings accurately', () {
      const projector = RDLedgerProjector();
      final rd = _rd(startDate: DateTime(2026, 1, 10));

      // Clean ledger: no warnings
      final clean = projector.project(
        RDLedgerFacts(deposit: rd),
        asOf: DateTime(2026, 1, 12),
      );
      final cleanCheck = RDClosureCheck.evaluate(clean);
      expect(cleanCheck.hasWarnings, isFalse);
      expect(cleanCheck.receivableAmount, 0.0);
      expect(cleanCheck.inHandAmount, 0.0);

      // Cash in hand (customer paid, not yet deposited at PO)
      final withInHand = projector.project(
        RDLedgerFacts(
          deposit: rd,
          transactions: [
            RDTransaction(
              id: 'tx-1',
              rdId: rd.id,
              paidDate: DateTime(2026, 1, 12),
              amount: 1000,
              paymentMode: RDPaymentMode.cash,
            ),
          ],
        ),
        asOf: DateTime(2026, 1, 12),
      );
      final inHandCheck = RDClosureCheck.evaluate(withInHand);
      expect(inHandCheck.hasWarnings, isTrue);
      expect(inHandCheck.inHandAmount, 1000.0);
      expect(inHandCheck.receivableAmount, 0.0);

      // Receivable (agent deposited at PO from pocket)
      final withReceivable = projector.project(
        RDLedgerFacts(
          deposit: rd,
          poDeposits: [
            RDPoDeposit(
              id: 'po-1',
              rdId: rd.id,
              depositedOn: DateTime(2026, 1, 12),
              installmentCount: 1,
              amount: 1000,
              feePaid: 0,
            ),
          ],
        ),
        asOf: DateTime(2026, 1, 12),
      );
      final receivableCheck = RDClosureCheck.evaluate(withReceivable);
      expect(receivableCheck.hasWarnings, isTrue);
      expect(receivableCheck.receivableAmount, 1000.0);
      expect(receivableCheck.inHandAmount, 0.0);
    });
  });

  group('RDLedgerProjector lifecycle freeze & revival', () {
    const projector = RDLedgerProjector();

    test(
      'discontinued RD freezes fees and marks post-cutoff unpaid months stopped',
      () {
        final discontinuedOn = DateTime(2025, 3, 1);
        final wallClockNow = DateTime(2026, 6, 1);
        final rd = _rd(
          startDate: DateTime(2025, 1, 10),
          initialPaid:
              1, // Jan 2025 baseline; Feb 2025 due Feb 15; Mar 2025 due Mar 15
          status: RecurringDepositStatus.discontinued,
          discontinuedAt: discontinuedOn,
        );

        final projection = projector.project(
          RDLedgerFacts(deposit: rd),
          asOf: wallClockNow,
        );

        expect(projection.asOf, discontinuedOn);

        // Month 2 (due Feb 15, 2025 < Mar 1, 2025): missed before discontinuation, fee frozen at Mar 1
        final month2 = projection.byNo(2)!;
        expect(
          month2.displayStatusAt(wallClockNow),
          RDInstallmentDisplayStatus.overdue,
        );
        expect(month2.defaultedMonthsAt(wallClockNow), 1);

        // Month 3 (due Mar 15, 2025 > Mar 1, 2025): stopped, NOT overdue, zero fee
        final month3 = projection.byNo(3)!;
        expect(month3.isStopped, isTrue);
        expect(month3.isOverdueAt(wallClockNow), isFalse);
        expect(month3.lateFee, 0.0);
        expect(month3.poLateFee, 0.0);
        expect(
          month3.displayStatusAt(wallClockNow),
          RDInstallmentDisplayStatus.stopped,
        );

        // Only month 2 is counted in arrears
        expect(projection.summary.arrearsCount, 1);

        // Revival restores active evaluation at wallClockNow
        final revived = rd.copyWith(
          status: RecurringDepositStatus.active,
          discontinuedAt: null,
        );
        final revivedProjection = projector.project(
          RDLedgerFacts(deposit: revived),
          asOf: wallClockNow,
        );
        expect(revivedProjection.asOf, wallClockNow);
        expect(
          revivedProjection.byNo(3)!.displayStatusAt(wallClockNow),
          RDInstallmentDisplayStatus.overdue,
        );
        expect(revivedProjection.byNo(3)!.lateFee, greaterThan(0));
        expect(revivedProjection.summary.arrearsCount, greaterThan(1));
      },
    );

    test(
      'closed RD freezes at closedAt and legacy closed RD falls back to maturityDate',
      () {
        final wallClockNow = DateTime(2030, 1, 1);
        final closedRd = _rd(
          startDate: DateTime(2024, 1, 10),
          initialPaid: 12,
          status: RecurringDepositStatus.closed,
          closedAt: DateTime(2025, 1, 1),
          closureReason: ClosureReason.premature,
        );
        final closedProj = projector.project(
          RDLedgerFacts(deposit: closedRd),
          asOf: wallClockNow,
        );
        expect(closedProj.asOf, DateTime(2025, 1, 1));
        expect(
          closedProj.byNo(13)!.displayStatusAt(wallClockNow),
          RDInstallmentDisplayStatus.stopped,
        );
        expect(closedProj.summary.arrearsCount, 0);

        // Legacy closed RD with null closedAt falls back to maturityDate
        final legacyClosed = _rd(
          startDate: DateTime(2020, 1, 10), // matures 2025-01-10
          initialPaid: 60,
          status: RecurringDepositStatus.closed,
        );
        final legacyProj = projector.project(
          RDLedgerFacts(deposit: legacyClosed),
          asOf: wallClockNow,
        );
        expect(legacyProj.asOf, legacyClosed.maturityDate);
      },
    );
  });

  group('RDScheduleFactory.calculateInitialPaidInstallments', () {
    test('assumes totalMonths only for null or matured closureReason', () {
      final start = DateTime(2024, 1, 10);
      final asOf = DateTime(2025, 1, 10); // 12 months elapsed

      expect(
        RDScheduleFactory.calculateInitialPaidInstallments(
          startDate: start,
          termYears: 5,
          termMonths: 0,
          asOf: asOf,
          status: RecurringDepositStatus.closed,
        ),
        60,
      );
      expect(
        RDScheduleFactory.calculateInitialPaidInstallments(
          startDate: start,
          termYears: 5,
          termMonths: 0,
          asOf: asOf,
          status: RecurringDepositStatus.closed,
          closureReason: ClosureReason.matured,
        ),
        60,
      );
      expect(
        RDScheduleFactory.calculateInitialPaidInstallments(
          startDate: start,
          termYears: 5,
          termMonths: 0,
          asOf: asOf,
          status: RecurringDepositStatus.closed,
          closureReason: ClosureReason.premature,
        ),
        12,
      );
      expect(
        RDScheduleFactory.calculateInitialPaidInstallments(
          startDate: start,
          termYears: 5,
          termMonths: 0,
          asOf: asOf,
          status: RecurringDepositStatus.closed,
          closureReason: ClosureReason.handedOff,
        ),
        12,
      );
    });
  });

  group('DashboardCalculator with discontinued RDs', () {
    test(
      'excludes discontinued RDs from active book & progress but counts customer active',
      () {
        final now = DateTime(2026, 4, 15);
        final customers = [
          const Customer(id: 'c-active', name: 'Active Customer'),
          const Customer(id: 'c-disc', name: 'Discontinued Customer'),
          const Customer(id: 'c-closed', name: 'Closed Customer'),
        ];
        final rds = [
          _rd(
            id: 'rd-active',
            customerId: 'c-active',
            installmentAmount: 2000,
            startDate: DateTime(2025, 1, 10),
            status: RecurringDepositStatus.active,
          ),
          _rd(
            id: 'rd-disc',
            customerId: 'c-disc',
            installmentAmount: 5000,
            startDate: DateTime(2025, 1, 10),
            status: RecurringDepositStatus.discontinued,
            discontinuedAt: DateTime(2026, 1, 10),
          ),
          _rd(
            id: 'rd-closed',
            customerId: 'c-closed',
            installmentAmount: 3000,
            startDate: DateTime(2020, 1, 10),
            status: RecurringDepositStatus.closed,
            closedAt: DateTime(2025, 1, 10),
            closureReason: ClosureReason.matured,
          ),
        ];

        final metrics = DashboardCalculator.computeMetrics(
          customers: customers,
          otds: const [],
          rds: rds,
        );
        expect(metrics.totalRds, 3);
        expect(metrics.activeRds, 1);
        expect(metrics.activeRdMonthlyInstallment, 2000.0);
        expect(metrics.activeRdTotalCommitted, 2000.0 * 60);
        expect(metrics.activeCustomers, 2); // c-active + c-disc

        final progress = DashboardCalculator.computeCurrentMonthRdProgress(
          rds: rds,
          summaries: const {},
          now: now,
        );
        expect(progress.totalCount, 1);
      },
    );
  });

  group('StorageService v2 RD status filter default', () {
    test(
      'ignores legacy rd_status_filters key and persists under rd_status_filters_v2',
      () async {
        SharedPreferences.setMockInitialValues({
          'rd_status_filters': ['active'],
        });
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);

        // Legacy key is ignored so existing users get the new RDSearchCriteria default
        expect(storage.getRDStatusFilters(), isNull);
        expect(const RDSearchCriteria().statusFilters, [
          RecurringDepositStatus.active,
          RecurringDepositStatus.discontinued,
        ]);

        await storage.setRDStatusFilters([
          RecurringDepositStatus.discontinued,
          RecurringDepositStatus.closed,
        ]);
        expect(prefs.getStringList('rd_status_filters_v2'), [
          'discontinued',
          'closed',
        ]);
        expect(storage.getRDStatusFilters(), [
          RecurringDepositStatus.discontinued,
          RecurringDepositStatus.closed,
        ]);

        await storage.clearListCriteria();
        expect(prefs.containsKey('rd_status_filters_v2'), isFalse);
        expect(prefs.containsKey('rd_status_filters'), isFalse);
      },
    );
  });

  group('RecurringDeposit.update lifecycle metadata', () {
    test(
      'preserves closure metadata when remaining closed and clears when reopened',
      () {
        final closed = _rd(
          startDate: DateTime(2020, 1, 10),
          status: RecurringDepositStatus.closed,
          discontinuedAt: DateTime(2023, 5, 1),
          closedAt: DateTime(2025, 1, 10),
          closureReason: ClosureReason.matured,
          closureNotes: 'Withdrawn at branch',
        );

        final stillClosed = RecurringDeposit.update(
          existing: closed,
          serialNo: closed.serialNo,
          accountNo: closed.accountNo,
          installmentAmount: closed.installmentAmount,
          termYears: closed.termYears,
          termMonths: closed.termMonths,
          interestRate: closed.interestRate,
          customerId: closed.customerId,
          schemeType: closed.schemeType,
          startDate: closed.startDate,
          hasPayments: false,
          status: RecurringDepositStatus.closed,
        );
        expect(stillClosed, isA<Success<RecurringDeposit, String>>());
        final kept = (stillClosed as Success<RecurringDeposit, String>).value;
        expect(kept.closedAt, DateTime(2025, 1, 10));
        expect(kept.closureReason, ClosureReason.matured);
        expect(kept.closureNotes, 'Withdrawn at branch');
        expect(kept.discontinuedAt, DateTime(2023, 5, 1));

        final toDiscontinued = RecurringDeposit.update(
          existing: closed,
          serialNo: closed.serialNo,
          accountNo: closed.accountNo,
          installmentAmount: closed.installmentAmount,
          termYears: closed.termYears,
          termMonths: closed.termMonths,
          interestRate: closed.interestRate,
          customerId: closed.customerId,
          schemeType: closed.schemeType,
          startDate: closed.startDate,
          hasPayments: false,
          status: RecurringDepositStatus.discontinued,
        );
        final disc =
            (toDiscontinued as Success<RecurringDeposit, String>).value;
        expect(disc.discontinuedAt, DateTime(2023, 5, 1));
        expect(disc.closedAt, isNull);
        expect(disc.closureReason, isNull);
        expect(disc.closureNotes, isNull);

        final toActive = RecurringDeposit.update(
          existing: closed,
          serialNo: closed.serialNo,
          accountNo: closed.accountNo,
          installmentAmount: closed.installmentAmount,
          termYears: closed.termYears,
          termMonths: closed.termMonths,
          interestRate: closed.interestRate,
          customerId: closed.customerId,
          schemeType: closed.schemeType,
          startDate: closed.startDate,
          hasPayments: false,
          status: RecurringDepositStatus.active,
        );
        final reopened = (toActive as Success<RecurringDeposit, String>).value;
        expect(reopened.discontinuedAt, isNull);
        expect(reopened.closedAt, isNull);
        expect(reopened.closureReason, isNull);
        expect(reopened.closureNotes, isNull);
      },
    );
  });
}
