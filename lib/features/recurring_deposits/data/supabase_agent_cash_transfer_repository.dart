import 'dart:async';

import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_error_mapper.dart';
import 'package:postfolio/core/utils/supabase_paginated_query.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase implementation for `public.agent_cash_transfers`, guarded by RLS.
class SupabaseAgentCashTransferRepository
    implements AgentCashTransferRepository {
  SupabaseAgentCashTransferRepository(this._client, {String? effectiveAgentId})
    : _effectiveAgentId = effectiveAgentId;

  final SupabaseClient _client;
  final String? _effectiveAgentId;

  final _localMutations = StreamController<void>.broadcast();

  static const _table = SupabaseTables.agentCashTransfers;

  String get _agentId {
    final override = _effectiveAgentId;
    if (override != null && override.isNotEmpty) return override;
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Agent not authenticated');
    return user.id;
  }

  void dispose() {
    if (!_localMutations.isClosed) {
      unawaited(_localMutations.close());
    }
  }

  @override
  Stream<Result<List<AgentCashTransfer>, String>> watchTransfers() {
    final agentId = (_effectiveAgentId != null && _effectiveAgentId.isNotEmpty)
        ? _effectiveAgentId
        : _client.auth.currentUser?.id;
    if (agentId == null) {
      return Stream.value(const Success(<AgentCashTransfer>[]));
    }
    return SupabasePaginatedQuery.watchPaginatedCollection<AgentCashTransfer>(
      client: _client,
      channelPrefix: 'agent-cash-transfers',
      table: _table,
      filterColumn: 'agent_id',
      filterValue: agentId,
      localMutations: _localMutations.stream,
      fetchAll: () => SupabasePaginatedQuery.fetchAllPages<AgentCashTransfer>(
        fetchPage: (from, to) => _client
            .from(_table)
            .select()
            .eq('agent_id', agentId)
            .order('transferred_on', ascending: false)
            .order('id', ascending: false)
            .range(from, to),
        fromJson: AgentCashTransfer.fromJson,
      ),
    );
  }

  @override
  Future<Result<void, String>> saveTransfer(AgentCashTransfer transfer) async {
    try {
      final row = transfer.toJson()
        ..remove('created_at')
        ..remove('updated_at')
        ..['agent_id'] = _agentId
        ..['transferred_on'] = transfer.transferredOn.toDateOnlyString();
      await _client.from(_table).upsert(row, onConflict: 'id');
      if (!_localMutations.isClosed) _localMutations.add(null);
      return const Success(null);
    } catch (e) {
      return Failure(SupabaseErrorMapper.describe(e));
    }
  }

  @override
  Future<Result<void, String>> deleteTransfer(String id) async {
    try {
      await _client.from(_table).delete().eq('id', id).eq('agent_id', _agentId);
      if (!_localMutations.isClosed) _localMutations.add(null);
      return const Success(null);
    } catch (e) {
      return Failure(SupabaseErrorMapper.describe(e));
    }
  }
}
