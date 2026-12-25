import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/features/profile/domain/agency_type.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';

/// The Dart enums own the vocabularies; Postgres mirrors them in CHECK constraints so a
/// token no client can decode is rejected at the door. This test fails when the two lists
/// drift: adding an enum value needs a migration that extends the matching CHECK.
void main() {
  // Every `ADD CONSTRAINT <name> CHECK (<column> IN (...))` across the migrations, in file
  // order; a later migration that redefines a constraint wins.
  final constraints = <String, Set<String>>{};
  setUpAll(() {
    final files =
        Directory('supabase/migrations')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final definition = RegExp(
      r'(?:ADD\s+)?CONSTRAINT (\w+)\s+CHECK \(\s*(?:\w+\s+IS\s+NULL\s+OR\s+)?\w+\s+(?:IN\s*\(([^)]*)\)|<@\s*ARRAY\[([^\]]*)\](?:::text\[\])?)\s*\)',
      multiLine: true,
    );
    final token = RegExp("'([^']+)'");
    for (final file in files) {
      for (final match in definition.allMatches(file.readAsStringSync())) {
        final body = match.group(2) ?? match.group(3)!;
        constraints[match.group(1)!] = {
          for (final t in token.allMatches(body)) t.group(1)!,
        };
      }
    }
  });

  final day = DateTime(2026, 1, 15);

  String otdWire(
    String key, {
    OneTimeSchemeType? scheme,
    OneTimeDepositStatus? status,
    ClosureReason? closureReason,
  }) =>
      OneTimeDeposit(
            id: 'x',
            principalAmount: 1000,
            termYears: 5,
            termMonths: 0,
            interestRate: 7.5,
            customerId: 'c',
            schemeType: scheme ?? OneTimeSchemeType.timeDeposit,
            startDate: day,
            status: status ?? OneTimeDepositStatus.active,
            closureReason: closureReason,
          ).toJson()[key]
          as String;

  String rdWire(
    String key, {
    RecurringSchemeType? scheme,
    RecurringDepositStatus? status,
    ClosureReason? closureReason,
  }) =>
      RecurringDeposit(
            id: 'x',
            installmentAmount: 1000,
            termYears: 5,
            termMonths: 0,
            interestRate: 6.7,
            customerId: 'c',
            schemeType: scheme ?? RecurringSchemeType.recurringDeposit,
            startDate: day,
            status: status ?? RecurringDepositStatus.active,
            closureReason: closureReason,
          ).toJson()[key]
          as String;

  final cases = <String, Set<String> Function()>{
    'one_time_deposits_status_check': () => {
      for (final s in OneTimeDepositStatus.values) otdWire('status', status: s),
    },
    'recurring_deposits_status_check': () => {
      for (final s in RecurringDepositStatus.values)
        rdWire('status', status: s),
    },
    'one_time_deposits_closure_reason_check': () => {
      for (final r in ClosureReason.values)
        otdWire('closure_reason', closureReason: r),
    },
    'recurring_deposits_closure_reason_check': () => {
      for (final r in ClosureReason.values)
        rdWire('closure_reason', closureReason: r),
    },
    'one_time_deposits_scheme_type_check': () => {
      for (final s in OneTimeSchemeType.values)
        otdWire('scheme_type', scheme: s),
    },
    'recurring_deposits_scheme_type_check': () => {
      for (final s in RecurringSchemeType.values)
        rdWire('scheme_type', scheme: s),
    },
    'nominees_relationship_check': () => {
      for (final r in NomineeRelationship.values)
        Nominee(
              name: 'n',
              relationship: r,
              percentage: 100,
            ).toJson()['relationship']
            as String,
    },
    'rd_transactions_payment_mode_check': () => {
      for (final m in RDPaymentMode.values)
        RDTransaction(
              id: 't',
              rdId: 'r',
              paidDate: day,
              amount: 1,
              paymentMode: m,
            ).toJson()['payment_mode']
            as String,
    },
    'agent_profiles_agency_types_check': () => {
      for (final a in AgencyType.values)
        (AgentProfile(id: 'a', agencyTypes: [a]).toJson()['agency_types']
                    as List)
                .first
            as String,
    },
    'deposit_extensions_rd_mode_check': () => {
      for (final m in RDExtensionMode.values)
        DepositExtension(
              id: 'ext',
              extensionNo: 1,
              extendedFromDate: day,
              addedYears: 5,
              interestRate: 6.7,
              rdMode: m,
            ).toJson()['rd_mode']
            as String,
    },
    'rd_po_deposits_payment_mode_check': () => {
      for (final m in RDPaymentMode.values)
        RDPoDeposit(
              id: 'po',
              rdId: 'r',
              depositedOn: day,
              installmentCount: 1,
              paymentMode: m,
            ).toJson()['payment_mode']
            as String,
    },
    'agent_cash_transfers_from_bucket_check': () => {
      for (final b in RDCustodyBucket.values)
        AgentCashTransfer(
              id: 'tr',
              fromBucket: b,
              toBucket: b == RDCustodyBucket.cash
                  ? RDCustodyBucket.bank
                  : RDCustodyBucket.cash,
              amount: 100,
              transferredOn: day,
            ).toJson()['from_bucket']
            as String,
    },
    'agent_cash_transfers_to_bucket_check': () => {
      for (final b in RDCustodyBucket.values)
        AgentCashTransfer(
              id: 'tr',
              fromBucket: b == RDCustodyBucket.cash
                  ? RDCustodyBucket.bank
                  : RDCustodyBucket.cash,
              toBucket: b,
              amount: 100,
              transferredOn: day,
            ).toJson()['to_bucket']
            as String,
    },
  };

  for (final entry in cases.entries) {
    test('SQL CHECK ${entry.key} lists exactly the Dart enum wire values', () {
      expect(
        constraints[entry.key],
        isNotNull,
        reason:
            'no `ADD CONSTRAINT ${entry.key} CHECK (... IN (...))` found in supabase/migrations',
      );
      expect(constraints[entry.key], entry.value());
    });
  }
}
