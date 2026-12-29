import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/supabase_provider.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/row_decoder.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/features/admin/domain/acting_as_state.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'admin_repository.g.dart';

abstract class AdminRepository {
  Future<Result<bool, String>> isCurrentUserAdmin();

  Future<Result<List<AgentProfile>, String>> listAgents();

  Future<Result<void, String>> logActingAsEvent({
    required String targetAgentId,
    required ActingAsAuditAction action,
  });
}

class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<bool, String>> isCurrentUserAdmin() {
    return guardSupabaseCall(() async {
      final Object? result = await _client.rpc<dynamic>(SupabaseRpcs.isAdmin);
      return result == true;
    });
  }

  @override
  Future<Result<List<AgentProfile>, String>> listAgents() {
    return guardSupabaseCall(() async {
      final Object? raw = await _client.rpc<dynamic>(
        SupabaseRpcs.listAgentsForAdmin,
      );
      if (raw case final List<Object?> items) {
        final rows = <Map<String, dynamic>>[
          for (final item in items)
            if (item is Map)
              Map<String, dynamic>.from(item)
            else
              throw const FormatException('Invalid agent profile row'),
        ];
        return List<AgentProfile>.unmodifiableOf(
          decodeRows(rows, AgentProfile.fromJson),
        );
      }
      throw const FormatException(
        'Unexpected response from list_agents_for_admin',
      );
    });
  }

  @override
  Future<Result<void, String>> logActingAsEvent({
    required String targetAgentId,
    required ActingAsAuditAction action,
  }) {
    return guardSupabaseCall(() async {
      await _client.rpc<dynamic>(
        SupabaseRpcs.logAdminActingAsEvent,
        params: {
          'p_target_agent_id': targetAgentId,
          'p_action': action.wireValue,
        },
      );
    });
  }
}

typedef ActingAsAuditRecord = ({
  String targetAgentId,
  ActingAsAuditAction action,
});

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({
    this.isAdmin = false,
    List<AgentProfile> agents = const [],
    this.isAdminError,
    this.transientIsAdminFailures = 0,
    this.listAgentsError,
    this.logEventError,
  }) : agents = List<AgentProfile>.of(agents);

  bool isAdmin;
  List<AgentProfile> agents;
  String? isAdminError;
  int transientIsAdminFailures;
  int isAdminCallCount = 0;
  String? listAgentsError;
  String? logEventError;
  final List<ActingAsAuditRecord> loggedEvents = [];

  @override
  Future<Result<bool, String>> isCurrentUserAdmin() async {
    isAdminCallCount++;
    if (transientIsAdminFailures > 0) {
      transientIsAdminFailures--;
      return Failure(isAdminError ?? 'Transient RPC error');
    }
    if (isAdminError != null) return Failure(isAdminError!);
    return Success(isAdmin);
  }

  @override
  Future<Result<List<AgentProfile>, String>> listAgents() async {
    if (listAgentsError != null) return Failure(listAgentsError!);
    return Success(List<AgentProfile>.unmodifiableOf(agents));
  }

  @override
  Future<Result<void, String>> logActingAsEvent({
    required String targetAgentId,
    required ActingAsAuditAction action,
  }) async {
    if (logEventError != null) return Failure(logEventError!);
    loggedEvents.add((targetAgentId: targetAgentId, action: action));
    return const Success(null);
  }
}

@riverpod
AdminRepository adminRepository(Ref ref) {
  if (ref.watch(demoModeProvider)) {
    return FakeAdminRepository(isAdmin: false);
  }
  return SupabaseAdminRepository(ref.watch(supabaseClientProvider));
}
