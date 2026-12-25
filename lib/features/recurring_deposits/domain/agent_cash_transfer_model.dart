import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/timestamp_converter.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/i18n/strings.g.dart';

part 'agent_cash_transfer_model.freezed.dart';
part 'agent_cash_transfer_model.g.dart';

/// Fact: on [transferredOn] the agent moved [amount] of held RD funds from [fromBucket]
/// into [toBucket] (for example an ATM withdrawal `bank -> cash`, a cash-for-UPI swap
/// `cash -> bank`, or cheque clearing `cheque -> bank`).
@freezed
sealed class AgentCashTransfer with _$AgentCashTransfer {
  const AgentCashTransfer._();

  const factory AgentCashTransfer({
    required String id,
    required RDCustodyBucket fromBucket,
    required RDCustodyBucket toBucket,
    required double amount,
    @DateOnlyConverter() required DateTime transferredOn,
    @JsonKey(includeIfNull: false) String? notes,
    @TimestampConverter() DateTime? createdAt,
    @TimestampConverter() DateTime? updatedAt,
  }) = _AgentCashTransfer;

  factory AgentCashTransfer.fromJson(Map<String, dynamic> json) =>
      _$AgentCashTransferFromJson(json);

  static Result<AgentCashTransfer, String> create({
    required String id,
    required RDCustodyBucket fromBucket,
    required RDCustodyBucket toBucket,
    required double amount,
    required DateTime transferredOn,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    if (fromBucket == toBucket) {
      return Failure(t.recurringDeposits.custody.errors.sameBucket);
    }
    if (Money.toPaise(amount) <= 0) {
      return Failure(t.errors.greaterThanZero(field: t.common.amount));
    }
    final trimmedNotes = notes?.trim();
    return Success(
      AgentCashTransfer(
        id: id,
        fromBucket: fromBucket,
        toBucket: toBucket,
        amount: Money.round(amount),
        transferredOn: transferredOn.toDateOnly(),
        notes: (trimmedNotes == null || trimmedNotes.isEmpty)
            ? null
            : trimmedNotes,
        createdAt: createdAt,
        updatedAt: updatedAt,
      ),
    );
  }

  /// Signed paise contribution of this transfer to [bucket].
  int deltaPaiseFor(RDCustodyBucket bucket) {
    final p = Money.toPaise(amount);
    if (toBucket == bucket) return p;
    if (fromBucket == bucket) return -p;
    return 0;
  }
}
