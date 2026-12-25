import 'dart:async';

import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_paginated_query.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/i18n/strings.g.dart';

class SupabaseRecurringDepositRepository
    with SupabaseRepositorySupport
    implements RecurringDepositRepository {
  @override
  final SupabaseClient supabaseClient;
  @override
  final String? effectiveAgentId;
  final _localMutations = StreamController<void>.broadcast();

  SupabaseRecurringDepositRepository(
    this.supabaseClient, {
    this.effectiveAgentId,
  });

  void dispose() {
    if (!_localMutations.isClosed) {
      unawaited(_localMutations.close());
    }
  }

  static const _listColumns =
      'id,agent_id,customer_id,customer_name,status,scheme_type,account_no,'
      'serial_no,installment_amount,interest_rate,term_years,term_months,'
      'start_date,initial_paid_installments,opening_receivable,'
      'discontinued_at,closed_at,closure_reason,closure_notes,'
      'extensions,notes,created_at,updated_at';

  @override
  Stream<Result<List<RecurringDeposit>, String>> watchRecurringDeposits() {
    final currentAgentId = agentId;
    return SupabasePaginatedQuery.watchPaginatedCollection<RecurringDeposit>(
      client: supabaseClient,
      channelPrefix: 'rd-list',
      table: SupabaseTables.accountIdentities,
      filterColumn: 'agent_id',
      filterValue: currentAgentId,
      localMutations: _localMutations.stream,
      shouldRefetch: (payload) {
        final type =
            payload.newRecord['account_type'] ??
            payload.oldRecord['account_type'];
        return type == null || type == 'RD';
      },
      fetchAll: () => SupabasePaginatedQuery.fetchAllPages<RecurringDeposit>(
        fetchPage: (from, to) => supabaseClient
            .from(SupabaseTables.recurringDepositDetailsView)
            .select(_listColumns)
            .eq('agent_id', currentAgentId)
            .order('id', ascending: true)
            .range(from, to),
        fromJson: RecurringDeposit.fromJson,
      ),
    );
  }

  @override
  Stream<Result<RecurringDeposit, String>> watchRecurringDepositById(
    String id,
  ) {
    return supabaseClient
        .from(SupabaseTables.accountIdentities)
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .asyncMapToResult((_) async {
          final data = await supabaseClient
              .from(SupabaseTables.recurringDepositDetailsView)
              .select()
              .eq('id', id)
              .maybeSingle();
          if (data == null) {
            return Failure<RecurringDeposit, String>(
              t.errors.recurringDepositNotFound,
            );
          }
          if (data['agent_id'] != agentId) {
            return Failure<RecurringDeposit, String>(t.errors.unauthorized);
          }
          return Success(RecurringDeposit.fromJson(data));
        });
  }

  @override
  Future<Result<void, String>> saveRecurringDeposit(
    RecurringDeposit deposit,
  ) async {
    return _saveRecurringDeposit(deposit);
  }

  @override
  Future<Result<void, String>> updateDepositStatus(
    String id,
    RecurringDepositStatus status, {
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) {
    return guardSupabaseCall(() async {
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.setDepositStatus,
        params: {
          'p_id': id,
          'p_status': status.toJson(),
          'p_discontinued_at': discontinuedAt?.toDateOnlyString(),
          'p_closed_at': closedAt?.toDateOnlyString(),
          'p_closure_reason': closureReason?.toJson(),
          'p_closure_notes': closureNotes,
          if (isActingAsOther) 'p_agent_id': agentId,
        },
      );
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }

  @override
  Future<Result<void, String>> deleteRecurringDeposit(String id) {
    return guardSupabaseCall(() async {
      await supabaseClient
          .from(SupabaseTables.accountIdentities)
          .delete()
          .eq('id', id)
          .eq('agent_id', agentId);
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }

  @override
  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  ) {
    return guardSupabaseCall(() async {
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.saveDepositExtension,
        params: {
          'p_id': extension.id.isEmpty ? null : extension.id,
          'p_account_id': accountId,
          'p_extension_no': extension.extensionNo,
          'p_extended_from_date': extension.extendedFromDate.toDateOnlyString(),
          'p_added_years': extension.addedYears,
          'p_added_months': extension.addedMonths,
          'p_interest_rate': extension.interestRate,
          'p_rd_mode': extension.rdMode?.toJson(),
          'p_notes': extension.notes,
          if (isActingAsOther) 'p_agent_id': agentId,
        },
      );
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }

  @override
  Future<Result<void, String>> deleteDepositExtension(
    String accountId,
    String extensionId,
  ) {
    return guardSupabaseCall(() async {
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.deleteDepositExtension,
        params: {
          'p_id': extensionId,
          if (isActingAsOther) 'p_agent_id': agentId,
        },
      );
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }

  Future<Result<void, String>> _saveRecurringDeposit(RecurringDeposit deposit) {
    return guardSupabaseCall(() async {
      final json = deposit.toJson();
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.saveRecurringDeposit,
        params: {
          'p_id': deposit.id,
          'p_customer_id': deposit.customerId,
          'p_status': json['status'],
          'p_scheme_type': json['scheme_type'],
          'p_account_no': deposit.accountNo,
          'p_serial_no': deposit.serialNo,
          'p_installment_amount': deposit.installmentAmount,
          'p_interest_rate': deposit.interestRate,
          'p_term_years': deposit.termYears,
          'p_term_months': deposit.termMonths,
          'p_start_date': deposit.startDate.toDateOnlyString(),
          'p_nominees': deposit.nominees.map((n) => n.toJson()).toList(),
          'p_initial_paid_installments': deposit.initialPaidInstallments,
          'p_opening_receivable': deposit.openingReceivable,
          'p_discontinued_at': deposit.discontinuedAt?.toDateOnlyString(),
          'p_closed_at': deposit.closedAt?.toDateOnlyString(),
          'p_closure_reason': deposit.closureReason?.toJson(),
          'p_closure_notes': deposit.closureNotes,
          'p_notes': deposit.notes,
          if (isActingAsOther) 'p_agent_id': agentId,
        },
      );
      if (!_localMutations.isClosed) _localMutations.add(null);
    });
  }
}
