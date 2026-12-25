import 'dart:async';

import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_error_mapper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shared agent-scoping helpers for Supabase repositories that support admin
/// "acting-as" sessions.
mixin SupabaseRepositorySupport {
  /// The underlying Supabase client used by this repository.
  SupabaseClient get supabaseClient;

  /// Optional agent ID override when an admin is acting as another agent.
  String? get effectiveAgentId;

  /// The active agent ID, throwing a [StateError] when unauthenticated.
  String get agentId {
    final resolved = agentIdOrNull;
    if (resolved == null) throw StateError('Agent not authenticated');
    return resolved;
  }

  /// The active agent ID, or `null` when neither overridden nor authenticated.
  String? get agentIdOrNull {
    final override = effectiveAgentId;
    if (override != null && override.isNotEmpty) return override;
    return supabaseClient.auth.currentUser?.id;
  }

  /// Whether this repository is scoped to an agent other than the signed-in
  /// user.
  bool get isActingAsOther {
    final override = effectiveAgentId;
    if (override == null || override.isEmpty) return false;
    final currentUserId = supabaseClient.auth.currentUser?.id;
    return currentUserId == null || override != currentUserId;
  }
}

/// Runs [operation] and maps any thrown error—preserving its [StackTrace]—via
/// [SupabaseErrorMapper.describe].
Future<Result<T, String>> guardSupabaseCall<T>(
  Future<T> Function() operation, {
  String? fallback,
}) async {
  try {
    return Success(await operation());
  } catch (e, st) {
    return Failure(
      SupabaseErrorMapper.describe(e, fallback: fallback, stackTrace: st),
    );
  }
}

/// Runs [operation] returning a [Result] and maps any thrown error—preserving
/// its [StackTrace]—via [SupabaseErrorMapper.describe].
Future<Result<T, String>> guardSupabaseResult<T>(
  Future<Result<T, String>> Function() operation, {
  String? fallback,
}) async {
  try {
    return await operation();
  } catch (e, st) {
    return Failure(
      SupabaseErrorMapper.describe(e, fallback: fallback, stackTrace: st),
    );
  }
}

/// Maps Supabase Realtime streams into [Result] values while catching both
/// upstream stream errors and callback errors with their [StackTrace].
extension SupabaseResultStreamX<T> on Stream<T> {
  /// Synchronously transforms each event with [mapper], converting both thrown
  /// errors and upstream stream errors into sanitized [Failure] events.
  Stream<Result<R, String>> mapToResult<R>(
    Result<R, String> Function(T event) mapper, {
    String? fallback,
  }) {
    return transform(
      StreamTransformer<T, Result<R, String>>.fromHandlers(
        handleData: (event, sink) {
          try {
            sink.add(mapper(event));
          } catch (e, st) {
            sink.add(
              Failure(
                SupabaseErrorMapper.describe(
                  e,
                  fallback: fallback,
                  stackTrace: st,
                ),
              ),
            );
          }
        },
        handleError: (error, stackTrace, sink) {
          sink.add(
            Failure(
              SupabaseErrorMapper.describe(
                error,
                fallback: fallback,
                stackTrace: stackTrace,
              ),
            ),
          );
        },
      ),
    );
  }

  /// Asynchronously transforms each event with [mapper], converting both thrown
  /// errors and upstream stream errors into sanitized [Failure] events.
  Stream<Result<R, String>> asyncMapToResult<R>(
    Future<Result<R, String>> Function(T event) mapper, {
    String? fallback,
  }) {
    return asyncMap(
      (event) => guardSupabaseResult(() => mapper(event), fallback: fallback),
    ).transform(
      StreamTransformer<Result<R, String>, Result<R, String>>.fromHandlers(
        handleError: (error, stackTrace, sink) {
          sink.add(
            Failure(
              SupabaseErrorMapper.describe(
                error,
                fallback: fallback,
                stackTrace: stackTrace,
              ),
            ),
          );
        },
      ),
    );
  }
}
