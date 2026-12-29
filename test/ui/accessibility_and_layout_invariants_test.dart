import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/domain/investment_projection_card.dart';
import 'package:postfolio/core/widgets/entity/entity_list_tile.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/expressive/app_fab.dart';
import 'package:postfolio/core/widgets/shells/shell_app_bar.dart';
import 'package:postfolio/features/auth/data/auth_repository.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/auth/presentation/screens/login_screen.dart';
import 'package:postfolio/features/admin/data/admin_repository.dart';
import 'package:postfolio/features/admin/presentation/widgets/admin_agent_picker_sheet.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/presentation/screens/customer_detail_screen.dart';
import 'package:postfolio/features/customers/presentation/screens/customer_form_screen.dart';
import 'package:postfolio/features/customers/presentation/screens/customers_screen.dart';
import 'package:postfolio/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_detail_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_form_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_screen.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_form_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposits_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_deposit_sheet.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_detail_balance_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installment_tile.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_monthly_operation_card.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_payment_bottom_sheets.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_transactions_section.dart';
import 'package:postfolio/features/profile/data/profile_repository.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/screens/profile_edit_screen.dart';
import 'package:postfolio/features/profile/presentation/screens/profile_screen.dart';
import 'package:postfolio/features/settings/presentation/screens/settings_screen.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart' show SkeletonizerConfig;

void main() {
  group('360x800 @ 2.0x TextScaler Accessibility, Overflow & Tap-Target Matrix', () {
    final source = FakeDataSource();
    final customer = source.customers.first;
    final otd = source.oneTimeDeposits.first;
    final rd = source.recurringDeposits.first;

    final screens = <({String name, Widget Function() build})>[
      (name: 'LoginScreen', build: () => const LoginScreen()),
      (name: 'DashboardScreen', build: () => const DashboardScreen()),
      (name: 'CustomersScreen', build: () => const CustomersScreen()),
      (
        name: 'OneTimeDepositsScreen',
        build: () => const OneTimeDepositsScreen(),
      ),
      (
        name: 'RecurringDepositsScreen (Accounts)',
        build: () => const RecurringDepositsScreen(initialView: 'accounts'),
      ),
      (
        name: 'RecurringDepositsScreen (Monthly Hub)',
        build: () => const RecurringDepositsScreen(initialView: 'hub'),
      ),
      (
        name: 'CustomerDetailScreen',
        build: () => CustomerDetailScreen(customerId: customer.id),
      ),
      (
        name: 'OneTimeDepositDetailScreen',
        build: () => OneTimeDepositDetailScreen(depositId: otd.id),
      ),
      (
        name: 'RecurringDepositDetailScreen (Info)',
        build: () =>
            RecurringDepositDetailScreen(depositId: rd.id, initialTab: 'info'),
      ),
      (
        name: 'RecurringDepositDetailScreen (Passbook)',
        build: () => RecurringDepositDetailScreen(
          depositId: rd.id,
          initialTab: 'schedule',
        ),
      ),
      (
        name: 'RecurringDepositDetailScreen (Transactions)',
        build: () => RecurringDepositDetailScreen(
          depositId: rd.id,
          initialTab: 'transactions',
        ),
      ),
      (name: 'CustomerFormScreen', build: () => const CustomerFormScreen()),
      (
        name: 'CustomerFormScreen (Edit)',
        build: () => CustomerFormScreen(customerId: customer.id),
      ),
      (
        name: 'OneTimeDepositFormScreen',
        build: () => const OneTimeDepositFormScreen(),
      ),
      (
        name: 'OneTimeDepositFormScreen (Edit)',
        build: () => OneTimeDepositFormScreen(depositId: otd.id),
      ),
      (
        name: 'RecurringDepositFormScreen',
        build: () => const RecurringDepositFormScreen(),
      ),
      (
        name: 'RecurringDepositFormScreen (Edit)',
        build: () => RecurringDepositFormScreen(depositId: rd.id),
      ),
      (name: 'ProfileScreen', build: () => const ProfileScreen()),
      (name: 'SettingsScreen', build: () => const SettingsScreen()),
      (name: 'ProfileEditScreen', build: () => const ProfileEditScreen()),
    ];

    final accessibleDenseScreens = <({String name, Widget Function() build})>[
      (name: 'DashboardScreen', build: () => const DashboardScreen()),
      (
        name: 'RecurringDepositsScreen (Monthly Hub)',
        build: () => const RecurringDepositsScreen(initialView: 'hub'),
      ),
      (
        name: 'RecurringDepositDetailScreen (Passbook)',
        build: () => RecurringDepositDetailScreen(
          depositId: rd.id,
          initialTab: 'schedule',
        ),
      ),
      (name: 'ProfileScreen', build: () => const ProfileScreen()),
      (name: 'SettingsScreen', build: () => const SettingsScreen()),
    ];

    Future<void> pumpAndVerifyAccessibleScreen(
      WidgetTester tester, {
      required String label,
      required ThemeData theme,
      required Widget childWidget,
    }) async {
      // 360x800 logical viewport
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final authRepo = FakeAuthRepository(
        initialUser: const AuthUser(id: 'demo_user', email: 'agent@demo.com'),
      );
      addTearDown(authRepo.dispose);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(() => DateTime(2026, 4, 20)),
          authRepositoryProvider.overrideWithValue(authRepo),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository.demo(today: DateTime(2026, 4, 20)),
          ),
          adminRepositoryProvider.overrideWithValue(
            FakeAdminRepository(
              isAdmin: true,
              agents: const [
                AgentProfile(
                  id: 'demo_user',
                  name: 'Jim Gordon',
                  email: 'agent@demo.com',
                  agencyCode: 'DOP-GTM-001',
                ),
                AgentProfile(
                  id: 'agent-lucius',
                  name: 'Lucius Fox',
                  email: 'lucius@postfolio.com',
                  agencyCode: 'DOP-GTM-002',
                ),
              ],
            ),
          ),
          customerRepositoryProvider.overrideWithValue(
            FakeCustomerRepository(customers: source.customers),
          ),
          oneTimeDepositRepositoryProvider.overrideWithValue(
            FakeOneTimeDepositRepository(deposits: source.oneTimeDeposits),
          ),
          recurringDepositRepositoryProvider.overrideWithValue(
            FakeRecurringDepositRepository(deposits: source.recurringDeposits),
          ),
          rdLedgerRepositoryProvider.overrideWithValue(
            FakeRDLedgerRepository(
              transactions: source.rdTransactions,
              poDeposits: source.rdPoDeposits,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: theme,
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: const TextScaler.linear(2.0),
                  disableAnimations: true,
                ),
                child: SkeletonizerConfig(
                  data: AppTheme.skeletonizerConfig(
                    Theme.of(context).colorScheme,
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: childWidget,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);

      // Verify every visible IconButton has a tooltip and >= 48x48dp hit box.
      for (final element in find.byType(IconButton).evaluate()) {
        final widget = element.widget as IconButton;
        final renderBox = element.renderObject as RenderBox?;
        if (renderBox == null || !renderBox.hasSize) continue;
        expect(
          widget.tooltip?.trim().isNotEmpty ?? false,
          isTrue,
          reason: '$label has an unlabeled IconButton without tooltip: $widget',
        );
        expect(
          renderBox.size.width,
          greaterThanOrEqualTo(AppDimensions.minTapTarget),
          reason:
              '$label IconButton (${widget.tooltip}) width ${renderBox.size.width} < ${AppDimensions.minTapTarget}',
        );
        expect(
          renderBox.size.height,
          greaterThanOrEqualTo(AppDimensions.minTapTarget),
          reason:
              '$label IconButton (${widget.tooltip}) height ${renderBox.size.height} < ${AppDimensions.minTapTarget}',
        );
      }
    }

    for (final themeEntry in <({String name, ThemeData theme})>[
      (name: 'Light', theme: AppTheme.lightTheme),
      (name: 'Dark', theme: AppTheme.darkTheme),
    ]) {
      for (final screen in screens) {
        testWidgets(
          '${themeEntry.name} | ${screen.name}: 0 RenderFlex overflows, >=48dp tap targets, and labeled IconButtons at 360x800 @ 2.0x text',
          (tester) => pumpAndVerifyAccessibleScreen(
            tester,
            label: '${themeEntry.name} | ${screen.name}',
            theme: themeEntry.theme,
            childWidget: screen.build(),
          ),
        );
      }
    }

    for (final themeEntry in <({String name, ThemeData theme})>[
      (name: 'Accessible Light', theme: AppTheme.accessibleLightTheme),
      (name: 'Accessible Dark', theme: AppTheme.accessibleDarkTheme),
    ]) {
      for (final screen in accessibleDenseScreens) {
        testWidgets(
          '${themeEntry.name} | ${screen.name}: 0 RenderFlex overflows and >=48dp tap targets at 360x800 @ 2.0x text',
          (tester) => pumpAndVerifyAccessibleScreen(
            tester,
            label: '${themeEntry.name} | ${screen.name}',
            theme: themeEntry.theme,
            childWidget: screen.build(),
          ),
        );
      }
    }

    for (final sheetEntry
        in <({String name, Future<void> Function(BuildContext context) open})>[
          (
            name: 'RDLogPaymentSheet',
            open: (context) {
              // ignore: unawaited_futures
              showRDLogPaymentSheet(
                context,
                rdId: rd.id,
                showDepositFromPocketShortcut: true,
              );
              return Future<void>.value();
            },
          ),
          (
            name: 'RDDepositSheet',
            open: (context) {
              // ignore: unawaited_futures
              showRDDepositSheet(context, rdId: rd.id, initialCount: 1);
              return Future<void>.value();
            },
          ),
          (
            name: 'AdminAgentPickerSheet',
            open: (context) {
              // ignore: unawaited_futures
              AdminAgentPickerSheet.show(context);
              return Future<void>.value();
            },
          ),
        ]) {
      testWidgets(
        'Modal Sheet | ${sheetEntry.name}: 0 overflows and >=48dp tap targets at 360x800 @ 2.0x text',
        (tester) async {
          await pumpAndVerifyAccessibleScreen(
            tester,
            label: sheetEntry.name,
            theme: AppTheme.lightTheme,
            childWidget: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => sheetEntry.open(context),
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open Sheet'));
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('1280x800 Desktop Visual Sanctity & Flush-Right Row Geometry', () {
    final source = FakeDataSource();

    Future<ProviderContainer> createDesktopContainer() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final authRepo = FakeAuthRepository(
        initialUser: const AuthUser(
          id: 'agent-1',
          email: 'agent@postfolio.dev',
        ),
      );
      addTearDown(authRepo.dispose);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(() => DateTime(2026, 4, 20)),
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(
              initialUser: const AuthUser(
                id: 'demo_user',
                email: 'agent@demo.com',
              ),
            ),
          ),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository.demo(today: DateTime(2026, 4, 20)),
          ),
          adminRepositoryProvider.overrideWithValue(
            FakeAdminRepository(isAdmin: true),
          ),
          customerRepositoryProvider.overrideWithValue(
            FakeCustomerRepository(customers: source.customers),
          ),
          oneTimeDepositRepositoryProvider.overrideWithValue(
            FakeOneTimeDepositRepository(deposits: source.oneTimeDeposits),
          ),
          recurringDepositRepositoryProvider.overrideWithValue(
            FakeRecurringDepositRepository(deposits: source.recurringDeposits),
          ),
          rdLedgerRepositoryProvider.overrideWithValue(
            FakeRDLedgerRepository(
              transactions: source.rdTransactions,
              poDeposits: source.rdPoDeposits,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    Future<void> pumpDesktop(
      WidgetTester tester,
      ProviderContainer container,
      Widget home,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(disableAnimations: true),
                child: SkeletonizerConfig(
                  data: AppTheme.skeletonizerConfig(
                    Theme.of(context).colorScheme,
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: home,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    }

    testWidgets(
      'OTD, RD, and Customer list views pin 3-dot menus flush-right and align SearchBar top & width',
      (tester) async {
        final container = await createDesktopContainer();
        final searchBarTops = <String, double>{};

        for (final entry in <({String name, Widget screen})>[
          (
            name: 'OneTimeDepositsScreen',
            screen: const OneTimeDepositsScreen(),
          ),
          (
            name: 'RecurringDepositsScreen',
            screen: const RecurringDepositsScreen(initialView: 'accounts'),
          ),
          (name: 'CustomersScreen', screen: const CustomersScreen()),
        ]) {
          await pumpDesktop(tester, container, entry.screen);

          final searchBarRect = tester.getRect(find.byType(SearchBar));
          searchBarTops[entry.name] = searchBarRect.top;
          // At 1280dp desktop, ListDetailScaffold allocates ~42% (clamped 440..540dp)
          // to the master list pane so names and search hints do not cramp.
          final expectedListPaneWidth = (1280.0 * 0.42).clamp(
            AppDimensions.listPaneWidthLarge,
            AppDimensions.listPaneWidthMax,
          );
          expect(
            expectedListPaneWidth - searchBarRect.width,
            lessThanOrEqualTo(40.0),
            reason:
                '${entry.name} SearchBar should span the List-Detail master pane width',
          );
          // Expanded+ (>= 840dp) promotes the Create CTA to ShellAppBar and omits
          // the overlapping floating AppExtendedFab.
          expect(
            find.descendant(
              of: find.byType(ShellAppBar),
              matching: find.byType(AppButton),
            ),
            findsOneWidget,
            reason:
                '${entry.name} should host desktop Create CTA in ShellAppBar',
          );
          expect(
            find.byType(FloatingActionButton),
            findsNothing,
            reason:
                '${entry.name} should omit mobile FAB when ShellAppBar Create CTA is shown',
          );
          if (entry.name == 'CustomersScreen') {
            // Embedded CustomerDetailScreen inside ListDetailScaffold also
            // promotes its + Add deposit menu to the detail header with no FAB.
            expect(
              find.byKey(const ValueKey('customer_detail_add_deposit_button')),
              findsOneWidget,
            );
            expect(find.byType(AppFabMenu), findsNothing);
          }

          final tiles = find.byType(EntityListTile);
          expect(tiles, findsWidgets);
          for (var i = 0; i < tiles.evaluate().length; i++) {
            final tileFinder = tiles.at(i);
            final tileRect = tester.getRect(tileFinder);
            final menuFinder = find.descendant(
              of: tileFinder,
              matching: find.byTooltip(t.common.moreOptions),
            );
            expect(menuFinder, findsOneWidget);
            final menuRect = tester.getRect(menuFinder);
            expect(menuRect.width, equals(AppDimensions.minTapTarget));
            expect(
              tileRect.right - menuRect.right,
              equals(0.0),
              reason:
                  '${entry.name} row #$i left dead empty space (${tileRect.right - menuRect.right}px) after 3-dot menu',
            );
          }
        }

        expect(
          searchBarTops['RecurringDepositsScreen'],
          equals(searchBarTops['OneTimeDepositsScreen']),
          reason: 'SearchBar vertical offset should not jump between OTD and RD tabs',
        );
        expect(
          searchBarTops['CustomersScreen'],
          equals(searchBarTops['OneTimeDepositsScreen']),
        );
      },
    );

    testWidgets(
      'Monthly Hub, RD Passbook, and Live Projection Card align trailing figures & actions flush-right on desktop',
      (tester) async {
        final container = await createDesktopContainer();

        // 1. Monthly Hub cards
        await pumpDesktop(
          tester,
          container,
          const RecurringDepositsScreen(initialView: 'hub'),
        );
        final hubCards = find.byType(RDMonthlyOperationCard);
        expect(hubCards, findsWidgets);
        final firstHubCard = hubCards.first;
        final menuFinder = find.descendant(
          of: firstHubCard,
          matching: find.byTooltip(t.common.moreOptions),
        );
        expect(menuFinder, findsOneWidget);
        final menuRect = tester.getRect(menuFinder);
        final owesTexts = find.descendant(
          of: firstHubCard,
          matching: find.textContaining('₹'),
        );
        expect(owesTexts, findsWidgets);
        // On the desktop workbench single-row card, the trailing cluster places
        // money beside the fixed Call + Collect/Deposit action slot directly left
        // of the 3-dot overflow menu.
        final headlineRect = tester.getRect(owesTexts.first);
        final cardRect = tester.getRect(firstHubCard);
        expect(
          headlineRect.left,
          greaterThan(cardRect.center.dx),
          reason:
              'Monthly Hub money figure should stay in the trailing cluster',
        );
        expect(
          menuRect.left - headlineRect.right,
          greaterThanOrEqualTo(0.0),
          reason: 'Monthly Hub money figure must sit left of the 3-dot menu',
        );
        expect(
          cardRect.right - menuRect.right,
          equals(0.0),
          reason: 'Monthly Hub 3-dot overflow menu should remain flush-right',
        );

        // 2. RD Detail balance header action row & installment tiles
        await pumpDesktop(
          tester,
          container,
          RecurringDepositDetailScreen(
            depositId: source.recurringDeposits.first.id,
            initialTab: 'schedule',
          ),
        );
        final balanceHeader = find.byType(RDDetailBalanceHeader);
        expect(balanceHeader, findsOneWidget);
        final headerRect = tester.getRect(balanceHeader);
        final headerMenuRect = tester.getRect(
          find.descendant(
            of: balanceHeader,
            matching: find.byTooltip(
              t.recurringDeposits.ledger.passbook.poActionsTooltip,
            ),
          ),
        );
        expect(
          headerRect.right - headerMenuRect.right,
          lessThanOrEqualTo(20.0),
          reason:
              'RDDetailBalanceHeader left dead right space after 3-dot menu',
        );

        final instTile = find.byType(RDInstallmentTile).first;
        final instRect = tester.getRect(instTile);
        final instMoney = find.descendant(
          of: instTile,
          matching: find.textContaining('₹'),
        );
        expect(
          instRect.right - tester.getRect(instMoney.first).right,
          lessThanOrEqualTo(28.0),
          reason: 'RDInstallmentTile amount floated away from right edge',
        );

        // 3. InvestmentProjectionCard on OTD form
        await pumpDesktop(tester, container, const OneTimeDepositFormScreen());
        final principalField = find.ancestor(
          of: find.textContaining(t.oneTimeDeposits.fields.principalAmount),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(principalField, '100000');
        await tester.pumpAndSettle();

        final projCard = find.byType(InvestmentProjectionCard);
        expect(projCard, findsOneWidget);
        final projRect = tester.getRect(projCard);
        final projMoney = find.descendant(
          of: projCard,
          matching: find.textContaining('₹1,00,000'),
        );
        expect(
          projRect.right - tester.getRect(projMoney.first).right,
          lessThanOrEqualTo(24.0),
          reason: 'InvestmentProjectionCard value floated in center instead of flush-right',
        );
      },
    );

    testWidgets(
      'Dashboard, Profile, Settings, and Customer/RD Detail screens render cleanly at 1280x800',
      (tester) async {
        final container = await createDesktopContainer();

        for (final screen in <Widget>[
          const DashboardScreen(),
          const ProfileScreen(),
          const SettingsScreen(),
          CustomerDetailScreen(customerId: source.customers.first.id),
          RecurringDepositDetailScreen(
            depositId: source.recurringDeposits.first.id,
            initialTab: 'info',
          ),
        ]) {
          await pumpDesktop(tester, container, screen);
          if (screen is CustomerDetailScreen) {
            expect(
              find.byKey(const ValueKey('customer_detail_add_deposit_button')),
              findsOneWidget,
            );
            expect(find.byType(AppFabMenu), findsNothing);
            await tester.tap(
              find.byKey(const ValueKey('customer_detail_add_deposit_button')),
            );
            await tester.pumpAndSettle();
            expect(find.text(t.recurringDeposits.newDeposit), findsOneWidget);
            expect(find.text(t.oneTimeDeposits.newDeposit), findsOneWidget);
            await tester.tapAt(Offset.zero);
            await tester.pumpAndSettle();
          }
        }

        // On wide desktop, RecurringDepositDetailScreen flattens Passbook,
        // Payments, and PO Deposits into one 3-segment right-pane switcher with
        // no nested RDTransactionsTab bar.
        expect(find.byType(AppButtonGroup<RDDetailTab>), findsOneWidget);
        expect(find.byType(AppButtonGroup<RDTransactionsTab>), findsNothing);
        final paymentsPrefix = t.recurringDeposits.ledger.passbook
            .paymentsSegment(count: '')
            .split('(')
            .first
            .trim();
        await tester.tap(
          find.descendant(
            of: find.byType(AppButtonGroup<RDDetailTab>),
            matching: find.textContaining(paymentsPrefix),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(AppButtonGroup<RDTransactionsTab>), findsNothing);
        expect(
          tester
              .widget<RDTransactionsSection>(find.byType(RDTransactionsSection))
              .forcedTab,
          RDTransactionsTab.payments,
        );

        final poVisitsPrefix = t.recurringDeposits.ledger.passbook
            .poDepositsSegment(count: '')
            .split('(')
            .first
            .trim();
        await tester.tap(
          find.descendant(
            of: find.byType(AppButtonGroup<RDDetailTab>),
            matching: find.textContaining(poVisitsPrefix),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(AppButtonGroup<RDTransactionsTab>), findsNothing);
        expect(
          tester
              .widget<RDTransactionsSection>(find.byType(RDTransactionsSection))
              .forcedTab,
          RDTransactionsTab.poDeposits,
        );
        expect(tester.takeException(), isNull);

        // Verify compact phone (360x800) and large-text desktop (1280x800 @ 2.0x)
        // keep AppFabMenu and omit the header Add button.
        for (final variant in <(Size, double)>[
          (const Size(360, 800), 1.0),
          (const Size(1280, 800), 2.0),
        ]) {
          tester.view.physicalSize = variant.$1;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    disableAnimations: true,
                    textScaler: TextScaler.linear(variant.$2),
                  ),
                  child: child!,
                ),
                home: CustomerDetailScreen(
                  customerId: source.customers.first.id,
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          expect(
            find.byKey(const ValueKey('customer_detail_add_deposit_button')),
            findsNothing,
          );
          final fabMenu = tester.widget<AppFabMenu>(find.byType(AppFabMenu));
          expect(fabMenu.actions.map((a) => a.label).toList(), [
            t.recurringDeposits.newDeposit,
            t.oneTimeDeposits.newDeposit,
          ]);
          expect(tester.takeException(), isNull);
        }

        // Verify Expanded viewport (1100x800, 840..1199dp) promotes list Create
        // CTAs and standalone CustomerDetailScreen Add menu to headers across
        // all four screens with zero floating FABs.
        tester.view.physicalSize = const Size(1100, 800);
        tester.view.devicePixelRatio = 1.0;
        for (final screen in <Widget>[
          const CustomersScreen(),
          const OneTimeDepositsScreen(),
          const RecurringDepositsScreen(initialView: 'accounts'),
          CustomerDetailScreen(customerId: source.customers.first.id),
        ]) {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: screen,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          if (screen is CustomerDetailScreen) {
            expect(
              find.byKey(const ValueKey('customer_detail_add_deposit_button')),
              findsOneWidget,
            );
          } else {
            expect(
              find.descendant(
                of: find.byType(ShellAppBar),
                matching: find.byType(AppButton),
              ),
              findsOneWidget,
            );
          }
          expect(find.byType(FloatingActionButton), findsNothing);
          expect(find.byType(AppFabMenu), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
