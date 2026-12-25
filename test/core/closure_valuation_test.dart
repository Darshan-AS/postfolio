import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/closure_valuation.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/services/closure_valuation_calculator.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';

void main() {
  group('ClosureValuationCalculator — RD', () {
    final rd = RecurringDeposit(
      id: 'rd-1',
      installmentAmount: 1000,
      termYears: 5,
      termMonths: 0,
      interestRate: 6.7,
      customerId: 'c-1',
      schemeType: RecurringSchemeType.recurringDeposit,
      startDate: DateTime(2022, 1, 10),
    );

    test('returns null for handedOff reason', () {
      expect(
        rd.estimateClosure(
          closedAt: DateTime(2025, 6, 10),
          reason: ClosureReason.handedOff,
          depositedInstallments: 40,
        ),
        isNull,
      );
    });

    test('returns lockedIn before 3 years from opening', () {
      final val = rd.estimateClosure(
        closedAt: DateTime(2024, 6, 10),
        reason: ClosureReason.premature,
        depositedInstallments: 29,
      );
      expect(val, isA<LockedInClosureValuation>());
      final locked = val! as LockedInClosureValuation;
      expect(locked.ruleKind, ClosureRuleKind.rdBeforeThreeYears);
      expect(locked.lockInEndsOn, DateTime(2025, 1, 10));
      expect(locked.principalDeposited, 29000);
      expect(locked.fullMaturityPayout, closeTo(rd.maturityAmount, 0.01));
    });

    test('applies POSA 4% after 3 years on actual deposited installments', () {
      final val = rd.estimateClosure(
        closedAt: DateTime(2025, 7, 10), // 42 months elapsed
        reason: ClosureReason.premature,
        depositedInstallments: 36, // 6 missed installments
      );
      expect(val, isA<PrematureClosureValuation>());
      final pre = val! as PrematureClosureValuation;
      expect(pre.ruleKind, ClosureRuleKind.rdPosaRate);
      expect(pre.appliedRatePercent, 4.0);
      expect(pre.principalDeposited, 36000);
      expect(pre.grossInterestEarned, greaterThan(0));
      expect(
        pre.estimatedPayout,
        pre.principalDeposited + pre.grossInterestEarned,
      );
      expect(pre.holdToMaturityGain, greaterThan(0));
      expect(pre.remainingMonths, 18);
    });

    test('matured discontinued RD compounds only deposited installments', () {
      final val = rd.estimateClosure(
        closedAt: DateTime(2027, 1, 10),
        reason: ClosureReason.matured,
        depositedInstallments: 24,
      );
      expect(val, isA<MaturedClosureValuation>());
      final matured = val! as MaturedClosureValuation;
      expect(matured.ruleKind, ClosureRuleKind.maturedDiscontinuedRd);
      expect(matured.principalDeposited, 24000);
      expect(matured.estimatedPayout, greaterThan(24000));
      expect(matured.estimatedPayout, lessThan(rd.maturityAmount));
    });

    test('handles 0 deposited installments and closedAt before startDate', () {
      final zeroDeposited =
          rd.estimateClosure(
                closedAt: DateTime(2025, 7, 10),
                reason: ClosureReason.premature,
                depositedInstallments: 0,
              )!
              as PrematureClosureValuation;
      expect(zeroDeposited.principalDeposited, 0);
      expect(zeroDeposited.estimatedPayout, 0);

      final beforeStart = rd.estimateClosure(
        closedAt: DateTime(2021, 12, 1),
        reason: ClosureReason.premature,
      );
      expect(beforeStart, isA<LockedInClosureValuation>());
      expect((beforeStart! as LockedInClosureValuation).principalDeposited, 0);
    });

    test(
      'extended RD premature closure earns RD rate on completed years + POSA on extra months',
      () {
        final extRd = rd.copyWith(
          extensions: [
            DepositExtension(
              id: 'rd-ext-1',
              extensionNo: 1,
              extendedFromDate: DateTime(2027, 1, 10),
              addedYears: 5,
              addedMonths: 0,
              interestRate: 6.7,
              rdMode: RDExtensionMode.withDeposits,
            ),
          ],
        );

        // 7 years 6 months elapsed (90 months), 90 installments deposited.
        final val =
            extRd.estimateClosure(
                  closedAt: DateTime(2029, 7, 10),
                  reason: ClosureReason.premature,
                  depositedInstallments: 90,
                )!
                as PrematureClosureValuation;
        expect(val.ruleKind, ClosureRuleKind.rdExtendedPremature);
        expect(val.principalDeposited, 90000);
        // Should be strictly higher than applying 4% POSA across all 90 months (~₹1,03,650).
        expect(val.estimatedPayout, greaterThan(114000));
        expect(val.estimatedPayout, lessThan(extRd.maturityAmount));
        expect(val.holdToMaturityGain, greaterThan(0));
      },
    );
  });

  group('ClosureValuationCalculator — OTD', () {
    test('MIS applies 2% deduction (1-3Y) and 1% deduction (3-5Y)', () {
      final mis = OneTimeDeposit(
        id: 'mis-1',
        principalAmount: 100000,
        termYears: 5,
        termMonths: 0,
        interestRate: 7.4,
        customerId: 'c-1',
        schemeType: OneTimeSchemeType.monthlyIncomeScheme,
        startDate: DateTime(2022, 1, 1),
      );

      final locked = mis.estimateClosure(
        closedAt: DateTime(2022, 10, 1),
        reason: ClosureReason.premature,
      );
      expect(locked, isA<LockedInClosureValuation>());
      expect(
        (locked! as LockedInClosureValuation).fullMaturityPayout,
        greaterThan(100000),
      );

      final twoPct =
          mis.estimateClosure(
                closedAt: DateTime(2024, 1, 1), // 2 years
                reason: ClosureReason.premature,
              )!
              as PrematureClosureValuation;
      expect(twoPct.ruleKind, ClosureRuleKind.misTwoPercentDeduction);
      expect(twoPct.principalDeduction, closeTo(2000, 0.01));
      expect(twoPct.estimatedPayout, closeTo(98000, 0.01));

      final onePct =
          mis.estimateClosure(
                closedAt: DateTime(2025, 6, 1), // 3.5 years
                reason: ClosureReason.premature,
              )!
              as PrematureClosureValuation;
      expect(onePct.ruleKind, ClosureRuleKind.misOnePercentDeduction);
      expect(onePct.principalDeduction, closeTo(1000, 0.01));
      expect(onePct.estimatedPayout, closeTo(99000, 0.01));
    });

    test('TD recovers prior annual payouts on premature closure >1Y', () {
      final td = OneTimeDeposit(
        id: 'td-3y',
        principalAmount: 100000,
        termYears: 3,
        termMonths: 0,
        interestRate: 7.1,
        customerId: 'c-1',
        schemeType: OneTimeSchemeType.timeDeposit,
        startDate: DateTime(2024, 1, 1),
      );

      final pre =
          td.estimateClosure(
                closedAt: DateTime(2026, 1, 1), // 2 full years completed
                reason: ClosureReason.premature,
              )!
              as PrematureClosureValuation;
      expect(pre.ruleKind, ClosureRuleKind.tdPenaltyTwoPercent);
      expect(pre.priorPayoutsRecovered, greaterThan(0));
      // Because 2 years of 7.1% were already paid out, net refund is below 100k.
      expect(pre.estimatedPayout, lessThan(100000));
      expect(pre.holdToMaturityGain, greaterThan(0));
    });

    test(
      '5Y TD opened on/after Nov 9 2023 enforces 4Y lock-in and POSA rate',
      () {
        final td5 = OneTimeDeposit(
          id: 'td-5y',
          principalAmount: 100000,
          termYears: 5,
          termMonths: 0,
          interestRate: 7.5,
          customerId: 'c-1',
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2024, 1, 1),
        );

        final locked = td5.estimateClosure(
          closedAt: DateTime(2026, 6, 1), // 2.5Y < 4Y
          reason: ClosureReason.premature,
        );
        expect(locked, isA<LockedInClosureValuation>());
        final lockedTd = locked! as LockedInClosureValuation;
        expect(lockedTd.ruleKind, ClosureRuleKind.tdFiveYearBeforeFourYears);
        expect(lockedTd.fullMaturityPayout, greaterThan(100000));

        final afterFourY =
            td5.estimateClosure(
                  closedAt: DateTime(2028, 3, 1), // 4Y 2M
                  reason: ClosureReason.premature,
                )!
                as PrematureClosureValuation;
        expect(afterFourY.ruleKind, ClosureRuleKind.tdPosaRate);
        expect(afterFourY.appliedRatePercent, 4.0);
        expect(afterFourY.priorPayoutsRecovered, greaterThan(0));
      },
    );

    test('NSC is locked until 5Y maturity and KVP unlocks after 30 months', () {
      final nsc = OneTimeDeposit(
        id: 'nsc-1',
        principalAmount: 50000,
        termYears: 5,
        termMonths: 0,
        interestRate: 7.7,
        customerId: 'c-1',
        schemeType: OneTimeSchemeType.nationalSavingsCertificate,
        startDate: DateTime(2024, 1, 1),
      );
      final nscVal = nsc.estimateClosure(
        closedAt: DateTime(2026, 1, 1),
        reason: ClosureReason.premature,
      );
      expect(nscVal, isA<LockedInClosureValuation>());
      expect(
        (nscVal! as LockedInClosureValuation).ruleKind,
        ClosureRuleKind.nscLockedUntilMaturity,
      );

      final kvp = OneTimeDeposit(
        id: 'kvp-1',
        principalAmount: 50000,
        termYears: 9,
        termMonths: 7,
        interestRate: 7.5,
        customerId: 'c-1',
        schemeType: OneTimeSchemeType.kisanVikasPatra,
        startDate: DateTime(2022, 1, 1),
      );
      final kvpLocked = kvp.estimateClosure(
        closedAt: DateTime(2024, 1, 1), // 24m < 30m
        reason: ClosureReason.premature,
      );
      expect(kvpLocked, isA<LockedInClosureValuation>());

      final kvpPre =
          kvp.estimateClosure(
                closedAt: DateTime(2025, 1, 1), // 36m >= 30m
                reason: ClosureReason.premature,
              )!
              as PrematureClosureValuation;
      expect(kvpPre.ruleKind, ClosureRuleKind.kvpSurrenderEstimate);
      expect(kvpPre.estimatedPayout, greaterThan(50000));
      expect(kvpPre.estimatedPayout, lessThan(kvp.maturityAmount));
    });

    test(
      'TD mid-year premature closure preserves full remaining annual payouts in holdToMaturityGain',
      () {
        final td1y = OneTimeDeposit(
          id: 'td-1y',
          principalAmount: 100000,
          termYears: 1,
          termMonths: 0,
          interestRate: 6.9,
          customerId: 'c-1',
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2025, 1, 1),
        );

        final pre =
            td1y.estimateClosure(
                  closedAt: DateTime(2025, 12, 1), // 11 months (< 1Y)
                  reason: ClosureReason.premature,
                )!
                as PrematureClosureValuation;
        expect(pre.ruleKind, ClosureRuleKind.tdPosaRateBeforeOneYear);
        expect(pre.priorPayoutsRecovered, 0);
        // Exact India Post CBS reference values:
        // 11m @ 4% POSA = ₹1,03,666.67; 1Y @ 6.9% quarterly = ₹1,07,080.56.
        expect(pre.estimatedPayout, closeTo(103666.67, 1.0));
        expect(pre.fullMaturityPayout, closeTo(107080.56, 1.0));
        expect(pre.holdToMaturityGain, closeTo(3413.89, 1.0));
      },
    );

    test(
      '5Y TD Nov 9 2023 boundary: 2023-11-08 uses 6m lock-in while 2023-11-09 uses 4Y lock-in',
      () {
        final preAmendment = OneTimeDeposit(
          id: 'td-5y-pre',
          principalAmount: 100000,
          termYears: 5,
          termMonths: 0,
          interestRate: 7.5,
          customerId: 'c-1',
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2023, 11, 8),
        );
        final postAmendment = preAmendment.copyWith(
          id: 'td-5y-post',
          startDate: DateTime(2023, 11, 9),
        );

        final checkDate = DateTime(2025, 11, 10); // ~2Y elapsed
        expect(
          preAmendment.estimateClosure(
            closedAt: checkDate,
            reason: ClosureReason.premature,
          ),
          isA<PrematureClosureValuation>(),
        );
        expect(preAmendment.prematureAdvisoryAt(checkDate), isNull);

        expect(
          postAmendment.estimateClosure(
            closedAt: checkDate,
            reason: ClosureReason.premature,
          ),
          isA<LockedInClosureValuation>(),
        );
        expect(
          postAmendment.prematureAdvisoryAt(checkDate),
          PrematureClosureAdvisory.tdFiveYearBeforeFourYears,
        );
      },
    );

    test(
      'extended TD premature closure does not claw back completed base-term payouts',
      () {
        final extTd = OneTimeDeposit(
          id: 'td-ext',
          principalAmount: 100000,
          termYears: 1,
          termMonths: 0,
          interestRate: 6.9,
          customerId: 'c-1',
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: DateTime(2024, 1, 1),
          extensions: [
            DepositExtension(
              id: 'ext-1',
              extensionNo: 1,
              extendedFromDate: DateTime(2025, 1, 1),
              addedYears: 1,
              addedMonths: 0,
              interestRate: 7.0,
            ),
          ],
        );

        // 8 months into the 1Y extension (20 months from original startDate)
        final pre =
            extTd.estimateClosure(
                  closedAt: DateTime(2025, 9, 1),
                  reason: ClosureReason.premature,
                )!
                as PrematureClosureValuation;
        expect(pre.ruleKind, ClosureRuleKind.tdPosaRateBeforeOneYear);
        expect(pre.priorPayoutsRecovered, 0);
        expect(pre.estimatedPayout, greaterThan(100000));
        expect(pre.holdToMaturityGain, greaterThan(0));

        // Closing during base term (8 months from start) includes subsequent extension
        // interest in fullMaturityPayout so it aligns with fullProjection.maturityDate.
        final basePre =
            extTd.estimateClosure(
                  closedAt: DateTime(2024, 9, 1),
                  reason: ClosureReason.premature,
                )!
                as PrematureClosureValuation;
        // 1Y base (~₹7,081) + 1Y ext (~₹7,186) + ₹1,00,000 principal ≈ ₹1,14,266.
        expect(basePre.fullMaturityPayout, closeTo(114266.46, 2.0));
      },
    );
  });

  test('ClosureValuationCalculator tdFiveYearAmendmentDate is 2023-11-09', () {
    expect(
      ClosureValuationCalculator.tdFiveYearAmendmentDate,
      DateTime(2023, 11, 9),
    );
  });
}
