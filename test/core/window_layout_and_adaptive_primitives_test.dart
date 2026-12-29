import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter_test/flutter_test.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_side_sheet.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/expressive/app_navigation.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_sheet_header.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/layout/adaptive_pair.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/core/widgets/shells/app_scroll_page.dart';
import 'package:postfolio/core/widgets/shells/entity_detail_scaffold.dart';
import 'package:postfolio/core/widgets/shells/form_screen_body.dart';
import 'package:postfolio/core/widgets/shells/list_detail_scaffold.dart';
import 'package:postfolio/core/widgets/shells/shell_app_bar.dart';
import 'package:postfolio/core/widgets/shells/supporting_pane_scaffold.dart';

import '../helpers/viewport_matrix.dart';

void main() {
  group('WindowLayout value classes and tokens', () {
    test('WindowWidthClass resolves exact Material 3 five-tier boundaries', () {
      expect(WindowWidthClass.fromWidth(360), WindowWidthClass.compact);
      expect(WindowWidthClass.fromWidth(599.9), WindowWidthClass.compact);
      expect(WindowWidthClass.fromWidth(600), WindowWidthClass.medium);
      expect(WindowWidthClass.fromWidth(839.9), WindowWidthClass.medium);
      expect(WindowWidthClass.fromWidth(840), WindowWidthClass.expanded);
      expect(WindowWidthClass.fromWidth(1199.9), WindowWidthClass.expanded);
      expect(WindowWidthClass.fromWidth(1200), WindowWidthClass.large);
      expect(WindowWidthClass.fromWidth(1599.9), WindowWidthClass.large);
      expect(WindowWidthClass.fromWidth(1600), WindowWidthClass.extraLarge);
      expect(WindowWidthClass.fromWidth(2560), WindowWidthClass.extraLarge);
    });

    test('WindowHeightClass resolves exact Material 3 height boundaries', () {
      expect(WindowHeightClass.fromHeight(360), WindowHeightClass.compact);
      expect(WindowHeightClass.fromHeight(479.9), WindowHeightClass.compact);
      expect(WindowHeightClass.fromHeight(480), WindowHeightClass.medium);
      expect(WindowHeightClass.fromHeight(899.9), WindowHeightClass.medium);
      expect(WindowHeightClass.fromHeight(900), WindowHeightClass.expanded);
    });

    test(
      'WindowLayoutData derives navigationMode, margins, and hinge bounds',
      () {
        final compact = WindowLayoutData.fromSize(const Size(412, 915));
        expect(compact.navigationMode, ShellNavigationMode.bottomBar);
        expect(compact.pageMargin, AppDimensions.pageMargin);
        expect(compact.paneGap, AppDimensions.paneGapCompact);
        expect(compact.isShortHeight, isFalse);

        final landscape = WindowLayoutData.fromSize(const Size(800, 360));
        expect(landscape.navigationMode, ShellNavigationMode.collapsedRail);
        expect(landscape.pageMargin, AppDimensions.pageMarginWide);
        expect(landscape.isShortHeight, isTrue);

        final expanded = WindowLayoutData.fromSize(const Size(1024, 768));
        expect(expanded.navigationMode, ShellNavigationMode.expandableRail);
        expect(expanded.paneGap, AppDimensions.paneGapWide);

        final large = WindowLayoutData.fromSize(const Size(1440, 900));
        expect(large.navigationMode, ShellNavigationMode.expandedRail);
        expect(large.listPaneWidth, AppDimensions.listPaneWidthLarge);

        final foldable = WindowLayoutData.fromSize(
          const Size(1000, 800),
          displayFeatures: const [
            DisplayFeature(
              bounds: Rect.fromLTWH(490, 0, 20, 800),
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.postureFlat,
            ),
          ],
        );
        expect(foldable.hingeBounds, const Rect.fromLTWH(490, 0, 20, 800));

        // Local hinge conversion accounts for leading rail offset and RTL direction.
        final ltrWithRail = WindowLayout.resolveLocalHingeSplit(
          hingeBounds: const Rect.fromLTWH(600, 0, 20, 800),
          viewportWidth: 1200,
          localWidth: 960, // 240dp leading rail
          isRtl: false,
          minStartWidth: 300,
          minEndWidth: 360,
          fallbackGap: 24,
        );
        expect(ltrWithRail, isNotNull);
        expect(ltrWithRail!.startWidth, 360);
        expect(ltrWithRail.gapWidth, 20);

        final rtlWithRail = WindowLayout.resolveLocalHingeSplit(
          hingeBounds: const Rect.fromLTWH(560, 0, 20, 800),
          viewportWidth: 1200,
          localWidth: 960,
          isRtl: true,
          minStartWidth: 300,
          minEndWidth: 360,
          fallbackGap: 24,
        );
        expect(rtlWithRail, isNotNull);
        expect(rtlWithRail!.startWidth, 380);
        expect(rtlWithRail.gapWidth, 20);
      },
    );

    testWidgets(
      'WindowLayoutScope aspect filtering skips rebuilds within the same class',
      (tester) async {
        _AspectCounter.widthBuilds = 0;
        _AspectCounter.heightBuilds = 0;

        tester.view.physicalSize = const Size(2000, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        Widget buildTree(Size size) => MaterialApp(
          theme: AppTheme.lightTheme,
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: size,
              child: const WindowLayoutHost(child: _AspectCounter()),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(const Size(1300, 800)));
        expect(_AspectCounter.widthBuilds, 1);
        expect(_AspectCounter.heightBuilds, 1);

        // Resizing within the same Large x Medium bucket must not notify either dependent.
        await tester.pumpWidget(buildTree(const Size(1450, 850)));
        expect(_AspectCounter.widthBuilds, 1);
        expect(_AspectCounter.heightBuilds, 1);

        // Crossing only the height boundary (Medium -> Compact) notifies heightClass only.
        await tester.pumpWidget(buildTree(const Size(1450, 400)));
        expect(_AspectCounter.widthBuilds, 1);
        expect(_AspectCounter.heightBuilds, 2);

        // Crossing only the width boundary (Large -> Compact) notifies widthClass only.
        await tester.pumpWidget(buildTree(const Size(400, 400)));
        expect(_AspectCounter.widthBuilds, 2);
        expect(_AspectCounter.heightBuilds, 2);
      },
    );
  });

  group('AdaptivePair, AppFormRow, and DetailStatRow container queries', () {
    testWidgets(
      'AdaptivePair renders side-by-side when wide and stacks when narrow or >1.3x text',
      (tester) async {
        Future<void> pumpPair(double width, {double textScale = 1.0}) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.lightTheme,
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 600),
                  textScaler: TextScaler.linear(textScale),
                ),
                child: Scaffold(
                  body: SizedBox(
                    width: width,
                    child: const AdaptivePair(
                      minPairWidth: 320,
                      left: Text('Left'),
                      right: Text('Right'),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        await pumpPair(400);
        expect(
          tester.getTopLeft(find.text('Left')).dy,
          tester.getTopLeft(find.text('Right')).dy,
        );

        await pumpPair(280);
        expect(
          tester.getTopLeft(find.text('Right')).dy,
          greaterThan(tester.getTopLeft(find.text('Left')).dy),
        );

        await pumpPair(480, textScale: 1.5);
        expect(
          tester.getTopLeft(find.text('Right')).dy,
          greaterThan(tester.getTopLeft(find.text('Left')).dy),
        );
      },
    );

    testWidgets(
      'AppFormRow and DetailStatRow stack inside narrow split panes',
      (tester) async {
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          Scaffold(
            body: SizedBox(
              width: 240,
              child: Column(
                children: const [
                  AppFormRow(left: Text('Field A'), right: Text('Field B')),
                  DetailStatRow(
                    children: [
                      DetailStatCard(title: 'One', value: '1'),
                      DetailStatCard(title: 'Two', value: '2'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );

        // Even on a 1440dp desktop window, a 240dp container forces stacking.
        expect(
          tester.getTopLeft(find.text('Field B')).dy,
          greaterThan(tester.getTopLeft(find.text('Field A')).dy),
        );
        expect(
          tester.getTopLeft(find.text('Two')).dy,
          greaterThan(tester.getTopLeft(find.text('One')).dy),
        );
      },
    );
  });

  group(
    'TwoColumnFormBody, FormScreenBody, and ListDetailScaffold proportions',
    () {
      test(
        'ListDetailScaffold.resolveListPaneWidth clamps across desktop widths',
        () {
          const large = WindowLayoutData(
            widthClass: WindowWidthClass.large,
            heightClass: WindowHeightClass.expanded,
          );
          const extraLarge = WindowLayoutData(
            widthClass: WindowWidthClass.extraLarge,
            heightClass: WindowHeightClass.expanded,
          );

          expect(
            ListDetailScaffold.resolveListPaneWidth(
              availableWidth: 960,
              layout: large,
            ),
            AppDimensions.listPaneWidthLarge,
          );
          expect(
            ListDetailScaffold.resolveListPaneWidth(
              availableWidth: 1040,
              layout: large,
            ),
            AppDimensions.listPaneWidthLarge,
          );
          expect(
            ListDetailScaffold.resolveListPaneWidth(
              availableWidth: 1200,
              layout: large,
            ),
            closeTo(504.0, 0.01),
          );
          expect(
            ListDetailScaffold.resolveListPaneWidth(
              availableWidth: 1440,
              layout: extraLarge,
            ),
            AppDimensions.listPaneWidthMax,
          );
          expect(
            ListDetailScaffold.resolveListPaneWidth(
              availableWidth: 2000,
              layout: extraLarge,
            ),
            AppDimensions.listPaneWidthMax,
          );
        },
      );

      testWidgets(
        'TwoColumnFormBody aligns with FormScreenBody footer and preserves mobile section order across breakpoints',
        (tester) async {
          final formKey = GlobalKey<FormState>();
          Widget buildForm() => Scaffold(
            body: FormScreenBody(
              isSaving: false,
              submitLabel: 'Save',
              hasSupportingPane: true,
              expandedFooterWidth: AppPageWidth.workspace,
              minSplitWidth: AppDimensions.minTwoPaneFormWidth,
              onSave: () {},
              child: TwoColumnFormBody(
                formKey: formKey,
                header: const SizedBox(
                  key: ValueKey('form_header'),
                  width: double.infinity,
                  height: 40,
                ),
                stackedSections: const [
                  SizedBox(
                    key: ValueKey('sec_personal'),
                    width: double.infinity,
                    height: 60,
                  ),
                  SizedBox(
                    key: ValueKey('sec_identity'),
                    width: double.infinity,
                    height: 60,
                  ),
                  SizedBox(
                    key: ValueKey('sec_notes'),
                    width: double.infinity,
                    height: 60,
                  ),
                ],
                leftSections: const [
                  SizedBox(
                    key: ValueKey('sec_personal'),
                    width: double.infinity,
                    height: 60,
                  ),
                  SizedBox(
                    key: ValueKey('sec_notes'),
                    width: double.infinity,
                    height: 60,
                  ),
                ],
                rightSections: const [
                  SizedBox(
                    key: ValueKey('sec_identity'),
                    width: double.infinity,
                    height: 60,
                  ),
                ],
              ),
            ),
          );

          // 900dp (< 960dp): stacked in canonical mobile order, header & Save right edges match.
          await ViewportMatrix.pumpPreset(
            tester,
            const ViewportPreset(
              name: '900dp stacked',
              size: Size(900, 800),
              expectedWidthClass: WindowWidthClass.expanded,
              expectedHeightClass: WindowHeightClass.medium,
            ),
            buildForm(),
          );
          final header900 = tester.getRect(
            find.byKey(const ValueKey('form_header')),
          );
          final save900 = tester.getRect(find.byType(AppButton));
          final personal900 = tester.getRect(
            find.byKey(const ValueKey('sec_personal')),
          );
          final identity900 = tester.getRect(
            find.byKey(const ValueKey('sec_identity')),
          );
          final notes900 = tester.getRect(
            find.byKey(const ValueKey('sec_notes')),
          );
          expect(header900.width, AppDimensions.maxFormWidth);
          expect(identity900.top, greaterThan(personal900.bottom));
          expect(notes900.top, greaterThan(identity900.bottom));
          expect(save900.right, closeTo(header900.right, 1.0));

          // 980dp (>= 960dp, inside old 960..1007 dead-zone): BOTH body and footer split together.
          await ViewportMatrix.pumpPreset(
            tester,
            const ViewportPreset(
              name: '980dp split',
              size: Size(980, 800),
              expectedWidthClass: WindowWidthClass.expanded,
              expectedHeightClass: WindowHeightClass.medium,
            ),
            buildForm(),
          );
          final header980 = tester.getRect(
            find.byKey(const ValueKey('form_header')),
          );
          final save980 = tester.getRect(find.byType(AppButton));
          final personal980 = tester.getRect(
            find.byKey(const ValueKey('sec_personal')),
          );
          final identity980 = tester.getRect(
            find.byKey(const ValueKey('sec_identity')),
          );
          expect(header980.width, greaterThan(AppDimensions.maxFormWidth));
          expect(identity980.left, greaterThan(personal980.right));
          expect(save980.right, closeTo(header980.right, 1.0));

          // 1280dp @ 1.0x: split to 1120dp workspace width with aligned Save button.
          await ViewportMatrix.pumpPreset(
            tester,
            const ViewportPreset(
              name: '1280dp split',
              size: Size(1280, 800),
              expectedWidthClass: WindowWidthClass.large,
              expectedHeightClass: WindowHeightClass.medium,
            ),
            buildForm(),
          );
          final header1280 = tester.getRect(
            find.byKey(const ValueKey('form_header')),
          );
          final save1280 = tester.getRect(find.byType(AppButton));
          expect(header1280.width, AppDimensions.maxWorkspaceWidth);
          expect(save1280.right, closeTo(header1280.right, 1.0));

          // 1280dp @ 2.0x text: stacks back to 720dp reading width in canonical mobile order.
          await ViewportMatrix.pumpPreset(
            tester,
            const ViewportPreset(
              name: '1280dp 2.0x',
              size: Size(1280, 800),
              expectedWidthClass: WindowWidthClass.large,
              expectedHeightClass: WindowHeightClass.medium,
              textScale: 2.0,
            ),
            buildForm(),
          );
          final header2x = tester.getRect(
            find.byKey(const ValueKey('form_header')),
          );
          final save2x = tester.getRect(find.byType(AppButton));
          final identity2x = tester.getRect(
            find.byKey(const ValueKey('sec_identity')),
          );
          final notes2x = tester.getRect(
            find.byKey(const ValueKey('sec_notes')),
          );
          expect(header2x.width, AppDimensions.maxFormWidth);
          expect(save2x.right, closeTo(header2x.right, 1.0));
          expect(notes2x.top, greaterThan(identity2x.bottom));
        },
      );

      testWidgets(
        'embedded EntityDetailScaffold caps content width at AppPageWidth.reading (720dp)',
        (tester) async {
          await ViewportMatrix.pumpPreset(
            tester,
            ViewportMatrix.extraLargeDesktop,
            Scaffold(
              body: EntityDetailScaffold(
                appBarTitle: 'Detail',
                embedded: true,
                onEdit: () {},
                onDelete: () async => null,
                deleteDialogTitle: 'Delete',
                deleteDialogContent: 'Confirm',
                header: const SizedBox(
                  key: ValueKey('embedded_detail_header'),
                  width: double.infinity,
                  height: 60,
                ),
                body: const [Text('Section')],
              ),
            ),
          );

          expect(
            tester
                .getRect(find.byKey(const ValueKey('embedded_detail_header')))
                .width,
            AppDimensions.maxFormWidth,
          );
        },
      );
    },
  );

  group('SupportingPaneScaffold and ListDetailScaffold', () {
    testWidgets(
      'SupportingPaneScaffold stacks on compact and splits side-by-side on expanded+',
      (tester) async {
        const widget = Scaffold(
          body: SupportingPaneScaffold(
            primary: SizedBox(
              key: ValueKey('primary'),
              height: 200,
              child: Text('Primary Content'),
            ),
            supporting: SizedBox(
              key: ValueKey('supporting'),
              height: 120,
              child: Text('Supporting Content'),
            ),
          ),
        );

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.standardPhone,
          widget,
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('supporting'))).dy,
          greaterThan(
            tester.getTopLeft(find.byKey(const ValueKey('primary'))).dy,
          ),
        );

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.expandedTablet,
          widget,
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('supporting'))).dx,
          greaterThan(
            tester.getTopLeft(find.byKey(const ValueKey('primary'))).dx,
          ),
        );
      },
    );

    testWidgets(
      'ListDetailScaffold stays single-pane below 960dp and auto-selects first item on Large+',
      (tester) async {
        Widget buildMasterDetail({String? selectedId, String? fallbackId}) =>
            Scaffold(
              body: ListDetailScaffold(
                selectedId: selectedId,
                fallbackSelectedId: fallbackId,
                isSelectedIdValid: selectedId == 'a' || selectedId == 'b',
                listPaneBuilder: (context, isTwoPane) =>
                    Text(isTwoPane ? 'TwoPane List' : 'SinglePane List'),
                detailPaneBuilder: (context, id) => Text('Detail $id'),
                emptyDetailPlaceholder: const Text('Empty Placeholder'),
              ),
            );

        // Below 960dp: single pane only, no detail rendered.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.mediumTablet,
          buildMasterDetail(selectedId: null, fallbackId: 'a'),
        );
        expect(find.text('SinglePane List'), findsOneWidget);
        expect(find.text('Detail a'), findsNothing);

        // Large desktop with no ?selected=: auto-selects fallback 'a'.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildMasterDetail(selectedId: null, fallbackId: 'a'),
        );
        expect(find.text('TwoPane List'), findsOneWidget);
        expect(find.text('Detail a'), findsOneWidget);

        // Large desktop with explicit valid ?selected=b shows 'b'.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildMasterDetail(selectedId: 'b', fallbackId: 'a'),
        );
        expect(find.text('Detail b'), findsOneWidget);

        // Large desktop with empty list shows placeholder.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildMasterDetail(selectedId: null, fallbackId: null),
        );
        expect(find.text('Empty Placeholder'), findsOneWidget);

        // Initial loading without deep-link shows loading indicator (never empty flash).
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          Scaffold(
            body: ListDetailScaffold(
              selectedId: null,
              fallbackSelectedId: null,
              isSelectedIdValid: false,
              isLoading: true,
              listPaneBuilder: (context, _) => const Text('Loading List'),
              detailPaneBuilder: (context, id) => Text('Detail $id'),
              emptyDetailPlaceholder: const Text('Empty Placeholder'),
            ),
          ),
        );
        expect(find.byType(AppLoadingIndicator), findsOneWidget);
        expect(find.text('Empty Placeholder'), findsNothing);

        // Initial loading WITH deep-linked ?selected=deep-1 renders detail immediately.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          Scaffold(
            body: ListDetailScaffold(
              selectedId: 'deep-1',
              fallbackSelectedId: null,
              isSelectedIdValid: false,
              isLoading: true,
              listPaneBuilder: (context, _) => const Text('Loading List'),
              detailPaneBuilder: (context, id) => Text('Detail $id'),
              emptyDetailPlaceholder: const Text('Empty Placeholder'),
            ),
          ),
        );
        expect(find.text('Detail deep-1'), findsOneWidget);
      },
    );

    testWidgets(
      'ListDetailScaffold + embedded EntityDetailScaffold isolates PrimaryScrollController',
      (tester) async {
        final listController = ScrollController();
        addTearDown(listController.dispose);

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          Scaffold(
            body: ListDetailScaffold(
              selectedId: 'a',
              fallbackSelectedId: 'a',
              isSelectedIdValid: true,
              listPaneBuilder: (context, _) => PrimaryScrollController(
                controller: listController,
                child: ListView.builder(
                  controller: listController,
                  itemCount: 30,
                  itemBuilder: (context, i) =>
                      SizedBox(height: 50, child: Text('Row $i')),
                ),
              ),
              detailPaneBuilder: (context, id) => EntityDetailScaffold(
                appBarTitle: 'Customer',
                embedded: true,
                onEdit: () {},
                onDelete: () async => null,
                deleteDialogTitle: 'Delete',
                deleteDialogContent: 'Confirm',
                header: const EntityDetailHeader(title: 'Ramesh Rao'),
                body: const [Text('Details body')],
              ),
              emptyDetailPlaceholder: const SizedBox.shrink(),
            ),
          ),
        );

        // Must have exactly 1 attached ScrollPosition (no multi-attachment assertion).
        expect(listController.positions.length, 1);
        listController.jumpTo(120);
        await tester.pump();
        expect(listController.offset, closeTo(120, 0.5));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SupportingPaneScaffold respects foldable hinge and stacks at 2.0x text',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(1200, 800),
                displayFeatures: [
                  DisplayFeature(
                    bounds: Rect.fromLTWH(580, 0, 40, 800),
                    type: DisplayFeatureType.hinge,
                    state: DisplayFeatureState.postureFlat,
                  ),
                ],
              ),
              child: const WindowLayoutHost(
                child: Scaffold(
                  body: SupportingPaneScaffold(
                    supportingPosition: SupportingPanePosition.start,
                    supporting: SizedBox(
                      key: ValueKey('hinge_start'),
                      height: 100,
                      child: Text('Start Pane'),
                    ),
                    primary: SizedBox(
                      key: ValueKey('hinge_end'),
                      height: 100,
                      child: Text('End Pane'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final startRect = tester.getRect(
          find.byKey(const ValueKey('hinge_start')),
        );
        final endRect = tester.getRect(find.byKey(const ValueKey('hinge_end')));
        // Panes stay strictly on opposite sides of the 580..620 physical hinge.
        expect(startRect.right, lessThanOrEqualTo(580.5));
        expect(endRect.left, greaterThanOrEqualTo(619.5));

        // 2.0x text stacks even on Large desktop.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktopLargeText,
          const Scaffold(
            body: SupportingPaneScaffold(
              supportingFirstWhenStacked: true,
              supporting: SizedBox(
                key: ValueKey('stacked_top'),
                height: 80,
                child: Text('Top'),
              ),
              primary: SizedBox(
                key: ValueKey('stacked_bottom'),
                height: 80,
                child: Text('Bottom'),
              ),
            ),
          ),
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('stacked_bottom'))).dy,
          greaterThan(
            tester.getTopLeft(find.byKey(const ValueKey('stacked_top'))).dy,
          ),
        );
      },
    );
  });

  group('AppAdaptiveSheet trailing M3E side sheet & AppNavigationRail expanded', () {
    testWidgets(
      'AppAdaptiveSheet inspector opens BottomSheet on compact, Dialog on medium, and SideSheet on expanded+, while modal stays a 460dp Dialog on wide',
      (tester) async {
        Widget buildHost({AppSheetRole role = AppSheetRole.inspector}) =>
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () {
                    AppAdaptiveSheet.show<void>(
                      context,
                      role: role,
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(AppDimensions.paddingLg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppSheetHeader(title: 'Inspector'),
                            Text('Sheet Body'),
                          ],
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            );

        // Compact phone -> BottomSheet
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.standardPhone,
          buildHost(),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Sheet Body'), findsOneWidget);
        Navigator.of(tester.element(find.text('Sheet Body'))).pop();
        await tester.pumpAndSettle();

        // Medium tablet -> Dialog
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.mediumTablet,
          buildHost(),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Sheet Body'), findsOneWidget);
        Navigator.of(tester.element(find.text('Sheet Body'))).pop();
        await tester.pumpAndSettle();

        // Large desktop -> Trailing M3E Side Sheet (anchored at right edge, full height)
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildHost(),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        expect(find.text('Sheet Body'), findsOneWidget);
        final sheetRect = tester.getRect(
          find
              .ancestor(
                of: find.text('Sheet Body'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(sheetRect.right, closeTo(1440, 1.0));
        expect(sheetRect.width, closeTo(AppDimensions.sideSheetWidth, 1.0));
        expect(sheetRect.height, closeTo(900, 1.0));
        final sideBarrier = tester
            .widgetList<ModalBarrier>(find.byType(ModalBarrier))
            .last;
        expect(sideBarrier.color, Colors.black26);
        Navigator.of(tester.element(find.text('Sheet Body'))).pop();
        await tester.pumpAndSettle();

        // Large desktop + AppSheetRole.modal -> centered 460dp Dialog with black38 scrim & extraLarge corners
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildHost(role: AppSheetRole.modal),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        final dialogWidget = tester.widget<Dialog>(find.byType(Dialog));
        expect(dialogWidget.shape, AppShapes.rounded(AppShapes.extraLarge));
        final modalBarrier = tester
            .widgetList<ModalBarrier>(find.byType(ModalBarrier))
            .last;
        expect(modalBarrier.color, Colors.black38);
        final modalSurface = tester.getRect(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(modalSurface.width, closeTo(AppDimensions.dialogMaxWidth, 0.5));
        expect(modalSurface.center.dx, closeTo(720, 1.0));
      },
    );

    testWidgets(
      'AppNavigationRail starts expanded on ShellNavigationMode.expandedRail and notifies trailingBuilder',
      (tester) async {
        bool? reportedExpanded;
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          Scaffold(
            body: Row(
              children: [
                AppNavigationRail(
                  mode: ShellNavigationMode.expandedRail,
                  destinations: const [
                    AppDestination(
                      icon: HugeIcons.strokeRoundedDashboardSquare01,
                      label: 'Dashboard',
                    ),
                    AppDestination(
                      icon: HugeIcons.strokeRoundedUserMultiple,
                      label: 'Customers',
                    ),
                  ],
                  selectedIndex: 0,
                  onSelected: (_) {},
                  trailingBuilder: (context, isExpanded) {
                    reportedExpanded = isExpanded;
                    return Text(
                      isExpanded ? 'Expanded Footer' : 'Compact Footer',
                    );
                  },
                ),
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));

        expect(reportedExpanded, isTrue);
        expect(find.text('Expanded Footer'), findsOneWidget);
        expect(
          tester.getSize(find.byType(AppNavigationRail)).width,
          closeTo(AppDimensions.railExpandedWidth, 0.5),
        );

        // Toggling the rail collapses smoothly to 96dp without overflow at
        // mid-transition frames, and updates trailingBuilder cleanly.
        await tester.tap(find.byKey(const ValueKey('rail_toggle_button')));
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 140));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();

        expect(reportedExpanded, isFalse);
        expect(find.text('Compact Footer'), findsOneWidget);
        expect(
          tester.getSize(find.byType(AppNavigationRail)).width,
          closeTo(AppDimensions.railCollapsedWidth, 0.5),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SupportingPaneScaffold reserves trailing scrollbar gutters while keeping content edges aligned with FormScreenBody',
      (tester) async {
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.extraLargeDesktop,
          Scaffold(
            body: FormScreenBody(
              isSaving: false,
              submitLabel: 'Save',
              hasSupportingPane: true,
              expandedFooterWidth: AppPageWidth.workspace,
              onSave: () {},
              child: SupportingPaneScaffold(
                expandedWidth: AppPageWidth.workspace,
                primary: const SizedBox(
                  key: ValueKey('gutter_primary'),
                  width: double.infinity,
                  height: 1200,
                ),
                supporting: const SizedBox(
                  key: ValueKey('gutter_supporting'),
                  width: double.infinity,
                  height: 600,
                ),
              ),
            ),
          ),
        );

        final scrollViews = tester
            .widgetList<SingleChildScrollView>(
              find.byType(SingleChildScrollView),
            )
            .toList();
        expect(scrollViews, hasLength(2));
        for (final sv in scrollViews) {
          final resolved = sv.padding!.resolve(TextDirection.ltr);
          expect(resolved.right, AppDimensions.paddingMd);
        }

        final primaryRect = tester.getRect(
          find.byKey(const ValueKey('gutter_primary')),
        );
        final supportingRect = tester.getRect(
          find.byKey(const ValueKey('gutter_supporting')),
        );
        final saveRect = tester.getRect(find.byType(AppButton));

        // Content span matches AppPageWidth.workspace (1120dp) and aligns
        // pixel-for-pixel with the Save footer trailing edge.
        expect(
          supportingRect.right - primaryRect.left,
          closeTo(AppDimensions.maxWorkspaceWidth, 1.0),
        );
        expect(saveRect.right, closeTo(supportingRect.right, 1.0));
        expect(
          supportingRect.left - primaryRect.right,
          closeTo(AppDimensions.paneGapWide, 1.0),
        );
      },
    );

    testWidgets(
      'ShellAppBar aligns pixel-for-pixel with AppScrollPage and ListDetailScaffold at 1920px, supports RTL, and keeps actions out of header semantics',
      (tester) async {
        final semantics = tester.ensureSemantics();

        // 1. ShellAppBar(wide 1280dp) vs AppScrollPage(wide 1280dp) + header semantics isolation.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.extraLargeDesktop,
          Scaffold(
            appBar: ShellAppBar(
              title: 'Dashboard',
              contentWidth: AppPageWidth.wide,
              actions: [
                AppButton(
                  key: const ValueKey('shell_header_cta'),
                  label: 'New',
                  size: AppButtonSize.small,
                  onPressed: () {},
                ),
              ],
            ),
            body: const AppScrollPage(
              width: AppPageWidth.wide,
              child: SizedBox(
                key: ValueKey('scroll_body_box'),
                width: double.infinity,
                height: 120,
              ),
            ),
          ),
        );

        final dashTitle = tester.getRect(find.text('Dashboard'));
        final dashCta = tester.getRect(
          find.byKey(const ValueKey('shell_header_cta')),
        );
        final dashBody = tester.getRect(
          find.byKey(const ValueKey('scroll_body_box')),
        );
        expect(dashTitle.left, closeTo(dashBody.left, 1.0));
        expect(dashCta.right, closeTo(dashBody.right, 1.0));
        expect(
          tester
              .getSemantics(find.text('Dashboard'))
              .getSemanticsData()
              .flagsCollection
              .isHeader,
          isTrue,
        );
        expect(
          tester
              .getSemantics(find.byKey(const ValueKey('shell_header_cta')))
              .getSemanticsData()
              .flagsCollection
              .isHeader,
          isFalse,
        );

        // 2. ShellAppBar(expanded 1440dp) vs ListDetailScaffold(1440dp) edges at 1920px.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.extraLargeDesktop,
          Scaffold(
            appBar: ShellAppBar(
              title: 'Customers',
              actions: [
                AppButton(
                  key: const ValueKey('shell_list_cta'),
                  label: 'Add Customer',
                  size: AppButtonSize.small,
                  onPressed: () {},
                ),
              ],
            ),
            body: ListDetailScaffold(
              selectedId: 'a',
              emptyDetailPlaceholder: const SizedBox.shrink(),
              listPaneBuilder: (context, isTwoPane) => const SizedBox(
                key: ValueKey('list_pane_edge'),
                width: double.infinity,
                height: 80,
              ),
              detailPaneBuilder: (context, id) => const SizedBox(
                key: ValueKey('detail_pane_edge'),
                width: double.infinity,
                height: 80,
              ),
            ),
          ),
        );

        final listTitle = tester.getRect(find.text('Customers'));
        final listCta = tester.getRect(
          find.byKey(const ValueKey('shell_list_cta')),
        );
        final listEdge = tester.getRect(
          find.byKey(const ValueKey('list_pane_edge')),
        );
        final detailEdge = tester.getRect(
          find.byKey(const ValueKey('detail_pane_edge')),
        );
        expect(listTitle.left, closeTo(listEdge.left, 1.0));
        expect(listCta.right, closeTo(detailEdge.right, 1.5));

        // 3. RTL ultra-wide alignment mirrors title to right edge and CTA to left edge.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.extraLargeDesktop,
          Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              appBar: ShellAppBar(
                title: 'Workspace',
                contentWidth: AppPageWidth.expanded,
                actions: [
                  AppButton(
                    key: const ValueKey('rtl_cta'),
                    label: 'New',
                    size: AppButtonSize.small,
                    onPressed: () {},
                  ),
                ],
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        );
        final rtlTitle = tester.getRect(find.text('Workspace'));
        final rtlCta = tester.getRect(find.byKey(const ValueKey('rtl_cta')));
        const expectedStart =
            (1920.0 - AppDimensions.maxExpandedCanvasWidth) / 2.0;
        expect(rtlCta.left, closeTo(expectedStart, 1.0));
        expect(
          rtlTitle.right,
          closeTo(expectedStart + AppDimensions.maxExpandedCanvasWidth, 1.0),
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'SupportingPaneScaffold handles narrow 8dp hinge without overflow and AppNavigationRail handles RTL, reduced motion, and notched SafeArea',
      (tester) async {
        // 1. Narrow 8dp physical hinge (< 12dp scrollbar gutter) must not overflow.
        tester.view.physicalSize = const Size(900, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                displayFeatures: const [
                  DisplayFeature(
                    bounds: Rect.fromLTWH(446, 0, 8, 800),
                    type: DisplayFeatureType.hinge,
                    state: DisplayFeatureState.postureFlat,
                  ),
                ],
              ),
              child: WindowLayoutHost(child: child!),
            ),
            home: const Scaffold(
              body: SupportingPaneScaffold(
                primary: SizedBox(width: double.infinity, height: 900),
                supporting: SizedBox(width: double.infinity, height: 400),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // 2. AppNavigationRail under RTL + reduced motion + horizontal cutout.
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: true,
                padding: const EdgeInsets.only(right: 48),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: Scaffold(
              body: Row(
                children: [
                  AppNavigationRail(
                    mode: ShellNavigationMode.expandedRail,
                    destinations: const [
                      AppDestination(
                        icon: HugeIcons.strokeRoundedDashboardSquare01,
                        label: 'Dashboard',
                      ),
                      AppDestination(
                        icon: HugeIcons.strokeRoundedUserMultiple,
                        label: 'Customers',
                      ),
                    ],
                    selectedIndex: 0,
                    onSelected: (_) {},
                  ),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.getSize(find.byType(AppNavigationRail)).width,
          closeTo(AppDimensions.railExpandedWidth + 48.0, 0.5),
        );

        // Reduced motion collapses immediately on a single pump with zero overflow.
        await tester.tap(find.byKey(const ValueKey('rail_toggle_button')));
        await tester.pump();
        expect(
          tester.getSize(find.byType(AppNavigationRail)).width,
          closeTo(AppDimensions.railCollapsedWidth + 48.0, 0.5),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppExpressiveSideSheetRoute handles RTL, <330dp narrow width, reduced motion, and drag dismiss',
      (tester) async {
        // Narrow < 330dp + reduced motion: must not throw ArgumentError and settles instantly.
        tester.view.physicalSize = const Size(300, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      AppExpressiveSideSheetRoute<void>(
                        builder: (_) => const Text('RTL Side Sheet'),
                      ),
                    );
                  },
                  child: const Text('Launch'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Launch'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('RTL Side Sheet'), findsOneWidget);

        final sheetRect = tester.getRect(
          find
              .ancestor(
                of: find.text('RTL Side Sheet'),
                matching: find.byType(Material),
              )
              .first,
        );
        // Anchored to trailing edge (left in RTL) and clamped to 85% of 300dp = 255dp.
        expect(sheetRect.left, closeTo(0, 1.0));
        expect(sheetRect.width, closeTo(255, 1.0));

        // Drag left (toward trailing edge in RTL) to dismiss.
        await tester.fling(
          find.text('RTL Side Sheet'),
          const Offset(-200, 0),
          1200,
        );
        await tester.pumpAndSettle();
        expect(find.text('RTL Side Sheet'), findsNothing);
      },
    );

    testWidgets(
      'ListDetailScaffold ignores blank/whitespace selectedId during load',
      (tester) async {
        var builtDetailIds = <String>[];
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          Scaffold(
            body: ListDetailScaffold(
              selectedId: '   ',
              fallbackSelectedId: null,
              isLoading: true,
              emptyDetailPlaceholder: const Text('Empty'),
              listPaneBuilder: (context, isTwoPane) => Text('List:$isTwoPane'),
              detailPaneBuilder: (context, id) {
                builtDetailIds.add(id);
                return Text('Detail:$id');
              },
            ),
          ),
        );

        expect(find.text('List:true'), findsOneWidget);
        expect(builtDetailIds, isEmpty);
        expect(find.text('Empty'), findsNothing);
      },
    );

    testWidgets('AppScrollPage applies responsive pageMargin and caps width', (
      tester,
    ) async {
      const bodyKey = ValueKey('scroll_page_body');

      await ViewportMatrix.pumpPreset(
        tester,
        ViewportMatrix.largeDesktop,
        const Scaffold(
          body: AppScrollPage(
            width: AppPageWidth.reading,
            child: SizedBox(key: bodyKey, width: double.infinity, height: 120),
          ),
        ),
      );
      expect(
        tester.getRect(find.byKey(bodyKey)).width,
        AppDimensions.maxFormWidth,
      );

      await ViewportMatrix.pumpPreset(
        tester,
        ViewportMatrix.compactPhone,
        const Scaffold(
          body: AppScrollPage(
            width: AppPageWidth.full,
            child: SizedBox(key: bodyKey, width: double.infinity, height: 120),
          ),
        ),
      );
      expect(
        tester.getRect(find.byKey(bodyKey)).left,
        AppDimensions.pageMargin,
      );

      await ViewportMatrix.pumpPreset(
        tester,
        ViewportMatrix.mediumTablet,
        const Scaffold(
          body: AppScrollPage(
            width: AppPageWidth.full,
            child: SizedBox(key: bodyKey, width: double.infinity, height: 120),
          ),
        ),
      );
      expect(
        tester.getRect(find.byKey(bodyKey)).left,
        AppDimensions.pageMarginWide,
      );
    });

    testWidgets(
      'EntityDetailScaffold uses stackedBody on compact, embedded, and large text, and splits on expanded+',
      (tester) async {
        Widget buildDetail({bool embedded = false}) => EntityDetailScaffold(
          appBarTitle: 'RD Detail',
          embedded: embedded,
          onEdit: () {},
          onDelete: () async => null,
          deleteDialogTitle: 'Delete',
          deleteDialogContent: 'Confirm',
          header: const Text('Header'),
          body: const [Text('Info Pane')],
          stackedBody: const [Text('Stacked Tab View')],
          secondaryBody: const [Text('Passbook Pane')],
        );

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.compactPhone,
          buildDetail(),
        );
        expect(find.text('Stacked Tab View'), findsOneWidget);
        expect(find.text('Passbook Pane'), findsNothing);

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.expandedTablet,
          buildDetail(),
        );
        expect(find.text('Info Pane'), findsOneWidget);
        expect(find.text('Passbook Pane'), findsOneWidget);
        expect(find.text('Stacked Tab View'), findsNothing);

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.expandedTablet,
          buildDetail(embedded: true),
        );
        expect(find.text('Stacked Tab View'), findsOneWidget);
        expect(find.text('Passbook Pane'), findsNothing);

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.expandedTablet,
          MediaQuery(
            data: const MediaQueryData(
              size: Size(1024, 768),
              textScaler: TextScaler.linear(1.5),
            ),
            child: buildDetail(),
          ),
        );
        expect(find.text('Stacked Tab View'), findsOneWidget);
        expect(find.text('Passbook Pane'), findsNothing);
      },
    );

    testWidgets(
      'AppAdaptiveSheet bounds sheet height across compact scrollable, compact non-scrollable, and dialog',
      (tester) async {
        Future<void> verifyBounded(
          ViewportPreset preset, {
          required bool isScrollable,
        }) async {
          await ViewportMatrix.pumpPreset(
            tester,
            preset,
            Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AppAdaptiveSheet.show<void>(
                    context,
                    isScrollable: isScrollable,
                    maxHeightFraction: AppAdaptiveSheet.boundedHeightFraction,
                    builder: (_) => const SizedBox(
                      key: ValueKey('bounded_sheet_body'),
                      height: 2000,
                    ),
                  ),
                  child: const Text('Open Bounded'),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Open Bounded'));
          await tester.pumpAndSettle();

          final size = tester.getSize(
            find.byKey(const ValueKey('bounded_sheet_body')),
          );
          expect(
            size.height,
            lessThanOrEqualTo(
              preset.size.height * AppAdaptiveSheet.boundedHeightFraction + 1.0,
            ),
            reason: '${preset.name} (isScrollable: $isScrollable)',
          );

          Navigator.of(
            tester.element(find.byKey(const ValueKey('bounded_sheet_body'))),
          ).pop();
          await tester.pumpAndSettle();
        }

        await verifyBounded(ViewportMatrix.compactPhone, isScrollable: true);
        await verifyBounded(ViewportMatrix.compactPhone, isScrollable: false);
        await verifyBounded(ViewportMatrix.mediumTablet, isScrollable: true);
      },
    );

    testWidgets(
      'ListDetailScaffold crossfades selection switches and short-circuits under reduced motion',
      (tester) async {
        final selected = ValueNotifier<String>('a');
        addTearDown(selected.dispose);
        final mounts = <String, int>{};

        Widget buildHarness({required bool disableAnimations}) => MediaQuery(
          data: MediaQueryData(
            size: ViewportMatrix.largeDesktop.size,
            disableAnimations: disableAnimations,
          ),
          child: Scaffold(
            body: ValueListenableBuilder<String>(
              valueListenable: selected,
              builder: (_, id, _) => ListDetailScaffold(
                selectedId: id,
                fallbackSelectedId: 'a',
                isSelectedIdValid: true,
                listPaneBuilder: (_, _) => const Text('List Pane'),
                detailPaneBuilder: (_, itemId) => _MountCountingDetail(
                  id: itemId,
                  onMount: () => mounts[itemId] = (mounts[itemId] ?? 0) + 1,
                ),
                emptyDetailPlaceholder: const Text('Empty'),
              ),
            ),
          ),
        );

        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildHarness(disableAnimations: false),
        );
        expect(find.text('Detail a'), findsOneWidget);
        expect(mounts['a'], 1);

        final switcher = tester.widget<AnimatedSwitcher>(
          find.byType(AnimatedSwitcher),
        );
        expect(switcher.duration, AppMotion.effectsFastDuration);
        expect(switcher.reverseDuration, AppMotion.effectsFastDuration);

        // Mid-crossfade: incoming 'b' is interactive while outgoing 'a' is
        // shielded from pointer, keyboard focus, and semantics, preserves its
        // Element without remounting, and fades out along the flipped effects
        // curve (< 0.5 opacity by 50 ms).
        selected.value = 'b';
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Detail b'), findsOneWidget);
        expect(mounts['a'], 1, reason: 'Outgoing pane must not remount');
        expect(mounts['b'], 1);

        final switcherFinder = find.byType(AnimatedSwitcher);
        final outgoingIgnorePointer = find.descendant(
          of: switcherFinder,
          matching: find.ancestor(
            of: find.text('Detail a'),
            matching: find.byType(IgnorePointer),
          ),
        );
        final outgoingExcludeFocus = find.descendant(
          of: switcherFinder,
          matching: find.ancestor(
            of: find.text('Detail a'),
            matching: find.byType(ExcludeFocus),
          ),
        );
        final outgoingExcludeSemantics = find.descendant(
          of: switcherFinder,
          matching: find.ancestor(
            of: find.text('Detail a'),
            matching: find.byType(ExcludeSemantics),
          ),
        );
        expect(
          tester.widget<IgnorePointer>(outgoingIgnorePointer).ignoring,
          isTrue,
        );
        expect(
          tester.widget<ExcludeFocus>(outgoingExcludeFocus).excluding,
          isTrue,
        );
        expect(
          tester.widget<ExcludeSemantics>(outgoingExcludeSemantics).excluding,
          isTrue,
        );

        final incomingIgnorePointer = find.descendant(
          of: switcherFinder,
          matching: find.ancestor(
            of: find.text('Detail b'),
            matching: find.byType(IgnorePointer),
          ),
        );
        final incomingExcludeFocus = find.descendant(
          of: switcherFinder,
          matching: find.ancestor(
            of: find.text('Detail b'),
            matching: find.byType(ExcludeFocus),
          ),
        );
        final incomingExcludeSemantics = find.descendant(
          of: switcherFinder,
          matching: find.ancestor(
            of: find.text('Detail b'),
            matching: find.byType(ExcludeSemantics),
          ),
        );
        expect(
          tester.widget<IgnorePointer>(incomingIgnorePointer).ignoring,
          isFalse,
        );
        expect(
          tester.widget<ExcludeFocus>(incomingExcludeFocus).excluding,
          isFalse,
        );
        expect(
          tester.widget<ExcludeSemantics>(incomingExcludeSemantics).excluding,
          isFalse,
        );
        final outgoingFade = tester.widget<FadeTransition>(
          find.descendant(
            of: switcherFinder,
            matching: find.ancestor(
              of: find.text('Detail a'),
              matching: find.byType(FadeTransition),
            ),
          ),
        );
        expect(outgoingFade.opacity.value, lessThan(0.5));

        await tester.pumpAndSettle();
        expect(find.text('Detail a'), findsNothing);
        expect(find.text('Detail b'), findsOneWidget);

        // Reduced motion: bypasses AnimatedSwitcher completely for a single-frame swap.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.largeDesktop,
          buildHarness(disableAnimations: true),
        );
        expect(find.byType(AnimatedSwitcher), findsNothing);

        selected.value = 'a';
        await tester.pump();
        expect(find.text('Detail a'), findsOneWidget);
        expect(find.text('Detail b'), findsNothing);
      },
    );

    testWidgets(
      'AppAdaptiveSheet modal dialog uses asymmetric M3E spring entrance, focus trap, SafeArea, continuous mid-flight exit, and reduced-motion bypass',
      (tester) async {
        const customIconColor = Color(0xFF123456);

        // Animated path on Medium+ with an ancestor InheritedTheme to verify capture.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.mediumTablet,
          Scaffold(
            body: IconTheme(
              data: const IconThemeData(color: customIconColor),
              child: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AppAdaptiveSheet.show<void>(
                    context,
                    role: AppSheetRole.modal,
                    builder: (dialogCtx) => SizedBox(
                      height: 160,
                      child: Center(
                        child: Text(
                          'Expressive Modal ${IconTheme.of(dialogCtx).color == customIconColor}',
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Open Modal'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Modal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        expect(find.text('Expressive Modal true'), findsOneWidget);
        final scaleFinder = find.ancestor(
          of: find.byType(Dialog),
          matching: find.byType(ScaleTransition),
        );
        final fadeFinder = find.ancestor(
          of: find.byType(Dialog),
          matching: find.byType(FadeTransition),
        );
        expect(scaleFinder, findsOneWidget);
        expect(fadeFinder, findsOneWidget);
        expect(
          find.ancestor(
            of: find.byType(Dialog),
            matching: find.byType(SafeArea),
          ),
          findsWidgets,
        );

        // Verify closed-loop keyboard focus trap on the dialog route.
        final modalRoute =
            ModalRoute.of(tester.element(find.byType(Dialog)))!
                as RawDialogRoute<void>;
        expect(
          modalRoute.traversalEdgeBehavior,
          TraversalEdgeBehavior.closedLoop,
        );
        expect(modalRoute.transitionDuration, AppMotion.spatialFastDuration);
        expect(
          modalRoute.reverseTransitionDuration,
          AppMotion.effectsFastDuration,
        );

        final midScale = tester
            .widget<ScaleTransition>(scaleFinder)
            .scale
            .value;
        final midOpacity = tester
            .widget<FadeTransition>(fadeFinder)
            .opacity
            .value;
        expect(midScale, greaterThan(AppMotion.dialogScaleFrom));
        expect(midOpacity, greaterThan(0.0));
        expect(midOpacity, lessThan(1.0));

        // Mid-flight dismissal at ~150 ms must reverse smoothly without teleporting opacity.
        await tester.pump(const Duration(milliseconds: 90));
        final beforeDismissOpacity = tester
            .widget<FadeTransition>(fadeFinder)
            .opacity
            .value;
        Navigator.of(tester.element(find.byType(Dialog))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        final afterDismissOpacity = tester
            .widget<FadeTransition>(fadeFinder)
            .opacity
            .value;
        expect(
          beforeDismissOpacity - afterDismissOpacity,
          lessThan(0.35),
          reason: 'Mid-flight dismiss must not teleport dialog opacity',
        );

        // Exit completes cleanly within reverseTransitionDuration (150 ms).
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(find.text('Expressive Modal true'), findsNothing);

        // Re-open, settle to 1.0, and verify barrier dismissal.
        await tester.tap(find.text('Open Modal'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<ScaleTransition>(scaleFinder).scale.value,
          closeTo(1.0, 0.001),
        );
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Expressive Modal true'), findsNothing);

        // Reduced-motion path: zero ScaleTransition wrapper and immediate render.
        await ViewportMatrix.pumpPreset(
          tester,
          ViewportMatrix.mediumTablet,
          MediaQuery(
            data: MediaQueryData(
              size: ViewportMatrix.mediumTablet.size,
              disableAnimations: true,
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AppAdaptiveSheet.show<void>(
                    context,
                    role: AppSheetRole.modal,
                    builder: (_) => const SizedBox(
                      height: 160,
                      child: Center(child: Text('Instant Modal')),
                    ),
                  ),
                  child: const Text('Open Instant'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Instant'));
        await tester.pump();
        expect(find.text('Instant Modal'), findsOneWidget);
        expect(
          find.ancestor(
            of: find.byType(Dialog),
            matching: find.byType(ScaleTransition),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppPageContainer validates cleanly across full ViewportMatrix',
      (tester) async {
        for (final preset in ViewportMatrix.all) {
          WindowLayoutData? captured;
          await ViewportMatrix.pumpPreset(
            tester,
            preset,
            Scaffold(
              body: Builder(
                builder: (context) {
                  captured = WindowLayout.of(context);
                  return const AppPageContainer(
                    width: AppPageWidth.expanded,
                    applyHorizontalPadding: true,
                    child: SizedBox(height: 100, child: Text('Canvas')),
                  );
                },
              ),
            ),
          );
          expect(
            captured?.widthClass,
            preset.expectedWidthClass,
            reason: preset.name,
          );
          expect(
            captured?.heightClass,
            preset.expectedHeightClass,
            reason: preset.name,
          );
        }
      },
    );
  });
}

class _AspectCounter extends StatelessWidget {
  const _AspectCounter();

  static int widthBuilds = 0;
  static int heightBuilds = 0;

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [_WidthClassListener(), _HeightClassListener()],
    );
  }
}

class _WidthClassListener extends StatelessWidget {
  const _WidthClassListener();

  @override
  Widget build(BuildContext context) {
    _AspectCounter.widthBuilds++;
    WindowLayout.widthClassOf(context);
    return const SizedBox.shrink();
  }
}

class _HeightClassListener extends StatelessWidget {
  const _HeightClassListener();

  @override
  Widget build(BuildContext context) {
    _AspectCounter.heightBuilds++;
    WindowLayout.heightClassOf(context);
    return const SizedBox.shrink();
  }
}

class _MountCountingDetail extends StatefulWidget {
  const _MountCountingDetail({required this.id, required this.onMount});

  final String id;
  final VoidCallback onMount;

  @override
  State<_MountCountingDetail> createState() => _MountCountingDetailState();
}

class _MountCountingDetailState extends State<_MountCountingDetail> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => Text('Detail ${widget.id}');
}
