import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_rules.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:uuid/uuid.dart';

/// Pure calendar arithmetic for an RD schedule. No money logic lives here.
abstract final class RDScheduleFactory {
  static const _uuid = Uuid();

  /// Deterministic UUIDv5 for `(rdId, installmentNo)` so virtual (never-persisted) months
  /// are still addressable by a stable identifier.
  static String installmentId(String rdId, int installmentNo) =>
      _uuid.v5(Namespace.url.value, 'postfolio:rd:$rdId:inst:$installmentNo');

  /// Adds calendar months without day overflow (Jan 31 + 1 month = Feb 28/29).
  static DateTime addMonths(DateTime start, int months) {
    final targetYear = start.year + (start.month + months - 1) ~/ 12;
    final targetMonth = (start.month + months - 1) % 12 + 1;
    final maxDays = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay = start.day > maxDays ? maxDays : start.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  /// 1-based installment number for the calendar month containing [date].
  /// May be `< 1` (before start) or `> totalMonths` (after maturity); callers bound-check.
  static int installmentNoFor(DateTime startDate, DateTime date) =>
      (date.year - startDate.year) * 12 + (date.month - startDate.month) + 1;

  /// Calendar month (1st of month) for [installmentNo].
  static DateTime installmentDateFor(DateTime startDate, int installmentNo) =>
      addMonths(startDate, installmentNo - 1);

  /// Builds an untouched installment row: either an opening-baseline month (already paid and
  /// deposited before onboarding) or a pristine unpaid month.
  static RDInstallment baselineInstallment({
    required RecurringDeposit deposit,
    required int installmentNo,
    RDLedgerRules rules = RDLedgerRules.standard,
  }) {
    final installmentDate = installmentDateFor(
      deposit.startDate,
      installmentNo,
    );
    final dueDate = rules.dueDateFor(deposit.startDate, installmentDate);
    final isOpeningBaseline = installmentNo <= deposit.initialPaidInstallments;

    return RDInstallment(
      id: installmentId(deposit.id, installmentNo),
      rdId: deposit.id,
      installmentNo: installmentNo,
      installmentDate: installmentDate,
      dueDate: dueDate,
      installmentAmount: deposit.installmentAmount,
      isOpeningBaseline: isOpeningBaseline,
      customerPaidAmount: isOpeningBaseline ? deposit.installmentAmount : 0.0,
      poDepositedOn: isOpeningBaseline ? dueDate : null,
    );
  }

  /// Full untouched schedule for [deposit].
  static List<RDInstallment> baselineSchedule(
    RecurringDeposit deposit, {
    RDLedgerRules rules = RDLedgerRules.standard,
  }) => [
    for (var no = 1; no <= deposit.totalMonths; no++)
      baselineInstallment(deposit: deposit, installmentNo: no, rules: rules),
  ];

  /// Whether [deposit] has an installment falling in the calendar month of [month].
  static bool coversMonth(RecurringDeposit deposit, DateTime month) {
    final no = installmentNoFor(deposit.startDate, month.toMonthStart());
    return no >= 1 && no <= deposit.totalMonths;
  }

  /// Onboarding baseline for legacy/migrated accounts whose earlier months were never
  /// tracked as transactions: counts the calendar months elapsed before [asOf]
  /// (closed accounts are fully settled; an explicit override wins).
  static int calculateInitialPaidInstallments({
    required DateTime startDate,
    required int termYears,
    required int termMonths,
    required DateTime asOf,
    RecurringDepositStatus status = RecurringDepositStatus.active,
    ClosureReason? closureReason,
    int? explicitInitialPaid,
  }) {
    final totalMonths = termYears * 12 + termMonths;
    if (totalMonths <= 0) return 0;
    if (explicitInitialPaid != null && explicitInitialPaid > 0) {
      return explicitInitialPaid.clamp(0, totalMonths);
    }
    if (status == RecurringDepositStatus.closed &&
        (closureReason == null || closureReason == ClosureReason.matured)) {
      return totalMonths;
    }
    final elapsed =
        (asOf.year - startDate.year) * 12 + (asOf.month - startDate.month);
    return elapsed.clamp(0, totalMonths);
  }

  /// Live calendar preview for an onboarding baseline input (`"Through Dec 2026 · Next due: Jan 2027"`
  /// or `"All 60 installments settled (through Dec 2030)"`), or `null` when input is empty/out of range.
  static String? formatOnboardingPreview({
    required DateTime startDate,
    required int totalMonths,
    required String rawPaidCount,
  }) {
    final parsed = int.tryParse(rawPaidCount.trim()) ?? 0;
    if (parsed <= 0 || parsed > totalMonths) return null;
    final through = installmentDateFor(
      startDate,
      parsed,
    ).toShortMonthYearFormat();
    if (parsed == totalMonths) {
      return t.recurringDeposits.fields.initialPaidAllSettled(
        count: parsed.toString(),
        through: through,
      );
    }
    final next = installmentDateFor(
      startDate,
      parsed + 1,
    ).toShortMonthYearFormat();
    return t.recurringDeposits.fields.initialPaidPreview(
      through: through,
      next: next,
    );
  }
}
