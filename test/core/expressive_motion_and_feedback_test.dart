import 'package:flutter_animate/flutter_animate.dart';
import 'package:haptic_feedback/haptic_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/widgets/expressive/app_removal_collapse.dart';
import 'package:postfolio/core/widgets/expressive/app_snack.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/layout/entity_detail_scaffold.dart';
import 'package:postfolio/core/widgets/layout/entity_hero.dart';

void main() {
  tearDown(() {
    AppFeedback.clearAll();
    AppHaptics.resetForTest();
  });

  group('AppAdaptiveSheet spring routes', () {
    testWidgets(
      'compact non-scrollable sheet uses AppExpressiveSheetRoute with BottomSheet',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => AppAdaptiveSheet.show<void>(
                    context,
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Compact Expressive Sheet'),
                    ),
                  ),
                  child: const Text('Open Compact'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Compact'));
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Compact Expressive Sheet'), findsOneWidget);

        // Dismiss via scrim tap.
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.text('Compact Expressive Sheet'), findsNothing);
      },
    );

    testWidgets(
      'compact scrollable sheet uses StupidSimpleSheetRoute with BottomSheet',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => AppAdaptiveSheet.show<void>(
                    context,
                    isScrollable: true,
                    builder: (_) => SizedBox(
                      height: 300,
                      child: ListView(
                        children: const [
                          ListTile(title: Text('Scrollable Row 1')),
                          ListTile(title: Text('Scrollable Row 2')),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('Open Scrollable'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Scrollable'));
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Scrollable Row 1'), findsOneWidget);

        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.text('Scrollable Row 1'), findsNothing);
      },
    );
  });

  group('AppSnackOverlay & AppFeedback', () {
    testWidgets(
      'deduplicates identical messages, caps stack at 3, invokes Undo, and clears cleanly',
      (tester) async {
        var undoCalled = false;
        late BuildContext captured;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) {
                captured = context;
                return const Scaffold(body: SizedBox.shrink());
              },
            ),
          ),
        );

        AppFeedback.showSuccess(captured, 'Saved');
        AppFeedback.showSuccess(captured, 'Saved');
        await tester.pump();
        expect(AppSnackOverlay.activeMessages, ['Saved']);
        expect(find.byType(AppSnackCard), findsOneWidget);

        AppFeedback.showInfo(captured, 'Second');
        AppFeedback.showError(captured, 'Third');
        AppFeedback.showSuccess(
          captured,
          'Fourth',
          undoLabel: 'Undo',
          onUndo: () => undoCalled = true,
        );
        await tester.pumpAndSettle();

        // Max stack depth is 3: 'Saved' was evicted when 'Fourth' arrived.
        expect(AppSnackOverlay.activeMessages, ['Second', 'Third', 'Fourth']);
        expect(find.byType(AppSnackCard), findsNWidgets(3));

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(undoCalled, isTrue);
        expect(AppSnackOverlay.activeMessages, ['Second', 'Third']);

        AppFeedback.clearAll();
        await tester.pump();
        expect(AppSnackOverlay.activeMessages, isEmpty);
      },
    );
  });

  group('AppHaptics', () {
    test('respects enabled flag and dispatches semantic types', () {
      final fired = <HapticsType>[];
      AppHaptics.debugVibrateOverride = (type) async => fired.add(type);

      AppHaptics.enabled = true;
      AppHaptics.success();
      AppHaptics.error();
      AppHaptics.warning();
      AppHaptics.selection();
      AppHaptics.light();

      expect(fired, [
        HapticsType.success,
        HapticsType.error,
        HapticsType.warning,
        HapticsType.selection,
        HapticsType.light,
      ]);

      fired.clear();
      AppHaptics.enabled = false;
      AppHaptics.success();
      AppHaptics.selection();
      expect(fired, isEmpty);
    });
  });

  group('Switch thumbIcon & AppRemovalCollapse', () {
    test('SwitchThemeData resolves check and close icons', () {
      final switchTheme = AppTheme.lightTheme.switchTheme;
      final selectedIcon = switchTheme.thumbIcon?.resolve({
        WidgetState.selected,
      });
      final unselectedIcon = switchTheme.thumbIcon?.resolve({});

      expect(selectedIcon?.icon, Icons.check_rounded);
      expect(unselectedIcon?.icon, Icons.close_rounded);
    });

    testWidgets('AppRemovalCollapse completes removal and invokes onRemoved', (
      tester,
    ) async {
      var removed = false;
      var removing = false;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Column(
                children: [
                  AppRemovalCollapse(
                    removing: removing,
                    onRemoved: () => removed = true,
                    child: const SizedBox(height: 60, child: Text('Row')),
                  ),
                  ElevatedButton(
                    onPressed: () => setState(() => removing = true),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
    });
  });

  group('Motion consistency regressions', () {
    testWidgets(
      'AppAdaptiveSheet on wide screens opens and dismisses a Dialog cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => AppAdaptiveSheet.show<void>(
                    context,
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Desktop Dialog Sheet'),
                    ),
                  ),
                  child: const Text('Open Wide'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Wide'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Desktop Dialog Sheet'), findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Desktop Dialog Sheet'), findsNothing);
      },
    );

    testWidgets(
      'EntityDetailScaffold skips flutter_animate when arriving via Hero and skips spacers without Hero',
      (tester) async {
        Widget buildDetail({Object? heroTag}) => MaterialApp(
          theme: AppTheme.lightTheme,
          home: EntityDetailScaffold(
            appBarTitle: 'Details',
            onEdit: () {},
            onDelete: () async => null,
            deleteDialogTitle: 'Delete',
            deleteDialogContent: 'Delete?',
            header: EntityDetailHeader(
              heroTag: heroTag,
              avatarText: 'RD',
              title: 'Bruce Wayne',
            ),
            body: const [
              Text('Section 1'),
              AppSpacings.gapLg,
              Text('Section 2'),
            ],
          ),
        );

        // Hero arrival: EntityHeroFollower owns the reveal; zero Animate wrappers.
        await tester.pumpWidget(
          buildDetail(heroTag: EntityHero.tagFrom(EntityHero.ownList, 'rd-1')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Animate), findsNothing);

        // Deep-link / non-Hero arrival: only the 2 real sections are staggered,
        // never the header or the spacer SizedBox.
        await tester.pumpWidget(buildDetail(heroTag: null));
        await tester.pumpAndSettle();
        expect(find.byType(Animate), findsNWidgets(2));
      },
    );
  });
}
