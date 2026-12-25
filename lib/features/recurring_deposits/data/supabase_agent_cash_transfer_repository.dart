import 'dart:async';

import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_paginated_query.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase implementation for `public.agent_cash_transfers`, guarded by RLS.
class SupabaseAgentCashTransferRepository
    with SupabaseRepositorySupport
    implements AgentCashTransferRepository {
  SupabaseAgentCashTransferRepository(
    this.supabaseClient, {
    this.effectiveAgentId,
  });

  @override
  final SupabaseClient supabaseClient;
  @override
  final String? effectiveAgentId;

  final _localMutations = StreamController<void>.broadcast();

  static const _table = SupabaseTables.agentCashTransfers;

  void dispose() {
    if (!_localMutations.isClosed) {
      unawaited(_localMutations.close());
    }
  }

  @override
  Stream<Result<List<AgentCashTransfer>, String>> watchTransfers() {
    final currentAgentId = agentIdOrNull;
    if (currentAgentId == null) {
      return Stream.value(const Success(<AgentCashTransfer>[]));
    }
    return SupabasePaginatedQuery.watchPaginatedCollection<AgentCashTransfer>(
      client: supabaseClient,
      channelPrefix: 'agent-cash-transfers',
      table: _table,
      filterColumn: 'agent_id',
      filterValue: currentAgentId,
      localMutations: _localMutations.stream,
      fetchAll: () => SupabasePaginatedQuery.fetchAllPages<AgentCashTransfer>(
        fetchPage: (from, to) => supabaseClient
            .from(_table)
            .select()
            .eq('agent_id', currentAgentId)
            .order('transferred_on', ascending: false)
            .order('id', ascending: false)
            .range(from, to),
        fromJson: AgentCashTransfer.fromJson,
      ),
    );
  }

  @override
  Future<Result<void, String>> saveTransfer(AgentCashTransfer transfer) =>
      guardSupabaseCall(() async {
        final row = transfer.toJson()
          ..remove('created_at')
          ..remove('updated_at')
          ..['agent_id'] = agentId
          ..['transferred_on'] = transfer.transferredOn.toDateOnlyString();
        await supabaseClient.from(_table).upsert(row, onConflict: 'id');
        if (!_localMutations.isClosed) _localMutations.add(null);
      });

  @override
  Future<Result<void, String>> deleteTransfer(String id) =>
      guardSupabaseCall(() async {
        await supabaseClient
            .from(_table)
            .delete()
            .eq('id', id)
            .eq('agent_id', agentId);
        if (!_localMutations.isClosed) _localMutations.add(null);
      });
}
