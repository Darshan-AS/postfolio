import 'dart:collection';

import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/features/one_time_deposits/domain/otd_search_criteria.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';

import 'package:uuid/uuid.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';

part 'one_time_deposits_controller.g.dart';

@Riverpod(keepAlive: true)
class OneTimeListCriteria extends _$OneTimeListCriteria {
  @override
  OTDSearchCriteria build() {
    ref.watch(activeSessionKeyProvider);
    final storage = ref.watch(storageServiceProvider);
    const defaults = OTDSearchCriteria();
    return defaults.copyWith(
      sortField:
          storage.getOTDSortField(OTDSortField.values) ?? defaults.sortField,
      sortDirection: storage.getOTDSortDirection() ?? defaults.sortDirection,
      statusFilters: storage.getOTDStatusFilters() ?? defaults.statusFilters,
      urgencyFilters: storage.getOTDUrgencyFilters() ?? defaults.urgencyFilters,
      schemeFilters: storage.getOTDSchemeFilters() ?? defaults.schemeFilters,
    );
  }

  void updateSearch(String query) => state = state.copyWith(searchQuery: query);

  void updateSortField(OTDSortField field) {
    state = state.copyWith(sortField: field);
    ref.read(storageServiceProvider).setOTDSortField(field);
  }

  void updateSortDirection(SortDirection direction) {
    state = state.copyWith(sortDirection: direction);
    ref.read(storageServiceProvider).setOTDSortDirection(direction);
  }

  void toggleStatusFilter(OneTimeDepositStatus status) {
    final newFilters = state.statusFilters.contains(status)
        ? state.statusFilters.where((s) => s != status).toList()
        : [...state.statusFilters, status];

    state = state.copyWith(statusFilters: newFilters);
    ref.read(storageServiceProvider).setOTDStatusFilters(newFilters);
  }

  void toggleUrgencyFilter(MaturityUrgency urgency) {
    final newFilters = state.urgencyFilters.contains(urgency)
        ? state.urgencyFilters.where((u) => u != urgency).toList()
        : [...state.urgencyFilters, urgency];

    state = state.copyWith(urgencyFilters: newFilters);
    ref.read(storageServiceProvider).setOTDUrgencyFilters(newFilters);
  }

  void toggleSchemeFilter(OneTimeSchemeType type) {
    final newFilters = state.schemeFilters.contains(type)
        ? state.schemeFilters.where((t) => t != type).toList()
        : [...state.schemeFilters, type];

    state = state.copyWith(schemeFilters: newFilters);
    ref.read(storageServiceProvider).setOTDSchemeFilters(newFilters);
  }

  void clearSort() {
    state = state.copyWith(
      sortField: OTDSortField.maturityDate,
      sortDirection: SortDirection.asc,
    );
    ref.read(storageServiceProvider).setOTDSortField(OTDSortField.maturityDate);
    ref.read(storageServiceProvider).setOTDSortDirection(SortDirection.asc);
  }

  void clearAll() {
    const defaults = OTDSearchCriteria();
    state = defaults;
    final storage = ref.read(storageServiceProvider);
    storage.setOTDSortField(defaults.sortField);
    storage.setOTDSortDirection(defaults.sortDirection);
    storage.setOTDStatusFilters(defaults.statusFilters);
    storage.setOTDUrgencyFilters(defaults.urgencyFilters);
    storage.setOTDSchemeFilters(defaults.schemeFilters);
  }

  void clearFilters() {
    state = state.copyWith(
      statusFilters: const [OneTimeDepositStatus.active],
      urgencyFilters: const [],
      schemeFilters: const [],
    );
    ref.read(storageServiceProvider).setOTDStatusFilters([
      OneTimeDepositStatus.active,
    ]);
    ref.read(storageServiceProvider).setOTDUrgencyFilters([]);
    ref.read(storageServiceProvider).setOTDSchemeFilters([]);
  }

  /// Atomically applies an in-memory filter preset (clearing search) for Dashboard jumps
  /// without overwriting persisted SharedPreferences filters.
  void applyPreset({
    List<OneTimeDepositStatus> statusFilters = const [
      OneTimeDepositStatus.active,
    ],
    List<MaturityUrgency> urgencyFilters = const [],
    List<OneTimeSchemeType> schemeFilters = const [],
  }) {
    state = state.copyWith(
      searchQuery: '',
      statusFilters: statusFilters,
      urgencyFilters: urgencyFilters,
      schemeFilters: schemeFilters,
    );
  }
}

@riverpod
Future<UnmodifiableListView<OneTimeDeposit>> filteredOneTimeDeposits(
  Ref ref,
) async {
  final criteria = ref.watch(oneTimeListCriteriaProvider);
  final depositsFuture = ref.watch(oneTimeDepositsControllerProvider.future);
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

  if (criteria.schemeFilters.isNotEmpty) {
    result = result
        .where((d) => criteria.schemeFilters.contains(d.schemeType))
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
          (d.notes?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  // Sort
  final isAsc = criteria.sortDirection.isAscending;
  switch (criteria.sortField) {
    case OTDSortField.startDate:
      result.sort((a, b) {
        final comp = a.startDate.compareTo(b.startDate);
        return isAsc ? comp : -comp;
      });
      break;
    case OTDSortField.amount:
      result.sort((a, b) {
        final comp = a.principalAmount.compareTo(b.principalAmount);
        return isAsc ? comp : -comp;
      });
      break;
    case OTDSortField.maturityDate:
      result.sort((a, b) {
        final comp = OneTimeDeposit.defaultCompare(a, b);
        return isAsc ? comp : -comp;
      });
      break;
    case OTDSortField.name:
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
class OneTimeDepositsController extends _$OneTimeDepositsController {
  @override
  Stream<UnmodifiableListView<OneTimeDeposit>> build() {
    return _watchOneTimeDeposits();
  }

  Stream<UnmodifiableListView<OneTimeDeposit>> _watchOneTimeDeposits() {
    ref.watch(activeSessionKeyProvider);
    final repository = ref.watch(oneTimeDepositRepositoryProvider);
    return repository.watchOneTimeDeposits().map((result) {
      return switch (result) {
        Success(value: final deposits) => UnmodifiableListView(deposits),
        Failure(error: final error) => throw Exception(error),
      };
    });
  }

  Future<Result<void, String>> saveOneTimeDeposit({
    String? id,
    String? accountNo,
    required String principalAmount,
    required String customerId,
    required OneTimeSchemeType schemeType,
    required DateTime startDate,
    int? termYears,
    int? termMonths,
    String? interestRate,
    OneTimeDepositStatus status = OneTimeDepositStatus.active,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
    String? notes,
    List<Nominee> nominees = const [],
  }) async {
    final depositId = id ?? const Uuid().v7();
    final postalRateService = ref.read(postalRateServiceProvider);

    final amount = double.tryParse(principalAmount.trim()) ?? 0.0;
    final rate = interestRate != null
        ? double.tryParse(interestRate.trim())
        : null;

    final createResult = OneTimeDeposit.create(
      id: depositId,
      accountNo: accountNo,
      principalAmount: amount,
      termYears: termYears,
      termMonths: termMonths,
      interestRate: rate,
      customerId: customerId,
      schemeType: schemeType,
      status: status,
      closedAt: closedAt,
      closureReason: closureReason,
      closureNotes: closureNotes,
      notes: notes,
      startDate: startDate,
      nominees: nominees,
      postalRateService: postalRateService,
    );

    final OneTimeDeposit deposit;
    switch (createResult) {
      case Failure(error: final err):
        return Failure(err);
      case Success(value: final d):
        deposit = d;
    }

    final link = ref.keepAlive();
    try {
      final repository = ref.read(oneTimeDepositRepositoryProvider);
      var toSave = deposit;
      if (id != null) {
        var existing = state.value?.where((d) => d.id == id).firstOrNull;
        if (existing == null) {
          switch (await repository.watchOneTimeDepositById(id).first) {
            case Success(value: final found):
              existing = found;
            case Failure(:final error):
              return Failure(error);
          }
        }
        final validation = OneTimeDeposit.validateUpdate(
          existing: existing,
          updated: deposit,
        );
        if (validation case Failure(error: final err)) {
          return Failure(err);
        }
        if (existing.extensions.isNotEmpty) {
          toSave = deposit.copyWith(extensions: existing.extensions);
        }
      }

      final Result<void, String> result = id != null
          ? await repository.updateOneTimeDeposit(toSave)
          : await repository.createOneTimeDeposit(toSave);

      return switch (result) {
        Success() => const Success<void, String>(null),
        Failure(error: final err) => Failure<void, String>(err),
      };
    } finally {
      link.close();
    }
  }

  Future<Result<void, String>> deleteOneTimeDeposit(String id) async {
    final repository = ref.read(oneTimeDepositRepositoryProvider);
    final result = await repository.deleteOneTimeDeposit(id);

    return switch (result) {
      Success() => const Success<void, String>(null),
      Failure(error: final err) => Failure<void, String>(err),
    };
  }

  Future<Result<void, String>> toggleDepositStatus(
    String id,
    OneTimeDepositStatus newStatus, {
    OneTimeDeposit? deposit,
    DateTime? closedAt,
    ClosureReason? closureReason,
    String? closureNotes,
  }) {
    return ref
        .read(oneTimeDepositRepositoryProvider)
        .updateDepositStatus(
          id,
          newStatus,
          closedAt: closedAt,
          closureReason: closureReason,
          closureNotes: closureNotes,
        );
  }

  Future<Result<void, String>> saveDepositExtension(
    String accountId,
    DepositExtension extension,
  ) {
    return ref
        .read(oneTimeDepositRepositoryProvider)
        .saveDepositExtension(accountId, extension);
  }

  Future<Result<void, String>> deleteDepositExtension(
    String accountId,
    String extensionId,
  ) {
    return ref
        .read(oneTimeDepositRepositoryProvider)
        .deleteDepositExtension(accountId, extensionId);
  }
}

/// The list's record of a deposit, once the list has loaded it.
///
/// It is what the deposit's rows are built from, in the list and on its customer's
/// screen: the deposit without its nominees, which only [oneTimeDepositById] fetches. A
/// screen shows its head from this record until the full one arrives.
@riverpod
OneTimeDeposit? oneTimeDepositInList(Ref ref, String id) => ref
    .watch(oneTimeDepositsControllerProvider)
    .value
    ?.where((deposit) => deposit.id == id)
    .firstOrNull;

@riverpod
Stream<OneTimeDeposit> oneTimeDepositById(Ref ref, String id) {
  final repository = ref.watch(oneTimeDepositRepositoryProvider);
  return repository.watchOneTimeDepositById(id).map((result) {
    return switch (result) {
      Success(value: final deposit) => deposit,
      Failure(error: final error) => throw Exception(error),
    };
  });
}
