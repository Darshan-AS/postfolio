import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_menu.dart';
import 'package:postfolio/core/widgets/layout/entity_avatar.dart';
import 'package:postfolio/core/widgets/layout/entity_hero.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposits_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_capsule.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_toolbar.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_monthly_operation_card.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_monthly_operations_view.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_payment_bottom_sheets.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_status_pill.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart'
    show Skeletonizer, SkeletonizerConfig;

/// The Monthly Hub's controls and states: uniform KPI filters, sort sheet,
/// fixed Serial # order, `#` avatars with hero tags, top-right money column,
/// M3E capsule + pill, unified AppButton Collect / Deposit actions, and Settled rows.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  final source = FakeDataSource();
  final ops = t.recurringDeposits.monthlyOperations;

  const oneAccount = 'Alfred Pennyworth';

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<ProviderContainer> pumpHub(
    WidgetTester tester, {
    double width = 360,
    double height = 800,
    double textScale = 1.0,
    bool disableAnimations = true,
    DateTime? today,
  }) async {
    tester.view.physicalSize = Size(width, height) * 2.0;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final ledger = FakeRDLedgerRepository(
      transactions: source.rdTransactions,
      poDeposits: source.rdPoDeposits,
      absorptions: source.rdFeeAbsorptions,
    );
    final deposits = FakeRecurringDepositRepository(
      deposits: source.recurringDeposits,
    );
    addTearDown(ledger.dispose);
    addTearDown(deposits.dispose);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(
          () => today ?? FakeDataSource.defaultReferenceDate,
        ),
        customerRepositoryProvider.overrideWithValue(
          FakeCustomerRepository(customers: source.customers),
        ),
        recurringDepositRepositoryProvider.overrideWithValue(deposits),
        rdLedgerRepositoryProvider.overrideWithValue(ledger),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: disableAnimations,
              ),
              child: SkeletonizerConfig(
                data: AppTheme.skeletonizerConfig(
                  Theme.of(context).colorScheme,
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: const Scaffold(body: RDMonthlyOperationsView()),
        ),
      ),
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    return container;
  }

  group('Monthly Hub controls', () {
    testWidgets('due-window group and sort sheet drive the Hub state', (
      tester,
    ) async {
      final container = await pumpHub(tester, height: 3600);
      expect(find.byType(RDMonthlyOperationCard), findsWidgets);
      RDHubFiltersState filters() => container.read(rDHubFiltersProvider);
      final kpis = container.read(monthlyOperationsKpiProvider);
      final firstHalf = ops.toolbar.window15th(count: kpis.firstHalfCount);

      expect(find.text(ops.toolbar.windowAll), findsOneWidget);
      expect(find.text(firstHalf), findsOneWidget);
      expect(
        find.text(ops.toolbar.windowEom(count: kpis.secondHalfCount)),
        findsOneWidget,
      );

      expect(filters().dueWindow, RDDueWindowFilter.all);
      await tester.tap(find.text(firstHalf));
      await settle(tester);
      expect(filters().dueWindow, RDDueWindowFilter.firstHalf);

      await tester.tap(find.text(ops.toolbar.windowAll));
      await settle(tester);
      expect(filters().dueWindow, RDDueWindowFilter.all);

      // Sort sheet switches from default Serial # to Overdue first and resets cleanly.
      expect(filters().sortField, RDHubSortField.serialNo);
      expect(filters().sortDirection, SortDirection.asc);
      await tester.tap(find.byTooltip(ops.toolbar.sort));
      await settle(tester);
      expect(find.text(ops.toolbar.sortByOverdue), findsOneWidget);
      await tester.tap(find.text(ops.toolbar.sortByOverdue));
      await settle(tester);
      expect(filters().sortField, RDHubSortField.overdueFirst);

      await tester.tap(find.text(t.common.clear));
      await settle(tester);
      expect(filters().sortField, RDHubSortField.serialNo);
      expect(filters().sortDirection, SortDirection.asc);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Hero In hand, 2x2 live cluster, and Paid to PO strip act as filters, announce breakdown semantics, and filter by Cash/UPI/Bank/Chq',
      (tester) async {
        final container = await pumpHub(tester);

        // Hero In hand tile uses inHand palette and swaps toolbar to 4 payment modes.
        final inHandTile = find.ancestor(
          of: find.text(ops.kpis.inHand),
          matching: find.byType(AppGroupTile),
        );
        final inHandPalette = AppFinancialColors.of(
          tester.element(inHandTile),
        ).inHand;
        expect(
          tester.widget<AppGroupTile>(inHandTile).color,
          inHandPalette.container,
        );
        expect(tester.widget<AppGroupTile>(inHandTile).selected, isFalse);

        // Connected Custody strip displays Cash bag, In bank, and Move action below In hand.
        expect(find.text(ops.kpis.cashBag), findsOneWidget);
        expect(find.text(ops.kpis.inBank), findsOneWidget);
        expect(find.text(ops.kpis.moveAction), findsOneWidget);

        // TalkBack semantics on In hand include total + Cash bag / In bank breakdown.
        final heroSemantics = tester.getSemantics(inHandTile);
        expect(heroSemantics.label, contains(ops.kpis.inHand));
        expect(heroSemantics.label, contains('Cash'));

        await tester.tap(find.text(ops.kpis.inHand));
        await settle(tester);
        expect(
          container.read(rDHubFiltersProvider).status,
          RDMonthlyFilter.inHand,
        );
        expect(tester.widget<AppGroupTile>(inHandTile).selected, isTrue);
        expect(find.byType(AppButtonGroup<RDPaymentMode?>), findsOneWidget);
        expect(find.byType(AppButtonGroup<RDDueWindowFilter>), findsNothing);

        // Tapping individual Cash / UPI / Bank / Chq segments updates inHandMode cleanly.
        final kpis = container.read(monthlyOperationsKpiProvider);
        for (final entry in <(String, RDPaymentMode)>[
          (
            ops.toolbar.bucketCash(
              count: kpis.inHandCountFor(RDPaymentMode.cash),
            ),
            RDPaymentMode.cash,
          ),
          (
            ops.toolbar.bucketUpi(
              count: kpis.inHandCountFor(RDPaymentMode.upi),
            ),
            RDPaymentMode.upi,
          ),
          (
            ops.toolbar.bucketBank(
              count: kpis.inHandCountFor(RDPaymentMode.bankTransfer),
            ),
            RDPaymentMode.bankTransfer,
          ),
          (
            ops.toolbar.bucketCheque(
              count: kpis.inHandCountFor(RDPaymentMode.cheque),
            ),
            RDPaymentMode.cheque,
          ),
        ]) {
          await tester.tap(find.text(entry.$1));
          await settle(tester);
          expect(container.read(rDHubFiltersProvider).inHandMode, entry.$2);
        }

        // Tapping In hand again resets to all and restores the due-window toolbar.
        await tester.tap(find.text(ops.kpis.inHand));
        await settle(tester);
        expect(
          container.read(rDHubFiltersProvider).status,
          RDMonthlyFilter.all,
        );
        expect(container.read(rDHubFiltersProvider).inHandMode, isNull);
        expect(find.byType(AppButtonGroup<RDDueWindowFilter>), findsOneWidget);

        // 2x2 cluster tiles: Due, Overdue, Receivable, Settled (in RDHubHeader), and Paid to PO (in RDHubPaidToPoStrip).
        for (final entry in <(String, RDMonthlyFilter, Type)>[
          (ops.kpis.due, RDMonthlyFilter.due, RDHubHeader),
          (ops.kpis.overdue, RDMonthlyFilter.overdue, RDHubHeader),
          (ops.kpis.receivable, RDMonthlyFilter.receivable, RDHubHeader),
          (ops.kpis.settled, RDMonthlyFilter.settled, RDHubHeader),
          (ops.kpis.paidToPo, RDMonthlyFilter.paidToPo, RDHubPaidToPoStrip),
        ]) {
          final labelFinder = find.descendant(
            of: find.byType(entry.$3),
            matching: find.text(entry.$1),
          );
          await tester.tap(labelFinder);
          await settle(tester);
          expect(container.read(rDHubFiltersProvider).status, entry.$2);
          await tester.tap(labelFinder);
          await settle(tester);
          expect(
            container.read(rDHubFiltersProvider).status,
            RDMonthlyFilter.all,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'inline Paid to PO month stepper updates only Paid to PO and tapping month resets to current month',
      (tester) async {
        final container = await pumpHub(tester);
        DateTime month() => container.read(rDHubMonthProvider);
        final beforeKpis = container.read(monthlyOperationsKpiProvider);

        expect(month(), DateTime(2026, 10));

        await tester.tap(find.byTooltip(ops.nextMonth));
        await settle(tester);
        expect(month(), DateTime(2026, 11));

        final afterNext = container.read(monthlyOperationsKpiProvider);
        expect(afterNext.inHandAmount, beforeKpis.inHandAmount);
        expect(afterNext.overdueAmount, beforeKpis.overdueAmount);
        expect(afterNext.settledCount, beforeKpis.settledCount);

        // Tapping the month label away from current month resets back to Oct 2026.
        await tester.tap(find.byTooltip(ops.currentMonth));
        await settle(tester);
        expect(month(), DateTime(2026, 10));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Monthly Hub layout', () {
    testWidgets(
      'Deposit from pocket via Collect sheet shortcut and row menu opens Deposit sheet',
      (tester) async {
        await pumpHub(tester, height: 3600);
        final cardFinder = find
            .byWidgetPredicate(
              (w) =>
                  w is RDMonthlyOperationCard &&
                  w.item.canDepositFromPocket &&
                  w.onDepositFromPocket != null,
            )
            .first;
        final targetCard = tester.widget<RDMonthlyOperationCard>(cardFinder);
        final customer = targetCard.item.deposit.customerName!;
        final expectedTitle = t.recurringDeposits.ledger.depositTitleFor(
          n: targetCard.item.fromPocketInstallmentCount.toString(),
          customer: customer,
        );

        // Path 1: Collect button -> inline "Not paid yet? Deposit from pocket" shortcut.
        await tester.tap(
          find.descendant(
            of: cardFinder,
            matching: find.text(ops.card.collectShort),
          ),
        );
        await settle(tester);
        final shortcut = find.text(
          t.recurringDeposits.ledger.depositFromPocketShortcut,
        );
        expect(shortcut, findsOneWidget);

        await tester.tap(shortcut);
        await settle(tester);
        expect(find.text(expectedTitle), findsOneWidget);

        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.text(expectedTitle), findsNothing);

        // Path 2: accessible row overflow menu.
        await tester.tap(
          find.descendant(
            of: cardFinder,
            matching: find.byTooltip(t.common.moreOptions),
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        await tester.tap(find.text(ops.card.depositFromPocket));
        await settle(tester);
        expect(find.text(expectedTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'rows show #serial in avatar with hero tag, Inst N in subtitle, live money & base /mo in top-right, '
      'and Collect / tonal Deposit / Settled actions',
      (tester) async {
        await pumpHub(tester, height: 3600);

        final cards = tester
            .widgetList<RDMonthlyOperationCard>(
              find.byType(RDMonthlyOperationCard),
            )
            .toList();
        expect(cards, isNotEmpty);

        // Fixed Serial # default order keeps #1 (Alfred Pennyworth) first with Hub hero tag.
        expect(cards.first.item.deposit.customerName, oneAccount);
        expect(
          cards.first.heroTag,
          EntityHero.tagFrom(EntityHero.rdHub, cards.first.item.deposit.id),
        );
        expect(
          find.descendant(
            of: find.byType(EntityAvatar),
            matching: find.text(cards.first.item.deposit.avatarLabel),
          ),
          findsWidgets,
        );

        // Unified AppButton Collect + Deposit + 2-step Paid | PO track + clean Settled edge.
        expect(find.text(ops.card.collectShort), findsWidgets);
        expect(find.text(ops.card.deposit), findsWidgets);
        expect(find.text(ops.card.stepPaid), findsWidgets);
        expect(find.text(ops.card.stepPo), findsWidgets);

        final settledCard = cards.firstWhere((c) => c.item.isSettled);
        expect(
          find.descendant(
            of: find.byWidget(settledCard),
            matching: find.byType(AppButton),
          ),
          findsNothing,
        );

        // Top-right money column shows totalOutstanding and base /mo when they differ.
        final overdueWithDiff = cards.firstWhere(
          (c) =>
              c.item.isCustomerPending &&
              c.item.totalOutstanding > c.item.deposit.installmentAmount,
        );
        final cardFinder = find.byWidget(overdueWithDiff);
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text(
              overdueWithDiff.item.totalOutstanding.toRupeeFormat(),
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.text(
              ops.card.basePerMonth(
                amount: overdueWithDiff.item.deposit.installmentAmount
                    .toRupeeFormat(),
              ),
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('Deposit action is tonal, Collect action is filled', (
      tester,
    ) async {
      await pumpHub(tester, height: 3600);
      final actionButtons = tester
          .widgetList<AppButton>(
            find.descendant(
              of: find.byType(RDOperationActionButton),
              matching: find.byType(AppButton),
            ),
          )
          .toList();
      final deposits = actionButtons
          .where((button) => button.label == ops.card.deposit)
          .toList();
      expect(deposits, isNotEmpty);
      for (final button in deposits) {
        expect(button.variant, AppButtonVariant.tonal, reason: button.label);
      }

      final collects = actionButtons
          .where((button) => button.label == ops.card.collectShort)
          .toList();
      expect(collects, isNotEmpty);
      for (final collect in collects) {
        expect(collect.variant, AppButtonVariant.filled);
      }
    });

    testWidgets(
      'Hero In hand sits above 2x2 live cluster at 360dp and side-by-side at 840dp',
      (tester) async {
        await pumpHub(tester, width: 360, height: 1200);

        Rect tileRect(String label, {Type scope = RDHubHeader}) =>
            tester.getRect(
              find.ancestor(
                of: find.descendant(
                  of: find.byType(scope),
                  matching: find.text(label),
                ),
                matching: find.byType(AppGroupTile),
              ),
            );

        final hero = tileRect(ops.kpis.inHand);
        final custody = tileRect(ops.kpis.cashBag);
        final due = tileRect(ops.kpis.due);
        final overdue = tileRect(ops.kpis.overdue);
        final receivable = tileRect(ops.kpis.receivable);
        final settled = tileRect(ops.kpis.settled);
        final paidToPo = tileRect(ops.kpis.paidToPo, scope: RDHubPaidToPoStrip);

        // Phone (360dp): Hero In hand + connected Custody strip sit above 2x2 cluster.
        expect(custody.top, greaterThan(hero.bottom));
        expect(due.top, greaterThan(custody.bottom));
        expect(due.top, overdue.top);
        expect(receivable.top, greaterThan(due.bottom));
        expect(receivable.top, settled.top);
        expect(paidToPo.top, greaterThan(settled.bottom));

        // Expanded (840dp): Hero In hand + Custody strip sit left of the 2x2 cluster.
        tester.view.physicalSize =
            const Size(AppDimensions.breakpointExpanded, 1200) * 2.0;
        await settle(tester);
        final heroWide = tileRect(ops.kpis.inHand);
        final custodyWide = tileRect(ops.kpis.cashBag);
        final dueWide = tileRect(ops.kpis.due);
        final settledWide = tileRect(ops.kpis.settled);
        expect(custodyWide.top, greaterThan(heroWide.bottom));
        expect(dueWide.left, greaterThan(heroWide.right));
        expect(heroWide.top, dueWide.top);
        expect(custodyWide.bottom, closeTo(settledWide.bottom, 1.0));
      },
    );
  });

  group('Monthly Hub spacing', () {
    const roomy = 700.0;

    testWidgets(
      'the 2-step track aligns cleanly across rows with Collect, Deposit, and Settled',
      (tester) async {
        await pumpHub(tester, width: roomy, height: 3600);

        final leftPositions = <double>[];
        for (final element in find.byType(RDMonthlyOperationCard).evaluate()) {
          final card = find.byWidget(element.widget);
          final capsule = tester.getRect(
            find.descendant(of: card, matching: find.byType(RDHubStageCapsule)),
          );
          leftPositions.add(capsule.left);
        }
        expect(leftPositions, isNotEmpty);
        final sorted = [...leftPositions]..sort();
        expect(sorted.last - sorted.first, lessThanOrEqualTo(1));
      },
    );

    testWidgets('a tile\'s text starts on the edge a row\'s avatar starts on', (
      tester,
    ) async {
      await pumpHub(tester, height: 1600);
      for (final label in [
        ops.kpis.inHand,
        ops.kpis.due,
        ops.kpis.receivable,
      ]) {
        expect(
          tester
              .getRect(
                find.descendant(
                  of: find.byType(RDHubHeader),
                  matching: find.text(label),
                ),
              )
              .left,
          2 * AppDimensions.pageMargin,
        );
      }
    });

    testWidgets(
      'where the search hint does not fit, the pill shows the short one',
      (tester) async {
        await pumpHub(tester);
        expect(find.text(t.common.search), findsOneWidget);
        expect(find.text(ops.searchHint), findsNothing);
      },
    );

    testWidgets('where the search hint fits, it is shown whole', (
      tester,
    ) async {
      await pumpHub(tester, width: roomy);
      final hint = find.text(ops.searchHint);
      expect(hint, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: hint, matching: find.byType(RichText)).first,
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    });

    testWidgets(
      'sort button uses shared Sorting01 icon and toggles Badge visibility',
      (tester) async {
        final container = await pumpHub(tester);

        Badge sortBadge() => tester.widget<Badge>(
          find.descendant(
            of: find.byTooltip(ops.toolbar.sort),
            matching: find.byType(Badge),
          ),
        );
        final sortIcon = tester.widget<AppIcon>(
          find.descendant(
            of: find.byTooltip(ops.toolbar.sort),
            matching: find.byType(AppIcon),
          ),
        );
        expect(sortIcon.icon, HugeIcons.strokeRoundedSorting01);
        expect(sortBadge().isLabelVisible, isFalse);

        container
            .read(rDHubFiltersProvider.notifier)
            .setSort(RDHubSortField.overdueFirst, SortDirection.asc);
        await settle(tester);
        expect(sortBadge().isLabelVisible, isTrue);
      },
    );

    testWidgets(
      'RDHubStageCapsule renders all 7 tracks with full-opacity muted foreground and scaled icons at 2.0x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800) * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      RDHubStageCapsule(
                        key: ValueKey('track_baseline'),
                        track: RDHubBaselineTrack(),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_overdue_1'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerOverdue(months: 1),
                          po: RDPoStep.pending,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_overdue_3'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerOverdue(months: 3),
                          po: RDPoStep.pending,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_due'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerDueToday(),
                          po: RDPoStep.pending,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_upcoming'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerUpcoming(),
                          po: RDPoStep.pending,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_partial'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerPartial(),
                          po: RDPoStep.pending,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_receivable'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerReceivable(),
                          po: RDPoStep.deposited,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_inhand'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerPaid(),
                          po: RDPoStep.pending,
                        ),
                      ),
                      RDHubStageCapsule(
                        key: ValueKey('track_settled'),
                        track: RDHubTwoStepTrack(
                          customer: RDCustomerPaid(),
                          po: RDPoStep.deposited,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final statuses = t.recurringDeposits.ledger.statuses;
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('track_baseline')),
            matching: find.byType(RDStatusPill),
          ),
          findsOneWidget,
        );
        expect(find.text(statuses.overdue), findsOneWidget);
        expect(find.text(ops.card.lateMonthsShort(n: 3)), findsOneWidget);
        expect(find.text(statuses.dueToday), findsOneWidget);
        expect(find.text(ops.card.partialShort), findsOneWidget);
        expect(find.text(ops.card.stepUnpaid), findsNWidgets(2));
        expect(find.text(ops.card.stepPaid), findsNWidgets(2));

        // Upcoming chip uses full-opacity onSurfaceVariant (never attenuated by 0.7 alpha)
        // and scales its icon with textScaler (12 * 2.0 = 24.0).
        final upcomingFinder = find.byKey(const ValueKey('track_upcoming'));
        final ctx = tester.element(upcomingFinder);
        final upcomingText = tester.widget<Text>(
          find.descendant(
            of: upcomingFinder,
            matching: find.text(ops.card.stepUnpaid),
          ),
        );
        expect(
          upcomingText.style?.color,
          Theme.of(ctx).colorScheme.onSurfaceVariant,
        );

        final upcomingIcon = tester.widget<AppIcon>(
          find
              .descendant(of: upcomingFinder, matching: find.byType(AppIcon))
              .first,
        );
        expect(upcomingIcon.size, AppDimensions.iconXs * 2.0);
      },
    );

    testWidgets(
      'collect sheet with Deposit from pocket shortcut fits 360x800 @ 2.0x text and confirms before discarding modified input',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800) * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final ledger = FakeRDLedgerRepository(
          transactions: source.rdTransactions,
          poDeposits: source.rdPoDeposits,
          absorptions: source.rdFeeAbsorptions,
        );
        final deposits = FakeRecurringDepositRepository(
          deposits: source.recurringDeposits,
        );
        addTearDown(ledger.dispose);
        addTearDown(deposits.dispose);

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clockProvider.overrideWithValue(
              () => FakeDataSource.defaultReferenceDate,
            ),
            customerRepositoryProvider.overrideWithValue(
              FakeCustomerRepository(customers: source.customers),
            ),
            recurringDepositRepositoryProvider.overrideWithValue(deposits),
            rdLedgerRepositoryProvider.overrideWithValue(ledger),
          ],
        );
        addTearDown(container.dispose);

        RDLogPaymentOutcome? outcome;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () async {
                        outcome = await showRDLogPaymentSheet(
                          context,
                          rdId: source.recurringDeposits.first.id,
                          initialAmount: 1000,
                          showDepositFromPocketShortcut: true,
                        );
                      },
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Modify the amount so hasUnsavedInput becomes true, then tap Deposit from pocket shortcut.
        await tester.enterText(find.byType(TextFormField).first, '2500');
        await tester.pump();
        await tester.tap(
          find.text(t.recurringDeposits.ledger.depositFromPocketShortcut),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(t.recurringDeposits.ledger.discardChangesTitle),
          findsOneWidget,
        );
        await tester.tap(find.text(t.recurringDeposits.ledger.discard));
        await tester.pumpAndSettle();
        expect(outcome, RDLogPaymentOutcome.depositFromPocket);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'collectedPendingPo row announces its readyForPoAmount in TalkBack semantics instead of settled',
      (tester) async {
        await pumpHub(tester, height: 3600);
        final cards = tester
            .widgetList<RDMonthlyOperationCard>(
              find.byType(RDMonthlyOperationCard),
            )
            .toList();
        final inHandCard = cards.firstWhere(
          (c) =>
              c.item.displayStatus(FakeDataSource.defaultReferenceDate) ==
              RDInstallmentDisplayStatus.collectedPendingPo,
        );
        final rowSemantics = tester.getSemantics(find.byWidget(inHandCard));
        expect(
          rowSemantics.label,
          contains(inHandCard.item.readyForPoAmount.toRupeeFormat()),
        );
      },
    );
  });

  group(
    'Monthly Hub states at 360dp wide: no overflow, labelled 44dp icon buttons',
    () {
      const tallWindow = 3600.0;

      final states =
          <
            ({
              String name,
              DateTime? today,
              Future<void> Function(
                WidgetTester tester,
                ProviderContainer container,
              )
              arrange,
              Finder expects,
              bool hasRows,
            })
          >[
            (
              name: 'default serial order with mixed states',
              today: null,
              arrange: (tester, container) async {},
              expects: find.byType(RDMonthlyOperationCard),
              hasRows: true,
            ),
            (
              name: 'another month, Paid to PO filter selected',
              today: null,
              arrange: (tester, container) async {
                container.read(rDHubMonthProvider.notifier).previousMonth();
                container
                    .read(rDHubFiltersProvider.notifier)
                    .setStatus(RDMonthlyFilter.paidToPo);
              },
              expects: find.text(ops.kpis.paidToPo),
              hasRows: true,
            ),
            (
              name: 'In hand filter swaps toolbar to Cash / UPI / Bank / Chq',
              today: null,
              arrange: (tester, container) async {
                container
                    .read(rDHubFiltersProvider.notifier)
                    .setStatus(RDMonthlyFilter.inHand);
              },
              expects: find.byType(AppButtonGroup<RDPaymentMode?>),
              hasRows: true,
            ),
            (
              name: 'overdue accounts sorted by Overdue first',
              today: DateTime(2026, 12, 20),
              arrange: (tester, container) async {
                final filters = container.read(rDHubFiltersProvider.notifier);
                filters.setSort(RDHubSortField.overdueFirst, SortDirection.asc);
                filters.setStatus(RDMonthlyFilter.overdue);
              },
              expects: find.byType(RDOperationActionButton),
              hasRows: true,
            ),
            (
              name: 'no account matches the search',
              today: null,
              arrange: (tester, container) async {
                container
                    .read(rDHubFiltersProvider.notifier)
                    .setSearchQuery('no such account');
              },
              expects: find.text(ops.noFilterResults),
              hasRows: false,
            ),
          ];

      for (final textScale in const [1.0, 1.3, 2.0]) {
        for (final state in states) {
          testWidgets('${state.name} @ ${textScale}x text', (tester) async {
            final container = await pumpHub(
              tester,
              height: tallWindow,
              textScale: textScale,
              today: state.today,
            );
            await state.arrange(tester, container);
            await settle(tester);

            expect(tester.takeException(), isNull);
            expect(state.expects, findsWidgets);
            expect(
              find.byType(RDMonthlyOperationCard),
              state.hasRows ? findsWidgets : findsNothing,
            );

            for (final element in find.byType(IconButton).evaluate()) {
              final widget = element.widget as IconButton;
              final renderBox = element.renderObject as RenderBox?;
              if (renderBox == null || !renderBox.hasSize) continue;
              expect(
                widget.tooltip?.trim().isNotEmpty ?? false,
                isTrue,
                reason: '${state.name}: an IconButton has no tooltip: $widget',
              );
              expect(
                renderBox.size.shortestSide,
                greaterThanOrEqualTo(AppDimensions.minTapTarget),
                reason:
                    '${state.name}: IconButton (${widget.tooltip}) is ${renderBox.size}',
              );
            }
          });
        }
      }
    },
  );

  testWidgets(
    'RDMonthlyOperationCard exposes Deposit menu action when prior months are in hand and renders from-pocket caption on prior receivable',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800) * 2.0;
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final now = DateTime(2026, 4, 20);
      final deposit = source.recurringDeposits.first.copyWith(
        startDate: DateTime(2026, 1, 10),
        initialPaidInstallments: 0,
      );
      final summaryInHand = RDLedgerSummary(
        rdId: deposit.id,
        factsVersion: 1,
        projectedOn: now,
        paidThroughNo: 3,
        depositedThroughNo: 1,
        cashInHandCash: 2000,
      );
      final inst4 = summaryInHand.installmentFor(deposit, 4, now);
      var depositTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(AppDimensions.pageMargin),
              child: RDMonthlyOperationCard(
                item: RDMonthlyOperationItem(
                  deposit: deposit,
                  installment: inst4,
                  summary: summaryInHand,
                ),
                evaluationDate: now,
                onTap: () {},
                onCollect: () {},
                onDeposit: () => depositTapped = true,
              ),
            ),
          ),
        ),
      );

      expect(
        find.textContaining(ops.card.readyForPoCaption(n: 2)),
        findsOneWidget,
      );
      final menu = tester.widget<AppMenu>(find.byType(AppMenu));
      final depositEntry = menu.entries.singleWhere(
        (e) => e.label == ops.card.deposit,
      );
      expect(depositEntry.onPressed, isNotNull);
      depositEntry.onPressed!();
      expect(depositTapped, isTrue);

      // Now verify prior-month receivable caption alongside arrears.
      final summaryRec = RDLedgerSummary(
        rdId: deposit.id,
        factsVersion: 1,
        projectedOn: now,
        paidThroughNo: 0,
        depositedThroughNo: 2,
        receivable: 2000,
      );
      final priors = summaryRec.priorOpenInstallments(deposit, 4, now);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: RDMonthlyOperationCard(
              item: RDMonthlyOperationItem(
                deposit: deposit,
                installment: summaryRec.installmentFor(deposit, 4, now),
                summary: summaryRec,
                priorOpen: priors,
              ),
              evaluationDate: now,
              onTap: () {},
              onCollect: () {},
              onDeposit: () {},
            ),
          ),
        ),
      );
      expect(find.textContaining(ops.card.fromPocketCaption), findsOneWidget);
    },
  );

  testWidgets(
    'Monthly Hub preserves scroll position after collecting a payment and jumps to pinned toolbar on sort/search change',
    (tester) async {
      final container = await pumpHub(tester, height: 600);

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      final controller = scrollView.controller!;
      final headerHeight = tester.getSize(find.byType(RDHubHeader)).height;
      expect(headerHeight, greaterThan(100));
      expect(controller.position.maxScrollExtent, greaterThan(headerHeight));

      // Scroll past the header morph range into the Hub list (the pinned RDHubHeader
      // stays in viewport so we also assert its Skeletonizer never flashes on reload).
      const targetOffset = 320.0;
      controller.jumpTo(targetOffset);
      await tester.pump();
      expect(controller.offset, targetOffset);

      // Perform a real customer payment write (the same path the Collect sheet runs),
      // driving the summary stream -> monthlyOperationItemsProvider -> filteredMonthlyOperationsProvider.
      final items = await container.read(
        filteredMonthlyOperationsProvider.future,
      );
      final target = items.firstWhere((i) => i.isCustomerPending);
      final result = await container
          .read(rDLedgerControllerProvider.notifier)
          .recordPayment((
            rdId: target.deposit.id,
            transactionId: null,
            amount: target.deposit.installmentAmount,
            paidDate: FakeDataSource.defaultReferenceDate,
            paymentMode: RDPaymentMode.cash,
          ));
      expect(result, isA<Success<void, String>>());

      await tester.pump();
      expect(controller.offset, targetOffset);

      // Header must not flash Skeletonizer during the post-write reload.
      final headerSkeleton = tester.widget<Skeletonizer>(
        find.descendant(
          of: find.byType(RDHubHeader),
          matching: find.byWidgetPredicate((w) => w is Skeletonizer),
        ),
      );
      expect(headerSkeleton.enabled, isFalse);

      await settle(tester);
      expect(controller.offset, targetOffset);

      final paidToPoHeight = tester
          .getSize(find.byType(RDHubPaidToPoStrip))
          .height;
      final toolbarHeight = tester.getSize(find.byType(RDHubToolbar)).height;
      final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
        textScale: 1.0,
        isExpandedWide: false,
      );
      final expectedPinnedOffset =
          (maxExtent - minExtent) + paidToPoHeight + toolbarHeight;

      // Scroll past RDHubHeader + RDHubPaidToPoStrip + inline RDHubToolbar so only
      // the 2-Row Micro-Dock stays pinned at top, then change sort: scroll should
      // jump to expectedPinnedOffset rather than slamming expanded KPIs back at 0.
      final deepOffset = (expectedPinnedOffset + 120).clamp(
        0.0,
        controller.position.maxScrollExtent,
      );
      controller.jumpTo(deepOffset);
      await tester.pump();
      expect(controller.offset, deepOffset);

      container
          .read(rDHubFiltersProvider.notifier)
          .setSort(RDHubSortField.customerName, SortDirection.asc);
      await settle(tester);
      expect(controller.offset, closeTo(expectedPinnedOffset, 0.5));
    },
  );

  testWidgets(
    'RecurringDepositsScreen restores both Accounts and Monthly Hub scroll positions across view switches',
    (tester) async {
      tester.view.physicalSize = const Size(360, 600) * 2.0;
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final ledger = FakeRDLedgerRepository(
        transactions: source.rdTransactions,
        poDeposits: source.rdPoDeposits,
        absorptions: source.rdFeeAbsorptions,
      );
      final deposits = FakeRecurringDepositRepository(
        deposits: source.recurringDeposits,
      );
      addTearDown(ledger.dispose);
      addTearDown(deposits.dispose);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(
            () => FakeDataSource.defaultReferenceDate,
          ),
          customerRepositoryProvider.overrideWithValue(
            FakeCustomerRepository(customers: source.customers),
          ),
          recurringDepositRepositoryProvider.overrideWithValue(deposits),
          rdLedgerRepositoryProvider.overrideWithValue(ledger),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const RecurringDepositsScreen(),
          ),
        ),
      );
      await settle(tester);

      // 1. Scroll Accounts list down.
      final accountsList = tester.widget<ListView>(find.byType(ListView));
      final accountsController = accountsList.controller!;
      expect(accountsController.position.maxScrollExtent, greaterThan(200));
      accountsController.jumpTo(200);
      await tester.pump();
      expect(accountsController.offset, 200);

      // 2. Switch to Monthly Hub and scroll it down.
      container
          .read(rDViewModeControllerProvider.notifier)
          .setMode(RDViewMode.monthlyHub);
      await settle(tester);
      final hubScrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      final hubController = hubScrollView.controller!;
      expect(hubController.position.maxScrollExtent, greaterThan(250));
      hubController.jumpTo(250);
      await tester.pump();
      expect(hubController.offset, 250);

      // 3. Switch back to Accounts: offset 200 is restored.
      container
          .read(rDViewModeControllerProvider.notifier)
          .setMode(RDViewMode.accounts);
      await settle(tester);
      final restoredAccounts = tester.widget<ListView>(find.byType(ListView));
      expect(restoredAccounts.controller!.offset, 200);

      // 4. Switch back to Monthly Hub: offset 250 is restored.
      container
          .read(rDViewModeControllerProvider.notifier)
          .setMode(RDViewMode.monthlyHub);
      await settle(tester);
      final restoredHub = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(restoredHub.controller!.offset, 250);
    },
  );

  testWidgets(
    'Monthly Hub shows footer Call icon on unpaid, in-hand, and settled rows when phone is present, omits it when missing, and keeps Call out of the overflow menu',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = FakeDataSource.defaultReferenceDate;
      final intent = _RecordingIntentService();
      final customers = [
        for (final c in source.customers)
          // Clear phone on Lois to test blank/missing guard while keeping
          // Alfred (in-hand), Arthur (overdue), and Barry (settled) covered.
          if (c.name == 'Lois Lane') c.copyWith(phone: '   ') else c,
      ];
      final deposits = FakeRecurringDepositRepository(
        deposits: source.recurringDeposits,
      );
      final ledger = FakeRDLedgerRepository(
        transactions: source.rdTransactions,
        poDeposits: source.rdPoDeposits,
        absorptions: source.rdFeeAbsorptions,
      );
      addTearDown(ledger.dispose);
      addTearDown(deposits.dispose);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(() => now),
          customerRepositoryProvider.overrideWithValue(
            FakeCustomerRepository(customers: customers),
          ),
          recurringDepositRepositoryProvider.overrideWithValue(deposits),
          rdLedgerRepositoryProvider.overrideWithValue(ledger),
          intentServiceProvider.overrideWithValue(intent),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: RDMonthlyOperationsView()),
          ),
        ),
      );
      await settle(tester);

      // Verify domain & controller phone resolution (live desk + Paid to PO branch).
      final items = container.read(monthlyOperationItemsProvider).requireValue;
      final alfredItem = items.firstWhere(
        (i) => i.deposit.customerName == 'Alfred Pennyworth',
      );
      expect(alfredItem.hasCustomerPhone, isTrue);
      expect(alfredItem.customerPhone, isNotEmpty);

      final loisItem = items.firstWhere(
        (i) => i.deposit.customerName == 'Lois Lane',
      );
      expect(loisItem.hasCustomerPhone, isFalse);
      expect(loisItem.customerPhone, isNull);

      container
          .read(rDHubFiltersProvider.notifier)
          .setStatus(RDMonthlyFilter.paidToPo);
      await settle(tester);
      final paidToPoItems = container
          .read(filteredMonthlyOperationsProvider)
          .requireValue;
      expect(paidToPoItems, isNotEmpty);
      expect(paidToPoItems.any((i) => i.hasCustomerPhone), isTrue);
      container.read(rDHubFiltersProvider.notifier).clear();
      await settle(tester);

      Future<void> verifyRowCall(
        String customerName,
        String? expectedPhone,
      ) async {
        container
            .read(rDHubFiltersProvider.notifier)
            .setSearchQuery(customerName);
        await settle(tester);

        final cardFinder = find.byType(RDMonthlyOperationCard);
        expect(cardFinder, findsOneWidget);

        final callFinder = find.descendant(
          of: cardFinder,
          matching: find.byTooltip(t.customers.actions.call),
        );
        if (expectedPhone == null) {
          expect(callFinder, findsNothing);
        } else {
          expect(callFinder, findsOneWidget);
          await tester.tap(callFinder);
          await tester.pump();
          expect(intent.calledPhones.last, expectedPhone);
        }

        // Verify Call was not added to the three-dots overflow menu.
        final menu = tester.widget<AppMenu>(
          find.descendant(of: cardFinder, matching: find.byType(AppMenu)),
        );
        expect(
          menu.entries.any((e) => e.label == t.customers.actions.call),
          isFalse,
        );
      }

      final arthurItem = items.firstWhere(
        (i) => i.deposit.customerName == 'Arthur Curry',
      );
      final barryItem = items.firstWhere(
        (i) => i.deposit.customerName == 'Barry Allen',
      );
      expect(barryItem.isSettled, isTrue);

      await verifyRowCall('Alfred Pennyworth', alfredItem.customerPhone);
      await verifyRowCall('Arthur Curry', arthurItem.customerPhone);
      await verifyRowCall('Barry Allen', barryItem.customerPhone);
      await verifyRowCall('Lois Lane', null);
    },
  );

  testWidgets(
    'RDMonthlyOperationCard with Call icon and Collect button has zero overflow at 360x800 @ 2.0x text scale',
    (tester) async {
      final now = FakeDataSource.defaultReferenceDate;
      final deposit = source.recurringDeposits.first;
      final summary = RDLedgerSummary(
        rdId: deposit.id,
        factsVersion: 1,
        projectedOn: now,
        paidThroughNo: 0,
        depositedThroughNo: 0,
      );
      final item = RDMonthlyOperationItem.buildLive(
        deposit: deposit,
        summary: summary,
        now: now,
        customerPhone: ' +91 98765 43210 ',
      )!;
      expect(item.customerPhone, '+91 98765 43210');

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var called = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(AppDimensions.pageMargin),
                child: RDMonthlyOperationCard(
                  item: item,
                  evaluationDate: now,
                  onTap: () {},
                  onCollect: () {},
                  onDeposit: () {},
                  onCall: () => called = true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final callFinder = find.byTooltip(t.customers.actions.call);
      expect(callFinder, findsOneWidget);
      await tester.tap(callFinder);
      expect(called, isTrue);
    },
  );
}

class _RecordingIntentService extends IntentService {
  final List<String> calledPhones = [];

  @override
  Future<void> launchPhone(String phone) async {
    calledPhones.add(phone);
  }
}
