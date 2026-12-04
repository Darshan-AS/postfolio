import 'dart:math';

import 'package:postfolio/core/enums/payout_frequency.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';

/// Pure utility class to calculate investment projections based on Post Office formulas.
class ProjectionCalculator {
  const ProjectionCalculator._();

  static const int _monthsInYear = 12;
  static const int _monthsInQuarter = 3;
  static const int _quartersInYear = 4;
  static const double _percentageDivisor = 100.0;
  static const PostalRateService _postalRateService = PostalRateService();

  /// Calculate projection for Recurring Deposit (RD)
  /// Compounding Frequency: Quarterly.
  static InvestmentProjection calculateRD({
    required double monthlyInstallment,
    required DateTime startDate,
    double? interestRate,
    int? termYears,
    int? termMonths,
    int defaultedMonths = 0,
    List<DepositExtension> extensions = const [],
    PostalRateService postalRateService = _postalRateService,
  }) {
    final postalTerms = postalRateService.resolveRecurringSchemeTerms(
      schemeType: RecurringSchemeType.recurringDeposit,
      startDate: startDate,
    );
    final resolvedRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;
    final resolvedYears = (termYears != null && termYears > 0)
        ? termYears
        : postalTerms.termYears;
    final resolvedMonths = termMonths ?? postalTerms.termMonths;

    final sortedExtensions = [...extensions]
      ..sort((a, b) => a.extensionNo.compareTo(b.extensionNo));

    final baseMonths = (resolvedYears * _monthsInYear) + resolvedMonths;
    final withDepositMonths =
        baseMonths +
        sortedExtensions
            .where((e) => e.rdMode == RDExtensionMode.withDeposits)
            .fold<int>(0, (sum, e) => sum + e.totalMonths);
    final withoutDepositMonths = sortedExtensions
        .where((e) => e.rdMode == RDExtensionMode.withoutDeposits)
        .fold<int>(0, (sum, e) => sum + e.totalMonths);
    final effectiveMonths = withDepositMonths + withoutDepositMonths;

    final decimalInterestRate = resolvedRate / _percentageDivisor;
    final quarterlyInterestRate = decimalInterestRate / _quartersInYear;

    // RD Compounding Formula: M = sum(P * (1 + r/n)^(n*t_i))
    // t_i is the time in quarters the i-th deposit stays in the account
    final accumulatedWithDeposits =
        List.generate(withDepositMonths, (index) {
          // withDepositMonths - index gives us months remaining for this deposit
          final monthsRemaining = withDepositMonths - index;
          final quartersRemaining = monthsRemaining / _monthsInQuarter;
          return monthlyInstallment *
              pow(1 + quarterlyInterestRate, quartersRemaining);
        }).fold<double>(
          0.0,
          (accumulatedTotal, installmentMaturity) =>
              accumulatedTotal + installmentMaturity,
        );

    // India Post RD continuation without deposits compounds the accumulated
    // corpus quarterly at the original opening rate for the retention period.
    final maturityAmount = withoutDepositMonths > 0
        ? accumulatedWithDeposits *
              pow(
                1 + quarterlyInterestRate,
                withoutDepositMonths / _monthsInQuarter,
              )
        : accumulatedWithDeposits;

    final totalInvested = monthlyInstallment * withDepositMonths;
    final totalInterestEarned = maturityAmount - totalInvested;

    // RD maturity date is extended by defaults and clamped to calendar month-end.
    final maturityDate = startDate
        .toLocalDate()
        .addMonths(effectiveMonths + defaultedMonths)
        .toDateTime();

    return InvestmentProjection.wealthAccumulation(
      totalInvested: totalInvested,
      maturityAmount: maturityAmount,
      totalInterestEarned: totalInterestEarned,
      maturityDate: maturityDate,
      interestRate: resolvedRate,
      termYears: effectiveMonths ~/ _monthsInYear,
      termMonths: effectiveMonths % _monthsInYear,
    );
  }

  /// Calculate projection for Time Deposit (TD)
  /// Compounding Frequency: Quarterly, paid annually.
  static InvestmentProjection calculateTD({
    required double principal,
    required DateTime startDate,
    required int termYears,
    double? interestRate,
    List<DepositExtension> extensions = const [],
    PostalRateService postalRateService = _postalRateService,
  }) {
    final postalTerms = postalRateService.resolveOneTimeSchemeTerms(
      schemeType: OneTimeSchemeType.timeDeposit,
      startDate: startDate,
      tdTenureYears: termYears,
    );
    final resolvedRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;

    final baseQuarterlyRate =
        (resolvedRate / _percentageDivisor) / _quartersInYear;

    // Annual Payout: P * [ (1 + r/n)^n - 1 ]
    final baseAnnual =
        principal * (pow(1 + baseQuarterlyRate, _quartersInYear) - 1);
    final baseInterest = baseAnnual * termYears;

    final sortedExtensions = [...extensions]
      ..sort((a, b) => a.extensionNo.compareTo(b.extensionNo));

    var extensionInterest = 0.0;
    var activeAnnualPayout = baseAnnual;
    var activeRate = resolvedRate;
    var addedMonths = 0;

    for (final ext in sortedExtensions) {
      final extQuarterlyRate =
          (ext.interestRate / _percentageDivisor) / _quartersInYear;
      final extAnnual =
          principal * (pow(1 + extQuarterlyRate, _quartersInYear) - 1);
      extensionInterest += extAnnual * (ext.totalMonths / _monthsInYear);
      activeAnnualPayout = extAnnual;
      activeRate = ext.interestRate;
      addedMonths += ext.totalMonths;
    }

    final totalInterestEarned = baseInterest + extensionInterest;
    final effectiveMonths = (termYears * _monthsInYear) + addedMonths;
    final maturityDate = startDate
        .toLocalDate()
        .addMonths(effectiveMonths)
        .toDateTime();

    return InvestmentProjection.incomeGeneration(
      totalInvested: principal,
      maturityAmount: principal, // Principal is returned at maturity
      totalInterestEarned: totalInterestEarned,
      maturityDate: maturityDate,
      periodicPayoutAmount: activeAnnualPayout,
      payoutFrequency: PayoutFrequency.annually,
      interestRate: activeRate,
      termYears: effectiveMonths ~/ _monthsInYear,
      termMonths: effectiveMonths % _monthsInYear,
    );
  }

  /// Calculate projection for Monthly Income Scheme (MIS)
  /// Interest Type: Simple interest, paid monthly.
  static InvestmentProjection calculateMIS({
    required double principal,
    required DateTime startDate,
    double? interestRate,
    int? termYears,
    PostalRateService postalRateService = _postalRateService,
  }) {
    final postalTerms = postalRateService.resolveOneTimeSchemeTerms(
      schemeType: OneTimeSchemeType.monthlyIncomeScheme,
      startDate: startDate,
    );
    final resolvedRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;
    final resolvedYears = (termYears != null && termYears > 0)
        ? termYears
        : postalTerms.termYears;

    final decimalInterestRate = resolvedRate / _percentageDivisor;

    // Monthly Payout: P * (r / 12)
    final monthlyPayout = principal * (decimalInterestRate / _monthsInYear);
    final totalMonths = resolvedYears * _monthsInYear;
    final totalInterestEarned = monthlyPayout * totalMonths;

    final maturityDate = startDate
        .toLocalDate()
        .addYears(resolvedYears)
        .toDateTime();

    return InvestmentProjection.incomeGeneration(
      totalInvested: principal,
      maturityAmount: principal, // Principal is returned at maturity
      totalInterestEarned: totalInterestEarned,
      maturityDate: maturityDate,
      periodicPayoutAmount: monthlyPayout,
      payoutFrequency: PayoutFrequency.monthly,
      interestRate: resolvedRate,
      termYears: resolvedYears,
    );
  }

  /// Calculate projection for National Savings Certificate (NSC)
  /// Compounding Frequency: Annually.
  static InvestmentProjection calculateNSC({
    required double principal,
    required DateTime startDate,
    double? interestRate,
    int? termYears,
    PostalRateService postalRateService = _postalRateService,
  }) {
    final postalTerms = postalRateService.resolveOneTimeSchemeTerms(
      schemeType: OneTimeSchemeType.nationalSavingsCertificate,
      startDate: startDate,
    );
    final resolvedRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;
    final resolvedYears = (termYears != null && termYears > 0)
        ? termYears
        : postalTerms.termYears;

    final decimalInterestRate = resolvedRate / _percentageDivisor;

    // Maturity Amount: P * (1 + r)^t
    final maturityAmount =
        principal * pow(1 + decimalInterestRate, resolvedYears);
    final totalInterestEarned = maturityAmount - principal;

    final maturityDate = startDate
        .toLocalDate()
        .addYears(resolvedYears)
        .toDateTime();

    return InvestmentProjection.wealthAccumulation(
      totalInvested: principal,
      maturityAmount: maturityAmount,
      totalInterestEarned: totalInterestEarned,
      maturityDate: maturityDate,
      interestRate: resolvedRate,
      termYears: resolvedYears,
    );
  }

  /// Calculate projection for Kisan Vikas Patra (KVP)
  /// Maturity: Dynamic based on Post Office circular schedule or interest rate (Strictly doubles).
  static InvestmentProjection calculateKVP({
    required double principal,
    required DateTime startDate,
    double? interestRate,
    int? termYears,
    int? termMonths,
    PostalRateService postalRateService = _postalRateService,
  }) {
    final postalTerms = postalRateService.resolveOneTimeSchemeTerms(
      schemeType: OneTimeSchemeType.kisanVikasPatra,
      startDate: startDate,
    );
    final resolvedRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;

    // Principal strictly doubles
    final maturityAmount = principal * 2;
    final totalInterestEarned = principal;

    final providedMonths =
        ((termYears ?? 0) * _monthsInYear) + (termMonths ?? 0);
    final timeInMonths = providedMonths > 0
        ? providedMonths
        : postalRateService.calculateKvpTermMonths(
            resolvedRate,
            startDate: startDate,
          );

    final maturityDate = startDate
        .toLocalDate()
        .addMonths(timeInMonths)
        .toDateTime();

    final years = timeInMonths ~/ _monthsInYear;
    final months = timeInMonths % _monthsInYear;
    final durationNote = timeInMonths > 0
        ? '$years Years & $months Months'
        : null;

    return InvestmentProjection.wealthAccumulation(
      totalInvested: principal,
      maturityAmount: maturityAmount,
      totalInterestEarned: totalInterestEarned,
      maturityDate: maturityDate,
      interestRate: resolvedRate,
      termYears: years,
      termMonths: months,
      note: durationNote,
    );
  }

  /// Calculates the official Post Office KVP doubling tenure in months.
  static int calculateKvpTermMonths(
    double interestRate, {
    DateTime? startDate,
    PostalRateService postalRateService = _postalRateService,
  }) {
    return postalRateService.calculateKvpTermMonths(
      interestRate,
      startDate: startDate,
    );
  }

  /// Helper to route One Time Deposits to the correct calculation
  static InvestmentProjection calculateOneTimeDeposit({
    required OneTimeSchemeType schemeType,
    required double principalAmount,
    required DateTime startDate,
    double? interestRate,
    int? termYears,
    int? termMonths,
    List<DepositExtension> extensions = const [],
    PostalRateService postalRateService = _postalRateService,
  }) => switch (schemeType) {
    OneTimeSchemeType.timeDeposit => calculateTD(
      principal: principalAmount,
      interestRate: interestRate,
      startDate: startDate,
      termYears: termYears ?? OneTimeSchemeType.timeDeposit.defaultTenureYears,
      extensions: extensions,
      postalRateService: postalRateService,
    ),
    OneTimeSchemeType.monthlyIncomeScheme => calculateMIS(
      principal: principalAmount,
      interestRate: interestRate,
      startDate: startDate,
      termYears: termYears,
      postalRateService: postalRateService,
    ),
    OneTimeSchemeType.nationalSavingsCertificate => calculateNSC(
      principal: principalAmount,
      interestRate: interestRate,
      startDate: startDate,
      termYears: termYears,
      postalRateService: postalRateService,
    ),
    OneTimeSchemeType.kisanVikasPatra => calculateKVP(
      principal: principalAmount,
      interestRate: interestRate,
      startDate: startDate,
      termYears: termYears,
      termMonths: termMonths,
      postalRateService: postalRateService,
    ),
  };
}
