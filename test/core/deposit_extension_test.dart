import 'dart:math';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/payout_frequency.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/dashboard/domain/dashboard_models.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_facts.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projector.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

RecurringDeposit _rd({
  String id = 'rd-1',
  String customerId = 'c-1',
  String? customerName = 'Asha Devi',
  DateTime? startDate,
  double installmentAmount = 1000,
  double interestRate = 6.7,
  RecurringDepositStatus status = RecurringDepositStatus.active,
  List<DepositExtension> extensions = const [],
}) => RecurringDeposit(
  id: id,
  customerId: customerId,
  customerName: customerName,
  installmentAmount: installmentAmount,
  termYears: 5,
  termMonths: 0,
  interestRate: interestRate,
  schemeType: RecurringSchemeType.recurringDeposit,
  startDate: startDate ?? DateTime(2020, 1, 10),
  status: status,
  extensions: extensions,
);

OneTimeDeposit _otd({
  String id = 'otd-1',
  String customerId = 'c-1',
  OneTimeSchemeType scheme = OneTimeSchemeType.timeDeposit,
  DateTime? startDate,
  int termYears = 5,
  int termMonths = 0,
  double principal = 100000,
  double interestRate = 7.5,
  OneTimeDepositStatus status = OneTimeDepositStatus.active,
  List<DepositExtension> extensions = const [],
}) => OneTimeDeposit(
  id: id,
  customerId: customerId,
  principalAmount: principal,
  termYears: termYears,
  termMonths: termMonths,
  interestRate: interestRate,
  schemeType: scheme,
  startDate: startDate ?? DateTime(2020, 1, 10),
  status: status,
  extensions: extensions,
);

void main() {
  group('RDExtensionMode & DepositExtension serialization', () {
    test('wire values and JSON round-trip match Postgres contract', () {
      expect(RDExtensionMode.withDeposits.toJson(), 'withDeposits');
      expect(RDExtensionMode.withoutDeposits.toJson(), 'withoutDeposits');
      expect(RDExtensionMode.withDeposits.displayName, isNotEmpty);
      expect(RDExtensionMode.withoutDeposits.displayName, isNotEmpty);

      final ext = DepositExtension(
        id: 'ext-1',
        extensionNo: 1,
        extendedFromDate: DateTime(2025, 1, 10),
        addedYears: 5,
        addedMonths: 0,
        interestRate: 6.7,
        rdMode: RDExtensionMode.withDeposits,
        notes: 'Extended at counter',
      );
      expect(ext.totalMonths, 60);

      final json = ext.toJson();
      expect(json['id'], 'ext-1');
      expect(json['extension_no'], 1);
      expect(json['extended_from_date'], '2025-01-10');
      expect(json['added_years'], 5);
      expect(json['added_months'], 0);
      expect(json['interest_rate'], 6.7);
      expect(json['rd_mode'], 'withDeposits');
      expect(json['notes'], 'Extended at counter');
      expect(json.containsKey('created_at'), isFalse);

      final decoded = DepositExtension.fromJson(json);
      expect(decoded, ext);
    });

    test(
      'DepositExtension.create validates invariants and normalizes fields',
      () {
        final valid = DepositExtension.create(
          id: 'ext-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10, 14, 30),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 7.5,
          rdMode: RDExtensionMode.withDeposits,
          notes: '  Counter renewal  ',
        );
        expect(valid, isA<Success<DepositExtension, String>>());
        final ext = (valid as Success<DepositExtension, String>).value;
        expect(ext.extendedFromDate, DateTime(2025, 1, 10));
        expect(ext.notes, 'Counter renewal');

        // Blank notes become null; months-only tenure is allowed.
        final monthsOnly = DepositExtension.create(
          id: 'ext-2',
          extensionNo: 2,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 0,
          addedMonths: 6,
          interestRate: 6.7,
          notes: '   ',
        );
        expect(monthsOnly, isA<Success<DepositExtension, String>>());
        expect(
          (monthsOnly as Success<DepositExtension, String>).value.notes,
          isNull,
        );

        // Invalid extensionNo
        expect(
          DepositExtension.create(
            id: 'bad-no',
            extensionNo: 0,
            extendedFromDate: DateTime(2025, 1, 10),
            addedYears: 5,
            interestRate: 6.7,
          ),
          isA<Failure<DepositExtension, String>>(),
        );

        // Negative years / months
        expect(
          DepositExtension.create(
            id: 'neg-yr',
            extensionNo: 1,
            extendedFromDate: DateTime(2025, 1, 10),
            addedYears: -1,
            addedMonths: 6,
            interestRate: 6.7,
          ),
          isA<Failure<DepositExtension, String>>(),
        );
        expect(
          DepositExtension.create(
            id: 'neg-mo',
            extensionNo: 1,
            extendedFromDate: DateTime(2025, 1, 10),
            addedYears: 5,
            addedMonths: -1,
            interestRate: 6.7,
          ),
          isA<Failure<DepositExtension, String>>(),
        );

        // Zero tenure
        expect(
          DepositExtension.create(
            id: 'zero-term',
            extensionNo: 1,
            extendedFromDate: DateTime(2025, 1, 10),
            addedYears: 0,
            addedMonths: 0,
            interestRate: 6.7,
          ),
          isA<Failure<DepositExtension, String>>(),
        );

        // Interest rate bounds
        expect(
          DepositExtension.create(
            id: 'zero-rate',
            extensionNo: 1,
            extendedFromDate: DateTime(2025, 1, 10),
            addedYears: 5,
            interestRate: 0,
          ),
          isA<Failure<DepositExtension, String>>(),
        );
        expect(
          DepositExtension.create(
            id: 'over-max-rate',
            extensionNo: 1,
            extendedFromDate: DateTime(2025, 1, 10),
            addedYears: 5,
            interestRate: AppConstants.maxInterestRate + 0.1,
          ),
          isA<Failure<DepositExtension, String>>(),
        );
      },
    );
  });

  group('RD extension — withDeposits', () {
    test(
      'extends schedule to 120 months, compounds at original rate, and stays in Monthly Hub',
      () {
        final ext = DepositExtension(
          id: 'ext-rd-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        final rd = _rd(
          startDate: DateTime(2020, 1, 10),
          installmentAmount: 1000,
          interestRate: 6.7,
          extensions: [ext],
        );

        expect(rd.isExtended, isTrue);
        expect(rd.isCollectingMonthly, isTrue);
        expect(rd.baseTotalMonths, 60);
        expect(rd.totalMonths, 120);
        expect(rd.effectiveTermMonths, 120);
        expect(rd.totalScheduledAmount, 120000);

        // Schedule & ledger projector generate 120 installments.
        final schedule = RDScheduleFactory.baselineSchedule(rd);
        expect(schedule.length, 120);
        final projected = const RDLedgerProjector().project(
          RDLedgerFacts(deposit: rd),
          asOf: DateTime(2025, 6, 15),
        );
        expect(projected.installments.length, 120);

        // Projection math matches 120 monthly installments at 6.7% quarterly compounding.
        final proj = rd.projection as WealthAccumulation;
        expect(proj.totalInvested, 120000);
        expect(proj.interestRate, 6.7);
        expect(proj.termYears, 10);
        expect(proj.termMonths, 0);
        expect(proj.maturityDate, DateTime(2030, 1, 10));

        final baseProj =
            ProjectionCalculator.calculateRD(
                  monthlyInstallment: 1000,
                  startDate: DateTime(2020, 1, 10),
                  interestRate: 6.7,
                  termYears: 5,
                  termMonths: 0,
                )
                as WealthAccumulation;
        expect(proj.maturityAmount, greaterThan(baseProj.maturityAmount * 2));
        expect(
          proj.totalInterestEarned,
          closeTo(proj.maturityAmount - proj.totalInvested, 0.001),
        );
      },
    );
  });

  group('RD extension — withoutDeposits', () {
    test(
      'keeps 60 installments, compounds corpus for 5Y retention, and excludes from Monthly Hub & Monthly Book',
      () async {
        final ext = DepositExtension(
          id: 'ext-rd-nod',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withoutDeposits,
        );
        final rdNoDeposits = _rd(
          id: 'rd-nod',
          customerId: 'c-1',
          startDate: DateTime(2020, 1, 10),
          installmentAmount: 1000,
          interestRate: 6.7,
          extensions: [ext],
        );
        final rdNormal = _rd(
          id: 'rd-normal',
          customerId: 'c-2',
          customerName: 'Bala Rao',
          startDate: DateTime(2024, 1, 10),
          installmentAmount: 2000,
          interestRate: 6.7,
        );
        final rdDiscontinued = _rd(
          id: 'rd-disc',
          customerId: 'c-3',
          customerName: 'Chitra Nair',
          startDate: DateTime(2023, 1, 10),
          installmentAmount: 500,
          status: RecurringDepositStatus.discontinued,
        );

        expect(rdNoDeposits.isExtended, isTrue);
        expect(rdNoDeposits.isActive, isTrue);
        expect(rdNoDeposits.isCollectingMonthly, isFalse);
        expect(rdNoDeposits.baseTotalMonths, 60);
        expect(rdNoDeposits.totalMonths, 60);
        expect(rdNoDeposits.effectiveTermMonths, 120);

        // Schedule & ledger stay at 60 installments.
        expect(RDScheduleFactory.baselineSchedule(rdNoDeposits).length, 60);
        final projected = const RDLedgerProjector().project(
          RDLedgerFacts(deposit: rdNoDeposits),
          asOf: DateTime(2025, 6, 15),
        );
        expect(projected.installments.length, 60);

        // Projection math: 60-month accumulated value compounded for 20 more quarters.
        final baseProj =
            ProjectionCalculator.calculateRD(
                  monthlyInstallment: 1000,
                  startDate: DateTime(2020, 1, 10),
                  interestRate: 6.7,
                  termYears: 5,
                  termMonths: 0,
                )
                as WealthAccumulation;
        final quarterlyRate = (6.7 / 100.0) / 4.0;
        final expectedMaturity =
            baseProj.maturityAmount * pow(1 + quarterlyRate, 60 / 3.0);

        final extProj = rdNoDeposits.projection as WealthAccumulation;
        expect(extProj.totalInvested, 60000);
        expect(extProj.maturityAmount, closeTo(expectedMaturity, 0.01));
        expect(
          extProj.totalInterestEarned,
          closeTo(expectedMaturity - 60000, 0.01),
        );
        expect(extProj.maturityDate, DateTime(2030, 1, 10));
        expect(extProj.termYears, 10);
        expect(extProj.termMonths, 0);

        // Dashboard metrics: Active RD Monthly Book excludes withoutDeposits,
        // while Active Customers still includes both active modes + discontinued.
        final customers = [
          Customer(id: 'c-1', name: 'Asha Devi'),
          Customer(id: 'c-2', name: 'Bala Rao'),
          Customer(id: 'c-3', name: 'Chitra Nair'),
        ];
        final metrics = DashboardCalculator.computeMetrics(
          customers: customers,
          otds: const [],
          rds: [rdNoDeposits, rdNormal, rdDiscontinued],
        );
        expect(metrics.activeRds, 2);
        expect(metrics.activeCustomers, 3);
        expect(metrics.activeRdMonthlyInstallment, 2000);

        // Dashboard current-month RD collection progress excludes withoutDeposits.
        final progress = DashboardCalculator.computeCurrentMonthRdProgress(
          rds: [rdNoDeposits, rdNormal, rdDiscontinued],
          summaries: const {},
          now: DateTime(2024, 6, 15),
        );
        expect(progress.totalCount, 1);

        // Monthly Hub (RDMonthlyOperationsController) excludes withoutDeposits
        // even during a month within its first 60 months.
        final fakeRepo = FakeRecurringDepositRepository(
          deposits: [rdNoDeposits, rdNormal, rdDiscontinued],
        );
        final fakeLedger = FakeRDLedgerRepository();
        final container = ProviderContainer(
          overrides: [
            clockProvider.overrideWithValue(() => DateTime(2024, 6, 15)),
            recurringDepositRepositoryProvider.overrideWithValue(fakeRepo),
            rdLedgerRepositoryProvider.overrideWithValue(fakeLedger),
          ],
        );
        addTearDown(() {
          container.dispose();
          fakeRepo.dispose();
          fakeLedger.dispose();
        });

        final sub = container.listen(monthlyOperationItemsProvider, (_, _) {});
        addTearDown(sub.close);
        final hubItems = await container.read(
          monthlyOperationItemsProvider.future,
        );
        expect(hubItems.map((i) => i.deposit.id).toList(), ['rd-normal']);
      },
    );
  });

  group('TD multi-segment rate extension', () {
    test(
      'sums interest across rate segments and updates active annual payout & maturity date',
      () {
        final ext1 = DepositExtension(
          id: 'ext-td-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 7.1,
        );
        final ext2 = DepositExtension(
          id: 'ext-td-2',
          extensionNo: 2,
          extendedFromDate: DateTime(2030, 1, 10),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 7.5,
        );
        final td = _otd(
          scheme: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2020, 1, 10),
          termYears: 5,
          principal: 100000,
          interestRate: 6.7,
          extensions: [ext1, ext2],
        );

        expect(td.isExtended, isTrue);

        final baseAnnual = 100000 * (pow(1 + (6.7 / 100.0) / 4.0, 4) - 1);
        final ext1Annual = 100000 * (pow(1 + (7.1 / 100.0) / 4.0, 4) - 1);
        final ext2Annual = 100000 * (pow(1 + (7.5 / 100.0) / 4.0, 4) - 1);
        final expectedTotalInterest =
            (baseAnnual * 5) + (ext1Annual * 5) + (ext2Annual * 5);

        final proj = td.projection as IncomeGeneration;
        expect(proj.totalInvested, 100000);
        expect(proj.maturityAmount, 100000);
        expect(proj.payoutFrequency, PayoutFrequency.annually);
        expect(proj.periodicPayoutAmount, closeTo(ext2Annual, 0.01));
        expect(proj.totalInterestEarned, closeTo(expectedTotalInterest, 0.01));
        expect(proj.interestRate, 7.5);
        expect(proj.termYears, 15);
        expect(proj.termMonths, 0);
        expect(proj.maturityDate, DateTime(2035, 1, 10));
      },
    );

    test(
      'ProjectionCalculator is order-invariant when extensions are passed unsorted',
      () {
        final ext1 = DepositExtension(
          id: 'ext-td-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 7.1,
        );
        final ext2 = DepositExtension(
          id: 'ext-td-2',
          extensionNo: 2,
          extendedFromDate: DateTime(2030, 1, 10),
          addedYears: 5,
          addedMonths: 0,
          interestRate: 7.5,
        );

        final orderedTd =
            ProjectionCalculator.calculateTD(
                  principal: 100000,
                  startDate: DateTime(2020, 1, 10),
                  termYears: 5,
                  interestRate: 6.7,
                  extensions: [ext1, ext2],
                )
                as IncomeGeneration;
        final reversedTd =
            ProjectionCalculator.calculateTD(
                  principal: 100000,
                  startDate: DateTime(2020, 1, 10),
                  termYears: 5,
                  interestRate: 6.7,
                  extensions: [ext2, ext1],
                )
                as IncomeGeneration;

        expect(reversedTd.interestRate, 7.5);
        expect(reversedTd.interestRate, orderedTd.interestRate);
        expect(
          reversedTd.periodicPayoutAmount,
          closeTo(orderedTd.periodicPayoutAmount, 0.001),
        );
        expect(
          reversedTd.totalInterestEarned,
          closeTo(orderedTd.totalInterestEarned, 0.001),
        );
        expect(reversedTd.maturityDate, orderedTd.maturityDate);

        final rdExt1 = DepositExtension(
          id: 'ext-rd-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        final rdExt2 = DepositExtension(
          id: 'ext-rd-2',
          extensionNo: 2,
          extendedFromDate: DateTime(2030, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withoutDeposits,
        );

        final orderedRd = ProjectionCalculator.calculateRD(
          monthlyInstallment: 1000,
          startDate: DateTime(2020, 1, 10),
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          extensions: [rdExt1, rdExt2],
        );
        final reversedRd = ProjectionCalculator.calculateRD(
          monthlyInstallment: 1000,
          startDate: DateTime(2020, 1, 10),
          interestRate: 6.7,
          termYears: 5,
          termMonths: 0,
          extensions: [rdExt2, rdExt1],
        );

        expect(
          reversedRd.maturityAmount,
          closeTo(orderedRd.maturityAmount, 0.001),
        );
        expect(reversedRd.totalInvested, orderedRd.totalInvested);
        expect(reversedRd.maturityDate, orderedRd.maturityDate);
      },
    );
  });

  group('DepositLifecyclePolicy.canExtend & buildNextExtensionDefaults', () {
    test('canExtend is true only for active RD and active TD', () {
      expect(DepositLifecyclePolicy.canExtend(_rd()), isTrue);
      expect(
        DepositLifecyclePolicy.canExtend(
          _otd(scheme: OneTimeSchemeType.timeDeposit),
        ),
        isTrue,
      );

      // Non-extendable schemes
      expect(
        DepositLifecyclePolicy.canExtend(
          _otd(scheme: OneTimeSchemeType.monthlyIncomeScheme),
        ),
        isFalse,
      );
      expect(
        DepositLifecyclePolicy.canExtend(
          _otd(scheme: OneTimeSchemeType.nationalSavingsCertificate),
        ),
        isFalse,
      );
      expect(
        DepositLifecyclePolicy.canExtend(
          _otd(scheme: OneTimeSchemeType.kisanVikasPatra),
        ),
        isFalse,
      );

      // Non-active statuses
      expect(
        DepositLifecyclePolicy.canExtend(
          _rd(status: RecurringDepositStatus.discontinued),
        ),
        isFalse,
      );
      expect(
        DepositLifecyclePolicy.canExtend(
          _rd(status: RecurringDepositStatus.closed),
        ),
        isFalse,
      );
      expect(
        DepositLifecyclePolicy.canExtend(
          _otd(
            scheme: OneTimeSchemeType.timeDeposit,
            status: OneTimeDepositStatus.closed,
          ),
        ),
        isFalse,
      );
    });

    test('statutory extension caps: RD caps at 1 and TD caps at 2', () {
      final rdExt1 = DepositExtension(
        id: 'rd-ext-1',
        extensionNo: 1,
        extendedFromDate: DateTime(2025, 1, 10),
        addedYears: 5,
        interestRate: 6.7,
        rdMode: RDExtensionMode.withDeposits,
      );
      expect(_rd().canExtend, isTrue);
      expect(_rd(extensions: [rdExt1]).canExtend, isFalse);

      final tdExt1 = DepositExtension(
        id: 'td-ext-1',
        extensionNo: 1,
        extendedFromDate: DateTime(2025, 1, 10),
        addedYears: 5,
        interestRate: 7.5,
      );
      final tdExt2 = DepositExtension(
        id: 'td-ext-2',
        extensionNo: 2,
        extendedFromDate: DateTime(2030, 1, 10),
        addedYears: 5,
        interestRate: 7.5,
      );
      expect(_otd().canExtend, isTrue);
      expect(_otd(extensions: [tdExt1]).canExtend, isTrue);
      expect(_otd(extensions: [tdExt1, tdExt2]).canExtend, isFalse);
    });

    test(
      'buildNextExtensionDefaults pre-fills RD (+5Y, opening rate, withDeposits)',
      () {
        final rd = _rd(startDate: DateTime(2020, 4, 15), interestRate: 5.8);
        final first = DepositLifecyclePolicy.buildNextExtensionDefaults(rd);
        expect(first.extensionNo, 1);
        expect(first.extendedFromDate, DateTime(2025, 4, 15));
        expect(first.addedYears, 5);
        expect(first.addedMonths, 0);
        expect(first.interestRate, 5.8);
        expect(first.defaultRdMode, RDExtensionMode.withDeposits);

        final extendedRd = rd.copyWith(
          extensions: [
            DepositExtension(
              id: 'ext-1',
              extensionNo: 1,
              extendedFromDate: first.extendedFromDate,
              addedYears: first.addedYears,
              interestRate: first.interestRate,
              rdMode: first.defaultRdMode,
            ),
          ],
        );
        final second = DepositLifecyclePolicy.buildNextExtensionDefaults(
          extendedRd,
        );
        expect(second.extensionNo, 2);
        expect(second.extendedFromDate, DateTime(2030, 4, 15));
        expect(second.interestRate, 5.8);
      },
    );

    test(
      'buildNextExtensionDefaults pre-fills TD (+tenure, maturity-date rate, null rdMode)',
      () {
        const rateService = PostalRateService();
        final td = _otd(
          scheme: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2020, 4, 15),
          termYears: 5,
          interestRate: 6.7,
        );
        final expectedRate = rateService
            .resolveOneTimeSchemeTerms(
              schemeType: OneTimeSchemeType.timeDeposit,
              startDate: DateTime(2025, 4, 15),
              tdTenureYears: 5,
            )
            .interestRate;

        final defaults = DepositLifecyclePolicy.buildNextExtensionDefaults(
          td,
          postalRateService: rateService,
        );
        expect(defaults.extensionNo, 1);
        expect(defaults.extendedFromDate, DateTime(2025, 4, 15));
        expect(defaults.addedYears, 5);
        expect(defaults.addedMonths, 0);
        expect(defaults.interestRate, expectedRate);
        expect(defaults.defaultRdMode, isNull);

        expect(
          () => DepositLifecyclePolicy.buildNextExtensionDefaults(
            _otd(scheme: OneTimeSchemeType.monthlyIncomeScheme),
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('Fake repositories — save & delete extension round-trip', () {
    test(
      'FakeRecurringDepositRepository save, update, sort, and delete',
      () async {
        final repo = FakeRecurringDepositRepository(
          deposits: [_rd(id: 'rd-1')],
        );
        addTearDown(repo.dispose);

        final ext2 = DepositExtension(
          id: 'ext-2',
          extensionNo: 2,
          extendedFromDate: DateTime(2030, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withoutDeposits,
        );
        final ext1 = DepositExtension(
          id: 'ext-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );

        expect(
          await repo.saveDepositExtension('rd-1', ext2),
          isA<Success<void, String>>(),
        );
        expect(
          await repo.saveDepositExtension('rd-1', ext1),
          isA<Success<void, String>>(),
        );

        // Sorted by extensionNo ascending.
        final afterSave = repo.deposits.single.extensions;
        expect(afterSave.map((e) => e.extensionNo).toList(), [1, 2]);

        // Upsert existing extension by id.
        expect(
          await repo.saveDepositExtension(
            'rd-1',
            ext1.copyWith(notes: 'Updated'),
          ),
          isA<Success<void, String>>(),
        );
        expect(repo.deposits.single.extensions.first.notes, 'Updated');
        expect(repo.deposits.single.extensions.length, 2);

        // Delete extension.
        expect(
          await repo.deleteDepositExtension('rd-1', 'ext-2'),
          isA<Success<void, String>>(),
        );
        expect(repo.deposits.single.extensions.map((e) => e.id).toList(), [
          'ext-1',
        ]);

        // Missing account / missing extension return Failure.
        expect(
          await repo.saveDepositExtension('missing', ext1),
          isA<Failure<void, String>>(),
        );
        expect(
          await repo.deleteDepositExtension('rd-1', 'missing'),
          isA<Failure<void, String>>(),
        );
      },
    );

    test(
      'FakeOneTimeDepositRepository save, update, sort, and delete',
      () async {
        final repo = FakeOneTimeDepositRepository(
          deposits: [_otd(id: 'otd-1')],
          delay: Duration.zero,
        );
        addTearDown(repo.dispose);

        final ext1 = DepositExtension(
          id: 'ext-td-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 7.5,
        );
        expect(
          await repo.saveDepositExtension('otd-1', ext1),
          isA<Success<void, String>>(),
        );
        expect(repo.deposits.single.extensions, [ext1]);

        expect(
          await repo.deleteDepositExtension('otd-1', 'ext-td-1'),
          isA<Success<void, String>>(),
        );
        expect(repo.deposits.single.extensions, isEmpty);

        expect(
          await repo.saveDepositExtension('missing', ext1),
          isA<Failure<void, String>>(),
        );
        expect(
          await repo.deleteDepositExtension('otd-1', 'missing'),
          isA<Failure<void, String>>(),
        );
      },
    );

    test(
      'buildNextExtensionDefaults uses max(extensionNo) + 1 when earlier extension was deleted',
      () {
        final rdWithGap = _rd(
          startDate: DateTime(2020, 1, 10),
          extensions: [
            DepositExtension(
              id: 'ext-2',
              extensionNo: 2,
              extendedFromDate: DateTime(2025, 1, 10),
              addedYears: 5,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withDeposits,
            ),
          ],
        );

        final defaults = DepositLifecyclePolicy.buildNextExtensionDefaults(
          rdWithGap,
        );
        expect(defaults.extensionNo, 3);
      },
    );

    test(
      'FakeOneTimeDepositRepository.updateOneTimeDeposit preserves existing extensions when update carries empty list',
      () async {
        final ext = DepositExtension(
          id: 'ext-td-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 7.5,
        );
        final initial = _otd(id: 'otd-1', extensions: [ext]);
        final repo = FakeOneTimeDepositRepository(
          deposits: [initial],
          delay: Duration.zero,
        );
        addTearDown(repo.dispose);

        final edited = initial.copyWith(
          accountNo: 'TD-UPDATED',
          extensions: const [],
        );
        expect(
          await repo.updateOneTimeDeposit(edited),
          isA<Success<void, String>>(),
        );
        expect(repo.deposits.single.accountNo, 'TD-UPDATED');
        expect(repo.deposits.single.extensions, [ext]);
      },
    );
  });

  group('RecurringDepositsController — extension deletion guard & summary refresh', () {
    ({
      ProviderContainer container,
      FakeRecurringDepositRepository rdRepo,
      FakeRDLedgerRepository ledgerRepo,
    })
    makeControllerHarness({
      required List<RecurringDeposit> deposits,
      Map<String, List<RDTransaction>> transactions = const {},
      Map<String, List<RDPoDeposit>> poDeposits = const {},
      DateTime? now,
    }) {
      final rdRepo = FakeRecurringDepositRepository(deposits: deposits);
      final ledgerRepo = FakeRDLedgerRepository(
        transactions: transactions,
        poDeposits: poDeposits,
      );
      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now ?? DateTime(2025, 6, 15)),
          recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
          rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
        ],
      );
      addTearDown(() {
        container.dispose();
        rdRepo.dispose();
        ledgerRepo.dispose();
      });
      return (container: container, rdRepo: rdRepo, ledgerRepo: ledgerRepo);
    }

    test(
      'deleteDepositExtension refuses removal when installments #61+ are paid or deposited',
      () async {
        final ext = DepositExtension(
          id: 'ext-with-dep',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        // Case A: 61st installment paid via customer transaction.
        final rdPaid = _rd(
          id: 'rd-paid-61',
          startDate: DateTime(2020, 1, 10),
          installmentAmount: 1000,
          extensions: [ext],
        ).copyWith(initialPaidInstallments: 60);
        final hPaid = makeControllerHarness(
          deposits: [rdPaid],
          transactions: {
            rdPaid.id: [
              RDTransaction(
                id: 'tx-61',
                rdId: rdPaid.id,
                paidDate: DateTime(2025, 1, 12),
                amount: 1000,
                paymentMode: RDPaymentMode.cash,
              ),
            ],
          },
        );

        final resPaid = await hPaid.container
            .read(recurringDepositsControllerProvider.notifier)
            .deleteDepositExtension(rdPaid.id, ext.id);
        expect(resPaid, isA<Failure<void, String>>());
        expect(
          (resPaid as Failure<void, String>).error,
          t.lifecycle.extensions.cannotRemoveUsedExtension,
        );
        expect(hPaid.rdRepo.deposits.single.extensions, [ext]);

        // Case B: 61st installment deposited at Post Office (without customer payment).
        final rdDeposited = _rd(
          id: 'rd-dep-61',
          startDate: DateTime(2020, 1, 10),
          installmentAmount: 1000,
          extensions: [ext],
        ).copyWith(initialPaidInstallments: 60);
        final hDep = makeControllerHarness(
          deposits: [rdDeposited],
          poDeposits: {
            rdDeposited.id: [
              RDPoDeposit(
                id: 'po-61',
                rdId: rdDeposited.id,
                depositedOn: DateTime(2025, 1, 14),
                installmentCount: 1,
                amount: 1000,
              ),
            ],
          },
        );

        final resDep = await hDep.container
            .read(recurringDepositsControllerProvider.notifier)
            .deleteDepositExtension(rdDeposited.id, ext.id);
        expect(resDep, isA<Failure<void, String>>());
        expect(
          (resDep as Failure<void, String>).error,
          t.lifecycle.extensions.cannotRemoveUsedExtension,
        );
        expect(hDep.rdRepo.deposits.single.extensions, [ext]);
      },
    );

    test(
      'deleteDepositExtension fails closed when ledger facts cannot be fetched',
      () async {
        final ext = DepositExtension(
          id: 'ext-offline',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        final rd = _rd(
          id: 'rd-offline',
          startDate: DateTime(2020, 1, 10),
          extensions: [ext],
        );
        final h = makeControllerHarness(deposits: [rd]);
        h.ledgerRepo.failReadsWith = 'Network unreachable';

        final res = await h.container
            .read(recurringDepositsControllerProvider.notifier)
            .deleteDepositExtension(rd.id, ext.id);
        expect(res, isA<Failure<void, String>>());
        expect(
          (res as Failure<void, String>).error,
          t.lifecycle.extensions.extensionRemovalUnverified,
        );
        expect(h.rdRepo.deposits.single.extensions, [ext]);
      },
    );

    test(
      'deleteDepositExtension allows removal when only <=60 installments exist or rdMode is withoutDeposits',
      () async {
        final extWith = DepositExtension(
          id: 'ext-with-60',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        final rdAt60 = _rd(
          id: 'rd-at-60',
          startDate: DateTime(2020, 1, 10),
          extensions: [extWith],
        ).copyWith(initialPaidInstallments: 60);
        final h60 = makeControllerHarness(deposits: [rdAt60]);

        final res60 = await h60.container
            .read(recurringDepositsControllerProvider.notifier)
            .deleteDepositExtension(rdAt60.id, extWith.id);
        expect(res60, isA<Success<void, String>>());
        expect(h60.rdRepo.deposits.single.extensions, isEmpty);
        expect(h60.ledgerRepo.summaryOf(rdAt60.id), isNotNull);

        final extWithout = DepositExtension(
          id: 'ext-without',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withoutDeposits,
        );
        final rdWithout = _rd(
          id: 'rd-without',
          startDate: DateTime(2020, 1, 10),
          extensions: [extWithout],
        );
        final hWithout = makeControllerHarness(deposits: [rdWithout]);
        // withoutDeposits does not even require reading ledger facts to allow removal.
        hWithout.ledgerRepo.failReadsWith = 'Offline';

        final resWithout = await hWithout.container
            .read(recurringDepositsControllerProvider.notifier)
            .deleteDepositExtension(rdWithout.id, extWithout.id);
        expect(resWithout, isA<Success<void, String>>());
        expect(hWithout.rdRepo.deposits.single.extensions, isEmpty);
      },
    );

    test(
      'refreshes single-RD rd_ledger_summary on revive and extension save (best-effort)',
      () async {
        final rd =
            _rd(
              id: 'rd-summary-refresh',
              startDate: DateTime(2020, 1, 10),
              status: RecurringDepositStatus.discontinued,
            ).copyWith(
              discontinuedAt: DateTime(2025, 2, 1),
              initialPaidInstallments: 60,
            );
        final h = makeControllerHarness(deposits: [rd]);
        final notifier = h.container.read(
          recurringDepositsControllerProvider.notifier,
        );

        expect(h.ledgerRepo.summaryOf(rd.id), isNull);

        // 1. Revive -> refreshes summary cache.
        final reviveRes = await notifier.toggleDepositStatus(
          rd.id,
          RecurringDepositStatus.active,
        );
        expect(reviveRes, isA<Success<void, String>>());
        expect(h.ledgerRepo.upsertSummariesCallCount, 1);
        final afterRevive = h.ledgerRepo.summaryOf(rd.id);
        expect(afterRevive, isNotNull);
        expect(afterRevive!.paidThroughNo, 60);
        expect(afterRevive.nextDueNo, isNull);

        // 2. Save withDeposits extension -> refreshes summary cache with updated projection.
        final ext = DepositExtension(
          id: 'ext-save-1',
          extensionNo: 1,
          extendedFromDate: DateTime(2025, 1, 10),
          addedYears: 5,
          interestRate: 6.7,
          rdMode: RDExtensionMode.withDeposits,
        );
        final saveExtRes = await notifier.saveDepositExtension(rd.id, ext);
        expect(saveExtRes, isA<Success<void, String>>());
        expect(h.ledgerRepo.upsertSummariesCallCount, 2);
        final afterExt = h.ledgerRepo.summaryOf(rd.id);
        expect(afterExt, isNotNull);
        // With 120 total months and 60 paid, installment #61 is now next due.
        expect(afterExt!.nextDueNo, 61);

        // 3. Secondary summary write failure does not fail primary mutation.
        h.ledgerRepo.failSummaryWith = 'Cache write failed';
        final closeRes = await notifier.toggleDepositStatus(
          rd.id,
          RecurringDepositStatus.closed,
          closedAt: DateTime(2025, 6, 15),
        );
        expect(closeRes, isA<Success<void, String>>());
      },
    );
  });
}
