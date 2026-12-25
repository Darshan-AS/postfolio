import 'dart:collection';

import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_summary.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'rd_custody_controller.g.dart';

/// Live stream of the agent's custody transfers, sorted newest first.
@riverpod
Stream<UnmodifiableListView<AgentCashTransfer>> agentCashTransfers(Ref ref) {
  ref.watch(activeSessionKeyProvider);
  final repo = ref.watch(agentCashTransferRepositoryProvider);
  return repo.watchTransfers().map((result) {
    return switch (result) {
      Failure(:final error) => throw Exception(error),
      Success(:final value) => UnmodifiableListView(
        [...value]..sort((a, b) {
          final byDay = b.transferredOn.compareTo(a.transferredOn);
          if (byDay != 0) return byDay;
          if (a.createdAt != null && b.createdAt != null) {
            final byCreated = b.createdAt!.compareTo(a.createdAt!);
            if (byCreated != 0) return byCreated;
          }
          return b.id.compareTo(a.id);
        }),
      ),
    };
  });
}

/// Live agent-wide physical custody split (`Cash bag`, `In bank`, `Cheques`) derived purely
/// from per-RD ledger summaries (including cross-funding deltas) and custody transfers.
@riverpod
RDCustodySummary rdCustodySummary(Ref ref) {
  final summaries = ref.watch(rdLedgerSummariesProvider).value ?? const {};
  final transfers =
      ref.watch(agentCashTransfersProvider).value ??
      const <AgentCashTransfer>[];
  return RDCustodySummary.compute(
    summaries: summaries.values,
    transfers: transfers,
  );
}

/// Write controller for creating, editing, and deleting agent custody transfers.
@Riverpod(keepAlive: true)
class AgentCashTransferController extends _$AgentCashTransferController {
  @override
  AsyncValue<void> build() {
    ref.watch(activeSessionKeyProvider);
    return const AsyncData(null);
  }

  Future<Result<AgentCashTransfer, String>> saveTransfer({
    String? id,
    required RDCustodyBucket fromBucket,
    required RDCustodyBucket toBucket,
    required double amount,
    DateTime? transferredOn,
    String? notes,
  }) async {
    final created = AgentCashTransfer.create(
      id: id ?? const Uuid().v7(),
      fromBucket: fromBucket,
      toBucket: toBucket,
      amount: amount,
      transferredOn: transferredOn ?? ref.read(clockProvider)(),
      notes: notes,
    );
    switch (created) {
      case Failure(:final error):
        return Failure(error);
      case Success(value: final transfer):
        state = const AsyncLoading();
        final repo = ref.read(agentCashTransferRepositoryProvider);
        final written = await repo.saveTransfer(transfer);
        if (!ref.mounted) return const Failure('');
        state = const AsyncData(null);
        return switch (written) {
          Failure(:final error) => Failure(error),
          Success() => Success(transfer),
        };
    }
  }

  Future<Result<void, String>> deleteTransfer(String id) async {
    state = const AsyncLoading();
    final repo = ref.read(agentCashTransferRepositoryProvider);
    final result = await repo.deleteTransfer(id);
    if (!ref.mounted) return const Failure('');
    state = const AsyncData(null);
    return result;
  }
}
