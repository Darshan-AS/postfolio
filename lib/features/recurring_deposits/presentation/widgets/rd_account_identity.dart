import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';

const int _accountTailLength = 4;

/// `Sl 12 · A/c …7890` (plus ` · <Account Note>` when set): the serial, account tail,
/// and optional disambiguation note shown on Collect / Deposit sheet headers.
String rdAccountIdentity(RecurringDeposit deposit) {
  final card = t.recurringDeposits.monthlyOperations.card;
  final accountNo = deposit.accountNo ?? '';
  final last4 = accountNo.length > _accountTailLength
      ? accountNo.substring(accountNo.length - _accountTailLength)
      : (accountNo.isEmpty ? t.common.notProvided : accountNo);
  final account = card.accountTail(last4: last4);
  final serialNo = deposit.serialNo;
  final base = serialNo == null || serialNo.isEmpty
      ? account
      : card.identity(
          serial: card.serial(serialNo: serialNo),
          account: account,
        );
  final note = BaseDeposit.normalizeNote(deposit.notes);
  return note == null ? base : '$base${t.format.bulletSeparator}$note';
}
