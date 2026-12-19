import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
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
            expect(expanded.detailsFactor, 1.0);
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
            expect(condensed.detailsFactor, 0.0);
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
    test(
      'all 5 live KPIs stay strictly disjoint and bounded across EVERY mid-morph step (0.0..1.0) on mobile, desktop, and RTL',
      () {
        for (final isExpandedWide in const [false, true]) {
          final widths = isExpandedWide
              ? const [840.0, 1280.0]
              : const [360.0, 412.0];
          for (final width in widths) {
            for (final scale in const [1.0, 1.3]) {
              for (final isRtl in const [false, true]) {
                for (var step = 0; step <= 20; step++) {
                  final progress = step / 20.0;
                  final g = RDHubDockGeometry.compute(
                    width: width,
                    textScale: scale,
                    progress: progress,
                    isRtl: isRtl,
                    isExpandedWide: isExpandedWide,
                  );
                  expectDisjointAndBounded(g, width: width);
                }
              }
            }
          }
        }
      },
    );

    test('clamps widths safely to >= 0 for degenerate zero/tiny widths', () {
      for (final isExpandedWide in const [false, true]) {
        for (final width in const [0.0, 10.0, 32.0]) {
          final g = RDHubDockGeometry.compute(
            width: width,
            textScale: 1.0,
            progress: 0.5,
            isRtl: false,
            isExpandedWide: isExpandedWide,
          );
          for (final r in [
            g.inHand.rect,
            g.due.rect,
            g.overdue.rect,
            g.receivable.rect,
            g.settled.rect,
          ]) {
            expect(r.width, greaterThanOrEqualTo(0.0));
            expect(r.height, greaterThan(0.0));
          }
        }
      }
    });

    test(
      'detailsFactor and detailsOpacity decay smoothly before mid-morph',
      () {
        final atZero = RDHubDockGeometry.compute(
          width: 360,
          textScale: 1.0,
          progress: 0.0,
          isRtl: false,
          isExpandedWide: false,
        );
        final atQuarter = RDHubDockGeometry.compute(
          width: 360,
          textScale: 1.0,
          progress: 0.25,
          isRtl: false,
          isExpandedWide: false,
        );
        final atHalf = RDHubDockGeometry.compute(
          width: 360,
          textScale: 1.0,
          progress: 0.5,
          isRtl: false,
          isExpandedWide: false,
        );
        expect(atZero.detailsOpacity, 1.0);
        expect(atZero.detailsFactor, 1.0);
        expect(atQuarter.detailsOpacity, inExclusiveRange(0.0, 1.0));
        expect(atQuarter.detailsFactor, greaterThan(atQuarter.detailsOpacity));
        expect(atHalf.detailsOpacity, 0.0);
        expect(atHalf.detailsFactor, 0.0);
      },
    );
  });

  group('Monthly Hub pinned 2-Row Micro-Dock & snap-to-rest widget behavior', () {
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

          // All 5 live KPIs remain pinned at top of viewport without abbreviating labels.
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
          final recv = pinnedRect(ops.kpis.receivable);
          final settled = pinnedRect(ops.kpis.settled);

          // Proportional bar segments inside In hand must stretch to full progressBarThin height
          // (not 0dp from a default CrossAxisAlignment.center Row).
          final barSegments = find.descendant(
            of: find.ancestor(
              of: find.descendant(
                of: find.byType(RDHubHeader),
                matching: find.text(ops.kpis.inHand),
              ),
              matching: find.byType(AppGroupTile),
            ),
            matching: find.byType(ColoredBox),
          );
          expect(barSegments, findsWidgets);
          for (final element in barSegments.evaluate()) {
            expect(
              (element.renderObject! as RenderBox).size.height,
              AppDimensions.progressBarThin,
            );
          }

          // Inline condensed bar sits to the right of `In hand 👤 N` and the rupee amount
          // without overlapping either (zero diagonal crossover).
          final inHandTileFinder = find.ancestor(
            of: find.descendant(
              of: find.byType(RDHubHeader),
              matching: find.text(ops.kpis.inHand),
            ),
            matching: find.byType(AppGroupTile),
          );
          final inHandLabelRect = tester.getRect(
            find.descendant(
              of: inHandTileFinder,
              matching: find.text(ops.kpis.inHand),
            ),
          );
          final figureRect = tester.getRect(
            find.descendant(
              of: inHandTileFinder,
              matching: find.textContaining('₹'),
            ),
          );
          final firstBarRect = tester.getRect(barSegments.first);
          expect(figureRect.left, greaterThan(inHandLabelRect.right));
          expect(firstBarRect.left, greaterThan(figureRect.right));
          expect(firstBarRect.width, greaterThan(0));

          expect(inHand.top, greaterThanOrEqualTo(0));
          expect(due.top, greaterThan(inHand.bottom));
          expect(due.top, overdue.top);
          expect(overdue.top, recv.top);
          expect(recv.top, settled.top);

          // Tapping a condensed tile filters the list AND keeps the dock condensed
          // (even when only 1–2 rows match) without yanking the header back open.
          await tester.tap(
            find.descendant(
              of: find.byType(RDHubHeader),
              matching: find.text(ops.kpis.receivable),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));
          expect(
            container.read(rDHubFiltersProvider).status,
            RDMonthlyFilter.receivable,
          );
          final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
            textScale: textScale,
            isExpandedWide: false,
          );
          final scrollView = tester.widget<CustomScrollView>(
            find.byType(CustomScrollView),
          );
          expect(
            scrollView.controller!.offset,
            greaterThanOrEqualTo(maxExtent - minExtent - 0.5),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'stopping mid-scroll inside the morph range snaps cleanly to expanded or condensed',
      (tester) async {
        await pumpHub(tester, disableAnimations: false);

        final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
          textScale: 1.0,
          isExpandedWide: false,
        );
        final morphRange = maxExtent - minExtent;

        // Drag ~25% into the morph range and release → should snap back to 0.0 (expanded).
        await tester.drag(
          find.byType(CustomScrollView),
          Offset(0, -(morphRange * 0.25)),
        );
        await tester.pumpAndSettle();
        final scrollView = tester.widget<CustomScrollView>(
          find.byType(CustomScrollView),
        );
        expect(scrollView.controller!.offset, closeTo(0.0, 1.0));
        expect(tester.takeException(), isNull);

        // Drag ~70% into the morph range and release → should snap forward to morphRange (condensed).
        await tester.drag(
          find.byType(CustomScrollView),
          Offset(0, -(morphRange * 0.70)),
        );
        await tester.pumpAndSettle();
        expect(scrollView.controller!.offset, closeTo(morphRange, 1.0));
        expect(tester.takeException(), isNull);
      },
    );

    for (final (label, width, isExpandedWide) in const [
      ('mobile', 360.0, false),
      ('desktop', 1280.0, true),
    ]) {
      testWidgets(
        'RDHubHeader renders with zero overflow across every intermediate progress (0.0..1.0) on $label @ 1.3x',
        (tester) async {
          await pumpHub(tester, width: width, textScale: 1.3);
          final scrollView = tester.widget<CustomScrollView>(
            find.byType(CustomScrollView),
          );
          final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
            textScale: 1.3,
            isExpandedWide: isExpandedWide,
          );
          final morphRange = maxExtent - minExtent;
          for (final fraction in const [0.0, 0.25, 0.45, 0.60, 0.80, 1.0]) {
            scrollView.controller!.jumpTo(morphRange * fraction);
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow at width=$width progress=$fraction',
            );
          }
          await tester.pump(const Duration(milliseconds: 50));
        },
      );
    }

    testWidgets(
      'snap-to-rest uses instant jumpTo under reduced motion (disableAnimations: true)',
      (tester) async {
        await pumpHub(tester, disableAnimations: true);
        final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
          textScale: 1.0,
          isExpandedWide: false,
        );
        final morphRange = maxExtent - minExtent;

        await tester.drag(
          find.byType(CustomScrollView),
          Offset(0, -(morphRange * 0.70)),
        );
        await tester.pump();
        await tester.pump();
        final scrollView = tester.widget<CustomScrollView>(
          find.byType(CustomScrollView),
        );
        expect(scrollView.controller!.offset, closeTo(morphRange, 1.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'filtering to zero matching rows while condensed keeps the dock condensed with zero layout exceptions',
      (tester) async {
        final container = await pumpHub(tester, textScale: 1.0);
        final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
          textScale: 1.0,
          isExpandedWide: false,
        );
        final morphRange = maxExtent - minExtent;

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 200));

        container
            .read(rDHubFiltersProvider.notifier)
            .setSearchQuery('no_customer_matches_this_xyz');
        await tester.pump(const Duration(milliseconds: 250));

        final scrollView = tester.widget<CustomScrollView>(
          find.byType(CustomScrollView),
        );
        expect(
          scrollView.controller!.offset,
          greaterThanOrEqualTo(morphRange - 0.5),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppGroupTile.selectedBorderRadius overrides AppShapes.large when selected',
      (tester) async {
        const customRadius = BorderRadius.all(Radius.circular(AppShapes.small));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: AppGroupTile(
                selected: true,
                selectedBorderRadius: customRadius,
                child: SizedBox(width: 80, height: 52),
              ),
            ),
          ),
        );
        final material = tester.widget<Material>(
          find.descendant(
            of: find.byType(AppGroupTile),
            matching: find.byType(Material),
          ),
        );
        expect(
          material.shape,
          const RoundedRectangleBorder(borderRadius: customRadius),
        );
      },
    );
  });
}
