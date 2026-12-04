import 'dart:async';

import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/mocks/demo_data_source_provider.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/providers/supabase_provider.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/one_time_deposits/data/supabase_one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'one_time_deposit_repository.g.dart';

abstract class OneTimeDepositRepository {
  Stream<Result<List<OneTimeDeposit>, String>> watchOneTimeDeposits();
  Stream<Result<OneTimeDeposit, String>> watchOneTimeDepositById(String id);
  Future<Result<void, String>> createOneTimeDeposit(OneTimeDeposit deposit);
  Future<Result<void, String>> updateOneTimeDeposit(OneTimeDeposit deposit);
  Future<Result<void, String>> updateDepositStatus(
    String id,
    OneTimeDepositStatus status, {
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  });
  Future<Result<void, String>> deleteOneTimeDeposit(String id);
  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  );
  Future<Result<void, String>> deleteDepositExtension(
    String accountId,
    String extensionId,
  );
}

class FakeOneTimeDepositRepository implements OneTimeDepositRepository {
  FakeOneTimeDepositRepository({
    List<OneTimeDeposit>? deposits,
    this.delay = const Duration(milliseconds: 500),
  }) : _deposits = [...(deposits ?? FakeDataSource().oneTimeDeposits)];

  final Duration delay;

  final _controller =
      StreamController<Result<List<OneTimeDeposit>, String>>.broadcast();

  final List<OneTimeDeposit> _deposits;

  List<OneTimeDeposit> get deposits => List.unmodifiable(_deposits);

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(Success([..._deposits]));
    }
  }

  @override
  Stream<Result<List<OneTimeDeposit>, String>> watchOneTimeDeposits() async* {
    yield Success([..._deposits]);
    yield* _controller.stream;
  }

  @override
  Stream<Result<OneTimeDeposit, String>> watchOneTimeDepositById(
    String id,
  ) async* {
    final deposit = _deposits.where((d) => d.id == id).firstOrNull;
    if (deposit != null) {
      yield Success(deposit);
    } else {
      yield Failure(t.errors.oneTimeDepositNotFound);
    }

    yield* _controller.stream.map((result) {
      return switch (result) {
        Success(value: final deposits) => () {
          final d = deposits.where((d) => d.id == id).firstOrNull;
          if (d != null) {
            return Success<OneTimeDeposit, String>(d);
          }
          return Failure<OneTimeDeposit, String>(
            t.errors.oneTimeDepositNotFound,
          );
        }(),
        Failure(error: final error) => Failure(error),
      };
    });
  }

  @override
  Future<Result<void, String>> createOneTimeDeposit(
    OneTimeDeposit deposit,
  ) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    final newDeposit = deposit.copyWith(
      id: deposit.id.isEmpty ? const Uuid().v7() : deposit.id,
    );
    _deposits.add(newDeposit);
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void, String>> updateOneTimeDeposit(
    OneTimeDeposit deposit,
  ) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    final index = _deposits.indexWhere((d) => d.id == deposit.id);
    if (index != -1) {
      final existing = _deposits[index];
      _deposits[index] = deposit.copyWith(
        extensions: deposit.extensions.isEmpty
            ? existing.extensions
            : deposit.extensions,
      );
      _emit();
      return const Success(null);
    }
    return Failure(t.errors.oneTimeDepositNotFound);
  }

  @override
  Future<Result<void, String>> updateDepositStatus(
    String id,
    OneTimeDepositStatus status, {
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    final index = _deposits.indexWhere((d) => d.id == id);
    if (index != -1) {
      final isClosing = status == OneTimeDepositStatus.closed;
      _deposits[index] = _deposits[index].copyWith(
        status: status,
        closedAt: isClosing ? closedAt?.toDateOnly() : null,
        closureReason: isClosing ? closureReason : null,
        closureNotes: isClosing ? closureNotes : null,
      );
      _emit();
      return const Success(null);
    }
    return Failure(t.errors.oneTimeDepositNotFound);
  }

  @override
  Future<Result<void, String>> deleteOneTimeDeposit(String id) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    final initialLength = _deposits.length;
    _deposits.removeWhere((d) => d.id == id);
    if (_deposits.length < initialLength) {
      _emit();
      return const Success(null);
    }
    return Failure(t.errors.oneTimeDepositNotFound);
  }

  @override
  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  ) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    final index = _deposits.indexWhere((d) => d.id == accountId);
    if (index == -1) return Failure(t.errors.oneTimeDepositNotFound);
    final existing = _deposits[index];
    final normalized = extension.copyWith(
      id: extension.id.isEmpty ? const Uuid().v7() : extension.id,
      extendedFromDate: extension.extendedFromDate.toDateOnly(),
    );
    final updated = [
      for (final e in existing.extensions)
        if (e.id != normalized.id && e.extensionNo != normalized.extensionNo) e,
      normalized,
    ]..sort((a, b) => a.extensionNo.compareTo(b.extensionNo));
    _deposits[index] = existing.copyWith(extensions: updated);
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void, String>> deleteDepositExtension(
    String accountId,
    String extensionId,
  ) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    final index = _deposits.indexWhere((d) => d.id == accountId);
    if (index == -1) return Failure(t.errors.oneTimeDepositNotFound);
    final existing = _deposits[index];
    final updated = existing.extensions
        .where((e) => e.id != extensionId)
        .toList();
    if (updated.length == existing.extensions.length) {
      return Failure(t.errors.recordNotFound);
    }
    _deposits[index] = existing.copyWith(extensions: updated);
    _emit();
    return const Success(null);
  }

  void dispose() {
    _controller.close();
  }
}

@riverpod
OneTimeDepositRepository oneTimeDepositRepository(Ref ref) {
  if (ref.watch(demoModeProvider)) {
    final source = ref.watch(demoDataSourceProvider);
    final repo = FakeOneTimeDepositRepository(deposits: source.oneTimeDeposits);
    ref.onDispose(repo.dispose);
    return repo;
  }
  final repo = SupabaseOneTimeDepositRepository(
    ref.watch(supabaseClientProvider),
    effectiveAgentId: ref.watch(effectiveAgentIdProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
}
