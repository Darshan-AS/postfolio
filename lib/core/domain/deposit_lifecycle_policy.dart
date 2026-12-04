import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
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

/// Pre-filled statutory defaults for recording the next extension on an RD or TD.
typedef DepositExtensionDefaults = ({
  int extensionNo,
  DateTime extendedFromDate,
  int addedYears,
  int addedMonths,
  double interestRate,
  RDExtensionMode? defaultRdMode,
});

/// Pure domain policy facade for deposit lifecycle transitions, suggested closure
/// reasons, statutory premature-closure advisories, and scheme extension defaults.
///
/// Delegates polymorphically to [BaseDeposit] so `lib/core/domain/` remains
/// completely decoupled from concrete feature deposit models.
abstract final class DepositLifecyclePolicy {
  /// Suggests [ClosureReason.matured] when [asOf] is on or after the deposit's maturity
  /// date, or when all scheduled installments are paid; otherwise [ClosureReason.premature].
  static ClosureReason suggestedClosureReason(
    BaseDeposit deposit, {
    required DateTime asOf,
    int? paidInstallments,
  }) => deposit.suggestedClosureReason(
    asOf: asOf,
    paidInstallments: paidInstallments,
  );

  /// Returns a statutory lock-in advisory when closing [deposit] on [asOf] before
  /// voluntary premature closure is normally permitted, or `null` otherwise.
  static PrematureClosureAdvisory? prematureAdvisory(
    BaseDeposit deposit, {
    required DateTime asOf,
  }) => deposit.prematureAdvisoryAt(asOf);

  /// Whether [deposit] is eligible for a scheme extension (active RD or active TD).
  static bool canExtend(BaseDeposit deposit) => deposit.canExtend;

  /// Pre-fills the next extension's statutory defaults for an extendable deposit.
  static DepositExtensionDefaults buildNextExtensionDefaults(
    BaseDeposit deposit, {
    PostalRateService postalRateService = const PostalRateService(),
  }) =>
      deposit.buildNextExtensionDefaults(postalRateService: postalRateService);
}
