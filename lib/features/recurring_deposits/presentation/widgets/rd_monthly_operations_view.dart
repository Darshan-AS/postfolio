import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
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
/// * Zone 1 — [RDHubHeaderSliver]: morphs the 5 live KPIs into a pinned micro-dock.
/// * Zone 2 — [RDHubPaidToPoStrip]: scrolls away (`‹ MMM yyyy › | Paid to PO`).
/// * Zone 3 — [RDHubToolbar]: pinned (search, sort toggle, due window or holding bucket).
/// * Zone 4 — [RDHubList]: the rows.
class RDMonthlyOperationsView extends HookConsumerWidget {
  const RDMonthlyOperationsView({super.key});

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
    final paidToPoKey = useMemoized(GlobalKey.new);
    final isSnapping = useRef(false);
    final viewportWidthRef = useRef(0.0);

    double currentMorphRange() {
      final textScale = MediaQuery.textScalerOf(
        context,
      ).scale(1.0).clamp(1.0, AppDimensions.largeTextScale);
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

    // Keep the shell out of search/filter rebuilds (zone isolation), and when filters/sort/
    // search change while scrolled past the header, jump to the pinned micro-dock + toolbar
    // offset rather than 0 so expanded KPIs never slam back on-screen over the soft keyboard.
    ref.listen(rDHubFiltersProvider, (previous, next) {
      if (previous == null || previous == next) return;
      if (!scrollController.hasClients) return;
      final paidToPoBox =
          paidToPoKey.currentContext?.findRenderObject() as RenderBox?;
      final paidToPoHeight = (paidToPoBox != null && paidToPoBox.hasSize)
          ? paidToPoBox.size.height
          : 0.0;

      final double pinnedOffset;
      if (RDHubLayout.isLargeText(context)) {
        final headerBox =
            headerKey.currentContext?.findRenderObject() as RenderBox?;
        final headerHeight = (headerBox != null && headerBox.hasSize)
            ? headerBox.size.height
            : 0.0;
        pinnedOffset = headerHeight + paidToPoHeight;
      } else {
        pinnedOffset = currentMorphRange() + paidToPoHeight;
      }

      if (scrollController.offset > pinnedOffset) {
        scrollController.jumpTo(pinnedOffset);
      }
    });

    bool onScrollEnd(ScrollEndNotification notification) {
      if (notification.depth != 0 || isSnapping.value) return false;
      if (RDHubLayout.isLargeText(context)) return false;
      if (!scrollController.hasClients) return false;

      final morphRange = currentMorphRange();
      if (morphRange <= 0) return false;

      final position = scrollController.position;
      if (position.maxScrollExtent < morphRange) return false;

      final offset = position.pixels;
      if (offset <= 0.5 || offset >= morphRange - 0.5) return false;

      final disableAnimations = MediaQuery.disableAnimationsOf(context);

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!context.mounted || !scrollController.hasClients) return;
        if (isSnapping.value) return;
        if (scrollController.position.isScrollingNotifier.value) return;
        final liveOffset = scrollController.position.pixels;
        if (liveOffset <= 0.5 || liveOffset >= morphRange - 0.5) return;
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

    return LayoutBuilder(
      builder: (context, constraints) {
        viewportWidthRef.value = constraints.maxWidth;
        final largeText = RDHubLayout.isLargeText(context);
        final morphRange = largeText ? 0.0 : currentMorphRange();
        return PrimaryScrollController(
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
                  RDHubHeaderSliver(fallbackHeaderKey: headerKey),
                  SliverToBoxAdapter(
                    child: RDHubPaidToPoStrip(key: paidToPoKey),
                  ),
                  const PinnedHeaderSliver(child: RDHubToolbar()),
                  const RDHubList(),
                  // Keep at least `morphRange` of scrollable extent so selecting a
                  // condensed KPI filter with 1–2 rows never collapses maxScrollExtent
                  // and yanks the expanded header back open.
                  if (morphRange > 0)
                    SliverLayoutBuilder(
                      builder: (context, sliverConstraints) {
                        final needed =
                            sliverConstraints.viewportMainAxisExtent +
                            morphRange;
                        final deficit =
                            (needed - sliverConstraints.precedingScrollExtent)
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
        );
      },
    );
  }
}
