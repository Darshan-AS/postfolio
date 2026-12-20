import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/features/customers/domain/savings_account.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';
import 'package:postfolio/features/admin/data/admin_repository.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/auth/data/auth_repository.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/contacts_sync/data/contacts_sync_bridge.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_models.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_snapshot_builder.dart';
import 'package:postfolio/features/contacts_sync/presentation/controllers/contacts_sync_controller.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/settings/presentation/screens/settings_screen.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeContactsSyncBridge implements ContactsSyncBridge {
  _FakeContactsSyncBridge({
    this.isSupported = true,
    this.permissionGranted = true,
    this.requestResult = ContactsPermissionResult.granted,
  });

  @override
  final bool isSupported;

  bool permissionGranted;
  ContactsPermissionResult requestResult;
  ContactAction? initialAction;

  int syncCalls = 0;
  int clearCalls = 0;
  int openSettingsCalls = 0;
  bool throwOnSync = false;
  bool throwOnClear = false;
  Completer<void>? syncGate;
  String? lastAccountName;
  List<SyncedContactEntry> lastEntries = const [];

  final StreamController<ContactAction> _actions =
      StreamController<ContactAction>.broadcast();

  @override
  Stream<ContactAction> get onContactAction => _actions.stream;

  void emitAction(ContactAction action) => _actions.add(action);

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<ContactsPermissionResult> requestPermission() async {
    if (requestResult == ContactsPermissionResult.granted) {
      permissionGranted = true;
    }
    return requestResult;
  }

  @override
  Future<bool> openAppSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<ContactSyncStats> syncContacts({
    required String accountName,
    required List<SyncedContactEntry> entries,
  }) async {
    syncCalls++;
    if (syncGate != null) {
      await syncGate!.future;
    }
    if (throwOnSync) {
      throw Exception('sync failed');
    }
    lastAccountName = accountName;
    lastEntries = entries;
    return ContactSyncStats(synced: entries.length, inserted: entries.length);
  }

  @override
  Future<int> clearContacts() async {
    clearCalls++;
    if (throwOnClear) {
      throw Exception('clear failed');
    }
    lastEntries = const [];
    return 1;
  }

  @override
  Future<ContactAction?> getInitialContactAction() async {
    final action = initialAction;
    initialAction = null;
    return action;
  }

  void dispose() => _actions.close();
}

ContactSyncLabels _testLabels() => ContactSyncLabels(
  profileActionTitle: 'View portfolio',
  profileActionWithSummary: (s) => 'View portfolio · $s',
  sharedPhoneActionLabel: (name, action) => '$name · $action',
  defaultProfileSubtitle: 'View customer profile',
  bulletSeparator: ' · ',
  rdCountLabel: (c) => c == 1 ? '1 RD' : '$c RDs',
  otdCountLabel: (c) => c == 1 ? '1 deposit' : '$c deposits',
  maturingCountLabel: (c) => '$c maturing',
  overdueCountLabel: (c) => c == 1 ? '1 RD overdue' : '$c RDs overdue',
  dueCountLabel: (c) => c == 1 ? '1 RD due' : '$c RDs due',
);

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.en);
  });

  group('normalizePhoneToE164 & formatBirthdayIso', () {
    test('normalizes Indian and international phone formats cleanly', () {
      expect(normalizePhoneToE164('9876543210'), '+919876543210');
      expect(normalizePhoneToE164('98765 43210'), '+919876543210');
      expect(normalizePhoneToE164('09876543210'), '+919876543210');
      expect(normalizePhoneToE164('919876543210'), '+919876543210');
      expect(normalizePhoneToE164('+91 98765-43210'), '+919876543210');
      expect(normalizePhoneToE164('+1 (415) 555-0199'), '+14155550199');
      expect(normalizePhoneToE164('00447700900123'), '+447700900123');
      expect(normalizePhoneToE164(''), isNull);
      expect(normalizePhoneToE164('   '), isNull);
      expect(normalizePhoneToE164('12345'), isNull);
      expect(normalizePhoneToE164(null), isNull);
    });

    test('formats birthday into zero-padded ISO YYYY-MM-DD', () {
      expect(formatBirthdayIso(DateTime(1985, 3, 7)), '1985-03-07');
      expect(formatBirthdayIso(null), isNull);
    });
  });

  group('buildContactSyncEntries', () {
    final asOf = DateTime(2026, 12, 19);

    test(
      'excludes sensitive KYC/financial identifiers and builds dynamic subtitles',
      () {
        final customer = Customer(
          id: 'cust-1',
          name: 'Alfred Pennyworth',
          phone: '98765 43210',
          email: 'alfred@wayne.com',
          address: '1007 Mountain Drive, Gotham',
          dateOfBirth: DateTime(1960, 4, 2),
          cifNumber: 'CIF999888777',
          aadhaarNumber: '123456789012',
          panNumber: 'ABCDE1234F',
          savingsAccount: const SavingsAccount(accountNumber: 'SB00112233'),
        );
        const noPhoneCustomer = Customer(id: 'cust-2', name: 'Selina Kyle');

        final rd = RecurringDeposit(
          id: 'rd-1',
          customerId: 'cust-1',
          schemeType: RecurringSchemeType.recurringDeposit,
          accountNo: '0200010001',
          installmentAmount: 5000,
          interestRate: 6.7,
          startDate: DateTime(2025, 1, 10),
          termYears: 5,
          termMonths: 0,
          status: RecurringDepositStatus.active,
        );
        final otd = OneTimeDeposit(
          id: 'otd-1',
          customerId: 'cust-1',
          schemeType: OneTimeSchemeType.timeDeposit,
          principalAmount: 250000,
          interestRate: 7.5,
          startDate: DateTime(2022, 1, 1),
          termYears: 5,
          termMonths: 0,
          status: OneTimeDepositStatus.active,
        );

        final entries = buildContactSyncEntries(
          customers: [customer, noPhoneCustomer],
          recurringDeposits: [rd],
          oneTimeDeposits: [otd],
          summaries: <String, RDLedgerSummary>{
            'rd-1': RDLedgerSummary(
              rdId: 'rd-1',
              factsVersion: 1,
              projectedOn: asOf,
              paidThroughNo: 10,
              arrearsCount: 1,
            ),
          },
          asOf: asOf,
          labels: _testLabels(),
        );

        expect(entries, hasLength(1));
        final entry = entries.single;
        expect(entry.customerId, 'cust-1');
        expect(entry.displayName, 'Alfred Pennyworth');
        expect(entry.phoneE164, '+919876543210');
        expect(entry.email, 'alfred@wayne.com');
        expect(entry.address, '1007 Mountain Drive, Gotham');
        expect(entry.birthdayIso, '1960-04-02');
        expect(entry.profileActionTitle, 'View portfolio');
        expect(
          entry.profileActionSubtitle,
          'View portfolio · 1 RD overdue · 1 maturing',
        );

        // Privacy boundary: no KYC, account numbers, or rupee figures leak out.
        final serialized = entry.toChannelMap().values.join(' ');
        expect(serialized, isNot(contains('CIF999888777')));
        expect(serialized, isNot(contains('123456789012')));
        expect(serialized, isNot(contains('ABCDE1234F')));
        expect(serialized, isNot(contains('SB00112233')));
        expect(serialized, isNot(contains('0200010001')));
        expect(serialized, isNot(contains('250000')));
        expect(serialized, isNot(contains('5000')));
      },
    );

    test(
      'uses View customer profile for customers with no active deposits',
      () {
        const customer = Customer(
          id: 'cust-otd',
          name: 'Victor Stone',
          phone: '9988776655',
        );
        final entries = buildContactSyncEntries(
          customers: [customer],
          recurringDeposits: const [],
          oneTimeDeposits: const [],
          summaries: const {},
          asOf: asOf,
          labels: _testLabels(),
        );

        expect(entries, hasLength(1));
        expect(entries.single.profileActionSubtitle, 'View customer profile');
      },
    );

    test(
      'formats non-urgent deposit counts and disambiguates shared family phone numbers',
      () {
        const husband = Customer(
          id: 'fam-1',
          name: 'Ramesh Kumar',
          phone: '9876543210',
        );
        const wife = Customer(
          id: 'fam-2',
          name: 'Sunita Kumar',
          phone: '+91 98765 43210',
        );
        const solo = Customer(
          id: 'solo-1',
          name: 'Bruce Wayne',
          phone: '9845012308',
        );
        final soloRd = RecurringDeposit(
          id: 'rd-solo',
          customerId: 'solo-1',
          schemeType: RecurringSchemeType.recurringDeposit,
          installmentAmount: 2000,
          interestRate: 6.7,
          startDate: DateTime(2025, 1, 10),
          termYears: 5,
          termMonths: 0,
          initialPaidInstallments: 24,
          status: RecurringDepositStatus.active,
        );
        final soloOtd = OneTimeDeposit(
          id: 'otd-solo',
          customerId: 'solo-1',
          schemeType: OneTimeSchemeType.timeDeposit,
          principalAmount: 100000,
          interestRate: 7.5,
          startDate: DateTime(2025, 6, 1),
          termYears: 5,
          termMonths: 0,
          status: OneTimeDepositStatus.active,
        );
        final husbandRd = RecurringDeposit(
          id: 'rd-husb',
          customerId: 'fam-1',
          schemeType: RecurringSchemeType.recurringDeposit,
          installmentAmount: 1000,
          interestRate: 6.7,
          startDate: DateTime(2025, 1, 10),
          termYears: 5,
          termMonths: 0,
          initialPaidInstallments: 24,
          status: RecurringDepositStatus.active,
        );

        final entries = buildContactSyncEntries(
          customers: [husband, wife, solo],
          recurringDeposits: [soloRd, husbandRd],
          oneTimeDeposits: [soloOtd],
          summaries: <String, RDLedgerSummary>{
            'rd-solo': RDLedgerSummary(
              rdId: 'rd-solo',
              factsVersion: 1,
              projectedOn: asOf,
              paidThroughNo: 24,
              depositedThroughNo: 24,
            ),
            'rd-husb': RDLedgerSummary(
              rdId: 'rd-husb',
              factsVersion: 1,
              projectedOn: asOf,
              paidThroughNo: 24,
              depositedThroughNo: 24,
            ),
          },
          asOf: asOf,
          labels: _testLabels(),
        );

        expect(entries, hasLength(3));
        expect(
          entries[0].profileActionSubtitle,
          'Ramesh Kumar · View portfolio · 1 RD',
        );
        expect(
          entries[1].profileActionSubtitle,
          'Sunita Kumar · View customer profile',
        );
        expect(
          entries[2].profileActionSubtitle,
          'View portfolio · 1 RD · 1 deposit',
        );
      },
    );

    test(
      'contentHash is deterministic and changes when synced fields change',
      () {
        const c1 = Customer(id: 'c1', name: 'Bruce Wayne', phone: '9876543210');
        const c2 = Customer(
          id: 'c1',
          name: 'Bruce Wayne',
          phone: '9876543210',
          address: 'Wayne Manor',
        );
        final e1 = buildContactSyncEntries(
          customers: [c1],
          recurringDeposits: const [],
          oneTimeDeposits: const [],
          summaries: const {},
          asOf: asOf,
          labels: _testLabels(),
        ).single;
        final e1Repeat = buildContactSyncEntries(
          customers: [c1],
          recurringDeposits: const [],
          oneTimeDeposits: const [],
          summaries: const {},
          asOf: asOf,
          labels: _testLabels(),
        ).single;
        final e2 = buildContactSyncEntries(
          customers: [c2],
          recurringDeposits: const [],
          oneTimeDeposits: const [],
          summaries: const {},
          asOf: asOf,
          labels: _testLabels(),
        ).single;

        expect(e1.contentHash, e1Repeat.contentHash);
        expect(e1.contentHash, isNot(e2.contentHash));
      },
    );
  });

  group('ContactsSyncController & Settings UI', () {
    Future<
      ({
        ProviderContainer container,
        _FakeContactsSyncBridge bridge,
        FakeDataSource source,
      })
    >
    createEnv({
      bool isSupported = true,
      bool permissionGranted = true,
      ContactsPermissionResult requestResult = ContactsPermissionResult.granted,
      bool demoMode = false,
      Map<String, Object> initialPrefs = const {},
      List<Customer>? customers,
      List<RecurringDeposit>? rds,
    }) async {
      SharedPreferences.setMockInitialValues({
        if (demoMode) 'demo_mode_enabled': true,
        ...initialPrefs,
      });
      final prefs = await SharedPreferences.getInstance();
      final source = FakeDataSource();
      final effectiveCustomers = customers ?? source.customers;
      final effectiveRds = rds ?? source.recurringDeposits;
      final bridge = _FakeContactsSyncBridge(
        isSupported: isSupported,
        permissionGranted: permissionGranted,
        requestResult: requestResult,
      );
      final authRepo = FakeAuthRepository(
        initialUser: const AuthUser(
          id: 'agent-1',
          email: 'jim@postfolio.com',
          displayName: 'Jim Gordon',
        ),
      );
      final rdRepo = FakeRecurringDepositRepository(deposits: effectiveRds);
      final ledgerRepo = FakeRDLedgerRepository(
        transactions: source.rdTransactions,
        poDeposits: source.rdPoDeposits,
      );
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 19, 10, 0)),
          contactsSyncBridgeProvider.overrideWithValue(bridge),
          authRepositoryProvider.overrideWithValue(authRepo),
          adminRepositoryProvider.overrideWithValue(
            FakeAdminRepository(isAdmin: true),
          ),
          customerRepositoryProvider.overrideWithValue(
            FakeCustomerRepository(
              customers: effectiveCustomers,
              delay: Duration.zero,
            ),
          ),
          recurringDepositRepositoryProvider.overrideWithValue(rdRepo),
          oneTimeDepositRepositoryProvider.overrideWithValue(
            FakeOneTimeDepositRepository(
              deposits: source.oneTimeDeposits,
              delay: Duration.zero,
            ),
          ),
          rdLedgerRepositoryProvider.overrideWithValue(ledgerRepo),
        ],
      );
      addTearDown(() {
        bridge.dispose();
        authRepo.dispose();
        rdRepo.dispose();
        ledgerRepo.dispose();
        container.dispose();
      });
      return (container: container, bridge: bridge, source: source);
    }

    test(
      'MethodChannelContactsSyncBridge stays gated off during soft launch',
      () {
        final bridge = MethodChannelContactsSyncBridge();
        addTearDown(bridge.dispose);
        expect(MethodChannelContactsSyncBridge.featureEnabled, isFalse);
        expect(bridge.isSupported, isFalse);
      },
    );

    test('enable syncs customers and disable purges them cleanly', () async {
      final env = await createEnv(
        permissionGranted: false,
        requestResult: ContactsPermissionResult.granted,
        customers: const [
          Customer(id: 'c1', name: 'Alfred', phone: '9876543210'),
          Customer(id: 'c2', name: 'Selina'),
        ],
        rds: const [],
      );

      final notifier = env.container.read(
        contactsSyncControllerProvider.notifier,
      );
      final outcome = await notifier.enable();

      expect(outcome, ContactsSyncEnableOutcome.enabled);
      expect(env.bridge.syncCalls, 1);
      expect(env.bridge.lastAccountName, 'jim@postfolio.com');
      expect(env.bridge.lastEntries, hasLength(1));

      final state = env.container.read(contactsSyncControllerProvider);
      expect(state.enabled, isTrue);
      expect(state.syncedCount, 1);
      expect(state.lastSyncedAt, DateTime(2026, 12, 19, 10, 0));

      await notifier.disable();
      expect(env.bridge.clearCalls, 1);
      final afterDisable = env.container.read(contactsSyncControllerProvider);
      expect(afterDisable.enabled, isFalse);
      expect(afterDisable.syncedCount, 0);
      expect(afterDisable.lastSyncedAt, isNull);
    });

    test('handles permanent permission denial without enabling sync', () async {
      final env = await createEnv(
        permissionGranted: false,
        requestResult: ContactsPermissionResult.permanentlyDenied,
      );

      final outcome = await env.container
          .read(contactsSyncControllerProvider.notifier)
          .enable();

      expect(outcome, ContactsSyncEnableOutcome.permissionPermanentlyDenied);
      expect(env.bridge.syncCalls, 0);
      final state = env.container.read(contactsSyncControllerProvider);
      expect(state.enabled, isFalse);
      expect(state.permissionPermanentlyDenied, isTrue);
    });

    test('blocks sync in Demo Mode and Admin Acting-As', () async {
      final demoEnv = await createEnv(demoMode: true);
      final demoOutcome = await demoEnv.container
          .read(contactsSyncControllerProvider.notifier)
          .enable();
      expect(demoOutcome, ContactsSyncEnableOutcome.pausedForDemoOrActingAs);
      expect(demoEnv.bridge.syncCalls, 0);

      final adminEnv = await createEnv();
      await adminEnv.container
          .read(actingAsControllerProvider.notifier)
          .startActingAs(
            const AgentProfile(
              id: 'other-agent',
              email: 'lucius@postfolio.com',
            ),
          );
      final actingOutcome = await adminEnv.container
          .read(contactsSyncControllerProvider.notifier)
          .enable();
      expect(actingOutcome, ContactsSyncEnableOutcome.pausedForDemoOrActingAs);
      expect(adminEnv.bridge.syncCalls, 0);
    });

    test(
      'revoked permission during syncNow disables sync and records error',
      () async {
        final env = await createEnv(
          initialPrefs: {'contacts_sync_enabled': true},
          permissionGranted: false,
        );
        final result = await env.container
            .read(contactsSyncControllerProvider.notifier)
            .syncNow();

        expect(result, isA<Failure<ContactSyncStats, String>>());
        expect(env.bridge.syncCalls, 0);
        final state = env.container.read(contactsSyncControllerProvider);
        expect(state.enabled, isFalse);
        expect(state.lastError, isNotNull);
      },
    );

    test(
      'deduplicates concurrent syncNow calls and surfaces errors cleanly',
      () async {
        final env = await createEnv(
          initialPrefs: {'contacts_sync_enabled': true},
          customers: const [
            Customer(id: 'c1', name: 'Alfred', phone: '9876543210'),
          ],
          rds: const [],
        );
        final gate = Completer<void>();
        env.bridge.syncGate = gate;

        final notifier = env.container.read(
          contactsSyncControllerProvider.notifier,
        );
        final f1 = notifier.syncNow();
        final f2 = notifier.syncNow();
        gate.complete();
        await Future.wait([f1, f2]);
        expect(env.bridge.syncCalls, 1);

        env.bridge.syncGate = null;
        env.bridge.throwOnSync = true;
        final errResult = await notifier.syncNow();
        expect(errResult, isA<Failure<ContactSyncStats, String>>());
        expect(
          env.container.read(contactsSyncControllerProvider).lastError,
          isNotNull,
        );
      },
    );

    test('disable surfaces failure when native clearContacts throws', () async {
      final env = await createEnv(
        initialPrefs: {'contacts_sync_enabled': true},
      );
      env.bridge.throwOnClear = true;
      final result = await env.container
          .read(contactsSyncControllerProvider.notifier)
          .disable();

      expect(result, isA<Failure<void, String>>());
      final state = env.container.read(contactsSyncControllerProvider);
      expect(state.enabled, isTrue);
      expect(state.lastError, isNotNull);
    });

    test(
      'clearOnSignOut purges contacts and resets persisted sync state',
      () async {
        final env = await createEnv(
          initialPrefs: {
            'contacts_sync_enabled': true,
            'contacts_synced_count': 4,
          },
        );
        await env.container
            .read(contactsSyncControllerProvider.notifier)
            .clearOnSignOut();

        expect(env.bridge.clearCalls, 1);
        final state = env.container.read(contactsSyncControllerProvider);
        expect(state.enabled, isFalse);
        expect(state.syncedCount, 0);
        expect(state.lastSyncedAt, isNull);
      },
    );

    test(
      'pausing for Admin Acting-As mid-sync clears isSyncing without wedging',
      () async {
        final env = await createEnv(
          initialPrefs: {'contacts_sync_enabled': true},
          customers: const [
            Customer(id: 'c1', name: 'Alfred', phone: '9876543210'),
          ],
          rds: const [],
        );
        final gate = Completer<void>();
        env.bridge.syncGate = gate;

        final notifier = env.container.read(
          contactsSyncControllerProvider.notifier,
        );
        final syncFuture = notifier.syncNow();
        await Future<void>.delayed(Duration.zero);
        expect(
          env.container.read(contactsSyncControllerProvider).isSyncing,
          isTrue,
        );

        await env.container
            .read(actingAsControllerProvider.notifier)
            .startActingAs(
              const AgentProfile(
                id: 'other-agent',
                email: 'lucius@postfolio.com',
              ),
            );
        expect(
          env.container.read(contactsSyncControllerProvider).isSyncing,
          isFalse,
        );

        gate.complete();
        await syncFuture;
        expect(
          env.container.read(contactsSyncControllerProvider).isSyncing,
          isFalse,
        );
      },
    );

    test(
      'resolveActionLocation routes viewProfile to Customer Detail',
      () async {
        final env = await createEnv(rds: const []);
        final notifier = env.container.read(
          contactsSyncControllerProvider.notifier,
        );
        expect(
          notifier.resolveActionLocation(
            const ContactAction.viewProfile('c-single'),
          ),
          '/customers/c-single',
        );
      },
    );

    testWidgets('SettingsScreen hides Contacts Sync when unsupported', (
      tester,
    ) async {
      final unsupportedEnv = await createEnv(isSupported: false);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: unsupportedEnv.container,
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocaleUtils.supportedLocales,
              home: const AppExpressiveTheme(child: SettingsScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings_contacts_sync_switch')),
        findsNothing,
      );
    });

    testWidgets(
      'SettingsScreen shows Contacts Sync on Android and toggles cleanly',
      (tester) async {
        final supportedEnv = await createEnv(
          isSupported: true,
          customers: const [
            Customer(id: 'c1', name: 'Alfred', phone: '9876543210'),
          ],
          rds: const [],
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: supportedEnv.container,
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: AppLocaleUtils.supportedLocales,
                home: const AppExpressiveTheme(child: SettingsScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggleFinder = find.byKey(
          const ValueKey('settings_contacts_sync_switch'),
        );
        expect(toggleFinder, findsOneWidget);
        expect(
          find.byKey(const ValueKey('settings_contacts_sync_now_row')),
          findsNothing,
        );

        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(supportedEnv.bridge.syncCalls, 1);
        expect(
          find.byKey(const ValueKey('settings_contacts_sync_now_row')),
          findsOneWidget,
        );

        // Let the AppFeedback snackbar auto-dismiss timer complete cleanly.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      },
    );
  });
}
