import 'dart:math' as math;

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/models/closure_valuation.dart';
import 'package:postfolio/core/services/closure_valuation_calculator.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/i18n/strings.g.dart';

part 'recurring_deposit_model.freezed.dart';
part 'recurring_deposit_model.g.dart';

@freezed
sealed class RecurringDeposit with _$RecurringDeposit implements BaseDeposit {
  const RecurringDeposit._();

  const factory RecurringDeposit({
    required String id,
    String? serialNo,
    String? accountNo,
    required double installmentAmount,
    required int termYears,
    required int termMonths,
    required double interestRate,
    required String customerId,
    @JsonKey(includeFromJson: true, includeToJson: false) String? customerName,
    required RecurringSchemeType schemeType,
    @DateOnlyConverter() required DateTime startDate,
    @Default([]) List<Nominee> nominees,
    @Default([]) List<DepositExtension> extensions,
    @Default(RecurringDepositStatus.active) RecurringDepositStatus status,
    @NullableDateOnlyConverter() DateTime? discontinuedAt,
    @NullableDateOnlyConverter() DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    @Default(0) int initialPaidInstallments,

    /// Amount the customer already owed the agent at onboarding (months the agent had
    /// paid from pocket before the app existed). Repaid first out of subsequent customer payments.
    @Default(0.0) double openingReceivable,
    @TimestampConverter() @JsonKey(includeIfNull: false) DateTime? createdAt,
    @TimestampConverter() @JsonKey(includeIfNull: false) DateTime? updatedAt,
    @JsonKey(includeIfNull: false) String? migrationSource,
  }) = _RecurringDeposit;

  @override
  InvestmentProjection get projection => ProjectionCalculator.calculateRD(
    monthlyInstallment: installmentAmount,
    interestRate: interestRate,
    startDate: startDate,
    termYears: termYears,
    termMonths: termMonths,
    extensions: extensions,
  );

  @override
  bool get isExtended => extensions.isNotEmpty;

  bool get isCollectingMonthly =>
      status == RecurringDepositStatus.active &&
      !(extensions.isNotEmpty &&
          extensions.last.rdMode == RDExtensionMode.withoutDeposits);

  @override
  double get maturityAmount => projection.maturityAmount;

  @override
  DateTime get maturityDate => projection.maturityDate;

  @override
  bool get isActive => status == RecurringDepositStatus.active;

  @override
  bool get isClosed => status == RecurringDepositStatus.closed;

  @override
  bool get isDiscontinued => status == RecurringDepositStatus.discontinued;

  @override
  String get statusDisplayName => status.displayName;

  @override
  ClosureReason suggestedClosureReason({
    required DateTime asOf,
    int? paidInstallments,
  }) {
    final asOfDay = asOf.toDateOnly();
    final maturityDay = maturityDate.toDateOnly();
    if (!asOfDay.isBefore(maturityDay)) {
      return ClosureReason.matured;
    }
    if (paidInstallments != null &&
        totalMonths > 0 &&
        paidInstallments >= totalMonths) {
      return ClosureReason.matured;
    }
    return ClosureReason.premature;
  }

  @override
  PrematureClosureAdvisory? prematureAdvisoryAt(DateTime asOf) =>
      DepositLifecyclePolicy.prematureAdvisoryFromValuation(
        estimateClosure(closedAt: asOf, reason: ClosureReason.premature),
      );

  @override
  bool get canExtend => isActive && extensions.isEmpty;

  @override
  DepositExtensionDefaults buildNextExtensionDefaults({
    PostalRateService postalRateService = const PostalRateService(),
  }) {
    final maxExtensionNo = extensions.isEmpty
        ? 0
        : extensions.map((e) => e.extensionNo).reduce(math.max);
    return (
      extensionNo: maxExtensionNo + 1,
      extendedFromDate: maturityDate.toDateOnly(),
      addedYears: 5,
      addedMonths: 0,
      interestRate: interestRate,
      defaultRdMode: RDExtensionMode.withDeposits,
    );
  }

  @override
  InvestmentProjection projectWithExtension(DepositExtension draft) =>
      ProjectionCalculator.calculateRD(
        monthlyInstallment: installmentAmount,
        interestRate: interestRate,
        startDate: startDate,
        termYears: termYears,
        termMonths: termMonths,
        extensions: [...extensions, draft],
      );

  @override
  ClosureValuation? estimateClosure({
    required DateTime closedAt,
    required ClosureReason reason,
    int? depositedInstallments,
    PostalRateService postalRateService = const PostalRateService(),
  }) => ClosureValuationCalculator.estimateRD(
    monthlyInstallment: installmentAmount,
    startDate: startDate,
    termYears: termYears,
    termMonths: termMonths,
    interestRate: interestRate,
    extensions: extensions,
    closedAt: closedAt,
    reason: reason,
    depositedInstallments: depositedInstallments,
    postalRateService: postalRateService,
  );

  /// Leading label for list avatars (`#<serialNo>` when present, otherwise `RD`).
  String get avatarLabel {
    final trimmed = serialNo?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      return trimmed.startsWith(t.format.countSymbol)
          ? trimmed
          : '${t.format.countSymbol}$trimmed';
    }
    return schemeType.shortName;
  }

  /// Base opening tenure in months derived from termYears and termMonths.
  int get baseTotalMonths => (termYears * 12) + termMonths;

  /// Extra installment-collecting months contributed by `withDeposits` extensions.
  static int collectingExtensionMonths(List<DepositExtension> extensions) =>
      extensions
          .where((e) => e.rdMode == RDExtensionMode.withDeposits)
          .fold<int>(0, (sum, e) => sum + e.totalMonths);

  /// Total installment-collecting months (base tenure + `withDeposits` extensions).
  /// `withoutDeposits` extensions do not add monthly installments.
  int get totalMonths =>
      baseTotalMonths + collectingExtensionMonths(extensions);

  /// Effective total tenure in months across base tenure and all extensions.
  int get effectiveTermMonths =>
      baseTotalMonths +
      extensions.fold<int>(0, (sum, e) => sum + e.totalMonths);

  /// Total principal committed across the full tenure.
  double get totalScheduledAmount => installmentAmount * totalMonths;

  /// Default sorting logic for Recurring Deposits (ascending by serial no).
  static int defaultCompare(RecurringDeposit a, RecurringDeposit b) {
    final sA = a.serialNo ?? '';
    final sB = b.serialNo ?? '';
    final numA = int.tryParse(sA);
    final numB = int.tryParse(sB);
    if (numA != null && numB != null) {
      return numA.compareTo(numB);
    }
    return sA.compareTo(sB);
  }

  factory RecurringDeposit.fromJson(Map<String, dynamic> json) =>
      _$RecurringDepositFromJson(json);

  static RecurringDeposit get dummy => RecurringDeposit(
    id: 'dummy',
    serialNo: '12',
    accountNo: t.common.loading,
    installmentAmount: 1000.0,
    termYears: 5,
    termMonths: 0,
    interestRate: 6.7,
    customerId: t.common.loading,
    customerName: t.common.loading,
    schemeType: RecurringSchemeType.recurringDeposit,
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

  static String? validateInitialPaidInstallments(
    String? val,
    int termYears,
    int termMonths, {
    int extraCollectingMonths = 0,
  }) {
    if (val == null || val.trim().isEmpty) return null;
    final num = int.tryParse(val.trim());
    if (num == null || num < 0) {
      return t.errors.invalidPositiveNumber;
    }
    final totalMonths = termYears * 12 + termMonths + extraCollectingMonths;
    if (num > totalMonths) {
      return t.errors.invalidInitialPaidInstallments(
        paid: num,
        total: totalMonths,
      );
    }
    return null;
  }

  /// Opening receivable is optional; when given it must be a non-negative amount.
  static String? validateOpeningReceivable(String? val) {
    if (val == null || val.trim().isEmpty) return null;
    final num = double.tryParse(val.trim());
    if (num == null || num < 0) return t.errors.invalidPositiveNumber;
    return null;
  }

  static Result<RecurringDeposit, String> create({
    required String id,
    String? serialNo,
    String? accountNo,
    required double installmentAmount,
    required String customerId,
    required RecurringSchemeType schemeType,
    required DateTime startDate,
    int? termYears,
    int? termMonths,
    double? interestRate,
    List<Nominee> nominees = const [],
    List<DepositExtension> extensions = const [],
    RecurringDepositStatus status = RecurringDepositStatus.active,
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    PostalRateService postalRateService = const PostalRateService(),
    int initialPaidInstallments = 0,
    double openingReceivable = 0.0,
  }) {
    final postalTerms = postalRateService.resolveRecurringSchemeTerms(
      schemeType: schemeType,
      startDate: startDate,
    );

    final resolvedTermYears = termYears ?? postalTerms.termYears;
    final resolvedTermMonths = termMonths ?? postalTerms.termMonths;
    final resolvedInterestRate = (interestRate != null && interestRate > 0)
        ? interestRate
        : postalTerms.interestRate;
    final withDepositsExtensionMonths = collectingExtensionMonths(extensions);

    final validationError =
        BaseDeposit.validateAccountNo(accountNo) ??
        BaseDeposit.validateAmount(
          installmentAmount,
          t.recurringDeposits.fields.installmentAmount,
        ) ??
        BaseDeposit.validateTerm(resolvedTermYears, resolvedTermMonths) ??
        BaseDeposit.validateInterestRate(
          resolvedInterestRate,
          t.recurringDeposits.fields.interestRate,
        ) ??
        validateInitialPaidInstallments(
          initialPaidInstallments.toString(),
          resolvedTermYears,
          resolvedTermMonths,
          extraCollectingMonths: withDepositsExtensionMonths,
        ) ??
        validateOpeningReceivable(openingReceivable.toString()) ??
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
      RecurringDeposit(
        id: id,
        serialNo: serialNo?.trim().isEmpty == true ? null : serialNo?.trim(),
        accountNo: accountNo?.trim(),
        installmentAmount: installmentAmount,
        termYears: resolvedTermYears,
        termMonths: resolvedTermMonths,
        interestRate: resolvedInterestRate,
        customerId: customerId,
        schemeType: schemeType,
        startDate: startDate,
        nominees: Nominee.sanitizeAll(nominees),
        extensions: extensions,
        status: status,
        discontinuedAt: discontinuedAt?.toDateOnly(),
        closedAt: closedAt?.toDateOnly(),
        closureReason: closureReason,
        closureNotes: closureNotes?.trim().isEmpty == true
            ? null
            : closureNotes?.trim(),
        notes: BaseDeposit.normalizeNote(notes),
        initialPaidInstallments: initialPaidInstallments,
        openingReceivable: openingReceivable,
      ),
    );
  }

  /// Whether [updated] differs from [existing] in any term the ledger is projected from:
  /// installment amount, tenure, start date, onboarding baseline or opening receivable.
  static bool financialTermsChanged({
    required RecurringDeposit existing,
    required RecurringDeposit updated,
  }) =>
      !Money.equals(existing.installmentAmount, updated.installmentAmount) ||
      existing.termYears != updated.termYears ||
      existing.termMonths != updated.termMonths ||
      existing.initialPaidInstallments != updated.initialPaidInstallments ||
      !Money.equals(existing.openingReceivable, updated.openingReceivable) ||
      existing.startDate.toLocalDate() != updated.startDate.toLocalDate();

  /// Whether [updated] changes any base schedule term coupled to `deposit_extensions`.
  static bool extensionCoupledTermsChanged({
    required RecurringDeposit existing,
    required RecurringDeposit updated,
  }) =>
      existing.termYears != updated.termYears ||
      existing.termMonths != updated.termMonths ||
      existing.startDate.toLocalDate() != updated.startDate.toLocalDate();

  static Result<void, String> validateUpdate({
    required RecurringDeposit existing,
    required RecurringDeposit updated,
    required bool hasPayments,
  }) {
    if (hasPayments &&
        financialTermsChanged(existing: existing, updated: updated)) {
      return Failure(t.recurringDeposits.fields.financialTermsLocked);
    }
    if (existing.isExtended &&
        extensionCoupledTermsChanged(existing: existing, updated: updated)) {
      return Failure(t.lifecycle.extensions.rdBaseTermsLocked);
    }
    return const Success(null);
  }

  static Result<RecurringDeposit, String> update({
    required RecurringDeposit existing,
    String? serialNo,
    String? accountNo,
    required double installmentAmount,
    required int termYears,
    required int termMonths,
    required double interestRate,
    required String customerId,
    required RecurringSchemeType schemeType,
    required DateTime startDate,
    required bool hasPayments,
    List<Nominee> nominees = const [],
    List<DepositExtension>? extensions,
    RecurringDepositStatus status = RecurringDepositStatus.active,
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    int initialPaidInstallments = 0,
    double openingReceivable = 0.0,
  }) {
    final tempRes = create(
      id: existing.id,
      serialNo: serialNo,
      accountNo: accountNo,
      installmentAmount: installmentAmount,
      termYears: termYears,
      termMonths: termMonths,
      interestRate: interestRate,
      customerId: customerId,
      schemeType: schemeType,
      startDate: startDate,
      nominees: nominees,
      extensions: extensions ?? existing.extensions,
      status: status,
      discontinuedAt: status == RecurringDepositStatus.active
          ? null
          : (discontinuedAt ?? existing.discontinuedAt),
      closedAt: status == RecurringDepositStatus.closed
          ? (closedAt ?? existing.closedAt)
          : null,
      closureReason: status == RecurringDepositStatus.closed
          ? (closureReason ?? existing.closureReason)
          : null,
      closureNotes: status == RecurringDepositStatus.closed
          ? (closureNotes ?? existing.closureNotes)
          : null,
      notes: notes,
      initialPaidInstallments: initialPaidInstallments,
      openingReceivable: openingReceivable,
    );

    switch (tempRes) {
      case Failure(error: final err):
        return Failure(err);
      case Success(value: final updated):
        final validation = validateUpdate(
          existing: existing,
          updated: updated,
          hasPayments: hasPayments,
        );
        if (validation case Failure(error: final err)) {
          return Failure(err);
        }
        return Success(updated);
    }
  }
}
