import 'dart:math' as math;

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/i18n/strings.g.dart';

part 'one_time_deposit_model.freezed.dart';
part 'one_time_deposit_model.g.dart';

@freezed
sealed class OneTimeDeposit with _$OneTimeDeposit implements BaseDeposit {
  const OneTimeDeposit._();

  const factory OneTimeDeposit({
    required String id,
    String? accountNo,
    required double principalAmount,
    required int termYears,
    required int termMonths,
    required double interestRate,
    required String customerId,
    @JsonKey(includeFromJson: true, includeToJson: false) String? customerName,
    required OneTimeSchemeType schemeType,
    @DateOnlyConverter() required DateTime startDate,
    @Default([]) List<Nominee> nominees,
    @Default([]) List<DepositExtension> extensions,
    @Default(OneTimeDepositStatus.active) OneTimeDepositStatus status,
    @NullableDateOnlyConverter() DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    @TimestampConverter() @JsonKey(includeIfNull: false) DateTime? createdAt,
    @TimestampConverter() @JsonKey(includeIfNull: false) DateTime? updatedAt,
    @JsonKey(includeIfNull: false) String? migrationSource,
  }) = _OneTimeDeposit;

  @override
  InvestmentProjection get projection =>
      ProjectionCalculator.calculateOneTimeDeposit(
        schemeType: schemeType,
        principalAmount: principalAmount,
        interestRate: interestRate,
        startDate: startDate,
        termYears: termYears,
        termMonths: termMonths,
        extensions: extensions,
      );

  @override
  bool get isExtended => extensions.isNotEmpty;

  @override
  double get maturityAmount => projection.maturityAmount;

  @override
  DateTime get maturityDate => projection.maturityDate;

  @override
  bool get isActive => status == OneTimeDepositStatus.active;

  @override
  bool get isClosed => status == OneTimeDepositStatus.closed;

  @override
  bool get isDiscontinued => false;

  @override
  String get statusDisplayName => status.displayName;

  @override
  ClosureReason suggestedClosureReason({
    required DateTime asOf,
    int? paidInstallments,
  }) {
    final asOfDay = asOf.toDateOnly();
    final maturityDay = maturityDate.toDateOnly();
    return !asOfDay.isBefore(maturityDay)
        ? ClosureReason.matured
        : ClosureReason.premature;
  }

  @override
  PrematureClosureAdvisory? prematureAdvisoryAt(DateTime asOf) {
    final asOfDay = asOf.toDateOnly();
    final maturityDay = maturityDate.toDateOnly();
    if (!asOfDay.isBefore(maturityDay)) return null;
    final start = startDate.toLocalDate();
    return switch (schemeType) {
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

  @override
  bool get canExtend =>
      isActive &&
      schemeType == OneTimeSchemeType.timeDeposit &&
      extensions.length < 2;

  @override
  DepositExtensionDefaults buildNextExtensionDefaults({
    PostalRateService postalRateService = const PostalRateService(),
  }) {
    if (schemeType != OneTimeSchemeType.timeDeposit) {
      throw ArgumentError('Deposit does not support scheme extensions: $this');
    }
    final maxExtensionNo = extensions.isEmpty
        ? 0
        : extensions.map((e) => e.extensionNo).reduce(math.max);
    final extendedFromDate = maturityDate.toDateOnly();
    final resolvedTerms = postalRateService.resolveOneTimeSchemeTerms(
      schemeType: OneTimeSchemeType.timeDeposit,
      startDate: extendedFromDate,
      tdTenureYears: termYears,
    );
    return (
      extensionNo: maxExtensionNo + 1,
      extendedFromDate: extendedFromDate,
      addedYears: termYears,
      addedMonths: 0,
      interestRate: resolvedTerms.interestRate,
      defaultRdMode: null,
    );
  }

  @override
  InvestmentProjection projectWithExtension(DepositExtension draft) =>
      ProjectionCalculator.calculateOneTimeDeposit(
        schemeType: schemeType,
        principalAmount: principalAmount,
        interestRate: interestRate,
        startDate: startDate,
        termYears: termYears,
        termMonths: termMonths,
        extensions: [...extensions, draft],
      );

  /// Optional term sub-label for list avatars (e.g., `5Y` for TD, `null` otherwise).
  String? get schemeTermLabel => schemeType == OneTimeSchemeType.timeDeposit
      ? t.common.duration.yearShort(n: termYears)
      : null;

  /// Default sorting logic for One Time Deposits (ascending by maturity date).
  static int defaultCompare(OneTimeDeposit a, OneTimeDeposit b) {
    return a.maturityDate.compareTo(b.maturityDate);
  }

  factory OneTimeDeposit.fromJson(Map<String, dynamic> json) =>
      _$OneTimeDepositFromJson(json);

  static OneTimeDeposit get dummy => OneTimeDeposit(
    id: 'dummy',
    accountNo: t.common.loading,
    principalAmount: 10000.0,
    termYears: 5,
    termMonths: 0,
    interestRate: 7.5,
    customerId: t.common.loading,
    customerName: t.common.loading,
    schemeType: OneTimeSchemeType.timeDeposit,
    startDate: DateTime(2026, 1, 1),
  );

  // --- Domain Validation Rules ---

  static String? validateAccountNo(String? accountNo) =>
      BaseDeposit.validateAccountNo(accountNo);

  static String? validateAmount(double? amount, String fieldName) =>
      BaseDeposit.validateAmount(amount, fieldName);

  static String? validateTerm(int years, int months) =>
      BaseDeposit.validateTerm(years, months);

  static String? validateInterestRate(double? rate, String fieldName) =>
      BaseDeposit.validateInterestRate(rate, fieldName);

  static Result<OneTimeDeposit, String> create({
    required String id,
    String? accountNo,
    required double principalAmount,
    required String customerId,
    required OneTimeSchemeType schemeType,
    required DateTime startDate,
    int? termYears,
    int? termMonths,
    double? interestRate,
    List<Nominee> nominees = const [],
    List<DepositExtension> extensions = const [],
    OneTimeDepositStatus status = OneTimeDepositStatus.active,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    PostalRateService postalRateService = const PostalRateService(),
  }) {
    final postalTerms = postalRateService.resolveOneTimeSchemeTerms(
      schemeType: schemeType,
      startDate: startDate,
      tdTenureYears: termYears,
    );

    final resolvedInterestRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;

    final int resolvedTermYears;
    final int resolvedTermMonths;

    if (schemeType == OneTimeSchemeType.kisanVikasPatra) {
      final providedMonths = ((termYears ?? 0) * 12) + (termMonths ?? 0);
      final totalMonths = providedMonths > 0
          ? providedMonths
          : postalRateService.calculateKvpTermMonths(
              resolvedInterestRate,
              startDate: startDate,
            );
      resolvedTermYears = totalMonths ~/ 12;
      resolvedTermMonths = totalMonths % 12;
    } else {
      resolvedTermYears = termYears ?? postalTerms.termYears;
      resolvedTermMonths = termMonths ?? postalTerms.termMonths;
    }

    final validationError =
        BaseDeposit.validateAccountNo(accountNo) ??
        BaseDeposit.validateAmount(
          principalAmount,
          t.oneTimeDeposits.fields.principalAmount,
        ) ??
        BaseDeposit.validateTerm(resolvedTermYears, resolvedTermMonths) ??
        BaseDeposit.validateInterestRate(
          resolvedInterestRate,
          t.oneTimeDeposits.fields.interestRate,
        ) ??
        Nominee.validateNominees(nominees);

    if (validationError != null) return Failure(validationError);

    if (schemeType.tenureInputType != TenureInputType.derived) {
      if (!schemeType.allowedTenuresInYears.contains(resolvedTermYears)) {
        return Failure(
          t.errors.invalidTenure(
            years: resolvedTermYears,
            scheme: schemeType.displayName,
          ),
        );
      }
      if (resolvedTermMonths != 0) {
        return Failure(t.errors.fixedTenureNoMonths);
      }
    }

    return Success(
      OneTimeDeposit(
        id: id,
        accountNo: accountNo?.trim(),
        principalAmount: principalAmount,
        termYears: resolvedTermYears,
        termMonths: resolvedTermMonths,
        interestRate: resolvedInterestRate,
        customerId: customerId,
        schemeType: schemeType,
        startDate: startDate,
        nominees: Nominee.sanitizeAll(nominees),
        extensions: extensions,
        status: status,
        closedAt: closedAt?.toDateOnly(),
        closureReason: closureReason,
        closureNotes: closureNotes?.trim().isEmpty == true
            ? null
            : closureNotes?.trim(),
        notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      ),
    );
  }

  /// Whether [updated] changes any base schedule term coupled to `deposit_extensions`.
  static bool extensionCoupledTermsChanged({
    required OneTimeDeposit existing,
    required OneTimeDeposit updated,
  }) =>
      existing.schemeType != updated.schemeType ||
      existing.termYears != updated.termYears ||
      existing.termMonths != updated.termMonths ||
      existing.startDate.toLocalDate() != updated.startDate.toLocalDate();

  static Result<void, String> validateUpdate({
    required OneTimeDeposit existing,
    required OneTimeDeposit updated,
  }) {
    if (existing.isExtended &&
        extensionCoupledTermsChanged(existing: existing, updated: updated)) {
      return Failure(t.lifecycle.extensions.otdBaseTermsLocked);
    }
    return const Success(null);
  }
}
