import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_monthly_operations_view.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart' show SkeletonizerConfig;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  group('RDHubDockGeometry', () {
    void expectDisjointAndBounded(
      RDHubDockGeometry g, {
      required double width,
    }) {
      final rects = [
        g.inHand.rect,
        g.due.rect,
        g.overdue.rect,
        g.receivable.rect,
        g.settled.rect,
      ];
      for (final r in rects) {
        expect(r.width, greaterThan(0));
        expect(r.height, greaterThan(0));
        expect(r.left, greaterThanOrEqualTo(AppDimensions.pageMargin - 0.5));
        expect(
          r.right,
          lessThanOrEqualTo(width - AppDimensions.pageMargin + 0.5),
        );
        expect(r.top, greaterThanOrEqualTo(0));
        expect(r.bottom, lessThanOrEqualTo(g.currentHeight + 0.5));
      }
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          expect(
            rects[i].overlaps(rects[j]),
            isFalse,
            reason:
                'Tiles $i (${rects[i]}) and $j (${rects[j]}) overlap at progress=${g.progress}',
          );
        }
      }
    }

    test(
      'mobile 2-Row Micro-Dock keeps all 5 live KPIs bounded and disjoint at 0.0 and 1.0 across 1.0x and 1.3x',
      () {
        for (final width in const [360.0, 412.0]) {
          for (final scale in const [1.0, 1.3]) {
            final expanded = RDHubDockGeometry.compute(
              width: width,
              textScale: scale,
              progress: 0.0,
              isRtl: false,
              isExpandedWide: false,
            );
            expectDisjointAndBounded(expanded, width: width);
            expect(expanded.isCondensed, isFalse);
            expect(expanded.detailsOpacity, 1.0);
            expect(expanded.inHand.rect.left, AppDimensions.pageMargin);
            expect(
              expanded.inHand.rect.right,
              width - AppDimensions.pageMargin,
            );
            expect(
              expanded.due.rect.top,
              greaterThan(expanded.inHand.rect.bottom),
            );
            expect(
              expanded.receivable.rect.top,
              greaterThan(expanded.due.rect.bottom),
            );

            final condensed = RDHubDockGeometry.compute(
              width: width,
              textScale: scale,
              progress: 1.0,
              isRtl: false,
              isExpandedWide: false,
            );
            expectDisjointAndBounded(condensed, width: width);
            expect(condensed.isCondensed, isTrue);
            expect(condensed.detailsOpacity, 0.0);
            // Row 1: full-width In hand.
            expect(condensed.inHand.rect.left, AppDimensions.pageMargin);
            expect(
              condensed.inHand.rect.right,
              width - AppDimensions.pageMargin,
            );
            // Row 2: 1x4 connected strip directly below Row 1.
            final row2Top = condensed.inHand.rect.bottom + AppShapes.groupGap;
            expect(condensed.due.rect.top, row2Top);
            expect(condensed.overdue.rect.top, row2Top);
            expect(condensed.receivable.rect.top, row2Top);
            expect(condensed.settled.rect.top, row2Top);
            expect(
              condensed.overdue.rect.left,
              condensed.due.rect.right + AppShapes.groupGap,
            );
            expect(
              condensed.receivable.rect.left,
              condensed.overdue.rect.right + AppShapes.groupGap,
            );
            expect(
              condensed.settled.rect.left,
              condensed.receivable.rect.right + AppShapes.groupGap,
            );
          }
        }
      },
    );

    test('wide desktop morphs Bento into 1-Row 5-Tile Dock', () {
      const width = 1280.0;
      final expanded = RDHubDockGeometry.compute(
        width: width,
        textScale: 1.0,
        progress: 0.0,
        isRtl: false,
        isExpandedWide: true,
      );
      expectDisjointAndBounded(expanded, width: width);
      expect(expanded.due.rect.left, greaterThan(expanded.inHand.rect.right));
      expect(expanded.inHand.rect.top, expanded.due.rect.top);
      expect(expanded.inHand.rect.bottom, expanded.settled.rect.bottom);

      final condensed = RDHubDockGeometry.compute(
        width: width,
        textScale: 1.0,
        progress: 1.0,
        isRtl: false,
        isExpandedWide: true,
      );
      expectDisjointAndBounded(condensed, width: width);
      expect(condensed.due.rect.top, condensed.inHand.rect.top);
      expect(condensed.overdue.rect.top, condensed.inHand.rect.top);
      expect(condensed.receivable.rect.top, condensed.inHand.rect.top);
      expect(condensed.settled.rect.top, condensed.inHand.rect.top);
    });

    test('RTL mirrors horizontal slot positions symmetrically', () {
      const width = 360.0;
      final ltr = RDHubDockGeometry.compute(
        width: width,
        textScale: 1.0,
        progress: 1.0,
        isRtl: false,
        isExpandedWide: false,
      );
      final rtl = RDHubDockGeometry.compute(
        width: width,
        textScale: 1.0,
        progress: 1.0,
        isRtl: true,
        isExpandedWide: false,
      );
      expectDisjointAndBounded(rtl, width: width);
      expect(rtl.due.rect.left, closeTo(width - ltr.due.rect.right, 0.01));
      expect(rtl.due.rect.left, greaterThan(rtl.overdue.rect.right));
      expect(rtl.overdue.rect.left, greaterThan(rtl.receivable.rect.right));
      expect(rtl.receivable.rect.left, greaterThan(rtl.settled.rect.right));
    });
  });

  group('computeRDHubKpiDeltas & RDHubKpiPulse', () {
    test('computes signed money and settled count deltas cleanly', () {
      const before = RDMonthlyKpiSummary(
        inHandAmount: 5000,
        dueAmount: 7500,
        overdueAmount: 2000,
        receivableAmount: 1500,
        settledCount: 2,
      );
      const afterCollect = RDMonthlyKpiSummary(
        inHandAmount: 7500,
        dueAmount: 5000,
        overdueAmount: 2000,
        receivableAmount: 1500,
        settledCount: 2,
      );
      expect(computeRDHubKpiDeltas(before, afterCollect), {
        RDMonthlyFilter.inHand: '+₹2,500',
        RDMonthlyFilter.due: '-₹2,500',
      });

      const afterDeposit = RDMonthlyKpiSummary(
        inHandAmount: 5000,
        dueAmount: 5000,
        overdueAmount: 2000,
        receivableAmount: 1500,
        settledCount: 3,
      );
      expect(computeRDHubKpiDeltas(afterCollect, afterDeposit), {
        RDMonthlyFilter.inHand: '-₹2,500',
        RDMonthlyFilter.settled: '+1',
      });
    });

    test('reduced motion (animate: false) leaves no active pulse state', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container
          .read(rDHubKpiPulseProvider.notifier)
          .trigger(
            before: const RDMonthlyKpiSummary(inHandAmount: 1000),
            after: const RDMonthlyKpiSummary(inHandAmount: 2000),
            animate: false,
          );
      expect(container.read(rDHubKpiPulseProvider), isNull);
    });
  });

  group('Monthly Hub pinned 2-Row Micro-Dock & pulse widget behavior', () {
    final source = FakeDataSource();
    final ops = t.recurringDeposits.monthlyOperations;

    Future<ProviderContainer> pumpHub(
      WidgetTester tester, {
      double width = 360,
      double height = 800,
      double textScale = 1.0,
      bool disableAnimations = true,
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
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      return container;
    }

    for (final textScale in const [1.0, 1.3]) {
      testWidgets(
        'scrolling condenses all 5 live KPIs into pinned 2-Row Micro-Dock with zero overflow @ ${textScale}x',
        (tester) async {
          final container = await pumpHub(tester, textScale: textScale);

          // Scroll well past the expanded header + Paid to PO strip.
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -600),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);

          // All 5 live KPIs remain pinned at top of viewport (Receivable switches to Recv).
          Rect pinnedRect(String label) => tester.getRect(
            find.ancestor(
              of: find.descendant(
                of: find.byType(RDHubHeader),
                matching: find.text(label),
              ),
              matching: find.byType(AppGroupTile),
            ),
          );

          final inHand = pinnedRect(ops.kpis.inHand);
          final due = pinnedRect(ops.kpis.due);
          final overdue = pinnedRect(ops.kpis.overdue);
          final recv = pinnedRect(ops.kpis.receivableShort);
          final settled = pinnedRect(ops.kpis.settled);

          expect(inHand.top, greaterThanOrEqualTo(0));
          expect(due.top, greaterThan(inHand.bottom));
          expect(due.top, overdue.top);
          expect(overdue.top, recv.top);
          expect(recv.top, settled.top);

          // Tapping a condensed tile still filters the list cleanly.
          await tester.tap(
            find.descendant(
              of: find.byType(RDHubHeader),
              matching: find.text(ops.kpis.receivableShort),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          expect(
            container.read(rDHubFiltersProvider).status,
            RDMonthlyFilter.receivable,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'KPI pulse renders signed delta chips on condensed pinned tiles and auto-clears cleanly',
      (tester) async {
        final container = await pumpHub(tester, disableAnimations: false);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 200));

        container
            .read(rDHubKpiPulseProvider.notifier)
            .trigger(
              before: const RDMonthlyKpiSummary(
                inHandAmount: 5000,
                dueAmount: 7500,
                settledCount: 2,
              ),
              after: const RDMonthlyKpiSummary(
                inHandAmount: 7500,
                dueAmount: 5000,
                settledCount: 3,
              ),
              animate: true,
            );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('+₹2,500'), findsOneWidget);
        expect(find.text('-₹2,500'), findsOneWidget);
        expect(find.text('+1'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Auto-clears after AppMotion.kpiPulseDuration so no timers remain pending.
        await tester.pump(AppMotion.kpiPulseDuration);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('+₹2,500'), findsNothing);
        expect(container.read(rDHubKpiPulseProvider), isNull);
      },
    );
  });
}
