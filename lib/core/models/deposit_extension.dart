import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';
import 'package:postfolio/i18n/strings.g.dart';

part 'deposit_extension.freezed.dart';
part 'deposit_extension.g.dart';

@freezed
sealed class DepositExtension with _$DepositExtension {
  const DepositExtension._();

  const factory DepositExtension({
    required String id,
    required int extensionNo,
    @DateOnlyConverter() required DateTime extendedFromDate,
    required int addedYears,
    @Default(0) int addedMonths,
    required double interestRate,
    RDExtensionMode? rdMode,
    String? notes,
    @TimestampConverter() @JsonKey(includeIfNull: false) DateTime? createdAt,
  }) = _DepositExtension;

  int get totalMonths => (addedYears * 12) + addedMonths;

  static Result<DepositExtension, String> create({
    required String id,
    required int extensionNo,
    required DateTime extendedFromDate,
    required int addedYears,
    int addedMonths = 0,
    required double interestRate,
    RDExtensionMode? rdMode,
    String? notes,
    DateTime? createdAt,
  }) {
    if (extensionNo < 1) {
      return Failure(t.errors.invalidPositiveNumber);
    }
    if (addedYears < 0 || addedMonths < 0) {
      return Failure(t.errors.negativeTerm);
    }
    if (addedYears == 0 && addedMonths == 0) {
      return Failure(
        t.errors.greaterThanZero(
          field: t.lifecycle.extensions.addedTenureLabel,
        ),
      );
    }
    if (interestRate <= 0) {
      return Failure(
        t.errors.greaterThanZero(
          field: t.lifecycle.extensions.interestRateLabel,
        ),
      );
    }
    if (interestRate > AppConstants.maxInterestRate) {
      return Failure(t.errors.invalidInterestRate);
    }
    final trimmedNotes = notes?.trim();
    return Success(
      DepositExtension(
        id: id,
        extensionNo: extensionNo,
        extendedFromDate: extendedFromDate.toDateOnly(),
        addedYears: addedYears,
        addedMonths: addedMonths,
        interestRate: interestRate,
        rdMode: rdMode,
        notes: (trimmedNotes == null || trimmedNotes.isEmpty)
            ? null
            : trimmedNotes,
        createdAt: createdAt,
      ),
    );
  }

  factory DepositExtension.fromJson(Map<String, dynamic> json) =>
      _$DepositExtensionFromJson(json);
}
