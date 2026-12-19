import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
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
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(1.0, AppDimensions.largeTextScale);
        final viewportWidth = scrollController.position.viewportDimension > 0
            ? MediaQuery.sizeOf(context).width
            : 0.0;
        final isExpandedWide =
            viewportWidth >= AppDimensions.breakpointExpanded;
        final (:maxExtent, :minExtent) = RDHubDockGeometry.extents(
          textScale: textScale,
          isExpandedWide: isExpandedWide,
        );
        pinnedOffset = (maxExtent - minExtent) + paidToPoHeight;
      }

      if (scrollController.offset > pinnedOffset) {
        scrollController.jumpTo(pinnedOffset);
      }
    });

    return PrimaryScrollController(
      controller: scrollController,
      child: AppRefreshIndicator(
        onRefresh: onRefresh,
        child: CustomScrollView(
          key: PageStorageKey<String>('rd_monthly_hub_scroll_$sessionKey'),
          controller: scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            RDHubHeaderSliver(fallbackHeaderKey: headerKey),
            SliverToBoxAdapter(child: RDHubPaidToPoStrip(key: paidToPoKey)),
            const PinnedHeaderSliver(child: RDHubToolbar()),
            const RDHubList(),
          ],
        ),
      ),
    );
  }
}
