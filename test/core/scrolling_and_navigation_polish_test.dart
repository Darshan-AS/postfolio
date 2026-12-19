import 'dart:async';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_scroll_behavior.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/entity_list_body.dart';
import 'package:postfolio/core/widgets/layout/progressive_fade.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';

void main() {
  group('AppScrollBehavior', () {
    testWidgets(
      'wraps vertical scrollables in an interactive Scrollbar and skips horizontal',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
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

        // Only the vertical ListView receives an interactive Scrollbar from AppScrollBehavior.
        final scrollbarFinder = find.byType(Scrollbar);
        expect(scrollbarFinder, findsOneWidget);
        expect(tester.widget<Scrollbar>(scrollbarFinder).interactive, isTrue);

        // Theme provides interactive scrollbar styling with 48dp min thumb & dragged feedback.
        final theme = AppTheme.lightTheme;
        expect(theme.scrollbarTheme.interactive, isTrue);
        expect(theme.scrollbarTheme.minThumbLength, AppDimensions.minTapTarget);
        expect(
          theme.scrollbarTheme.radius,
          const Radius.circular(AppDimensions.scrollbarRadius),
        );
        expect(
          theme.scrollbarTheme.thickness?.resolve({WidgetState.dragged}),
          AppDimensions.scrollbarThicknessActive,
        );
        expect(
          theme.scrollbarTheme.thickness?.resolve({}),
          AppDimensions.scrollbarThickness,
        );
        expect(
          theme.scrollbarTheme.thumbColor?.resolve({WidgetState.dragged}),
          theme.colorScheme.primary,
        );
      },
    );
  });

  group('EntityListBody scroll preservation', () {
    testWidgets(
      'preserves scroll position during AsyncLoading reloads with previous data',
      (tester) async {
        final items = List<String>.generate(40, (i) => 'Row $i');
        var completer = Completer<List<String>>()..complete(items);
        final listProvider = FutureProvider<List<String>>(
          (ref) => completer.future,
        );
        final controller = ScrollController();
        addTearDown(controller.dispose);

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => EntityListBody<String>(
                    state: ref.watch(listProvider),
                    scrollController: controller,
                    emptyMessage: 'Empty',
                    onRefresh: () async {},
                    onRetry: () {},
                    itemBuilder: (context, item, _) =>
                        SizedBox(height: 64, child: Text(item)),
                    skeletonBuilder: (_) => const SizedBox(height: 64),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        controller.jumpTo(600);
        await tester.pump();
        expect(controller.offset, 600);

        // Trigger a genuine Riverpod reload (AsyncLoading carrying previous value).
        completer = Completer<List<String>>();
        container.invalidate(listProvider);
        await tester.pump();
        expect(container.read(listProvider).isLoading, isTrue);
        expect(controller.hasClients, isTrue);
        expect(controller.offset, 600);

        // Complete the reload: offset remains intact.
        completer.complete(items);
        await tester.pumpAndSettle();
        expect(controller.offset, 600);
      },
    );

    testWidgets(
      'restores scroll offset across unmount/remount when listKey is a PageStorageKey',
      (tester) async {
        final items = List<String>.generate(40, (i) => 'Row $i');
        final bucket = PageStorageBucket();
        var controller = ScrollController();
        addTearDown(() => controller.dispose());

        Widget buildTree({required bool showList}) => MaterialApp(
          theme: AppTheme.lightTheme,
          home: PageStorage(
            bucket: bucket,
            child: Scaffold(
              body: showList
                  ? EntityListBody<String>(
                      state: AsyncData(items),
                      scrollController: controller,
                      listKey: const PageStorageKey<String>('test_list_scroll'),
                      emptyMessage: 'Empty',
                      onRefresh: () async {},
                      onRetry: () {},
                      itemBuilder: (context, item, _) =>
                          SizedBox(height: 64, child: Text(item)),
                      skeletonBuilder: (_) => const SizedBox(height: 64),
                    )
                  : const Text('Other view'),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(showList: true));
        controller.jumpTo(480);
        await tester.pump();
        expect(controller.offset, 480);

        // Unmount the list (simulating Accounts <-> Monthly Hub toggle).
        await tester.pumpWidget(buildTree(showList: false));
        expect(find.text('Other view'), findsOneWidget);

        // Remount with a fresh ScrollController: PageStorage restores 480.
        controller.dispose();
        controller = ScrollController();
        await tester.pumpWidget(buildTree(showList: true));
        expect(controller.offset, 480);
      },
    );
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

    testWidgets(
      'jumps to top when resetOn changes after mount while preserving offset on same value',
      (tester) async {
        var resetCallbacks = 0;
        late ScrollController controller;

        Widget buildTree(String criteria) => MaterialApp(
          home: HookBuilder(
            builder: (context) {
              controller = useTabScrollController(
                0,
                onScrollToTop: () => resetCallbacks++,
                resetOn: criteria,
              );
              return ListView.builder(
                controller: controller,
                itemCount: 40,
                itemBuilder: (context, index) =>
                    SizedBox(height: 60, child: Text('Item $index')),
              );
            },
          ),
        );

        await tester.pumpWidget(buildTree('all'));
        controller.jumpTo(450);
        await tester.pump();
        expect(controller.offset, 450);

        // Rebuilding with the same criteria keeps scroll offset intact.
        await tester.pumpWidget(buildTree('all'));
        expect(controller.offset, 450);
        expect(resetCallbacks, 0);

        // Changing criteria jumps back to 0 and invokes onScrollToTop.
        await tester.pumpWidget(buildTree('overdue'));
        expect(controller.offset, 0);
        expect(resetCallbacks, 1);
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

  group('HorizontalEdgeFade', () {
    testWidgets(
      'wraps overflowing horizontal strip in ShaderMask and updates on scroll',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 240,
                height: 60,
                child: HorizontalEdgeFade(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < 8; i++)
                          SizedBox(width: 80, child: Text('Chip $i')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(ShaderMask), findsOneWidget);

        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(-160, 0),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ShaderMask), findsOneWidget);
      },
    );
  });
}
