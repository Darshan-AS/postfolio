import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/theme/app_scroll_behavior.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/progressive_fade.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';
import 'package:postfolio/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_scheme_breakdown.dart';

void main() {
  group('AppScrollBehavior', () {
    testWidgets('wraps vertical scrollables in Scrollbar and skips horizontal', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 60,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: const [
                      SizedBox(width: 200, child: Text('H1')),
                      SizedBox(width: 200, child: Text('H2')),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: const [
                      SizedBox(height: 200, child: Text('V1')),
                      SizedBox(height: 200, child: Text('V2')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Only the vertical ListView receives a Scrollbar from AppScrollBehavior.
      expect(find.byType(Scrollbar), findsOneWidget);
    });
  });

  group('AppBottomPadding', () {
    testWidgets('adds MediaQuery.viewPadding.bottom to minimum', (
      tester,
    ) async {
      late double paddingZero;
      late double paddingWithInset;

      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              MediaQuery(
                data: const MediaQueryData(viewPadding: EdgeInsets.zero),
                child: Builder(
                  builder: (context) {
                    paddingZero = AppBottomPadding.of(context, minimum: 24);
                    return const SizedBox.shrink();
                  },
                ),
              ),
              MediaQuery(
                data: const MediaQueryData(
                  viewPadding: EdgeInsets.only(bottom: 34),
                ),
                child: Builder(
                  builder: (context) {
                    paddingWithInset = AppBottomPadding.of(
                      context,
                      minimum: 24,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        ),
      );

      expect(paddingZero, 24);
      expect(paddingWithInset, 58);
    });
  });

  group('TabScrollScope & useTabScrollController', () {
    testWidgets(
      'scrolls to top and invokes onScrollToTop only for matching branch',
      (tester) async {
        final notifier = TabReselectNotifier();
        var branch0CallbackCount = 0;
        late ScrollController controller0;

        await tester.pumpWidget(
          MaterialApp(
            home: TabScrollScope(
              notifier: notifier,
              child: HookBuilder(
                builder: (context) {
                  controller0 = useTabScrollController(
                    0,
                    onScrollToTop: () => branch0CallbackCount++,
                  );
                  return ListView.builder(
                    controller: controller0,
                    itemCount: 40,
                    itemBuilder: (context, index) =>
                        SizedBox(height: 60, child: Text('Item $index')),
                  );
                },
              ),
            ),
          ),
        );

        controller0.jumpTo(500);
        await tester.pump();
        expect(controller0.offset, 500);

        // Reselecting another tab should do nothing.
        notifier.notifyReselect(1);
        await tester.pumpAndSettle();
        expect(controller0.offset, 500);
        expect(branch0CallbackCount, 0);

        // Reselecting branch 0 animates to top and calls callback.
        notifier.notifyReselect(0);
        await tester.pumpAndSettle();
        expect(controller0.offset, 0);
        expect(branch0CallbackCount, 1);

        notifier.dispose();
      },
    );
  });

  group('ProgressiveFade', () {
    testWidgets('renders ShaderMask cleanly with and without top inset', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ProgressiveFade(inset: 0, child: Text('No inset')),
        ),
      );
      expect(find.byType(ShaderMask), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: ProgressiveFade(inset: 44, height: 48, child: Text('Inset')),
        ),
      );
      expect(find.byType(ShaderMask), findsOneWidget);
    });
  });

  group('DashboardSchemeBreakdown horizontal edge fade', () {
    testWidgets(
      'wraps overflowing horizontal strip in ShaderMask and scrolls',
      (tester) async {
        const metrics = DashboardMetrics(
          activeCustomers: 10,
          totalCustomers: 12,
          activeOtds: 27,
          totalOtds: 35,
          activeRds: 5,
          totalRds: 6,
          activeOtdsByScheme: {
            OneTimeSchemeType.timeDeposit: 12,
            OneTimeSchemeType.monthlyIncomeScheme: 8,
            OneTimeSchemeType.kisanVikasPatra: 3,
            OneTimeSchemeType.nationalSavingsCertificate: 4,
          },
          totalOtdsByScheme: {
            OneTimeSchemeType.timeDeposit: 15,
            OneTimeSchemeType.monthlyIncomeScheme: 10,
            OneTimeSchemeType.kisanVikasPatra: 4,
            OneTimeSchemeType.nationalSavingsCertificate: 6,
          },
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                child: DashboardSchemeBreakdown(metrics: metrics),
              ),
            ),
          ),
        );

        expect(find.byType(ShaderMask), findsOneWidget);

        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(-120, 0),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ShaderMask), findsOneWidget);
      },
    );
  });
}
