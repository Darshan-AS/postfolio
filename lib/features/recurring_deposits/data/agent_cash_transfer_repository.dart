import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';

/// Persistence contract for agent-level custody transfers (`agent_cash_transfers`).
abstract class AgentCashTransferRepository {
  Stream<Result<List<AgentCashTransfer>, String>> watchTransfers();

  Future<Result<void, String>> saveTransfer(AgentCashTransfer transfer);

  Future<Result<void, String>> deleteTransfer(String id);
}
