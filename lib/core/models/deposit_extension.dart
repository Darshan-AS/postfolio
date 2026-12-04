import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';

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

  factory DepositExtension.fromJson(Map<String, dynamic> json) =>
      _$DepositExtensionFromJson(json);
}
