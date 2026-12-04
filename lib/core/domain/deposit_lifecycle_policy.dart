import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projection.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Statutory lock-in / premature closure advisories for India Post small-savings schemes.
///
/// Informational only — never blocks recording a closure that already happened at the counter.
enum PrematureClosureAdvisory {
  rdBeforeThreeYears,
  tdBeforeSixMonths,
  misBeforeOneYear,
  kvpBeforeThirtyMonths,
  nscNotPermittedVoluntarily;

  String get message => switch (this) {
    PrematureClosureAdvisory.rdBeforeThreeYears =>
      t.lifecycle.advisories.rdBeforeThreeYears,
    PrematureClosureAdvisory.tdBeforeSixMonths =>
      t.lifecycle.advisories.tdBeforeSixMonths,
    PrematureClosureAdvisory.misBeforeOneYear =>
      t.lifecycle.advisories.misBeforeOneYear,
    PrematureClosureAdvisory.kvpBeforeThirtyMonths =>
      t.lifecycle.advisories.kvpBeforeThirtyMonths,
    PrematureClosureAdvisory.nscNotPermittedVoluntarily =>
      t.lifecycle.advisories.nscNotPermittedVoluntarily,
  };
}

/// Pure domain policy for deposit lifecycle transitions, suggested closure reasons,
/// and statutory premature-closure advisories.
abstract final class DepositLifecyclePolicy {
  /// Suggests [ClosureReason.matured] when [asOf] is on or after the deposit's maturity
  /// date, or when a [RecurringDeposit] has all scheduled installments paid; otherwise
  /// suggests [ClosureReason.premature].
  static ClosureReason suggestedClosureReason(
    BaseDeposit deposit, {
    required DateTime asOf,
    int? paidInstallments,
  }) {
    final asOfDay = asOf.toDateOnly();
    final maturityDay = deposit.maturityDate.toDateOnly();
    if (!asOfDay.isBefore(maturityDay)) {
      return ClosureReason.matured;
    }
    if (deposit is RecurringDeposit &&
        paidInstallments != null &&
        deposit.totalMonths > 0 &&
        paidInstallments >= deposit.totalMonths) {
      return ClosureReason.matured;
    }
    return ClosureReason.premature;
  }

  /// Returns a statutory lock-in advisory when closing [deposit] on [asOf] before
  /// voluntary premature closure is normally permitted, or `null` otherwise.
  static PrematureClosureAdvisory? prematureAdvisory(
    BaseDeposit deposit, {
    required DateTime asOf,
  }) {
    final asOfDay = asOf.toDateOnly();
    final maturityDay = deposit.maturityDate.toDateOnly();
    if (!asOfDay.isBefore(maturityDay)) return null;

    final start = deposit.startDate.toLocalDate();

    if (deposit is RecurringDeposit) {
      final lockInEnd = start.addYears(3).toDateTime();
      return asOfDay.isBefore(lockInEnd)
          ? PrematureClosureAdvisory.rdBeforeThreeYears
          : null;
    }

    if (deposit is OneTimeDeposit) {
      return switch (deposit.schemeType) {
        OneTimeSchemeType.timeDeposit =>
          asOfDay.isBefore(start.addMonths(6).toDateTime())
              ? PrematureClosureAdvisory.tdBeforeSixMonths
              : null,
        OneTimeSchemeType.monthlyIncomeScheme =>
          asOfDay.isBefore(start.addYears(1).toDateTime())
              ? PrematureClosureAdvisory.misBeforeOneYear
              : null,
        OneTimeSchemeType.kisanVikasPatra =>
          asOfDay.isBefore(start.addMonths(30).toDateTime())
              ? PrematureClosureAdvisory.kvpBeforeThirtyMonths
              : null,
        OneTimeSchemeType.nationalSavingsCertificate =>
          PrematureClosureAdvisory.nscNotPermittedVoluntarily,
      };
    }

    return null;
  }
}

/// Result of checking an RD's projected ledger balances before closing or discontinuing.
typedef RDClosureCheckResult = ({
  double receivableAmount,
  double inHandAmount,
  bool hasWarnings,
});

/// Evaluates whether an RD still has unsettled agent float (receivable or cash in hand)
/// prior to closing or discontinuing.
abstract final class RDClosureCheck {
  static RDClosureCheckResult evaluate(RDLedgerProjection projection) {
    final receivableAmount = Money.round(projection.summary.receivable);
    final inHandAmount = Money.round(projection.summary.cashInHand);
    final hasWarnings =
        Money.toPaise(receivableAmount) > 0 || Money.toPaise(inHandAmount) > 0;
    return (
      receivableAmount: receivableAmount,
      inHandAmount: inHandAmount,
      hasWarnings: hasWarnings,
    );
  }
}
