import 'package:freezed_annotation/freezed_annotation.dart';

part 'closure_valuation.freezed.dart';

/// Identifies which India Post statutory rule produced a [ClosureValuation].
enum ClosureRuleKind {
  maturedFull,
  maturedDiscontinuedRd,
  rdPosaRate,
  rdExtendedPremature,
  rdBeforeThreeYears,
  tdBeforeSixMonths,
  tdFiveYearBeforeFourYears,
  tdPosaRateBeforeOneYear,
  tdPosaRate,
  tdPenaltyTwoPercent,
  misBeforeOneYear,
  misTwoPercentDeduction,
  misOnePercentDeduction,
  kvpBeforeThirtyMonths,
  kvpSurrenderEstimate,
  nscLockedUntilMaturity,
}

/// Pure, immutable estimate of what a customer receives when closing a deposit
/// on a given date, alongside the opportunity cost of not holding to maturity.
@freezed
sealed class ClosureValuation with _$ClosureValuation {
  const ClosureValuation._();

  /// Account closed on or after maturity (full or discontinued-RD matured payout).
  const factory ClosureValuation.matured({
    required double principalDeposited,
    required double interestEarned,
    required double estimatedPayout,
    required ClosureRuleKind ruleKind,
  }) = MaturedClosureValuation;

  /// Account closed prematurely after its statutory lock-in period.
  const factory ClosureValuation.premature({
    required double principalDeposited,
    required double grossInterestEarned,
    @Default(0.0) double priorPayoutsRecovered,
    @Default(0.0) double principalDeduction,
    required double estimatedPayout,
    required double fullMaturityPayout,
    required double holdToMaturityGain,
    required int remainingMonths,
    required DateTime maturityDate,
    required ClosureRuleKind ruleKind,
    double? appliedRatePercent,
    double? penaltyPercent,
  }) = PrematureClosureValuation;

  /// Voluntary premature closure is inside the scheme's statutory lock-in window.
  const factory ClosureValuation.lockedIn({
    DateTime? lockInEndsOn,
    required double principalDeposited,
    required double fullMaturityPayout,
    required int remainingMonths,
    required DateTime maturityDate,
    required ClosureRuleKind ruleKind,
  }) = LockedInClosureValuation;
}
