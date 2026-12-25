import 'dart:collection';

import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_search_criteria.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_facts.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projector.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';

import 'package:uuid/uuid.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';

part 'recurring_deposits_controller.g.dart';

@Riverpod(keepAlive: true)
class RecurringListCriteria extends _$RecurringListCriteria {
  @override
  RDSearchCriteria build() {
    ref.watch(activeSessionKeyProvider);
    final storage = ref.watch(storageServiceProvider);
    const defaults = RDSearchCriteria();
    return defaults.copyWith(
      sortField:
          storage.getRDSortField(RDSortField.values) ?? defaults.sortField,
      sortDirection: storage.getRDSortDirection() ?? defaults.sortDirection,
      statusFilters: storage.getRDStatusFilters() ?? defaults.statusFilters,
      urgencyFilters: storage.getRDUrgencyFilters() ?? defaults.urgencyFilters,
    );
  }

  void updateSearch(String query) => state = state.copyWith(searchQuery: query);

  void updateSortField(RDSortField field) {
    state = state.copyWith(sortField: field);
    ref.read(storageServiceProvider).setRDSortField(field);
  }

  void updateSortDirection(SortDirection direction) {
    state = state.copyWith(sortDirection: direction);
    ref.read(storageServiceProvider).setRDSortDirection(direction);
  }

  void toggleFilter(RecurringDepositStatus status) {
    final newFilters = state.statusFilters.contains(status)
        ? state.statusFilters.where((s) => s != status).toList()
        : [...state.statusFilters, status];

    state = state.copyWith(statusFilters: newFilters);
    ref.read(storageServiceProvider).setRDStatusFilters(newFilters);
  }

  void toggleUrgencyFilter(MaturityUrgency urgency) {
    final newFilters = state.urgencyFilters.contains(urgency)
        ? state.urgencyFilters.where((u) => u != urgency).toList()
        : [...state.urgencyFilters, urgency];

    state = state.copyWith(urgencyFilters: newFilters);
    ref.read(storageServiceProvider).setRDUrgencyFilters(newFilters);
  }

  void clearSort() {
    state = state.copyWith(
      sortField: RDSortField.serialNo,
      sortDirection: SortDirection.asc,
    );
    ref.read(storageServiceProvider).setRDSortField(RDSortField.serialNo);
    ref.read(storageServiceProvider).setRDSortDirection(SortDirection.asc);
  }

  void clearAll() {
    const defaults = RDSearchCriteria();
    state = defaults;
    final storage = ref.read(storageServiceProvider);
    storage.setRDSortField(defaults.sortField);
    storage.setRDSortDirection(defaults.sortDirection);
    storage.setRDStatusFilters(defaults.statusFilters);
    storage.setRDUrgencyFilters(defaults.urgencyFilters);
  }

  void clearFilters() {
    const defaultStatuses = [
      RecurringDepositStatus.active,
      RecurringDepositStatus.discontinued,
    ];
    state = state.copyWith(
      statusFilters: defaultStatuses,
      urgencyFilters: const [],
    );
    ref.read(storageServiceProvider).setRDStatusFilters(defaultStatuses);
    ref.read(storageServiceProvider).setRDUrgencyFilters([]);
  }

  /// Atomically applies an in-memory filter preset (clearing search) for Dashboard jumps
  /// without overwriting persisted SharedPreferences filters.
  void applyPreset({
    List<RecurringDepositStatus> statusFilters = const [
      RecurringDepositStatus.active,
      RecurringDepositStatus.discontinued,
    ],
    List<MaturityUrgency> urgencyFilters = const [],
  }) {
    state = state.copyWith(
      searchQuery: '',
      statusFilters: statusFilters,
      urgencyFilters: urgencyFilters,
    );
  }
}

@riverpod
Future<UnmodifiableListView<RecurringDeposit>> filteredRecurringDeposits(
  Ref ref,
) async {
  final criteria = ref.watch(recurringListCriteriaProvider);
  final depositsFuture = ref.watch(recurringDepositsControllerProvider.future);
  final liveCustomers = ref.watch(customersControllerProvider).value;
  final today = criteria.urgencyFilters.isNotEmpty
      ? ref.watch(currentDateProvider)
      : null;

  final asyncDeposits = await depositsFuture;
  if (!ref.mounted) return UnmodifiableListView(const []);

  final Map<String, String> customerMap;
  if (liveCustomers != null) {
    customerMap = {for (final c in liveCustomers) c.id: c.name};
  } else if (asyncDeposits.any((d) => d.customerName == null)) {
    final asyncCustomers = await ref.watch(customersControllerProvider.future);
    if (!ref.mounted) return UnmodifiableListView(const []);
    customerMap = {for (final c in asyncCustomers) c.id: c.name};
  } else {
    customerMap = const {};
  }

  var result = customerMap.isNotEmpty
      ? asyncDeposits.map((d) {
          final liveName = customerMap[d.customerId];
          return (liveName != null && liveName != d.customerName)
              ? d.copyWith(customerName: liveName)
              : d;
        }).toList()
      : asyncDeposits.toList();

  // Filters
  if (criteria.statusFilters.isNotEmpty) {
    result = result
        .where((d) => criteria.statusFilters.contains(d.status))
        .toList();
  }

  if (today != null) {
    result = result
        .where(
          (d) => criteria.urgencyFilters.contains(d.maturityUrgencyAt(today)),
        )
        .toList();
  }

  // Search
  if (criteria.searchQuery.isNotEmpty) {
    final query = criteria.searchQuery.toLowerCase().trim();
    result = result.where((d) {
      final customerName =
          (d.customerName ?? customerMap[d.customerId])?.toLowerCase() ?? '';
      return (d.accountNo?.toLowerCase().contains(query) ?? false) ||
          customerName.contains(query) ||
          d.schemeType.displayName.toLowerCase().contains(query) ||
          (d.serialNo?.toLowerCase().contains(query) ?? false) ||
          (d.notes?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  // Sort
  final isAsc = criteria.sortDirection.isAscending;
  switch (criteria.sortField) {
    case RDSortField.serialNo:
      result.sort((a, b) {
        final comparison = RecurringDeposit.defaultCompare(a, b);
        return isAsc ? comparison : -comparison;
      });
      break;
    case RDSortField.startDate:
      result.sort((a, b) {
        final comp = a.startDate.compareTo(b.startDate);
        return isAsc ? comp : -comp;
      });
      break;
    case RDSortField.amount:
      result.sort((a, b) {
        final comp = a.installmentAmount.compareTo(b.installmentAmount);
        return isAsc ? comp : -comp;
      });
      break;
    case RDSortField.maturityDate:
      result.sort((a, b) {
        final comp = a.maturityDate.compareTo(b.maturityDate);
        return isAsc ? comp : -comp;
      });
      break;
    case RDSortField.name:
      result.sort((a, b) {
        final nameA =
            (a.customerName ?? customerMap[a.customerId])?.toLowerCase() ?? '';
        final nameB =
            (b.customerName ?? customerMap[b.customerId])?.toLowerCase() ?? '';
        final comp = nameA.compareTo(nameB);
        return isAsc ? comp : -comp;
      });
      break;
  }

  return UnmodifiableListView(result);
}

@riverpod
class RecurringDepositsController extends _$RecurringDepositsController {
  @override
  Stream<UnmodifiableListView<RecurringDeposit>> build() {
    return _watchRecurringDeposits();
  }

  Stream<UnmodifiableListView<RecurringDeposit>> _watchRecurringDeposits() {
    ref.watch(activeSessionKeyProvider);
    final repository = ref.watch(recurringDepositRepositoryProvider);
    return repository.watchRecurringDeposits().map((result) {
      return switch (result) {
        Success(value: final deposits) => UnmodifiableListView(deposits),
        Failure(error: final error) => throw Exception(error),
      };
    });
  }

  Future<Result<void, String>> saveRecurringDeposit({
    String? id,
    String? serialNo,
    String? accountNo,
    required String installmentAmount,
    required String customerId,
    required RecurringSchemeType schemeType,
    required DateTime startDate,
    int? termYears,
    int? termMonths,
    String? interestRate,
    RecurringDepositStatus status = RecurringDepositStatus.active,
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    List<Nominee> nominees = const [],
    String initialPaidInstallments = '0',
    String openingReceivable = '0',
  }) async {
    final link = ref.keepAlive();
    try {
      final depositId = id ?? const Uuid().v7();
      final postalRateService = ref.read(postalRateServiceProvider);
      final repository = ref.read(recurringDepositRepositoryProvider);

      // Load the stored account before creating the candidate so edits pass
      // loaded extensions into `RecurringDeposit.create` for totalMonths validation.
      RecurringDeposit? existing;
      if (id != null) {
        existing = state.value?.where((d) => d.id == id).firstOrNull;
        if (existing == null) {
          switch (await repository.watchRecurringDepositById(id).first) {
            case Success(value: final found):
              existing = found;
            case Failure(:final error):
              return Failure(error);
          }
        }
      }

      final amount = double.tryParse(installmentAmount.trim()) ?? 0.0;
      final rate = interestRate != null
          ? double.tryParse(interestRate.trim())
          : null;
      final initialPaid = int.tryParse(initialPaidInstallments.trim()) ?? 0;
      final openingReceivableAmount =
          double.tryParse(openingReceivable.trim()) ?? 0.0;

      final createResult = RecurringDeposit.create(
        id: depositId,
        serialNo: serialNo,
        accountNo: accountNo,
        installmentAmount: amount,
        termYears: termYears,
        termMonths: termMonths,
        interestRate: rate,
        customerId: customerId,
        schemeType: schemeType,
        status: status,
        discontinuedAt: discontinuedAt,
        closedAt: closedAt,
        closureReason: closureReason,
        closureNotes: closureNotes,
        notes: notes,
        startDate: startDate,
        nominees: nominees,
        extensions: existing?.extensions ?? const [],
        postalRateService: postalRateService,
        initialPaidInstallments: initialPaid,
        openingReceivable: openingReceivableAmount,
      );

      final RecurringDeposit deposit;
      switch (createResult) {
        case Failure(error: final err):
          return Failure(err);
        case Success(value: final d):
          deposit = d;
      }

      // An edit must be checked against the stored account. Every branch that cannot
      // establish "this change is allowed" refuses the save rather than letting it through.
      var termsChangedOnExisting = false;
      if (existing != null) {
        termsChangedOnExisting = RecurringDeposit.financialTermsChanged(
          existing: existing,
          updated: deposit,
        );
        // Only a terms change needs the ledger; metadata edits never depend on reading it.
        if (termsChangedOnExisting) {
          if (existing.isExtended &&
              RecurringDeposit.extensionCoupledTermsChanged(
                existing: existing,
                updated: deposit,
              )) {
            return Failure(t.lifecycle.extensions.rdBaseTermsLocked);
          }
          final bool isLocked;
          switch (await _hasLedgerActivity(existing)) {
            case Success(:final value):
              isLocked = value;
            case Failure():
              return Failure(
                t.recurringDeposits.fields.financialTermsUnverified,
              );
          }
          final lockCheck = RecurringDeposit.validateUpdate(
            existing: existing,
            updated: deposit,
            hasPayments: isLocked,
          );
          if (lockCheck case Failure(error: final err)) {
            return Failure(err);
          }
        }
      }

      final saveResult = await repository.saveRecurringDeposit(deposit);
      if (saveResult case Success() when termsChangedOnExisting) {
        // Pass the saved deposit directly instead of reading from the Realtime stream,
        // which may still hold the pre-edit `initialPaidInstallments` / terms.
        await ref.read(rDLedgerControllerProvider.notifier).rebuildSummaries([
          deposit,
        ]);
      }
      return saveResult;
    } finally {
      link.close();
    }
  }

  /// Whether [deposit] has any ledger fact, from one direct read. A failed read is returned
  /// as a `Failure` — the caller must not treat "unknown" as "no activity".
  Future<Result<bool, String>> _hasLedgerActivity(
    RecurringDeposit deposit,
  ) async {
    final raw = await ref.read(rdLedgerRepositoryProvider).fetchRawFactsForRds([
      deposit.id,
    ]);
    return switch (raw) {
      Failure(:final error) => Failure(error),
      Success(value: final bundles) => Success(
        RDLedgerFacts(
          deposit: deposit,
          transactions: bundles[deposit.id]?.transactions ?? const [],
          poDeposits: bundles[deposit.id]?.poDeposits ?? const [],
          absorptions: bundles[deposit.id]?.absorptions ?? const [],
        ).isFinancialTermsLocked,
      ),
    };
  }

  Future<Result<void, String>> deleteRecurringDeposit(String id) async {
    final repository = ref.read(recurringDepositRepositoryProvider);
    final result = await repository.deleteRecurringDeposit(id);

    return switch (result) {
      Success() => const Success<void, String>(null),
      Failure(error: final err) => Failure<void, String>(err),
    };
  }

  Future<Result<void, String>> toggleDepositStatus(
    String id,
    RecurringDepositStatus newStatus, {
    RecurringDeposit? deposit,
    DateTime? discontinuedAt,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) async {
    final link = ref.keepAlive();
    try {
      final result = await ref
          .read(recurringDepositRepositoryProvider)
          .updateDepositStatus(
            id,
            newStatus,
            discontinuedAt: discontinuedAt,
            closedAt: closedAt,
            closureReason: closureReason,
            closureNotes: closureNotes,
          );
      if (result case Success()) {
        await _refreshLedgerSummary(id);
      }
      return result;
    } finally {
      link.close();
    }
  }

  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  ) async {
    final link = ref.keepAlive();
    try {
      final result = await ref
          .read(recurringDepositRepositoryProvider)
          .saveDepositExtension(accountId, extension);
      if (result case Success()) {
        await _refreshLedgerSummary(accountId);
      }
      return result;
    } finally {
      link.close();
    }
  }

  Future<Result<void, String>> deleteDepositExtension(
    String accountId,
    String extensionId,
  ) async {
    final link = ref.keepAlive();
    try {
      final repository = ref.read(recurringDepositRepositoryProvider);
      RecurringDeposit deposit;
      switch (await repository.watchRecurringDepositById(accountId).first) {
        case Success(value: final found):
          deposit = found;
        case Failure(:final error):
          return Failure(error);
      }
      if (!ref.mounted) {
        return Failure(t.lifecycle.extensions.extensionRemovalUnverified);
      }

      final target = deposit.extensions
          .where((e) => e.id == extensionId)
          .firstOrNull;
      if (target != null && target.rdMode == RDExtensionMode.withDeposits) {
        final shortenedTotalMonths = deposit.totalMonths - target.totalMonths;
        final raw = await ref
            .read(rdLedgerRepositoryProvider)
            .fetchRawFactsForRds([accountId]);
        if (!ref.mounted) {
          return Failure(t.lifecycle.extensions.extensionRemovalUnverified);
        }
        switch (raw) {
          case Failure():
            return Failure(t.lifecycle.extensions.extensionRemovalUnverified);
          case Success(value: final bundles):
            final bundle = bundles[accountId];
            final facts = RDLedgerFacts(
              deposit: deposit,
              transactions: bundle?.transactions ?? const [],
              poDeposits: bundle?.poDeposits ?? const [],
              absorptions: bundle?.absorptions ?? const [],
            );
            final projection = RDLedgerProjector.standard.project(
              facts,
              asOf: ref.read(currentDateProvider),
            );
            if (projection.summary.depositedThroughNo > shortenedTotalMonths ||
                projection.summary.paidThroughNo > shortenedTotalMonths) {
              return Failure(t.lifecycle.extensions.cannotRemoveUsedExtension);
            }
        }
      }

      final result = await repository.deleteDepositExtension(
        accountId,
        extensionId,
      );
      if (result case Success()) {
        await _refreshLedgerSummary(accountId);
      }
      return result;
    } finally {
      link.close();
    }
  }

  /// Best-effort single-RD `rd_ledger_summary` refresh after lifecycle or extension
  /// mutations so the Monthly Hub cache never lags behind the updated deposit.
  Future<void> _refreshLedgerSummary(String rdId) async {
    if (!ref.mounted) return;
    try {
      final repository = ref.read(recurringDepositRepositoryProvider);
      final ledgerRepo = ref.read(rdLedgerRepositoryProvider);
      final depositResult = await repository
          .watchRecurringDepositById(rdId)
          .first;
      if (!ref.mounted) return;
      final RecurringDeposit updatedDeposit;
      switch (depositResult) {
        case Success(:final value):
          updatedDeposit = value;
        case Failure():
          return;
      }

      final rawResult = await ledgerRepo.fetchRawFactsForRds([rdId]);
      if (!ref.mounted) return;
      switch (rawResult) {
        case Failure():
          return;
        case Success(value: final bundles):
          final bundle = bundles[rdId];
          final facts = RDLedgerFacts(
            deposit: updatedDeposit,
            transactions: bundle?.transactions ?? const [],
            poDeposits: bundle?.poDeposits ?? const [],
            absorptions: bundle?.absorptions ?? const [],
          );
          final projection = RDLedgerProjector.standard.project(
            facts,
            asOf: ref.read(currentDateProvider),
          );
          await ledgerRepo.upsertSummaries([projection.summary]);
      }
    } catch (_) {
      // Best-effort secondary cache refresh: never fail the primary write.
    }
  }
}

/// The list's record of a deposit, once the list has loaded it.
///
/// It is what the deposit's rows are built from, in the list, in the Hub and on its
/// customer's screen: the deposit without its nominees, which only
/// [recurringDepositById] fetches. A screen shows its head from this record until the
/// full one arrives.
@riverpod
RecurringDeposit? recurringDepositInList(Ref ref, String id) => ref
    .watch(recurringDepositsControllerProvider)
    .value
    ?.where((deposit) => deposit.id == id)
    .firstOrNull;

@riverpod
Stream<RecurringDeposit> recurringDepositById(Ref ref, String id) {
  final repository = ref.watch(recurringDepositRepositoryProvider);
  return repository.watchRecurringDepositById(id).map((result) {
    return switch (result) {
      Success(value: final deposit) => deposit,
      Failure(error: final error) => throw Exception(error),
    };
  });
}
