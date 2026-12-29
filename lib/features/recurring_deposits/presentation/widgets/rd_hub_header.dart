import 'dart:ui' show lerpDouble;

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/widgets/common/animated_figure.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_custody_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_cash_transfer_sheet.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart';

part 'hub_header/rd_hero_in_hand_card.dart';
part 'hub_header/rd_live_cluster_tiles.dart';
part 'hub_header/rd_paid_to_po_strip.dart';

/// Sliver host for the Monthly Hub's live KPIs (`In hand`, `Custody`, `Due`, `Overdue`,
/// `Receivable`, `Settled`) plus the condensed `🔍` Search & filters toggle.
///
/// * At normal/medium text scales (`<= AppDimensions.largeTextScale`), pins a
///   [SliverPersistentHeader] that continuously morphs the tiles into a **2-Row Micro-Dock**
///   on mobile/tablet (Row 1: `In hand | Cash bag & In bank › | 🔍`, Row 2: 1×4 cluster) or
///   a **1-Row 7-Tile Dock** on wide desktop (`>= AppDimensions.breakpointExpanded`).
/// * Above `AppDimensions.largeTextScale` (`2.0x` accessibility text), gracefully falls back
///   to a non-pinned vertical [SliverToBoxAdapter] so large text never clips or crowds the list.
class RDHubHeaderSliver extends StatelessWidget {
  final Key? fallbackHeaderKey;
  final bool isSearchDrawerOpen;
  final VoidCallback? onToggleSearch;

  const RDHubHeaderSliver({
    super.key,
    this.fallbackHeaderKey,
    this.isSearchDrawerOpen = false,
    this.onToggleSearch,
  });

  @override
  Widget build(BuildContext context) {
    if (RDHubLayout.isLargeText(context) ||
        WindowLayout.isShortHeightOf(context)) {
      return SliverToBoxAdapter(child: RDHubHeader(key: fallbackHeaderKey));
    }
    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, AppDimensions.largeTextScale);

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final isExpandedWide =
            constraints.crossAxisExtent >= AppDimensions.breakpointExpanded;
        return SliverPersistentHeader(
          pinned: true,
          delegate: _RDHubHeaderSliverDelegate(
            textScale: textScale,
            isExpandedWide: isExpandedWide,
            isSearchDrawerOpen: isSearchDrawerOpen,
            onToggleSearch: onToggleSearch,
          ),
        );
      },
    );
  }
}

class _RDHubHeaderSliverDelegate extends SliverPersistentHeaderDelegate {
  final double textScale;
  final bool isExpandedWide;
  final bool isSearchDrawerOpen;
  final VoidCallback? onToggleSearch;
  final double _maxExtent;
  final double _minExtent;

  _RDHubHeaderSliverDelegate({
    required this.textScale,
    required this.isExpandedWide,
    required this.isSearchDrawerOpen,
    required this.onToggleSearch,
  }) : _maxExtent = RDHubDockGeometry.extents(
         textScale: textScale,
         isExpandedWide: isExpandedWide,
       ).maxExtent,
       _minExtent = RDHubDockGeometry.extents(
         textScale: textScale,
         isExpandedWide: isExpandedWide,
       ).minExtent;

  @override
  double get maxExtent => _maxExtent;

  @override
  double get minExtent => _minExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final range = _maxExtent - _minExtent;
    final progress = range > 0 ? (shrinkOffset / range).clamp(0.0, 1.0) : 0.0;
    return RDHubHeader(
      progress: progress,
      textScale: textScale,
      isExpandedWide: isExpandedWide,
      isSearchDrawerOpen: isSearchDrawerOpen,
      onToggleSearch: onToggleSearch,
    );
  }

  @override
  bool shouldRebuild(covariant _RDHubHeaderSliverDelegate oldDelegate) =>
      oldDelegate.textScale != textScale ||
      oldDelegate.isExpandedWide != isExpandedWide ||
      oldDelegate.isSearchDrawerOpen != isSearchDrawerOpen ||
      oldDelegate.onToggleSearch != onToggleSearch;
}

/// Live operational KPI header of the Monthly Hub:
/// 1. Hero `In hand` (`✓ | ○`) account filter tile connected to the physical `Custody`
///    (`Cash bag` / `In bank` / `Move ›`) strip.
/// 2. 2×2 M3E grouped live cluster (`Due`, `Overdue`, `Receivable`, `Settled`).
///
/// When [progress] is provided (by [RDHubHeaderSliver]), continuously hero-morphs all live
/// tiles from expanded (`0.0`) to condensed (`1.0`) and reveals the trailing `🔍` Search &
/// filters toggle tile during Phase 2. When [progress] is `null` (large-text fallback or
/// direct standalone render), renders the static vertical layout.
///
/// Rebuilds only on KPI or status-filter changes — never on a search keystroke or
/// `Paid to PO` month step.
class RDHubHeader extends ConsumerWidget {
  final double? progress;
  final double textScale;
  final bool? isExpandedWide;
  final bool isSearchDrawerOpen;
  final VoidCallback? onToggleSearch;
  final double? horizontalPadding;

  const RDHubHeader({
    super.key,
    this.progress,
    this.textScale = 1.0,
    this.isExpandedWide,
    this.isSearchDrawerOpen = false,
    this.onToggleSearch,
    this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isLoading = ref.watch(
      monthlyOperationItemsProvider.select((a) => a.isLoading && !a.hasValue),
    );
    final largeText = RDHubLayout.isLargeText(context);
    final pageMargin = horizontalPadding ?? WindowLayout.pageMarginOf(context);

    if (progress == null || largeText) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: pageMargin),
        child: Skeletonizer(
          enabled: isLoading,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSpacings.gapSm,
              _HeroInHandTile(),
              SizedBox(height: AppShapes.groupGap),
              _CustodyStripTile(),
              AppSpacings.gapSm,
              _LiveCluster(),
              AppSpacings.gapXs,
            ],
          ),
        ),
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return ColoredBox(
      color: scheme.page,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              isExpandedWide ??
              constraints.maxWidth >= AppDimensions.breakpointExpanded;
          final geometry = RDHubDockGeometry.compute(
            width: constraints.maxWidth,
            textScale: textScale,
            progress: progress!,
            isRtl: isRtl,
            isExpandedWide: wide,
            margin: pageMargin,
          );
          final boxHeight = constraints.hasBoundedHeight
              ? constraints.maxHeight
              : geometry.currentHeight;
          return Skeletonizer(
            enabled: isLoading,
            child: SizedBox(
              width: constraints.maxWidth,
              height: boxHeight,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fromRect(
                    rect: geometry.inHand.rect,
                    child: _HeroInHandTile(
                      geometry: geometry,
                      slot: geometry.inHand,
                    ),
                  ),
                  Positioned.fromRect(
                    rect: geometry.custody.rect,
                    child: _CustodyStripTile(
                      geometry: geometry,
                      slot: geometry.custody,
                    ),
                  ),
                  if (geometry.searchActionReveal > 0)
                    Positioned.fromRect(
                      rect: geometry.searchAction.rect,
                      child: _DockSearchToggleTile(
                        slot: geometry.searchAction,
                        reveal: geometry.searchActionReveal,
                        isOpen: isSearchDrawerOpen,
                        onTap: onToggleSearch,
                      ),
                    ),
                  Positioned.fromRect(
                    rect: geometry.due.rect,
                    child: _LiveClusterTileHost(
                      filter: RDMonthlyFilter.due,
                      geometry: geometry,
                      slot: geometry.due,
                    ),
                  ),
                  Positioned.fromRect(
                    rect: geometry.overdue.rect,
                    child: _LiveClusterTileHost(
                      filter: RDMonthlyFilter.overdue,
                      geometry: geometry,
                      slot: geometry.overdue,
                    ),
                  ),
                  Positioned.fromRect(
                    rect: geometry.receivable.rect,
                    child: _LiveClusterTileHost(
                      filter: RDMonthlyFilter.receivable,
                      geometry: geometry,
                      slot: geometry.receivable,
                    ),
                  ),
                  Positioned.fromRect(
                    rect: geometry.settled.rect,
                    child: _LiveClusterTileHost(
                      filter: RDMonthlyFilter.settled,
                      geometry: geometry,
                      slot: geometry.settled,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Scroll-away historical `‹ MMM yyyy › | Paid to PO` monthly counter strip rendered directly
/// below [RDHubHeaderSliver]. Stepping months only rebuilds this strip, never the 5 Live KPIs.
class RDHubPaidToPoStrip extends ConsumerWidget {
  const RDHubPaidToPoStrip({super.key, this.horizontalPadding});

  final double? horizontalPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(
      monthlyOperationItemsProvider.select((a) => a.isLoading && !a.hasValue),
    );
    final pageMargin = horizontalPadding ?? WindowLayout.pageMarginOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        pageMargin,
        AppDimensions.paddingXs,
        pageMargin,
        AppDimensions.paddingSm,
      ),
      child: Skeletonizer(enabled: isLoading, child: const _PaidToPoStrip()),
    );
  }
}
