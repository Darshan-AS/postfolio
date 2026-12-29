import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/expressive/app_refresh_indicator.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_list.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_toolbar.dart';

/// Monthly Hub shell. Composition only — each zone is its own consumer so a search
/// keystroke rebuilds the toolbar + list and nothing else.
///
/// * Below [AppDimensions.minHubWorkbenchWidth] (`980 dp`):
///   - Zone 1 — [RDHubHeaderSliver]: morphs `In hand`, `Custody`, `🔍` Search toggle, and the
///     4 cluster KPIs into a pinned 2-Row Micro-Dock (1-Row on `840..979 dp`).
///   - Zone 1b — Pinned spring search drawer beneath the condensed dock.
///   - Zone 2 — [RDHubPaidToPoStrip], Zone 3 — [RDHubToolbar], Zone 4 — [RDHubList].
/// * At or above [AppDimensions.minHubWorkbenchWidth] (`980 dp`, when not unpinned):
///   - Renders a 2-Pane Operations Workbench with a sticky left KPI/Month sidebar beside
///     the pinned single-row toolbar and 1-column sequential horizontal ledger stream.
class RDMonthlyOperationsView extends HookConsumerWidget {
  const RDMonthlyOperationsView({super.key});

  static const double _scrollTolerance = 0.5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // First run after migration: build summaries for RDs that have none yet.
    useEffect(() {
      Future.microtask(
        () => ref
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries(),
      );
      return null;
    }, const []);

    Future<void> onRefresh() async {
      final result = await ref
          .read(rDMonthlyOperationsActionsProvider.notifier)
          .ensureSummaries(rebuildAll: true);
      if (result case Failure(:final error) when context.mounted) {
        AppFeedback.showError(context, error);
      }
      ref.invalidate(monthlyOperationItemsProvider);
    }

    final sessionKey = ref.watch(activeSessionKeyProvider);
    final scrollController = useTabScrollController(2);
    final headerKey = useMemoized(GlobalKey.new);
    final paidToPoSliverKey = useMemoized(GlobalKey.new);
    final inlineToolbarSliverKey = useMemoized(GlobalKey.new);
    final inlineSearchFocusNode = useFocusNode();
    final drawerSearchFocusNode = useFocusNode();
    final isSearchDrawerOpen = useState(false);
    final isSnapping = useRef(false);
    final viewportWidthRef = useRef(0.0);

    double sliverScrollExtent(GlobalKey key) {
      final sliver = key.currentContext?.findRenderObject() as RenderSliver?;
      return sliver?.geometry?.scrollExtent ?? 0.0;
    }

    double currentMorphRange() {
      final textScale = MediaQuery.textScalerOf(context)
          .scale(1.0)
          .clamp(1.0, AppDimensions.largeTextScale);
      final availableWidth = viewportWidthRef.value > 0
          ? viewportWidthRef.value
          : MediaQuery.sizeOf(context).width;
      final isExpandedWide = availableWidth >= AppDimensions.breakpointExpanded;
      final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
        textScale: textScale,
        isExpandedWide: isExpandedWide,
      );
      return maxExtent - minExtent;
    }

    bool isUnpinnedMode() =>
        RDHubLayout.isLargeText(context) ||
        WindowLayout.isShortHeightOf(context);

    double currentToolbarOffscreenOffset() {
      final paidToPoExtent = sliverScrollExtent(paidToPoSliverKey);
      final toolbarExtent = sliverScrollExtent(inlineToolbarSliverKey);
      if (isUnpinnedMode()) {
        final headerBox =
            headerKey.currentContext?.findRenderObject() as RenderBox?;
        final headerHeight = (headerBox != null && headerBox.hasSize)
            ? headerBox.size.height
            : 0.0;
        return headerHeight + paidToPoExtent + toolbarExtent;
      }
      return currentMorphRange() + paidToPoExtent + toolbarExtent;
    }

    void closeSearchDrawer() {
      drawerSearchFocusNode.unfocus();
      if (isSearchDrawerOpen.value) {
        isSearchDrawerOpen.value = false;
      }
    }

    // Auto-close the pinned search drawer the moment the real inline toolbar begins
    // scrolling back into view so two search bars are never visible simultaneously.
    useEffect(() {
      void onScroll() {
        if (!isSearchDrawerOpen.value || !scrollController.hasClients) return;
        final offscreen = currentToolbarOffscreenOffset();
        if (scrollController.offset < offscreen - _scrollTolerance) {
          closeSearchDrawer();
        }
      }

      scrollController.addListener(onScroll);
      return () => scrollController.removeListener(onScroll);
    }, [scrollController]);

    // Memoized callback so `_RDHubHeaderSliverDelegate.shouldRebuild` stays cached across
    // unrelated parent rebuilds.
    final onToggleSearch = useCallback(
      () {
        final offscreen = currentToolbarOffscreenOffset();
        final scrolledPastToolbar =
            scrollController.hasClients &&
            scrollController.offset >= offscreen - _scrollTolerance;
        if (scrolledPastToolbar) {
          final next = !isSearchDrawerOpen.value;
          if (!next) {
            drawerSearchFocusNode.unfocus();
          }
          isSearchDrawerOpen.value = next;
        } else {
          closeSearchDrawer();
          inlineSearchFocusNode.requestFocus();
        }
      },
      [
        scrollController,
        isSearchDrawerOpen,
        drawerSearchFocusNode,
        inlineSearchFocusNode,
      ],
    );

    // Keep the shell out of search/filter rebuilds (zone isolation), and when filters/sort/
    // search change while scrolled past the inline toolbar, jump to the top of the filtered
    // list directly below the condensed dock (or top of the workbench stream).
    ref.listen(rDHubFiltersProvider, (previous, next) {
      if (previous == null || previous == next) return;
      if (!scrollController.hasClients) return;
      final isWorkbench =
          !isUnpinnedMode() &&
          viewportWidthRef.value >= AppDimensions.minHubWorkbenchWidth;
      final pinnedOffset = isWorkbench ? 0.0 : currentToolbarOffscreenOffset();
      if (scrollController.offset > pinnedOffset) {
        scrollController.jumpTo(pinnedOffset);
      }
    });

    bool onScrollEnd(ScrollEndNotification notification) {
      if (notification.depth != 0 || isSnapping.value) return false;
      if (isUnpinnedMode()) return false;
      if (!scrollController.hasClients) return false;

      final morphRange = currentMorphRange();
      if (morphRange <= 0) return false;

      final position = scrollController.position;
      if (position.maxScrollExtent < morphRange) return false;

      final offset = position.pixels;
      if (offset <= _scrollTolerance ||
          offset >= morphRange - _scrollTolerance) {
        return false;
      }

      final disableAnimations = MediaQuery.disableAnimationsOf(context);

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!context.mounted || !scrollController.hasClients) return;
        if (isSnapping.value) return;
        if (scrollController.position.isScrollingNotifier.value) return;
        final liveOffset = scrollController.position.pixels;
        if (liveOffset <= _scrollTolerance ||
            liveOffset >= morphRange - _scrollTolerance) {
          return;
        }
        final target = liveOffset < morphRange * 0.5 ? 0.0 : morphRange;
        isSnapping.value = true;
        try {
          if (disableAnimations) {
            scrollController.jumpTo(target);
          } else {
            await scrollController.animateTo(
              target,
              duration: AppMotion.effectsSlowDuration,
              curve: AppMotion.effectsSlowCurve,
            );
          }
        } finally {
          isSnapping.value = false;
        }
      });
      return false;
    }

    final scheme = Theme.of(context).colorScheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isUnpinned = isUnpinnedMode();

    useEffect(() {
      if (isUnpinned && isSearchDrawerOpen.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) closeSearchDrawer();
        });
      }
      return null;
    }, [isUnpinned]);

    return LayoutBuilder(
      builder: (context, constraints) {
        viewportWidthRef.value = constraints.maxWidth;
        final isWorkbench =
            !isUnpinned &&
            constraints.maxWidth >= AppDimensions.minHubWorkbenchWidth;

        if (isWorkbench && isSearchDrawerOpen.value) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) closeSearchDrawer();
          });
        }

        final Widget body;
        if (isWorkbench) {
          final pageMargin = WindowLayout.pageMarginOf(context);
          final paneGap = WindowLayout.paneGapOf(context);
          const scrollbarGutter = AppDimensions.paddingMd;
          final innerGap = (paneGap - scrollbarGutter).clamp(0.0, paneGap);
          final outerHorizontal = (pageMargin - scrollbarGutter).clamp(
            0.0,
            pageMargin,
          );
          body = Padding(
            padding: EdgeInsets.symmetric(horizontal: outerHorizontal),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth:
                      AppDimensions.maxExpandedCanvasWidth +
                      (2 * scrollbarGutter),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: scrollbarGutter,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width:
                            AppDimensions.supportingPaneWidthLarge +
                            scrollbarGutter,
                        child: AppRefreshIndicator(
                          onRefresh: onRefresh,
                          child: SingleChildScrollView(
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsetsDirectional.only(
                              end: scrollbarGutter,
                              bottom:
                                  AppDimensions.paddingXl +
                                  MediaQuery.viewPaddingOf(context).bottom,
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                RDHubPaidToPoStrip(horizontalPadding: 0),
                                RDHubHeader(
                                  progress: null,
                                  horizontalPadding: 0,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: innerGap),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: scrollbarGutter,
                              ),
                              child: RDHubToolbar(
                                searchFocusNode: inlineSearchFocusNode,
                                horizontalPadding: 0,
                                inlineRowOnWide: true,
                              ),
                            ),
                            Expanded(
                              child: PrimaryScrollController(
                                controller: scrollController,
                                child: AppRefreshIndicator(
                                  onRefresh: onRefresh,
                                  child: CustomScrollView(
                                    key: PageStorageKey<String>(
                                      'rd_monthly_hub_scroll_$sessionKey',
                                    ),
                                    controller: scrollController,
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    slivers: const [
                                      SliverPadding(
                                        padding: EdgeInsetsDirectional.only(
                                          end: scrollbarGutter,
                                        ),
                                        sliver: RDHubList(horizontalPadding: 0),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        } else {
          final morphRange = isUnpinned ? 0.0 : currentMorphRange();
          final stabilizerRange = (!isUnpinned && isSearchDrawerOpen.value)
              ? currentToolbarOffscreenOffset()
              : morphRange;
          final pageMargin = WindowLayout.pageMarginOf(context);
          body = Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    AppDimensions.maxExpandedCanvasWidth + (2 * pageMargin),
              ),
              child: PrimaryScrollController(
                controller: scrollController,
                child: AppRefreshIndicator(
                  onRefresh: onRefresh,
                  child: NotificationListener<ScrollEndNotification>(
                    onNotification: onScrollEnd,
                    child: CustomScrollView(
                      key: PageStorageKey<String>(
                        'rd_monthly_hub_scroll_$sessionKey',
                      ),
                      controller: scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        RDHubHeaderSliver(
                          fallbackHeaderKey: headerKey,
                          isSearchDrawerOpen:
                              !isUnpinned && isSearchDrawerOpen.value,
                          onToggleSearch: onToggleSearch,
                        ),
                        if (!isUnpinned)
                          PinnedHeaderSliver(
                            child: ColoredBox(
                              color: scheme.page,
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  end: isSearchDrawerOpen.value ? 1.0 : 0.0,
                                ),
                                duration: disableAnimations
                                    ? Duration.zero
                                    : AppMotion.effectsSlowDuration,
                                curve: AppMotion.effectsSlowCurve,
                                builder: (context, factor, child) {
                                  if (factor <= 0.0) {
                                    return const SizedBox.shrink();
                                  }
                                  final clamped = factor.clamp(0.0, 1.0);
                                  return ClipRect(
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      heightFactor: clamped,
                                      child: Opacity(
                                        opacity: clamped,
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                                child: RDHubToolbar(
                                  key: const ValueKey('rd_hub_drawer_toolbar'),
                                  searchFocusNode: drawerSearchFocusNode,
                                ),
                              ),
                            ),
                          ),
                        SliverToBoxAdapter(
                          key: paidToPoSliverKey,
                          child: const RDHubPaidToPoStrip(),
                        ),
                        SliverToBoxAdapter(
                          key: inlineToolbarSliverKey,
                          child: RDHubToolbar(
                            searchFocusNode: inlineSearchFocusNode,
                          ),
                        ),
                        const RDHubList(),
                        // Keep at least `stabilizerRange` of scrollable extent so filtering to
                        // 0–2 rows while condensed (or searching inside the drawer) never
                        // collapses maxScrollExtent and yanks the expanded header back open.
                        if (stabilizerRange > 0)
                          SliverLayoutBuilder(
                            builder: (context, sliverConstraints) {
                              final needed =
                                  sliverConstraints.viewportMainAxisExtent +
                                  stabilizerRange;
                              final deficit =
                                  (needed -
                                          sliverConstraints
                                              .precedingScrollExtent)
                                      .clamp(0.0, double.infinity);
                              return SliverToBoxAdapter(
                                child: SizedBox(height: deficit),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return PopScope(
          canPop: isUnpinned || isWorkbench || !isSearchDrawerOpen.value,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop &&
                !isUnpinned &&
                !isWorkbench &&
                isSearchDrawerOpen.value) {
              closeSearchDrawer();
            }
          },
          child: body,
        );
      },
    );
  }
}
