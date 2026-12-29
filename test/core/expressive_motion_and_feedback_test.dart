import 'package:flutter_test/flutter_test.dart';
import 'package:haptic_feedback/haptic_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart' show TrackBuilder;
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/widgets/expressive/app_entrance.dart';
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

    testWidgets(
      'promotes a buried duplicate snack, runs shake track, and auto-dismisses cleanly',
      (tester) async {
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

        AppFeedback.showInfo(captured, 'First');
        await tester.pump();
        AppFeedback.showInfo(captured, 'Second');
        await tester.pump();
        expect(AppSnackOverlay.activeMessages, ['First', 'Second']);

        // Promote mounted 'First' to front and exercise shakeAndRestartTimer() +
        // multi-pill TrackBuilder retargeting.
        AppFeedback.showInfo(captured, 'First');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(AppSnackOverlay.activeMessages, ['Second', 'First']);
        expect(find.byType(AppSnackCard), findsNWidgets(2));
        final frontTransforms = tester.widgetList<Transform>(
          find.ancestor(
            of: find.text('First'),
            matching: find.byType(Transform),
          ),
        );
        expect(
          frontTransforms.any((t) => t.transform.getTranslation().x.abs() > 0),
          isTrue,
        );

        // Let both auto-dismiss timers expire cleanly.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(AppSnackOverlay.activeMessages, isEmpty);
      },
    );

    testWidgets(
      'renders snacks without ticking when disableAnimations is true',
      (tester) async {
        late BuildContext captured;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Builder(
                builder: (context) {
                  captured = context;
                  return const Scaffold(body: SizedBox.shrink());
                },
              ),
            ),
          ),
        );

        AppFeedback.showSuccess(captured, 'Reduced motion');
        await tester.pump();
        expect(find.text('Reduced motion'), findsOneWidget);
        expect(find.byType(TrackBuilder), findsNothing);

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
      // Sample mid-Beat 1: pop shrinks/fades while slot heightFactor is still held at 1.0
      // by TrackStep.sync until Beat 1 settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final midOpacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(AppRemovalCollapse),
          matching: find.byType(Opacity),
        ),
      );
      final midAlign = tester.widget<Align>(
        find.descendant(
          of: find.byType(AppRemovalCollapse),
          matching: find.byType(Align),
        ),
      );
      expect(midOpacity.opacity, lessThan(1.0));
      expect(midAlign.heightFactor, equals(1.0));
      expect(removed, isFalse);

      await tester.pumpAndSettle();
      expect(removed, isTrue);
    });

    testWidgets(
      'AppRemovalCollapse handles initial removing=true under disableAnimations and re-removal after revert',
      (tester) async {
        var initialRemovedCount = 0;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: AppRemovalCollapse(
                  removing: true,
                  onRemoved: () => initialRemovedCount++,
                  child: const SizedBox(height: 60, child: Text('Initial')),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(initialRemovedCount, 1);

        // Verify removing: false -> true -> false -> true invokes onRemoved again.
        var removedCount = 0;
        var removing = false;
        late StateSetter updateState;
        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                updateState = setState;
                return Scaffold(
                  body: AppRemovalCollapse(
                    removing: removing,
                    onRemoved: () => removedCount++,
                    child: const SizedBox(height: 60, child: Text('Reusable')),
                  ),
                );
              },
            ),
          ),
        );

        updateState(() => removing = true);
        await tester.pumpAndSettle();
        expect(removedCount, 1);

        updateState(() => removing = false);
        await tester.pumpAndSettle();

        updateState(() => removing = true);
        await tester.pumpAndSettle();
        expect(removedCount, 2);
      },
    );

    test('AppTheme.skeletonizerConfig memoizes identical color schemes', () {
      final light = AppTheme.lightTheme.colorScheme;
      final dark = AppTheme.darkTheme.colorScheme;
      final first = AppTheme.skeletonizerConfig(light);
      final second = AppTheme.skeletonizerConfig(light);
      final darkConfig = AppTheme.skeletonizerConfig(dark);
      expect(identical(first, second), isTrue);
      expect(identical(first, darkConfig), isFalse);
      expect(first.brightness, Brightness.light);
      expect(darkConfig.brightness, Brightness.dark);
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
      'EntityDetailScaffold skips AppEntrance when arriving via Hero and skips spacers without Hero',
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

        // Hero arrival: EntityHeroFollower owns the reveal; zero AppEntrance wrappers.
        await tester.pumpWidget(
          buildDetail(heroTag: EntityHero.tagFrom(EntityHero.ownList, 'rd-1')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppEntrance), findsNothing);

        // Deep-link / non-Hero arrival: only the 2 real sections are staggered,
        // never the header or the spacer SizedBox.
        await tester.pumpWidget(buildDetail(heroTag: null));
        await tester.pumpAndSettle();
        expect(find.byType(AppEntrance), findsNWidgets(2));
      },
    );

    testWidgets(
      'AppEntrance respects stagger delay, slide/scale/fade transforms, rebuild stability, and disableAnimations bypass',
      (tester) async {
        late StateSetter rebuildParent;
        var counter = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  rebuildParent = setState;
                  return Column(
                    children: [
                      Text('count=$counter'),
                      const AppEntrance(
                        delay: Duration(milliseconds: 100),
                        child: Text('Delayed'),
                      ),
                      const AppEntrance.scale(
                        delay: Duration(milliseconds: 100),
                        child: Text('Scaled'),
                      ),
                      const AppEntrance.fade(child: Text('FadeOnly')),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        // During delay, Delayed and Scaled hold their initial from-values with zero flash.
        await tester.pump(const Duration(milliseconds: 40));
        final delayedOpacity = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('Delayed'),
            matching: find.byType(Opacity),
          ),
        );
        expect(delayedOpacity.opacity, 0.0);

        final delayedTransform = tester.widget<Transform>(
          find.ancestor(
            of: find.text('Delayed'),
            matching: find.byType(Transform),
          ),
        );
        expect(
          delayedTransform.transform.getTranslation().y,
          closeTo(AppMotion.slideDistance, 0.01),
        );

        final scaledTransform = tester.widget<Transform>(
          find.ancestor(
            of: find.text('Scaled'),
            matching: find.byType(Transform),
          ),
        );
        expect(
          scaledTransform.transform.storage[0],
          closeTo(AppMotion.entranceScaleFrom, 0.01),
        );

        // AppEntrance.fade applies Opacity only (no Transform wrapper).
        expect(
          find.ancestor(
            of: find.text('FadeOnly'),
            matching: find.byType(Transform),
          ),
          findsNothing,
        );

        await tester.pumpAndSettle();

        expect(
          tester
              .widget<Opacity>(
                find.ancestor(
                  of: find.text('Delayed'),
                  matching: find.byType(Opacity),
                ),
              )
              .opacity,
          1.0,
        );
        expect(
          tester
              .widget<Transform>(
                find.ancestor(
                  of: find.text('Delayed'),
                  matching: find.byType(Transform),
                ),
              )
              .transform
              .getTranslation()
              .y,
          closeTo(0.0, 0.01),
        );
        expect(
          tester
              .widget<Transform>(
                find.ancestor(
                  of: find.text('Scaled'),
                  matching: find.byType(Transform),
                ),
              )
              .transform
              .storage[0],
          closeTo(1.0, 0.01),
        );
        expect(
          tester
              .widget<Opacity>(
                find.ancestor(
                  of: find.text('FadeOnly'),
                  matching: find.byType(Opacity),
                ),
              )
              .opacity,
          1.0,
        );

        // Parent rebuild with unchanged entrance parameters must NOT reset opacity to 0.0.
        rebuildParent(() => counter++);
        await tester.pump();
        expect(find.text('count=1'), findsOneWidget);
        expect(
          tester
              .widget<Opacity>(
                find.ancestor(
                  of: find.text('Delayed'),
                  matching: find.byType(Opacity),
                ),
              )
              .opacity,
          1.0,
        );

        // Reduced motion short-circuits directly to child with zero TrackBuilder.
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: AppEntrance(
                  delay: Duration(milliseconds: 100),
                  child: Text('Instant'),
                ),
              ),
            ),
          ),
        );
        expect(find.text('Instant'), findsOneWidget);
        expect(find.byType(TrackBuilder), findsNothing);
      },
    );
  });
}
