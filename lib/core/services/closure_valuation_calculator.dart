import 'dart:math';

import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/closure_valuation.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';

/// Pure India Post closure payout & hold-to-maturity opportunity-cost estimator.
///
/// Reflects National Savings Scheme (2019 & Nov 2023 amendment) premature rules.
/// All outputs are transparent estimates — final counter figures are determined
/// by India Post Finacle CBS.
abstract final class ClosureValuationCalculator {
  static const int _monthsInYear = 12;
  static const int _quartersInYear = 4;
  static const double _percentageDivisor = 100.0;

  /// Effective date of G.S.R. 831(E) tightening 5-year TD premature lock-in to 4 years.
  static final DateTime tdFiveYearAmendmentDate = DateTime(2023, 11, 9);

  /// Estimates the closure payout for a Recurring Deposit on [closedAt].
  ///
  /// Returns `null` when [reason] is [ClosureReason.handedOff] (no PO cash-out).
  static ClosureValuation? estimateRD({
    required double monthlyInstallment,
    required DateTime startDate,
    required int termYears,
    required int termMonths,
    required double interestRate,
    List<DepositExtension> extensions = const [],
    required DateTime closedAt,
    required ClosureReason reason,
    int? depositedInstallments,
    PostalRateService postalRateService = const PostalRateService(),
  }) {
    if (reason == ClosureReason.handedOff) return null;

    final fullProjection = ProjectionCalculator.calculateRD(
      monthlyInstallment: monthlyInstallment,
      startDate: startDate,
      interestRate: interestRate,
      termYears: termYears,
      termMonths: termMonths,
      extensions: extensions,
      postalRateService: postalRateService,
    );

    final closedDay = closedAt.toDateOnly();
    final startLocal = startDate.toLocalDate();
    final maturityDay = fullProjection.maturityDate.toDateOnly();
    final scheduledMonths =
        (termYears * _monthsInYear) +
        termMonths +
        extensions
            .where((e) => e.rdMode == RDExtensionMode.withDeposits)
            .fold<int>(0, (s, e) => s + e.totalMonths);
    final elapsedMonths = _completedMonthsBetween(
      startDate.toDateOnly(),
      closedDay,
    );
    final actualDeposited = (depositedInstallments ?? elapsedMonths).clamp(
      0,
      scheduledMonths,
    );
    final principalDeposited = monthlyInstallment * actualDeposited;

    // Matured closure (on/after maturity date, or explicitly marked matured).
    if (reason == ClosureReason.matured || !closedDay.isBefore(maturityDay)) {
      if (actualDeposited >= scheduledMonths) {
        return ClosureValuation.matured(
          principalDeposited: fullProjection.totalInvested,
          interestEarned: fullProjection.totalInterestEarned,
          estimatedPayout: fullProjection.maturityAmount,
          ruleKind: ClosureRuleKind.maturedFull,
        );
      }
      // Discontinued / partially paid RD maturing at term end: compound only
      // the installments actually deposited at the Post Office.
      final effectiveMonths =
          (fullProjection.termYears * _monthsInYear) +
          fullProjection.termMonths;
      final qRate =
          (fullProjection.interestRate / _percentageDivisor) / _quartersInYear;
      var payout = 0.0;
      for (var i = 0; i < actualDeposited; i++) {
        final monthsHeld = max(0, effectiveMonths - i);
        payout += monthlyInstallment * pow(1 + qRate, monthsHeld / 3.0);
      }
      final interest = max(0.0, payout - principalDeposited);
      return ClosureValuation.matured(
        principalDeposited: principalDeposited,
        interestEarned: interest,
        estimatedPayout: payout,
        ruleKind: ClosureRuleKind.maturedDiscontinuedRd,
      );
    }

    // Premature closure during an RD extension (on/after 5Y base maturity):
    // completed years earn the original RD rate (compounded quarterly);
    // fractional months of an incomplete year earn POSA 4% simple interest.
    final baseMaturityDay = startLocal
        .addYears(termYears)
        .addMonths(termMonths)
        .toDateTime();
    final remainingMonths = _remainingMonths(closedDay, maturityDay);
    if (extensions.isNotEmpty && !closedDay.isBefore(baseMaturityDay)) {
      final completedYears = elapsedMonths ~/ _monthsInYear;
      final extraMonths = elapsedMonths % _monthsInYear;
      final completedYearMonths = completedYears * _monthsInYear;
      final qRate =
          (fullProjection.interestRate / _percentageDivisor) / _quartersInYear;
      final posaRate = postalRateService.posaRateAt(closedDay);
      final monthlyPosa = (posaRate / _percentageDivisor) / _monthsInYear;

      var corpusAtCompletedYears = 0.0;
      var extraMonthsDeposits = 0.0;
      for (var i = 0; i < actualDeposited; i++) {
        if (i < completedYearMonths) {
          final monthsAtRdRate = max(0, completedYearMonths - i);
          corpusAtCompletedYears +=
              monthlyInstallment * pow(1 + qRate, monthsAtRdRate / 3.0);
        } else {
          extraMonthsDeposits += monthlyInstallment;
        }
      }
      final extraPosaInterest =
          (corpusAtCompletedYears * monthlyPosa * extraMonths) +
          (extraMonthsDeposits * monthlyPosa * (extraMonths / 2.0));
      final estimatedPayout =
          corpusAtCompletedYears + extraMonthsDeposits + extraPosaInterest;
      final interestEarned = max(0.0, estimatedPayout - principalDeposited);
      final remainingDeposits =
          max(0, scheduledMonths - actualDeposited) * monthlyInstallment;
      final netHoldGain = max(
        0.0,
        fullProjection.maturityAmount - estimatedPayout - remainingDeposits,
      );

      return ClosureValuation.premature(
        principalDeposited: principalDeposited,
        grossInterestEarned: interestEarned,
        estimatedPayout: estimatedPayout,
        fullMaturityPayout: fullProjection.maturityAmount,
        holdToMaturityGain: netHoldGain,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: ClosureRuleKind.rdExtendedPremature,
        appliedRatePercent: posaRate,
      );
    }

    // Premature RD closure within base 5-year term: statutory 3-year lock-in.
    final lockInEnd = startLocal.addYears(3).toDateTime();
    if (closedDay.isBefore(lockInEnd)) {
      return ClosureValuation.lockedIn(
        lockInEndsOn: lockInEnd,
        principalDeposited: principalDeposited,
        fullMaturityPayout: fullProjection.maturityAmount,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: ClosureRuleKind.rdBeforeThreeYears,
      );
    }

    // After 3 years: entire RD earns POSA simple interest (4.0% p.a.).
    final posaRate = postalRateService.posaRateAt(closedDay);
    final monthlyPosa = (posaRate / _percentageDivisor) / _monthsInYear;
    final heldMonths = max(elapsedMonths, actualDeposited);
    var interestEarned = 0.0;
    for (var i = 0; i < actualDeposited; i++) {
      final monthsForInstallment = max(0, heldMonths - i);
      interestEarned += monthlyInstallment * monthlyPosa * monthsForInstallment;
    }
    final estimatedPayout = principalDeposited + interestEarned;
    // Compare against the additional net return of holding to full maturity.
    final remainingDeposits =
        max(0, scheduledMonths - actualDeposited) * monthlyInstallment;
    final netHoldGain = max(
      0.0,
      fullProjection.maturityAmount - estimatedPayout - remainingDeposits,
    );

    return ClosureValuation.premature(
      principalDeposited: principalDeposited,
      grossInterestEarned: interestEarned,
      estimatedPayout: estimatedPayout,
      fullMaturityPayout: fullProjection.maturityAmount,
      holdToMaturityGain: netHoldGain,
      remainingMonths: remainingMonths,
      maturityDate: maturityDay,
      ruleKind: ClosureRuleKind.rdPosaRate,
      appliedRatePercent: posaRate,
    );
  }

  /// Estimates the closure payout for a One-Time Deposit (TD, MIS, NSC, KVP)
  /// on [closedAt]. Returns `null` when [reason] is [ClosureReason.handedOff].
  static ClosureValuation? estimateOneTimeDeposit({
    required OneTimeSchemeType schemeType,
    required double principalAmount,
    required DateTime startDate,
    required int termYears,
    required int termMonths,
    required double interestRate,
    List<DepositExtension> extensions = const [],
    required DateTime closedAt,
    required ClosureReason reason,
    PostalRateService postalRateService = const PostalRateService(),
  }) {
    if (reason == ClosureReason.handedOff) return null;

    final fullProjection = ProjectionCalculator.calculateOneTimeDeposit(
      schemeType: schemeType,
      principalAmount: principalAmount,
      interestRate: interestRate,
      startDate: startDate,
      termYears: termYears,
      termMonths: termMonths,
      extensions: extensions,
      postalRateService: postalRateService,
    );

    final closedDay = closedAt.toDateOnly();
    final maturityDay = fullProjection.maturityDate.toDateOnly();

    // Matured closure.
    if (reason == ClosureReason.matured || !closedDay.isBefore(maturityDay)) {
      return switch (fullProjection) {
        WealthAccumulation w => ClosureValuation.matured(
          principalDeposited: w.totalInvested,
          interestEarned: w.totalInterestEarned,
          estimatedPayout: w.maturityAmount,
          ruleKind: ClosureRuleKind.maturedFull,
        ),
        IncomeGeneration i => ClosureValuation.matured(
          principalDeposited: i.totalInvested,
          interestEarned: 0.0, // Periodic interest already paid out.
          estimatedPayout: i.maturityAmount,
          ruleKind: ClosureRuleKind.maturedFull,
        ),
      };
    }

    final remainingMonths = _remainingMonths(closedDay, maturityDay);
    return switch (schemeType) {
      OneTimeSchemeType.timeDeposit => _estimatePrematureTD(
        principal: principalAmount,
        startDate: startDate,
        termYears: termYears,
        baseInterestRate: interestRate > 0
            ? interestRate
            : postalRateService
                  .resolveOneTimeSchemeTerms(
                    schemeType: OneTimeSchemeType.timeDeposit,
                    startDate: startDate,
                    tdTenureYears: termYears,
                  )
                  .interestRate,
        extensions: extensions,
        closedDay: closedDay,
        maturityDay: maturityDay,
        remainingMonths: remainingMonths,
        fullProjection: fullProjection,
        postalRateService: postalRateService,
      ),
      OneTimeSchemeType.monthlyIncomeScheme => _estimatePrematureMIS(
        principal: principalAmount,
        startDate: startDate,
        closedDay: closedDay,
        maturityDay: maturityDay,
        remainingMonths: remainingMonths,
        fullProjection: fullProjection,
      ),
      OneTimeSchemeType.kisanVikasPatra => _estimatePrematureKVP(
        principal: principalAmount,
        startDate: startDate,
        originalRate: fullProjection.interestRate,
        closedDay: closedDay,
        maturityDay: maturityDay,
        remainingMonths: remainingMonths,
        fullProjection: fullProjection,
      ),
      OneTimeSchemeType.nationalSavingsCertificate => ClosureValuation.lockedIn(
        lockInEndsOn: null,
        principalDeposited: principalAmount,
        fullMaturityPayout: fullProjection.maturityAmount,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: ClosureRuleKind.nscLockedUntilMaturity,
      ),
    };
  }

  static ClosureValuation _estimatePrematureTD({
    required double principal,
    required DateTime startDate,
    required int termYears,
    required double baseInterestRate,
    required List<DepositExtension> extensions,
    required DateTime closedDay,
    required DateTime maturityDay,
    required int remainingMonths,
    required InvestmentProjection fullProjection,
    required PostalRateService postalRateService,
  }) {
    // Resolve the active TD segment (base tenure or current extension tenure)
    // so already-matured base-term payouts are never clawed back on extended TDs.
    var segmentStart = startDate.toDateOnly();
    var segmentTermYears = termYears;
    var segmentRate = baseInterestRate;
    final sortedExtensions = [...extensions]
      ..sort((a, b) => a.extensionNo.compareTo(b.extensionNo));
    var nextExtensionIndex = 0;
    for (final ext in sortedExtensions) {
      final segmentEnd = segmentStart
          .toLocalDate()
          .addYears(segmentTermYears)
          .toDateTime();
      if (!closedDay.isBefore(segmentEnd)) {
        segmentStart = segmentEnd;
        segmentTermYears = ext.addedYears > 0 ? ext.addedYears : termYears;
        segmentRate = ext.interestRate;
        nextExtensionIndex += 1;
      } else {
        break;
      }
    }

    final segmentStartLocal = segmentStart.toLocalDate();
    final isPostNov2023FiveYear =
        segmentTermYears == 5 &&
        !segmentStart.isBefore(tdFiveYearAmendmentDate);

    final completedMonths = _completedMonthsBetween(segmentStart, closedDay);
    final completedYears = completedMonths ~/ _monthsInYear;
    final extraMonths = completedMonths % _monthsInYear;
    final posaRate = postalRateService.posaRateAt(closedDay);

    // Annual interest already paid to customer at segment TD rate for completed years.
    final origQuarterly = (segmentRate / _percentageDivisor) / _quartersInYear;
    final originalAnnualPayout =
        principal * (pow(1 + origQuarterly, _quartersInYear) - 1);
    final priorPayoutsRecovered = originalAnnualPayout * completedYears;

    // TD interest is paid annually at each completed year, so holding to maturity
    // yields all remaining full annual payouts of the active segment plus any
    // subsequent extension segments up to fullProjection.maturityDate.
    final remainingAnnualPayouts = max(0, segmentTermYears - completedYears);
    var subsequentExtensionInterest = 0.0;
    for (var i = nextExtensionIndex; i < sortedExtensions.length; i++) {
      final ext = sortedExtensions[i];
      final extYears = ext.addedYears > 0 ? ext.addedYears : termYears;
      final extQuarterly =
          (ext.interestRate / _percentageDivisor) / _quartersInYear;
      final extAnnualPayout =
          principal * (pow(1 + extQuarterly, _quartersInYear) - 1);
      subsequentExtensionInterest += extAnnualPayout * extYears;
    }
    final remainingFullInterest =
        (originalAnnualPayout * remainingAnnualPayouts) +
        subsequentExtensionInterest;
    final fullMaturityWithRemainingInterest = principal + remainingFullInterest;

    final lockInEnd = isPostNov2023FiveYear
        ? segmentStartLocal.addYears(4).toDateTime()
        : segmentStartLocal.addMonths(6).toDateTime();
    if (closedDay.isBefore(lockInEnd)) {
      return ClosureValuation.lockedIn(
        lockInEndsOn: lockInEnd,
        principalDeposited: principal,
        fullMaturityPayout: fullMaturityWithRemainingInterest,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: isPostNov2023FiveYear
            ? ClosureRuleKind.tdFiveYearBeforeFourYears
            : ClosureRuleKind.tdBeforeSixMonths,
      );
    }

    // Between 6m and 1y, OR post-Nov 2023 5Y TD (closed after 4Y): POSA rate applies.
    if (completedYears < 1 || isPostNov2023FiveYear) {
      final grossInterest =
          principal * (posaRate / _percentageDivisor) * (completedMonths / 12);
      final netPayout = max(
        0.0,
        principal + grossInterest - priorPayoutsRecovered,
      );
      final holdGain = max(0.0, fullMaturityWithRemainingInterest - netPayout);
      return ClosureValuation.premature(
        principalDeposited: principal,
        grossInterestEarned: grossInterest,
        priorPayoutsRecovered: priorPayoutsRecovered,
        estimatedPayout: netPayout,
        fullMaturityPayout: fullMaturityWithRemainingInterest,
        holdToMaturityGain: holdGain,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: completedYears < 1
            ? ClosureRuleKind.tdPosaRateBeforeOneYear
            : ClosureRuleKind.tdPosaRate,
        appliedRatePercent: posaRate,
      );
    }

    // Standard TD (> 1 year): (TD rate for completed years - 2%) + POSA for extra months.
    final completedTenure = completedYears.clamp(1, 3);
    final completedTenureRate = postalRateService
        .resolveOneTimeSchemeTerms(
          schemeType: OneTimeSchemeType.timeDeposit,
          startDate: segmentStart,
          tdTenureYears: completedTenure,
        )
        .interestRate;
    final reducedRate = max(0.0, completedTenureRate - 2.0);
    final reducedQuarterly =
        (reducedRate / _percentageDivisor) / _quartersInYear;
    final reducedAnnual =
        principal * (pow(1 + reducedQuarterly, _quartersInYear) - 1);
    final yearsInterest = reducedAnnual * completedYears;
    final monthsInterest =
        principal * (posaRate / _percentageDivisor) * (extraMonths / 12);
    final grossInterest = yearsInterest + monthsInterest;

    final netPayout = max(
      0.0,
      principal + grossInterest - priorPayoutsRecovered,
    );
    final holdGain = max(0.0, fullMaturityWithRemainingInterest - netPayout);

    return ClosureValuation.premature(
      principalDeposited: principal,
      grossInterestEarned: grossInterest,
      priorPayoutsRecovered: priorPayoutsRecovered,
      estimatedPayout: netPayout,
      fullMaturityPayout: fullMaturityWithRemainingInterest,
      holdToMaturityGain: holdGain,
      remainingMonths: remainingMonths,
      maturityDate: maturityDay,
      ruleKind: ClosureRuleKind.tdPenaltyTwoPercent,
      appliedRatePercent: reducedRate,
      penaltyPercent: 2.0,
    );
  }

  static ClosureValuation _estimatePrematureMIS({
    required double principal,
    required DateTime startDate,
    required DateTime closedDay,
    required DateTime maturityDay,
    required int remainingMonths,
    required InvestmentProjection fullProjection,
  }) {
    final startLocal = startDate.toLocalDate();
    final lockInEnd = startLocal.addYears(1).toDateTime();
    final remainingMonthlyPayouts = switch (fullProjection) {
      IncomeGeneration i => i.periodicPayoutAmount * remainingMonths,
      WealthAccumulation() => 0.0,
    };
    if (closedDay.isBefore(lockInEnd)) {
      return ClosureValuation.lockedIn(
        lockInEndsOn: lockInEnd,
        principalDeposited: principal,
        fullMaturityPayout: principal + remainingMonthlyPayouts,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: ClosureRuleKind.misBeforeOneYear,
      );
    }

    final threeYearMark = startLocal.addYears(3).toDateTime();
    final isTwoPercent = closedDay.isBefore(threeYearMark);
    final deductionPercent = isTwoPercent ? 2.0 : 1.0;
    final deduction = principal * (deductionPercent / _percentageDivisor);
    final estimatedPayout = principal - deduction;
    final holdGain = deduction + remainingMonthlyPayouts;

    return ClosureValuation.premature(
      principalDeposited: principal,
      grossInterestEarned: 0.0,
      principalDeduction: deduction,
      estimatedPayout: estimatedPayout,
      fullMaturityPayout: principal + remainingMonthlyPayouts,
      holdToMaturityGain: holdGain,
      remainingMonths: remainingMonths,
      maturityDate: maturityDay,
      ruleKind: isTwoPercent
          ? ClosureRuleKind.misTwoPercentDeduction
          : ClosureRuleKind.misOnePercentDeduction,
      penaltyPercent: deductionPercent,
    );
  }

  static ClosureValuation _estimatePrematureKVP({
    required double principal,
    required DateTime startDate,
    required double originalRate,
    required DateTime closedDay,
    required DateTime maturityDay,
    required int remainingMonths,
    required InvestmentProjection fullProjection,
  }) {
    final startDay = startDate.toDateOnly();
    final startLocal = startDate.toLocalDate();
    final lockInEnd = startLocal.addMonths(30).toDateTime();
    if (closedDay.isBefore(lockInEnd)) {
      return ClosureValuation.lockedIn(
        lockInEndsOn: lockInEnd,
        principalDeposited: principal,
        fullMaturityPayout: fullProjection.maturityAmount,
        remainingMonths: remainingMonths,
        maturityDate: maturityDay,
        ruleKind: ClosureRuleKind.kvpBeforeThirtyMonths,
      );
    }

    // Approximate India Post KVP premature surrender table using completed
    // half-year blocks at ~1% below notified KVP rate (compounded annually).
    final completedMonths = _completedMonthsBetween(startDay, closedDay);
    final completedHalfYears = completedMonths ~/ 6;
    final surrenderRate = max(4.0, originalRate - 1.0);
    final estimatedPayout =
        principal *
        pow(1 + (surrenderRate / _percentageDivisor), completedHalfYears / 2.0);
    final grossInterest = max(0.0, estimatedPayout - principal);
    final holdGain = max(0.0, fullProjection.maturityAmount - estimatedPayout);

    return ClosureValuation.premature(
      principalDeposited: principal,
      grossInterestEarned: grossInterest,
      estimatedPayout: estimatedPayout,
      fullMaturityPayout: fullProjection.maturityAmount,
      holdToMaturityGain: holdGain,
      remainingMonths: remainingMonths,
      maturityDate: maturityDay,
      ruleKind: ClosureRuleKind.kvpSurrenderEstimate,
      appliedRatePercent: surrenderRate,
    );
  }

  static int _completedMonthsBetween(DateTime start, DateTime end) {
    if (!end.isAfter(start)) return 0;
    var months =
        (end.year - start.year) * _monthsInYear + (end.month - start.month);
    if (end.day < start.day) {
      months -= 1;
    }
    return max(0, months);
  }

  static int _remainingMonths(DateTime from, DateTime to) {
    if (!to.isAfter(from)) return 0;
    final months = _completedMonthsBetween(from, to);
    return max(1, months);
  }
}
