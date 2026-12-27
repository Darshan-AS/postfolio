import 'dart:async';

import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/mocks/demo_data_source_provider.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/providers/supabase_provider.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/supabase_recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'recurring_deposit_repository.g.dart';

abstract class RecurringDepositRepository {
  Stream<Result<List<RecurringDeposit>, String>> watchRecurringDeposits();
  Stream<Result<RecurringDeposit, String>> watchRecurringDepositById(String id);
  Future<Result<void, String>> saveRecurringDeposit(RecurringDeposit deposit);
  Future<Result<void, String>> updateDepositStatus(
    String id,
    RecurringDepositStatus status, {
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  });
  Future<Result<void, String>> deleteRecurringDeposit(String id);
  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  );
  Future<Result<void, String>> deleteDepositExtension(
    String accountId,
    String extensionId,
  );
}

/// In-memory deposits store for demo mode and tests. Ledger facts live in
/// `FakeRDLedgerRepository`; this class only knows about deposits.
class FakeRecurringDepositRepository implements RecurringDepositRepository {
  FakeRecurringDepositRepository({List<RecurringDeposit>? deposits})
    : _deposits = [...(deposits ?? FakeDataSource().recurringDeposits)];

  final List<RecurringDeposit> _deposits;
  final _controller =
      StreamController<Result<List<RecurringDeposit>, String>>.broadcast();

  /// Hook for tests that need the "financial terms locked" rule to apply.
  bool Function(String rdId) hasLedgerActivity = (_) => false;

  List<RecurringDeposit> get deposits => List.unmodifiableOf(_deposits);

  void _emit() {
    if (!_controller.isClosed) _controller.add(Success([..._deposits]));
  }

  void dispose() => _controller.close();

  @override
  Stream<Result<List<RecurringDeposit>, String>>
  watchRecurringDeposits() async* {
    yield Success([..._deposits]);
    yield* _controller.stream;
  }

  @override
  Stream<Result<RecurringDeposit, String>> watchRecurringDepositById(
    String id,
  ) async* {
    Result<RecurringDeposit, String> lookup(List<RecurringDeposit> list) {
      final d = list.where((d) => d.id == id).firstOrNull;
      return d == null
          ? Failure(t.errors.recurringDepositNotFound)
          : Success(d);
    }

    yield lookup(_deposits);
    yield* _controller.stream.map(
      (r) => switch (r) {
        Success(value: final list) => lookup(list),
        Failure(error: final e) => Failure<RecurringDeposit, String>(e),
      },
    );
  }

  @override
  Future<Result<void, String>> saveRecurringDeposit(
    RecurringDeposit deposit,
  ) async {
    final index = _deposits.indexWhere((d) => d.id == deposit.id);
    if (index == -1) {
      _deposits.add(
        deposit.copyWith(
          id: deposit.id.isEmpty ? const Uuid().v7() : deposit.id,
        ),
      );
    } else {
      final validation = RecurringDeposit.validateUpdate(
        existing: _deposits[index],
        updated: deposit,
        hasPayments: hasLedgerActivity(deposit.id),
      );
      if (validation case Failure(error: final err)) return Failure(err);
      _deposits[index] = deposit;
    }
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void, String>> updateDepositStatus(
    String id,
    RecurringDepositStatus status, {
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) async {
    final index = _deposits.indexWhere((d) => d.id == id);
    if (index == -1) return Failure(t.errors.recurringDepositNotFound);
    final existing = _deposits[index];
    _deposits[index] = switch (status) {
      RecurringDepositStatus.active => existing.copyWith(
        status: status,
        discontinuedAt: null,
        closedAt: null,
        closureReason: null,
        closureNotes: null,
      ),
      RecurringDepositStatus.discontinued => existing.copyWith(
        status: status,
        discontinuedAt: discontinuedAt?.toDateOnly(),
        closedAt: null,
        closureReason: null,
        closureNotes: null,
      ),
      RecurringDepositStatus.closed => existing.copyWith(
        status: status,
        discontinuedAt: discontinuedAt?.toDateOnly() ?? existing.discontinuedAt,
        closedAt: closedAt?.toDateOnly(),
        closureReason: closureReason,
        closureNotes: closureNotes,
      ),
    };
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void, String>> deleteRecurringDeposit(String id) async {
    if (hasLedgerActivity(id)) {
      return Failure(t.errors.linkedRecordsDeleteBlocked);
    }
    final before = _deposits.length;
    _deposits.removeWhere((d) => d.id == id);
    if (_deposits.length == before) {
      return Failure(t.errors.recurringDepositNotFound);
    }
    _emit();
    return const Success(null);
  }

  @override
  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  ) async {
    final index = _deposits.indexWhere((d) => d.id == accountId);
    if (index == -1) return Failure(t.errors.recurringDepositNotFound);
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
    final index = _deposits.indexWhere((d) => d.id == accountId);
    if (index == -1) return Failure(t.errors.recurringDepositNotFound);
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
}

@riverpod
RecurringDepositRepository recurringDepositRepository(Ref ref) {
  if (ref.watch(demoModeProvider)) {
    final source = ref.watch(demoDataSourceProvider);
    final repo =
        FakeRecurringDepositRepository(deposits: source.recurringDeposits)
          ..hasLedgerActivity = (rdId) {
            final ledger = ref.read(rdLedgerRepositoryProvider);
            return ledger is FakeRDLedgerRepository &&
                (ledger.transactionsOf(rdId).isNotEmpty ||
                    ledger.poDepositsOf(rdId).isNotEmpty ||
                    ledger.absorptionsOf(rdId).isNotEmpty);
          };
    ref.onDispose(repo.dispose);
    return repo;
  }
  final repo = SupabaseRecurringDepositRepository(
    ref.watch(supabaseClientProvider),
    effectiveAgentId: ref.watch(effectiveAgentIdProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
}
