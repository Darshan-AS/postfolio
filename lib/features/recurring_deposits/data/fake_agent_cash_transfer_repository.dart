import 'dart:async';

import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';

/// Deterministic in-memory [AgentCashTransferRepository] for Demo Mode and tests.
class FakeAgentCashTransferRepository implements AgentCashTransferRepository {
  FakeAgentCashTransferRepository({
    Iterable<AgentCashTransfer> initial = const [],
  }) {
    for (final t in initial) {
      _items[t.id] = t;
    }
  }

  final Map<String, AgentCashTransfer> _items = {};
  final _changes = StreamController<List<AgentCashTransfer>>.broadcast();

  List<AgentCashTransfer> _snapshot() =>
      List<AgentCashTransfer>.unmodifiableOf(_items.values);

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(_snapshot());
    }
  }

  void dispose() {
    if (!_changes.isClosed) {
      unawaited(_changes.close());
    }
  }

  @override
  Stream<Result<List<AgentCashTransfer>, String>> watchTransfers() async* {
    yield Success(_snapshot());
    await for (final list in _changes.stream) {
      yield Success(list);
    }
  }

  @override
  Future<Result<void, String>> saveTransfer(AgentCashTransfer transfer) async {
    _items[transfer.id] = transfer;
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void, String>> deleteTransfer(String id) async {
    _items.remove(id);
    _emit();
    return const Success(null);
  }
}
