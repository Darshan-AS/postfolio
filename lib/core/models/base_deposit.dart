import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/models/closure_valuation.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/i18n/strings.g.dart';

abstract interface class BaseDeposit {
  String get id;
  String? get accountNo;
  int get termYears;
  int get termMonths;
  double get interestRate;
  String get customerId;
  String? get customerName;
  DateTime get startDate;
  InvestmentProjection get projection;
  double get maturityAmount;
  DateTime get maturityDate;
  List<Nominee> get nominees;
  List<DepositExtension> get extensions;
  bool get isExtended => extensions.isNotEmpty;
  bool get isActive;
  bool get isClosed;
  bool get isDiscontinued;
  String get statusDisplayName;
  DateTime? get closedAt;
  ClosureReason? get closureReason;
  String? get closureNotes;
  String? get notes;

  ClosureReason suggestedClosureReason({
    required DateTime asOf,
    int? paidInstallments,
  });

  PrematureClosureAdvisory? prematureAdvisoryAt(DateTime asOf);

  bool get canExtend;

  DepositExtensionDefaults buildNextExtensionDefaults({
    PostalRateService postalRateService = const PostalRateService(),
  });

  InvestmentProjection projectWithExtension(DepositExtension draft);

  ClosureValuation? estimateClosure({
    required DateTime closedAt,
    required ClosureReason reason,
    int? depositedInstallments,
    PostalRateService postalRateService = const PostalRateService(),
  });

  /// Maximum length for the optional one-line Account Note on RD and OTD.
  static const int maxNoteLength = 80;

  /// Trims [raw] and returns `null` when empty, clamping to [maxNoteLength] characters.
  static String? normalizeNote(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > maxNoteLength
        ? trimmed.substring(0, maxNoteLength)
        : trimmed;
  }

  static String? validateAccountNo(String? accountNo) {
    return null;
  }

  static String? validateAmount(double? amount, String fieldName) {
    if (amount == null) return t.errors.requiredField(field: fieldName);
    if (amount <= 0) return t.errors.greaterThanZero(field: fieldName);
    return null;
  }

  static String? validateTerm(int years, int months) {
    if (years < 0 || months < 0) return t.errors.negativeTerm;
    return null;
  }

  static String? validateInterestRate(double? rate, String fieldName) {
    if (rate == null) return t.errors.requiredField(field: fieldName);
    if (rate <= 0) return t.errors.greaterThanZero(field: fieldName);
    if (rate > AppConstants.maxInterestRate) {
      return t.errors.invalidInterestRate;
    }
    return null;
  }
}

extension BaseDepositMaturityUrgency on BaseDeposit {
  MaturityUrgency maturityUrgencyAt(DateTime now) {
    if (isClosed) {
      return MaturityUrgency.closed;
    }

    final today = DateTime(now.year, now.month, now.day);
    final maturity = DateTime(
      maturityDate.year,
      maturityDate.month,
      maturityDate.day,
    );
    final daysUntilMaturity = maturity.difference(today).inDays;

    if (daysUntilMaturity >= 0 &&
        daysUntilMaturity <= AppConstants.maturingSoonThresholdDays) {
      return MaturityUrgency.maturingSoon;
    }

    if (daysUntilMaturity < 0) {
      return MaturityUrgency.matured;
    }

    return MaturityUrgency.normal;
  }

  String maturityRelativeTimeAt(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final maturity = DateTime(
      maturityDate.year,
      maturityDate.month,
      maturityDate.day,
    );
    final daysUntilMaturity = maturity.difference(today).inDays;

    if (daysUntilMaturity == 0) {
      return t.enums.maturityRelativeTime.maturingToday;
    } else if (daysUntilMaturity > 0) {
      return t.enums.maturityRelativeTime.maturingIn(days: daysUntilMaturity);
    } else {
      return t.enums.maturityRelativeTime.maturedAgo(
        days: daysUntilMaturity.abs(),
      );
    }
  }
}
