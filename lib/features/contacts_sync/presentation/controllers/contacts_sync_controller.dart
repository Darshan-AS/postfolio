import 'dart:async';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/features/contacts_sync/data/contacts_sync_bridge.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_models.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_snapshot_builder.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'contacts_sync_controller.g.dart';

enum ContactsSyncEnableOutcome {
  enabled,
  permissionDenied,
  permissionPermanentlyDenied,
  pausedForDemoOrActingAs,
  failed,
}

@Riverpod(keepAlive: true)
class ContactsSyncController extends _$ContactsSyncController {
  Timer? _debounceTimer;
  StreamSubscription<ContactAction>? _actionSubscription;
  final List<ProviderSubscription<Object?>> _reactiveSubs = [];
  Future<Result<ContactSyncStats, String>>? _inFlightSync;
  int _syncGeneration = 0;
  bool _initialActionChecked = false;

  static const Duration _syncDebounceDuration = Duration(milliseconds: 800);

  @override
  ContactSyncState build() {
    final bridge = ref.watch(contactsSyncBridgeProvider);
    final storage = ref.watch(storageServiceProvider);
    final initialEnabled =
        bridge.isSupported && storage.getContactsSyncEnabled();

    ref.onDispose(() {
      _debounceTimer?.cancel();
      _detachReactiveSyncListeners();
      _actionSubscription?.cancel();
      _actionSubscription = null;
    });

    if (bridge.isSupported) {
      _actionSubscription ??= bridge.onContactAction.listen((action) {
        _handleContactAction(action).ignore();
      });
      _wireSessionLifecycleListeners();
      if (initialEnabled && !_isPausedForSession) {
        _attachReactiveSyncListeners();
      }
    }

    return ContactSyncState(
      isSupported: bridge.isSupported,
      enabled: initialEnabled,
      syncedCount: storage.getContactsSyncedCount(),
      lastSyncedAt: storage.getContactsLastSyncedAt(),
    );
  }

  /// Checks any cold-start Contact-card deep-link action once the app shell is
  /// mounted and authenticated.
  Future<void> consumeInitialContactAction() async {
    if (_initialActionChecked) return;
    _initialActionChecked = true;
    final bridge = ref.read(contactsSyncBridgeProvider);
    if (!bridge.isSupported) return;
    final action = await bridge.getInitialContactAction();
    if (!ref.mounted || action == null) return;
    await _handleContactAction(action);
  }

  /// Resolves a Contact-card [ContactAction] into a `go_router` location.
  String resolveActionLocation(ContactAction action) {
    return switch (action) {
      ContactActionViewProfile(:final customerId) => CustomerDetailRoute(
        customerId,
      ).location,
    };
  }

  Future<void> _handleContactAction(ContactAction action) async {
    if (!ref.mounted) return;
    if (_isPausedForSession || _ownAccountName == null) return;

    final location = resolveActionLocation(action);
    ref.read(goRouterProvider).go(location);
  }

  bool get _isPausedForSession {
    final isDemo = ref.read(demoModeProvider);
    final isActingAs = ref.read(actingAsControllerProvider).isActingAs;
    return isDemo || isActingAs;
  }

  String? get _ownAccountName {
    final authState = ref.read(authControllerProvider);
    return switch (authState) {
      AuthStateAuthenticated(:final user) =>
        (user.email?.trim().isNotEmpty ?? false) ? user.email!.trim() : user.id,
      _ => null,
    };
  }

  String? _userIdOf(AuthState? authState) => switch (authState) {
    AuthStateAuthenticated(:final user) => user.id,
    _ => null,
  };

  void _wireSessionLifecycleListeners() {
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      final prevUid = _userIdOf(prev);
      final nextUid = _userIdOf(next);
      // Session expired, signed out remotely, or switched to a different user.
      if (prevUid != null && prevUid != nextUid) {
        clearOnSignOut().ignore();
      }
    });

    ref.listen<bool>(demoModeProvider, (_, isDemo) {
      _syncGeneration++;
      if (isDemo) {
        _debounceTimer?.cancel();
        _detachReactiveSyncListeners();
        if (ref.mounted && state.isSyncing) {
          state = state.copyWith(isSyncing: false);
        }
      } else if (ref.mounted && state.enabled && !_isPausedForSession) {
        _attachReactiveSyncListeners();
      }
    });

    ref.listen<bool>(actingAsControllerProvider.select((s) => s.isActingAs), (
      _,
      isActingAs,
    ) {
      _syncGeneration++;
      if (isActingAs) {
        _debounceTimer?.cancel();
        _detachReactiveSyncListeners();
        if (ref.mounted && state.isSyncing) {
          state = state.copyWith(isSyncing: false);
        }
      } else if (ref.mounted && state.enabled && !_isPausedForSession) {
        _attachReactiveSyncListeners();
      }
    });
  }

  void _attachReactiveSyncListeners() {
    if (_reactiveSubs.isNotEmpty) return;

    void scheduleIfActive() {
      if (!ref.mounted || !state.enabled || _isPausedForSession) return;
      _scheduleDebouncedSync();
    }

    final customersSub = ref.listen(customersControllerProvider, (prev, next) {
      if (prev != null && prev.hasValue && next.hasValue) scheduleIfActive();
    });
    final rdsSub = ref.listen(recurringDepositsControllerProvider, (
      prev,
      next,
    ) {
      if (prev != null && prev.hasValue && next.hasValue) scheduleIfActive();
    });
    final otdsSub = ref.listen(oneTimeDepositsControllerProvider, (prev, next) {
      if (prev != null && prev.hasValue && next.hasValue) scheduleIfActive();
    });
    final summariesSub = ref.listen(rdLedgerSummariesProvider, (prev, next) {
      if (prev != null && prev.hasValue && next.hasValue) scheduleIfActive();
    });
    final dateSub = ref.listen(currentDateProvider, (_, _) {
      scheduleIfActive();
    });
    _reactiveSubs.addAll([
      customersSub,
      rdsSub,
      otdsSub,
      summariesSub,
      dateSub,
    ]);
  }

  void _detachReactiveSyncListeners() {
    for (final sub in _reactiveSubs) {
      sub.close();
    }
    _reactiveSubs.clear();
  }

  void _scheduleDebouncedSync() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_syncDebounceDuration, () {
      if (!ref.mounted || !state.enabled || _isPausedForSession) return;
      syncNow().ignore();
    });
  }

  /// Enables Device Contacts Sync after verifying/requesting Android Contacts
  /// permission, then runs an initial sync immediately.
  Future<ContactsSyncEnableOutcome> enable() async {
    final bridge = ref.read(contactsSyncBridgeProvider);
    if (!bridge.isSupported) return ContactsSyncEnableOutcome.failed;
    if (_isPausedForSession || _ownAccountName == null) {
      return ContactsSyncEnableOutcome.pausedForDemoOrActingAs;
    }

    final alreadyGranted = await bridge.hasPermission();
    if (!ref.mounted) return ContactsSyncEnableOutcome.failed;

    if (!alreadyGranted) {
      final perm = await bridge.requestPermission();
      if (!ref.mounted) return ContactsSyncEnableOutcome.failed;
      switch (perm) {
        case ContactsPermissionResult.granted:
          state = state.copyWith(permissionPermanentlyDenied: false);
        case ContactsPermissionResult.denied:
          state = state.copyWith(permissionPermanentlyDenied: false);
          return ContactsSyncEnableOutcome.permissionDenied;
        case ContactsPermissionResult.permanentlyDenied:
          state = state.copyWith(permissionPermanentlyDenied: true);
          return ContactsSyncEnableOutcome.permissionPermanentlyDenied;
      }
    }

    await ref.read(storageServiceProvider).setContactsSyncEnabled(true);
    if (!ref.mounted) return ContactsSyncEnableOutcome.failed;
    state = state.copyWith(
      enabled: true,
      permissionPermanentlyDenied: false,
      lastError: null,
    );

    final syncResult = await syncNow();
    if (!ref.mounted) return ContactsSyncEnableOutcome.failed;
    if (state.enabled && !_isPausedForSession) {
      _attachReactiveSyncListeners();
    }
    return switch (syncResult) {
      Success() => ContactsSyncEnableOutcome.enabled,
      Failure() => ContactsSyncEnableOutcome.failed,
    };
  }

  /// Disables Device Contacts Sync and purges all Postfolio-owned raw contacts
  /// and the isolated Android account.
  Future<Result<void, String>> disable() async {
    _syncGeneration++;
    _debounceTimer?.cancel();
    _detachReactiveSyncListeners();

    final bridge = ref.read(contactsSyncBridgeProvider);
    final storage = ref.read(storageServiceProvider);
    final wasEnabled = state.enabled;

    state = state.copyWith(enabled: false, isSyncing: true, lastError: null);

    // Wait for any in-flight sync to settle so it cannot re-create contacts after clear.
    final inFlight = _inFlightSync;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {
        // Ignored; generation check already prevents post-disable writes.
      }
    }

    try {
      await bridge.clearContacts();
      await storage.clearContactsSyncState();
      if (!ref.mounted) return const Success(null);
      state = state.copyWith(
        enabled: false,
        isSyncing: false,
        syncedCount: 0,
        lastSyncedAt: null,
        lastError: null,
      );
      return const Success(null);
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(
          enabled: wasEnabled,
          isSyncing: false,
          lastError: t.settings.contactsSyncDisableFailed,
        );
        if (wasEnabled && !_isPausedForSession) {
          _attachReactiveSyncListeners();
        }
      }
      return Failure(t.settings.contactsSyncDisableFailed);
    }
  }

  /// Purges synced contacts cleanly on sign-out or session expiry so a
  /// different agent signing in on the same device never inherits stale
  /// customer contacts.
  Future<void> clearOnSignOut() async {
    _syncGeneration++;
    _debounceTimer?.cancel();
    _detachReactiveSyncListeners();

    final bridge = ref.read(contactsSyncBridgeProvider);
    if (ref.mounted) {
      state = state.copyWith(enabled: false, isSyncing: false, lastError: null);
    }

    final inFlight = _inFlightSync;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
    }

    if (bridge.isSupported) {
      try {
        await bridge.clearContacts();
      } catch (_) {
        // Best-effort purge during sign-out; never block logout flow.
      }
    }
    try {
      await ref.read(storageServiceProvider).clearContactsSyncState();
    } catch (_) {}

    if (!ref.mounted) return;
    state = state.copyWith(
      enabled: false,
      isSyncing: false,
      syncedCount: 0,
      lastSyncedAt: null,
      lastError: null,
    );
  }

  Future<bool> openAppSettings() {
    return ref.read(contactsSyncBridgeProvider).openAppSettings();
  }

  /// Runs an incremental sync of the signed-in agent's customers right now.
  ///
  /// Deduplicates concurrent calls and silently no-ops when unsupported,
  /// disabled, in Demo Mode, or Admin Acting-As.
  Future<Result<ContactSyncStats, String>> syncNow() {
    final existing = _inFlightSync;
    if (existing != null) return existing;

    final future = _performSync();
    _inFlightSync = future;
    future.whenComplete(() {
      if (identical(_inFlightSync, future)) {
        _inFlightSync = null;
      }
    });
    return future;
  }

  bool _isSyncStillValid(int generation, String accountName) {
    return ref.mounted &&
        generation == _syncGeneration &&
        state.enabled &&
        !_isPausedForSession &&
        _ownAccountName == accountName;
  }

  Future<Result<ContactSyncStats, String>> _performSync() async {
    final bridge = ref.read(contactsSyncBridgeProvider);
    if (!bridge.isSupported || !state.enabled) {
      return const Success(ContactSyncStats());
    }
    if (_isPausedForSession) {
      return const Success(ContactSyncStats());
    }
    final accountName = _ownAccountName;
    if (accountName == null) {
      return const Success(ContactSyncStats());
    }

    final generation = _syncGeneration;

    final hasPerm = await bridge.hasPermission();
    if (!_isSyncStillValid(generation, accountName)) {
      return const Success(ContactSyncStats());
    }
    if (!hasPerm) {
      _detachReactiveSyncListeners();
      state = state.copyWith(
        enabled: false,
        lastError: t.settings.contactsSyncPermissionDenied,
      );
      await ref.read(storageServiceProvider).setContactsSyncEnabled(false);
      return Failure(t.settings.contactsSyncPermissionDenied);
    }

    state = state.copyWith(isSyncing: true, lastError: null);

    try {
      final customers = await _readCustomers();
      if (!_isSyncStillValid(generation, accountName)) {
        return const Success(ContactSyncStats());
      }
      final rds = await _readRds();
      if (!_isSyncStillValid(generation, accountName)) {
        return const Success(ContactSyncStats());
      }
      final otds = await _readOtds();
      if (!_isSyncStillValid(generation, accountName)) {
        return const Success(ContactSyncStats());
      }
      final summaries =
          ref.read(rdLedgerSummariesProvider).value ??
          const <String, RDLedgerSummary>{};

      final now = ref.read(clockProvider)();
      final entries = buildContactSyncEntries(
        customers: customers,
        recurringDeposits: rds,
        oneTimeDeposits: otds,
        summaries: summaries,
        asOf: now,
        labels: _buildLabels(),
      );

      _debounceTimer?.cancel();
      final stats = await bridge.syncContacts(
        accountName: accountName,
        entries: entries,
      );
      if (!_isSyncStillValid(generation, accountName)) {
        return Success(stats);
      }

      final storage = ref.read(storageServiceProvider);
      await Future.wait([
        storage.setContactsSyncedCount(stats.synced),
        storage.setContactsLastSyncedAt(now),
      ]);
      if (!_isSyncStillValid(generation, accountName)) {
        return Success(stats);
      }

      state = state.copyWith(
        isSyncing: false,
        syncedCount: stats.synced,
        lastSyncedAt: now,
        lastError: null,
      );
      return Success(stats);
    } catch (_) {
      if (ref.mounted && generation == _syncGeneration) {
        state = state.copyWith(
          isSyncing: false,
          lastError: t.settings.contactsSyncFailed,
        );
      }
      return Failure(t.settings.contactsSyncFailed);
    }
  }

  Future<List<Customer>> _readCustomers() async {
    final current = ref.read(customersControllerProvider).value;
    if (current != null) return current;
    final sub = ref.listen(customersControllerProvider, (_, _) {});
    try {
      return await ref.read(customersControllerProvider.future);
    } finally {
      sub.close();
    }
  }

  Future<List<RecurringDeposit>> _readRds() async {
    final current = ref.read(recurringDepositsControllerProvider).value;
    if (current != null) return current;
    final sub = ref.listen(recurringDepositsControllerProvider, (_, _) {});
    try {
      return await ref.read(recurringDepositsControllerProvider.future);
    } finally {
      sub.close();
    }
  }

  Future<List<OneTimeDeposit>> _readOtds() async {
    final current = ref.read(oneTimeDepositsControllerProvider).value;
    if (current != null) return current;
    final sub = ref.listen(oneTimeDepositsControllerProvider, (_, _) {});
    try {
      return await ref.read(oneTimeDepositsControllerProvider.future);
    } finally {
      sub.close();
    }
  }

  ContactSyncLabels _buildLabels() => ContactSyncLabels(
    profileActionTitle: t.settings.contactsSyncActionProfileTitle,
    profileActionWithSummary: (summary) =>
        t.settings.contactsSyncActionProfileWithSummary(summary: summary),
    sharedPhoneActionLabel: (name, action) =>
        t.settings.contactsSyncActionSharedPhone(name: name, action: action),
    defaultProfileSubtitle: t.settings.contactsSyncDefaultSubtitle,
    bulletSeparator: t.format.bulletSeparator,
    rdCountLabel: (c) => c == 1
        ? t.settings.contactsSyncRdCountSingle
        : t.settings.contactsSyncRdCount(count: c),
    otdCountLabel: (c) => c == 1
        ? t.settings.contactsSyncOtdCountSingle
        : t.settings.contactsSyncOtdCount(count: c),
    maturingCountLabel: (c) => t.settings.contactsSyncMaturingCount(count: c),
    overdueCountLabel: (c) => c == 1
        ? t.settings.contactsSyncOverdueCountSingle
        : t.settings.contactsSyncOverdueCount(count: c),
    dueCountLabel: (c) => c == 1
        ? t.settings.contactsSyncDueCountSingle
        : t.settings.contactsSyncDueCount(count: c),
  );
}
