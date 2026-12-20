import 'dart:async';

import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_paginated_query.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/i18n/strings.g.dart';

class SupabaseOneTimeDepositRepository
    with SupabaseRepositorySupport
    implements OneTimeDepositRepository {
  @override
  final SupabaseClient supabaseClient;
  @override
  final String? effectiveAgentId;
  final _localMutations = StreamController<void>.broadcast();

  SupabaseOneTimeDepositRepository(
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
      'principal_amount,interest_rate,term_years,term_months,start_date,'
      'closed_at,closure_reason,closure_notes,'
      'extensions,notes,created_at,updated_at';

  @override
  Stream<Result<List<OneTimeDeposit>, String>> watchOneTimeDeposits() {
    final currentAgentId = agentId;
    return SupabasePaginatedQuery.watchPaginatedCollection<OneTimeDeposit>(
      client: supabaseClient,
      channelPrefix: 'otd-list',
      table: SupabaseTables.accountIdentities,
      filterColumn: 'agent_id',
      filterValue: currentAgentId,
      localMutations: _localMutations.stream,
      shouldRefetch: (payload) {
        final type =
            payload.newRecord['account_type'] ??
            payload.oldRecord['account_type'];
        return type == null || type == 'OTD';
      },
      fetchAll: () => SupabasePaginatedQuery.fetchAllPages<OneTimeDeposit>(
        fetchPage: (from, to) => supabaseClient
            .from(SupabaseTables.oneTimeDepositDetailsView)
            .select(_listColumns)
            .eq('agent_id', currentAgentId)
            .order('id', ascending: true)
            .range(from, to),
        fromJson: OneTimeDeposit.fromJson,
      ),
    );
  }

  @override
  Stream<Result<OneTimeDeposit, String>> watchOneTimeDepositById(String id) {
    return supabaseClient
        .from(SupabaseTables.accountIdentities)
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .asyncMapToResult((_) async {
          final data = await supabaseClient
              .from(SupabaseTables.oneTimeDepositDetailsView)
              .select()
              .eq('id', id)
              .maybeSingle();
          if (data == null) {
            return Failure<OneTimeDeposit, String>(
              t.errors.oneTimeDepositNotFound,
            );
          }
          if (data['agent_id'] != agentId) {
            return Failure<OneTimeDeposit, String>(t.errors.unauthorized);
          }
          return Success(OneTimeDeposit.fromJson(data));
        });
  }

  @override
  Future<Result<void, String>> createOneTimeDeposit(
    OneTimeDeposit deposit,
  ) async {
    return _saveOneTimeDeposit(deposit);
  }

  @override
  Future<Result<void, String>> updateOneTimeDeposit(
    OneTimeDeposit deposit,
  ) async {
    return _saveOneTimeDeposit(deposit);
  }

  @override
  Future<Result<void, String>> updateDepositStatus(
    String id,
    OneTimeDepositStatus status, {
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
  Future<Result<void, String>> deleteOneTimeDeposit(String id) {
    return guardSupabaseCall(() async {
      // Deleting from account_identities will cascade to one_time_deposits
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

  Future<Result<void, String>> _saveOneTimeDeposit(OneTimeDeposit deposit) {
    return guardSupabaseCall(() async {
      final json = deposit.toJson();
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.saveOneTimeDeposit,
        params: {
          'p_id': deposit.id,
          'p_customer_id': deposit.customerId,
          'p_status': json['status'],
          'p_scheme_type': json['scheme_type'],
          'p_account_no': deposit.accountNo,
          'p_principal_amount': deposit.principalAmount,
          'p_interest_rate': deposit.interestRate,
          'p_term_years': deposit.termYears,
          'p_term_months': deposit.termMonths,
          'p_start_date': deposit.startDate.toDateOnlyString(),
          'p_nominees': deposit.nominees.map((n) => n.toJson()).toList(),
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
