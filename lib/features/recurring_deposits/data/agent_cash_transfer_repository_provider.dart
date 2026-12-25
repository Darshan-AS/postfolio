import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/providers/supabase_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_agent_cash_transfer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/supabase_agent_cash_transfer_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'agent_cash_transfer_repository_provider.g.dart';

/// Resolves the agent cash transfer backend: Demo Mode uses an in-memory fixture;
/// live mode uses the RLS-protected `agent_cash_transfers` table.
@Riverpod(keepAlive: true)
AgentCashTransferRepository agentCashTransferRepository(Ref ref) {
  ref.watch(activeSessionKeyProvider);
  if (ref.watch(demoModeProvider)) {
    final repo = FakeAgentCashTransferRepository();
    ref.onDispose(repo.dispose);
    return repo;
  }
  final repo = SupabaseAgentCashTransferRepository(
    ref.watch(supabaseClientProvider),
    effectiveAgentId: ref.watch(effectiveAgentIdProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
}
