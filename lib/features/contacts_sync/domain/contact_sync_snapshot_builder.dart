import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_models.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';

/// Localized labels passed into [buildContactSyncEntries] so the domain builder
/// remains pure and deterministic.
class ContactSyncLabels {
  const ContactSyncLabels({
    required this.profileActionTitle,
    required this.profileActionWithSummary,
    required this.sharedPhoneActionLabel,
    required this.defaultProfileSubtitle,
    required this.bulletSeparator,
    required this.rdCountLabel,
    required this.otdCountLabel,
    required this.maturingCountLabel,
    required this.overdueCountLabel,
    required this.dueCountLabel,
  });

  final String profileActionTitle;
  final String Function(String summary) profileActionWithSummary;
  final String Function(String customerName, String actionLabel)
  sharedPhoneActionLabel;
  final String defaultProfileSubtitle;
  final String bulletSeparator;
  final String Function(int count) rdCountLabel;
  final String Function(int count) otdCountLabel;
  final String Function(int count) maturingCountLabel;
  final String Function(int count) overdueCountLabel;
  final String Function(int count) dueCountLabel;
}

/// Normalizes a customer phone string to E.164 format (defaulting 10-digit
/// Indian numbers to `+91`) so Android's dialer and WhatsApp match it reliably.
///
/// Returns `null` when [raw] is empty or does not contain a valid phone number.
String? normalizePhoneToE164(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final hasLeadingPlus = trimmed.startsWith('+');
  final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
  if (digitsOnly.length < 7 || digitsOnly.length > 15) return null;

  if (hasLeadingPlus) {
    return '+$digitsOnly';
  }
  if (digitsOnly.startsWith('00') && digitsOnly.length >= 9) {
    final stripped = digitsOnly.substring(2);
    if (stripped.length >= 7 && stripped.length <= 15) {
      return '+$stripped';
    }
  }
  if (digitsOnly.length == 10) {
    return '+91$digitsOnly';
  }
  if (digitsOnly.length == 11 && digitsOnly.startsWith('0')) {
    return '+91${digitsOnly.substring(1)}';
  }
  if (digitsOnly.length == 12 && digitsOnly.startsWith('91')) {
    return '+$digitsOnly';
  }
  return '+$digitsOnly';
}

/// Formats a nullable [DateTime] into ISO-8601 date-only (`YYYY-MM-DD`) for
/// Android `CommonDataKinds.Event.START_DATE`.
String? formatBirthdayIso(DateTime? dob) {
  if (dob == null) return null;
  final year = dob.year.toString().padLeft(4, '0');
  final month = dob.month.toString().padLeft(2, '0');
  final day = dob.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Pure deterministic builder that converts the signed-in agent's customers
/// and deposits into privacy-safe [SyncedContactEntry] payloads.
///
/// - Skips customers with blank names or missing/invalid phone numbers.
/// - Never includes Aadhaar, PAN, CIF, account numbers, or rupee balances.
/// - Computes a deterministic [SyncedContactEntry.contentHash] so the native
///   sync layer skips unchanged contacts in O(1).
List<SyncedContactEntry> buildContactSyncEntries({
  required List<Customer> customers,
  required List<RecurringDeposit> recurringDeposits,
  required List<OneTimeDeposit> oneTimeDeposits,
  required Map<String, RDLedgerSummary> summaries,
  required DateTime asOf,
  required ContactSyncLabels labels,
}) {
  final activeRdsByCustomer = <String, List<RecurringDeposit>>{};
  for (final rd in recurringDeposits) {
    if (rd.isClosed) continue;
    (activeRdsByCustomer[rd.customerId] ??= <RecurringDeposit>[]).add(rd);
  }

  final activeOtdsByCustomer = <String, List<OneTimeDeposit>>{};
  for (final otd in oneTimeDeposits) {
    if (otd.isClosed) continue;
    (activeOtdsByCustomer[otd.customerId] ??= <OneTimeDeposit>[]).add(otd);
  }

  // Pre-count normalized phone numbers so family members sharing one mobile
  // number get disambiguated labels when Android merges their RawContacts.
  final normalizedCustomers = <(Customer, String, String)>[];
  final phoneCounts = <String, int>{};
  for (final customer in customers) {
    final name = customer.name.trim();
    final phoneE164 = normalizePhoneToE164(customer.phone);
    if (name.isEmpty || phoneE164 == null) continue;
    normalizedCustomers.add((customer, name, phoneE164));
    phoneCounts[phoneE164] = (phoneCounts[phoneE164] ?? 0) + 1;
  }

  final entries = <SyncedContactEntry>[];
  for (final (customer, name, phoneE164) in normalizedCustomers) {
    final rds = activeRdsByCustomer[customer.id] ?? const <RecurringDeposit>[];
    final otds = activeOtdsByCustomer[customer.id] ?? const <OneTimeDeposit>[];

    var maturingCount = 0;
    for (final rd in rds) {
      final urgency = rd.maturityUrgencyAt(asOf);
      if (urgency == MaturityUrgency.maturingSoon ||
          urgency == MaturityUrgency.matured) {
        maturingCount++;
      }
    }
    for (final otd in otds) {
      final urgency = otd.maturityUrgencyAt(asOf);
      if (urgency == MaturityUrgency.maturingSoon ||
          urgency == MaturityUrgency.matured) {
        maturingCount++;
      }
    }

    final collectingRds = rds.where((rd) => rd.isCollectingMonthly).toList();
    var overdueCount = 0;
    var dueCount = 0;
    for (final rd in collectingRds) {
      final summary = summaries[rd.id] ?? RDLedgerSummary.pristine(rd, asOf);
      final item = RDMonthlyOperationItem.buildLive(
        deposit: rd,
        summary: summary,
        now: asOf,
        hasSummary: summaries.containsKey(rd.id),
      );
      if (item == null) continue;
      if (item.matchesLiveOverdue(asOf)) {
        overdueCount++;
      } else if (item.matchesLiveDue(asOf)) {
        dueCount++;
      }
    }

    // Google Contacts' Connected Apps renders `detailColumn` (data3) as a single
    // clickable line, so include the action verb + concise status directly in it.
    final urgentParts = <String>[
      if (overdueCount > 0) labels.overdueCountLabel(overdueCount),
      if (dueCount > 0) labels.dueCountLabel(dueCount),
      if (maturingCount > 0) labels.maturingCountLabel(maturingCount),
    ];
    final countParts = <String>[
      if (rds.isNotEmpty) labels.rdCountLabel(rds.length),
      if (otds.isNotEmpty) labels.otdCountLabel(otds.length),
    ];
    final summaryParts = urgentParts.isNotEmpty ? urgentParts : countParts;
    final baseActionLabel = summaryParts.isEmpty
        ? labels.defaultProfileSubtitle
        : labels.profileActionWithSummary(
            summaryParts.join(labels.bulletSeparator),
          );
    final isSharedPhone = (phoneCounts[phoneE164] ?? 0) > 1;
    final profileSubtitle = isSharedPhone
        ? labels.sharedPhoneActionLabel(name, baseActionLabel)
        : baseActionLabel;

    final email = _cleanOptional(customer.email);
    final address = _cleanOptional(customer.address);
    final birthdayIso = formatBirthdayIso(customer.dateOfBirth);

    final hash = _computeContentHash(<String>[
      name,
      phoneE164,
      email ?? '',
      address ?? '',
      birthdayIso ?? '',
      labels.profileActionTitle,
      profileSubtitle,
    ]);

    entries.add(
      SyncedContactEntry(
        customerId: customer.id,
        displayName: name,
        phoneE164: phoneE164,
        email: email,
        address: address,
        birthdayIso: birthdayIso,
        profileActionTitle: labels.profileActionTitle,
        profileActionSubtitle: profileSubtitle,
        contentHash: hash,
      ),
    );
  }

  return entries;
}

String? _cleanOptional(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}

/// Deterministic 32-bit FNV-1a hex digest over [fields] (pure Dart, zero
/// external dependencies, identical across Dart VM and JS/Wasm).
String _computeContentHash(List<String> fields) {
  var hash = 0x811c9dc5;
  for (final field in fields) {
    for (var i = 0; i < field.length; i++) {
      hash ^= field.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    // Field separator to prevent boundary collisions ("ab","c" vs "a","bc").
    hash ^= 0x1f;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
