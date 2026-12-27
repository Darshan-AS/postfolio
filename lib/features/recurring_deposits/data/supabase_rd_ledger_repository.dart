import 'dart:async';

import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/row_decoder.dart';
import 'package:postfolio/core/utils/supabase_paginated_query.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_fee_absorption_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_change.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_transaction_model.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase implementation: three fact tables + one cache table, all under RLS.
///
/// Per-account fact streams are realtime subscriptions filtered server-side, so a payment on
/// one RD never triggers a refetch for another. Every fact write goes through one database
/// function ([applyChange]).
class SupabaseRDLedgerRepository
    with SupabaseRepositorySupport
    implements RDLedgerRepository {
  SupabaseRDLedgerRepository(this.supabaseClient, {this.effectiveAgentId});

  @override
  final SupabaseClient supabaseClient;
  @override
  final String? effectiveAgentId;

  /// Summaries this client has just stored. [watchSummaries] expects Realtime to deliver
  /// them and loads the list itself if it does not.
  final _localSummaryWrites =
      StreamController<List<RDLedgerSummary>>.broadcast();

  static const _transactions = SupabaseTables.rdTransactions;
  static const _poDeposits = SupabaseTables.rdPoDeposits;
  static const _feeAbsorptions = SupabaseTables.rdFeeAbsorptions;
  static const _summaries = SupabaseTables.rdLedgerSummary;

  void dispose() {
    if (!_localSummaryWrites.isClosed) {
      unawaited(_localSummaryWrites.close());
    }
  }

  // --- Reads ------------------------------------------------------------------------------

  @override
  Stream<Result<List<RDTransaction>, String>> watchTransactions(String rdId) =>
      supabaseClient
          .from(_transactions)
          .stream(primaryKey: ['id'])
          .eq('rd_id', rdId)
          .mapToResult((rows) => _mapRows(rows, RDTransaction.fromJson));

  @override
  Stream<Result<List<RDPoDeposit>, String>> watchPoDeposits(String rdId) =>
      supabaseClient
          .from(_poDeposits)
          .stream(primaryKey: ['id'])
          .eq('rd_id', rdId)
          .mapToResult((rows) => _mapRows(rows, RDPoDeposit.fromJson));

  @override
  Stream<Result<List<RDFeeAbsorption>, String>> watchFeeAbsorptions(
    String rdId,
  ) => supabaseClient
      .from(_feeAbsorptions)
      .stream(primaryKey: ['rd_id', 'installment_no'])
      .eq('rd_id', rdId)
      .mapToResult((rows) => _mapRows(rows, RDFeeAbsorption.fromJson));

  /// Largest `rd_id IN (...)` list sent in one request (keeps the URL well under limits).
  static const _rdIdChunkSize = 100;

  /// How many id chunks are fetched at the same time.
  static const _chunkConcurrency = 4;

  /// Rows of [table] for [rdIds], read in bounded `IN (...)` chunks and paginated within
  /// each chunk. The cost follows the accounts asked for, not the agent's whole history,
  /// and the same code path serves 3 accounts or 3,000.
  Future<List<T>> _fetchByRdIds<T>({
    required String table,
    required String agentId,
    required List<String> rdIds,
    required List<String> orderBy,
    required T Function(Map<String, dynamic>) fromJson,
    String columns = '*',
  }) async {
    final chunks = <List<String>>[
      for (var i = 0; i < rdIds.length; i += _rdIdChunkSize)
        rdIds.sublist(
          i,
          i + _rdIdChunkSize > rdIds.length ? rdIds.length : i + _rdIdChunkSize,
        ),
    ];
    final rows = <T>[];
    for (var i = 0; i < chunks.length; i += _chunkConcurrency) {
      final wave = chunks.skip(i).take(_chunkConcurrency);
      final results = await Future.wait([
        for (final chunk in wave)
          SupabasePaginatedQuery.fetchAllPages<T>(
            fetchPage: (from, to) {
              var query = supabaseClient
                  .from(table)
                  .select(columns)
                  .eq('agent_id', agentId)
                  .inFilter('rd_id', chunk)
                  .order(orderBy.first, ascending: true);
              for (final column in orderBy.skip(1)) {
                query = query.order(column, ascending: true);
              }
              return query.range(from, to);
            },
            fromJson: fromJson,
          ),
      ]);
      for (final result in results) {
        rows.addAll(result);
      }
    }
    return rows;
  }

  @override
  Future<Result<Map<String, RDRawFactsBundle>, String>> fetchRawFactsForRds(
    List<String> rdIds,
  ) {
    if (rdIds.isEmpty) {
      return Future.value(const Success(<String, RDRawFactsBundle>{}));
    }
    return guardSupabaseCall(() async {
      final currentAgentId = agentId;
      final ids = rdIds.toSet().toList(growable: false);

      final (transactions, poDeposits, absorptions) = await (
        _fetchByRdIds<RDTransaction>(
          table: _transactions,
          agentId: currentAgentId,
          rdIds: ids,
          orderBy: const ['paid_date', 'id'],
          fromJson: RDTransaction.fromJson,
        ),
        _fetchByRdIds<RDPoDeposit>(
          table: _poDeposits,
          agentId: currentAgentId,
          rdIds: ids,
          orderBy: const ['deposited_on', 'id'],
          fromJson: RDPoDeposit.fromJson,
        ),
        _fetchByRdIds<RDFeeAbsorption>(
          table: _feeAbsorptions,
          agentId: currentAgentId,
          rdIds: ids,
          orderBy: const ['rd_id', 'installment_no'],
          fromJson: RDFeeAbsorption.fromJson,
        ),
      ).wait;

      final txsByRd = <String, List<RDTransaction>>{};
      for (final tx in transactions) {
        (txsByRd[tx.rdId] ??= <RDTransaction>[]).add(tx);
      }
      final posByRd = <String, List<RDPoDeposit>>{};
      for (final po in poDeposits) {
        (posByRd[po.rdId] ??= <RDPoDeposit>[]).add(po);
      }
      final absByRd = <String, List<RDFeeAbsorption>>{};
      for (final abs in absorptions) {
        (absByRd[abs.rdId] ??= <RDFeeAbsorption>[]).add(abs);
      }

      return {
        for (final id in ids)
          id: (
            transactions: txsByRd[id] ?? const <RDTransaction>[],
            poDeposits: posByRd[id] ?? const <RDPoDeposit>[],
            absorptions: absByRd[id] ?? const <RDFeeAbsorption>[],
          ),
      };
    });
  }

  @override
  Stream<Result<List<RDLedgerSummary>, String>> watchSummaries() {
    final currentAgentId = agentIdOrNull;
    if (currentAgentId == null) {
      return Stream.value(const Success(<RDLedgerSummary>[]));
    }
    // One row per account, kept current from Realtime rows: a payment on one account must
    // not reload every account's summary.
    return SupabasePaginatedQuery.watchKeyedTable<RDLedgerSummary>(
      client: supabaseClient,
      channelPrefix: 'rd-summaries',
      table: _summaries,
      filterColumn: 'agent_id',
      filterValue: currentAgentId,
      fetchPage: (from, to) => supabaseClient
          .from(_summaries)
          .select()
          .eq('agent_id', currentAgentId)
          .order('rd_id', ascending: true)
          .range(from, to),
      fromJson: RDLedgerSummary.fromJson,
      keyColumn: 'rd_id',
      keyOf: (summary) => summary.rdId,
      writes: _localSummaryWrites.stream,
      // The server stamps `updated_at`; everything else is what was sent.
      shows: (held, written) =>
          held.copyWith(updatedAt: null) == written.copyWith(updatedAt: null),
    );
  }

  @override
  Future<Result<List<RDPoDeposit>, String>> fetchPoDepositsByBatch(
    String batchId,
  ) {
    return guardSupabaseCall(() {
      final currentAgentId = agentId;
      return SupabasePaginatedQuery.fetchAllPages<RDPoDeposit>(
        fetchPage: (from, to) => supabaseClient
            .from(_poDeposits)
            .select()
            .eq('batch_id', batchId)
            .eq('agent_id', currentAgentId)
            .order('id', ascending: true)
            .range(from, to),
        fromJson: RDPoDeposit.fromJson,
      );
    });
  }

  // --- Writes -----------------------------------------------------------------------------

  @override
  Future<Result<void, String>> upsertSummaries(
    List<RDLedgerSummary> summaries,
  ) {
    if (summaries.isEmpty) return Future.value(const Success(null));
    return _guard(() async {
      final currentAgentId = agentId;
      await supabaseClient.from(_summaries).upsert([
        for (final s in summaries)
          _summaryRow(s)..['agent_id'] = currentAgentId,
      ], onConflict: 'rd_id');
      if (!_localSummaryWrites.isClosed) _localSummaryWrites.add(summaries);
    });
  }

  /// One request, one database transaction (`public.apply_rd_ledger_change`): the facts in
  /// [change] and the [summaries] projected from them are stored together or not at all.
  /// The function runs with the caller's privileges, so row-level security applies to every
  /// statement, and it stamps `agent_id` from the session (or authorized `p_agent_id` when
  /// an admin acts on another agent's account) rather than trusting row payloads.
  @override
  Future<Result<void, String>> applyChange(
    RDLedgerChange change, {
    List<RDLedgerSummary> summaries = const [],
  }) {
    if (change.isEmpty && summaries.isEmpty) {
      return Future.value(const Success(null));
    }
    return _guard(() async {
      await supabaseClient.rpc<dynamic>(
        SupabaseRpcs.applyRdLedgerChange,
        params: {
          'p_upsert_transactions': [
            for (final tx in change.upsertTransactions) _transactionRow(tx),
          ],
          'p_delete_transaction_ids': [
            for (final d in change.deleteTransactions) d.transactionId,
          ],
          'p_insert_po_deposits': [
            for (final e in change.insertPoDeposits)
              e.toJson()..remove('created_at'),
          ],
          'p_delete_po_deposit_ids': [
            for (final d in change.deletePoDeposits) d.eventId,
          ],
          'p_upsert_fee_absorptions': [
            for (final a in change.upsertFeeAbsorptions)
              a.toJson()..remove('created_at'),
          ],
          'p_delete_fee_absorptions': [
            for (final d in change.deleteFeeAbsorptions)
              {'rd_id': d.rdId, 'installment_no': d.installmentNo},
          ],
          'p_summaries': [for (final s in summaries) _summaryRow(s)],
          if (isActingAsOther) 'p_agent_id': agentId,
        },
      );
      if (summaries.isNotEmpty && !_localSummaryWrites.isClosed) {
        _localSummaryWrites.add(summaries);
      }
    });
  }

  // --- Helpers ----------------------------------------------------------------------------

  static Map<String, dynamic> _transactionRow(RDTransaction tx) {
    final json = tx.toJson()
      ..remove('created_at')
      ..remove('updated_at');
    // DATE column: strip any time component the generic converter may have produced.
    json['paid_date'] = tx.paidDate.toDateOnlyString();
    return json;
  }

  static Map<String, dynamic> _summaryRow(RDLedgerSummary summary) =>
      summary.toJson()..remove('updated_at');

  static Result<List<T>, String> _mapRows<T>(
    List<Map<String, dynamic>> rows,
    T Function(Map<String, dynamic>) fromJson,
  ) => Success(List<T>.unmodifiableOf(decodeRows(rows, fromJson)));

  static Future<Result<void, String>> _guard(Future<void> Function() op) =>
      guardSupabaseCall(op, fallback: t.errors.ledgerUpdateFailed);
}
