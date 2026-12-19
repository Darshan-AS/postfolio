import 'dart:ui' show lerpDouble;

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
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
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_enums.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Sliver host for the Monthly Hub's 5 live KPIs (`In hand`, `Due`, `Overdue`, `Receivable`,
/// `Settled`).
///
/// * At normal/medium text scales (`<= AppDimensions.largeTextScale`), pins a
///   [SliverPersistentHeader] that continuously morphs the exact 5 live KPI tiles into a
///   **2-Row Micro-Dock** on mobile/tablet (slim full-width `In hand` over 1×4 cluster) or
///   a **1-Row 5-Tile Dock** on wide desktop (`>= AppDimensions.breakpointExpanded`).
/// * Above `AppDimensions.largeTextScale` (`2.0x` accessibility text), gracefully falls back
///   to a non-pinned vertical [SliverToBoxAdapter] so large text never clips or crowds the list.
class RDHubHeaderSliver extends StatelessWidget {
  final Key? fallbackHeaderKey;

  const RDHubHeaderSliver({super.key, this.fallbackHeaderKey});

  @override
  Widget build(BuildContext context) {
    if (RDHubLayout.isLargeText(context)) {
      return SliverToBoxAdapter(child: RDHubHeader(key: fallbackHeaderKey));
    }
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, AppDimensions.largeTextScale);

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final isExpandedWide =
            constraints.crossAxisExtent >= AppDimensions.breakpointExpanded;
        return SliverPersistentHeader(
          pinned: true,
          delegate: _RDHubHeaderSliverDelegate(
            textScale: textScale,
            isExpandedWide: isExpandedWide,
          ),
        );
      },
    );
  }
}

class _RDHubHeaderSliverDelegate extends SliverPersistentHeaderDelegate {
  final double textScale;
  final bool isExpandedWide;
  final double _maxExtent;
  final double _minExtent;

  _RDHubHeaderSliverDelegate({
    required this.textScale,
    required this.isExpandedWide,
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
    );
  }

  @override
  bool shouldRebuild(covariant _RDHubHeaderSliverDelegate oldDelegate) =>
      oldDelegate.textScale != textScale ||
      oldDelegate.isExpandedWide != isExpandedWide;
}

/// Live operational KPI header of the Monthly Hub:
/// 1. Hero `In hand` (`✓ | ○`) live float card with proportional Cash / UPI / Bank / Cheque bar.
/// 2. 2×2 M3E grouped live cluster (`Due`, `Overdue`, `Receivable`, `Settled`).
///
/// When [progress] is provided (by [RDHubHeaderSliver]), interpolates all 5 live tiles
/// continuously from expanded (`0.0`) to condensed (`1.0`). When [progress] is `null`
/// (large-text fallback or direct standalone render), renders the static vertical layout.
///
/// Rebuilds only on KPI or status-filter changes — never on a search keystroke or
/// `Paid to PO` month step.
class RDHubHeader extends ConsumerWidget {
  final double? progress;
  final double textScale;
  final bool? isExpandedWide;

  const RDHubHeader({
    super.key,
    this.progress,
    this.textScale = 1.0,
    this.isExpandedWide,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isLoading = ref.watch(
      monthlyOperationItemsProvider.select((a) => a.isLoading && !a.hasValue),
    );
    final largeText = RDHubLayout.isLargeText(context);

    if (progress == null || largeText) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.pageMargin,
        ),
        child: Skeletonizer(
          enabled: isLoading,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSpacings.gapSm,
              _HeroInHandCard(),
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
                    child: _HeroInHandCard(
                      geometry: geometry,
                      slot: geometry.inHand,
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
  const RDHubPaidToPoStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(
      monthlyOperationItemsProvider.select((a) => a.isLoading && !a.hasValue),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.pageMargin,
        AppDimensions.paddingXs,
        AppDimensions.pageMargin,
        AppDimensions.paddingSm,
      ),
      child: Skeletonizer(enabled: isLoading, child: const _PaidToPoStrip()),
    );
  }
}

/// Live global Hero `In hand` card (`✓ | ○`): single tap target with a 4-color proportional
/// bar and display-only Cash / UPI / Bank / Cheque legend.
class _HeroInHandCard extends ConsumerWidget {
  final RDHubDockGeometry? geometry;
  final RDHubDockTileSlot? slot;

  const _HeroInHandCard({this.geometry, this.slot});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;

    final kpis = ref.watch(monthlyOperationsKpiProvider);
    final statusFilter = ref.watch(
      rDHubFiltersProvider.select((s) => s.status),
    );
    final isSelected = statusFilter == RDMonthlyFilter.inHand;
    final hasInHand = kpis.inHandCount > 0;

    final baseBg = hasInHand ? financial.inHand.container : scheme.raised;
    final baseFg = hasInHand
        ? financial.inHand.onContainer
        : scheme.onSurfaceVariant;
    final fg = isSelected ? baseBg : baseFg;

    final caption = hasInHand
        ? strings.accountsCount(n: kpis.inHandCount)
        : strings.nothingToDeposit;
    final amountText = kpis.inHandAmount.toRupeeFormat();

    Color colorFor(RDPaymentMode mode) => switch (mode) {
      RDPaymentMode.cash =>
        isSelected ? financial.inHand.container : financial.inHand.accent,
      RDPaymentMode.upi =>
        isSelected ? scheme.primaryContainer : scheme.primary,
      RDPaymentMode.bankTransfer =>
        isSelected ? financial.partial.container : financial.partial.accent,
      RDPaymentMode.cheque =>
        isSelected ? scheme.tertiaryContainer : scheme.tertiary,
    };

    String labelFor(RDPaymentMode mode, double amount) {
      final formatted = amount.toRupeeFormat();
      return switch (mode) {
        RDPaymentMode.cash => strings.cashLabel(amount: formatted),
        RDPaymentMode.upi => strings.upiLabel(amount: formatted),
        RDPaymentMode.bankTransfer => strings.bankLabel(amount: formatted),
        RDPaymentMode.cheque => strings.chequeLabel(amount: formatted),
      };
    }

    final buckets = <({String label, double amount, Color color})>[
      for (final mode in RDPaymentMode.values)
        if (Money.toPaise(kpis.inHandAmountFor(mode)) > 0)
          (
            label: labelFor(mode, kpis.inHandAmountFor(mode)),
            amount: kpis.inHandAmountFor(mode),
            color: colorFor(mode),
          ),
    ];

    final breakdownDetail = buckets.isEmpty
        ? null
        : buckets.map((b) => b.label).join(t.format.bulletSeparator);

    void onTap() {
      AppHaptics.selection(context);
      ref
          .read(rDHubFiltersProvider.notifier)
          .setStatus(isSelected ? RDMonthlyFilter.all : RDMonthlyFilter.inHand);
    }

    final tMorph = geometry?.tileMorph ?? 0.0;
    final isExpandedWide = geometry?.isExpandedWide ?? false;
    final detailsFactor = geometry?.detailsFactor ?? 1.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final Widget proportionalBar = ClipRRect(
      borderRadius: BorderRadius.circular(AppShapes.extraSmall),
      child: SizedBox(
        height: AppDimensions.progressBarThin,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Hide the bar cleanly if an ultra-narrow viewport leaves less than 12dp
            // so inter-segment groupGap spacers never overflow a tight RenderFlex.
            if (constraints.maxWidth < AppDimensions.paddingMd) {
              return const SizedBox.shrink();
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < buckets.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppShapes.groupGap),
                  Expanded(
                    flex: Money.toPaise(buckets[i].amount),
                    child: ColoredBox(color: buckets[i].color),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );

    final Widget legendStrip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < buckets.length; i++) ...[
            if (i > 0) AppSpacings.gapMd,
            SizedBox(
              width: AppDimensions.badgeSizeSm,
              height: AppDimensions.badgeSizeSm,
              child: Material(color: buckets[i].color, shape: AppShapes.pill),
            ),
            AppSpacings.gapXs,
            Text(
              buckets[i].label,
              style: theme.textTheme.labelMedium?.copyWith(color: fg),
              maxLines: 1,
            ),
          ],
        ],
      ),
    );

    final Widget body;
    if (geometry == null || isExpandedWide) {
      // Static large-text fallback (t=0) and Desktop wide Bento → Slot 1 of 5 morph.
      final padH = lerpDouble(
        AppDimensions.paddingLg,
        AppDimensions.paddingMd,
        tMorph,
      )!;
      final padV = lerpDouble(
        geometry == null ? AppDimensions.paddingLg : AppDimensions.paddingMd,
        AppDimensions.paddingXs,
        tMorph,
      )!;
      final labelStyle = TextStyle.lerp(
        isSelected ? emphasized.labelLarge : theme.textTheme.labelLarge,
        isSelected ? emphasized.labelSmall : theme.textTheme.labelSmall,
        tMorph,
      )?.copyWith(color: fg);
      final figureStyle = TextStyle.lerp(
        emphasized.headlineSmall,
        emphasized.titleSmall,
        tMorph,
      )?.copyWith(color: fg);

      body = Padding(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: geometry == null ? MainAxisSize.min : MainAxisSize.max,
          children: [
            _MorphingHeaderRow(
              label: strings.inHand,
              labelStyle: labelStyle,
              count: kpis.inHandCount,
              countStyle: theme.textTheme.labelLarge?.copyWith(color: fg),
              detailsFactor: detailsFactor,
              detailsOpacity: detailsOpacity,
              foreground: fg,
              isSelected: isSelected,
              tickSize: lerpDouble(
                AppDimensions.iconSm,
                AppDimensions.iconXs,
                tMorph,
              )!,
            ),
            SizedBox(height: lerpDouble(AppDimensions.paddingXs, 0.0, tMorph)!),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedFigure(
                value: kpis.inHandAmount,
                format: _formatRupees,
                style: figureStyle,
              ),
            ),
            if (detailsFactor > 0)
              _CollapsingDetail(
                factor: detailsFactor,
                opacity: detailsOpacity,
                topPadding: AppDimensions.paddingSm,
                child: buckets.isEmpty
                    ? Text(
                        strings.nothingToDeposit,
                        style: theme.textTheme.labelMedium?.copyWith(color: fg),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          proportionalBar,
                          AppSpacings.gapSm,
                          if (geometry == null)
                            Wrap(
                              spacing: AppDimensions.paddingMd,
                              runSpacing: AppDimensions.paddingXs,
                              children: [
                                for (final bucket in buckets)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: AppDimensions.badgeSizeSm,
                                        height: AppDimensions.badgeSizeSm,
                                        child: Material(
                                          color: bucket.color,
                                          shape: AppShapes.pill,
                                        ),
                                      ),
                                      AppSpacings.gapXs,
                                      Flexible(
                                        child: Text(
                                          bucket.label,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(color: fg),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            )
                          else
                            legendStrip,
                        ],
                      ),
              ),
          ],
        ),
      );
    } else {
      // Mobile / tablet: continuous single-tree morph from Hero card to slim full-width bar.
      // Label glides topStart → centerStart; amount glides tightly from directly below label
      // to right-aligned centerEnd with bounded width so long figures scale instead of colliding.
      final padH = lerpDouble(
        AppDimensions.paddingLg,
        AppDimensions.paddingMd,
        tMorph,
      )!;
      final padV = lerpDouble(
        AppDimensions.paddingMd,
        AppDimensions.paddingXs,
        tMorph,
      )!;
      final labelStyle = TextStyle.lerp(
        isSelected ? emphasized.labelLarge : theme.textTheme.labelLarge,
        isSelected ? emphasized.labelMedium : theme.textTheme.labelMedium,
        tMorph,
      )?.copyWith(color: fg);
      final countStyle = TextStyle.lerp(
        theme.textTheme.labelLarge,
        theme.textTheme.labelSmall,
        tMorph,
      )?.copyWith(color: fg);
      final figureStyle = TextStyle.lerp(
        emphasized.headlineSmall,
        emphasized.titleSmall,
        tMorph,
      )?.copyWith(color: fg);
      final tickSize = lerpDouble(
        AppDimensions.iconSm,
        AppDimensions.iconXs,
        tMorph,
      )!;
      final isRtl = Directionality.of(context) == TextDirection.rtl;

      body = Padding(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CustomMultiChildLayout(
                delegate: _HeroInHandMorphDelegate(
                  tMorph: tMorph,
                  isRtl: isRtl,
                  hasBar: buckets.isNotEmpty,
                ),
                children: [
                  LayoutId(
                    id: _HeroSlot.label,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            strings.inHand,
                            style: labelStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        AppSpacings.gapXs,
                        AppIcon(
                          HugeIcons.strokeRoundedUser,
                          size: AppDimensions.iconXs,
                          color: fg,
                        ),
                        AppSpacings.gapXxs,
                        Text(
                          '${kpis.inHandCount}',
                          style: countStyle,
                          maxLines: 1,
                        ),
                        if (isSelected) ...[
                          AppSpacings.gapXs,
                          AppIcon(
                            HugeIcons.strokeRoundedTick02,
                            size: tickSize,
                            color: fg,
                            emphasized: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (buckets.isNotEmpty)
                    LayoutId(id: _HeroSlot.bar, child: proportionalBar),
                  LayoutId(
                    id: _HeroSlot.figure,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: AnimatedFigure(
                        value: kpis.inHandAmount,
                        format: _formatRupees,
                        style: figureStyle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (detailsFactor > 0)
              _CollapsingDetail(
                factor: detailsFactor,
                opacity: detailsOpacity,
                topPadding: AppDimensions.paddingSm,
                child: buckets.isEmpty
                    ? Text(
                        strings.nothingToDeposit,
                        style: theme.textTheme.labelMedium?.copyWith(color: fg),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    : legendStrip,
              ),
          ],
        ),
      );
    }

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: breakdownDetail == null
          ? strings.tileSemantics(
              label: strings.inHand,
              amount: amountText,
              caption: caption,
            )
          : strings.tileSemanticsDetail(
              label: strings.inHand,
              amount: amountText,
              detail: breakdownDetail,
              caption: caption,
            ),
      hint: strings.filterHint(label: strings.inHand),
      child: ExcludeSemantics(
        child: AppGroupTile(
          borderRadius:
              slot?.borderRadius ?? BorderRadius.circular(AppShapes.extraLarge),
          selectedBorderRadius: geometry == null
              ? null
              : BorderRadius.circular(
                  lerpDouble(AppShapes.large, AppShapes.medium, tMorph)!,
                ),
          selected: isSelected,
          color: baseBg,
          selectedColor: baseFg,
          onTap: onTap,
          child: body,
        ),
      ),
    );
  }
}

/// Hosts one of the 4 live cluster tiles (`Due`, `Overdue`, `Receivable`, `Settled`) with
/// isolated Riverpod subscriptions. Used both inside the morphing [Stack] and the large-text
/// vertical fallback so colors, captions, and semantics live in one place.
class _LiveClusterTileHost extends ConsumerWidget {
  final RDMonthlyFilter filter;
  final RDHubDockGeometry? geometry;
  final RDHubDockTileSlot? slot;
  final BorderRadiusGeometry? fallbackBorderRadius;

  const _LiveClusterTileHost({
    required this.filter,
    this.geometry,
    this.slot,
    this.fallbackBorderRadius,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;

    final kpis = ref.watch(monthlyOperationsKpiProvider);
    final statusFilter = ref.watch(
      rDHubFiltersProvider.select((s) => s.status),
    );
    final filters = ref.read(rDHubFiltersProvider.notifier);

    void onTap() {
      AppHaptics.selection(context);
      filters.setStatus(statusFilter == filter ? RDMonthlyFilter.all : filter);
    }

    ({Color background, Color foreground}) activeOrMuted(
      bool active, {
      required Color background,
      required Color foreground,
    }) => active
        ? (background: background, foreground: foreground)
        : (background: scheme.raised, foreground: scheme.onSurfaceVariant);

    final isSelected = statusFilter == filter;
    final borderRadius =
        slot?.borderRadius ??
        fallbackBorderRadius ??
        AppShapes.groupRadius(AppGroupPosition.single);

    return switch (filter) {
      RDMonthlyFilter.due => _ClusterMetricTile(
        label: strings.due,
        amount: kpis.dueAmount.toRupeeFormat(),
        figureValue: kpis.dueAmount,
        count: kpis.dueCount,
        caption: kpis.dueCount > 0 ? strings.thisMonth : strings.allCaughtUp,
        colors: activeOrMuted(
          kpis.dueCount > 0,
          background: scheme.primaryContainer,
          foreground: scheme.onPrimaryContainer,
        ),
        borderRadius: borderRadius,
        isSelected: isSelected,
        onTap: onTap,
        hint: strings.filterHint(label: strings.due),
        geometry: geometry,
      ),
      RDMonthlyFilter.overdue => _ClusterMetricTile(
        label: strings.overdue,
        amount: kpis.overdueAmount.toRupeeFormat(),
        figureValue: kpis.overdueAmount,
        count: kpis.overdueCount,
        caption: kpis.overdueCount > 0
            ? strings.pastDueMonths(n: kpis.overdueMonths)
            : strings.allCaughtUp,
        colors: activeOrMuted(
          kpis.overdueCount > 0,
          background: financial.overdue.container,
          foreground: financial.overdue.onContainer,
        ),
        borderRadius: borderRadius,
        isSelected: isSelected,
        onTap: onTap,
        hint: strings.filterHint(label: strings.overdue),
        geometry: geometry,
      ),
      RDMonthlyFilter.receivable => _ClusterMetricTile(
        label: strings.receivable,
        amount: kpis.receivableAmount.toRupeeFormat(),
        figureValue: kpis.receivableAmount,
        count: kpis.receivableCount,
        caption: kpis.receivableCount > 0
            ? strings.fromPocket
            : strings.allCaughtUp,
        colors: activeOrMuted(
          kpis.receivableCount > 0,
          background: financial.receivable.container,
          foreground: financial.receivable.onContainer,
        ),
        borderRadius: borderRadius,
        isSelected: isSelected,
        onTap: onTap,
        hint: strings.filterHint(label: strings.receivable),
        geometry: geometry,
      ),
      RDMonthlyFilter.settled => _SettledClusterTile(
        settledCount: kpis.settledCount,
        totalCount: kpis.totalCollectingCount,
        colors: activeOrMuted(
          kpis.settledCount > 0,
          background: financial.settled.container,
          foreground: financial.settled.onContainer,
        ),
        borderRadius: borderRadius,
        isSelected: isSelected,
        onTap: onTap,
        geometry: geometry,
      ),
      RDMonthlyFilter.all ||
      RDMonthlyFilter.inHand ||
      RDMonthlyFilter.paidToPo => const SizedBox.shrink(),
    };
  }
}

/// 2×2 M3E grouped live cluster (`Due`, `Overdue`, `Receivable`, `Settled`).
/// Used in the large-text (`> 1.3x`) vertical fallback layout.
class _LiveCluster extends StatelessWidget {
  const _LiveCluster();

  @override
  Widget build(BuildContext context) {
    final largeText = RDHubLayout.isLargeText(context);

    final dueTile = _LiveClusterTileHost(
      filter: RDMonthlyFilter.due,
      fallbackBorderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.first)
          : AppShapes.gridCell(topStart: true),
    );
    final overdueTile = _LiveClusterTileHost(
      filter: RDMonthlyFilter.overdue,
      fallbackBorderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.middle)
          : AppShapes.gridCell(topEnd: true),
    );
    final receivableTile = _LiveClusterTileHost(
      filter: RDMonthlyFilter.receivable,
      fallbackBorderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.middle)
          : AppShapes.gridCell(bottomStart: true),
    );
    final settledTile = _LiveClusterTileHost(
      filter: RDMonthlyFilter.settled,
      fallbackBorderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.last)
          : AppShapes.gridCell(bottomEnd: true),
    );

    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          dueTile,
          const SizedBox(height: AppShapes.groupGap),
          overdueTile,
          const SizedBox(height: AppShapes.groupGap),
          receivableTile,
          const SizedBox(height: AppShapes.groupGap),
          settledTile,
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: dueTile),
              const SizedBox(width: AppShapes.groupGap),
              Expanded(child: overdueTile),
            ],
          ),
        ),
        const SizedBox(height: AppShapes.groupGap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: receivableTile),
              const SizedBox(width: AppShapes.groupGap),
              Expanded(child: settledTile),
            ],
          ),
        ),
      ],
    );
  }
}

/// One money tile inside the live cluster (`Due`, `Overdue`, `Receivable`).
///
/// Uses a single continuous widget tree driven by [RDHubDockGeometry.progress] (`TextStyle.lerp`
/// + collapsing details) with zero threshold swaps or clipping hacks.
class _ClusterMetricTile extends StatelessWidget {
  final String label;
  final String amount;
  final double figureValue;
  final int count;
  final String caption;
  final ({Color background, Color foreground}) colors;
  final BorderRadiusGeometry borderRadius;
  final bool isSelected;
  final VoidCallback onTap;
  final String hint;
  final RDHubDockGeometry? geometry;

  const _ClusterMetricTile({
    required this.label,
    required this.amount,
    required this.figureValue,
    required this.count,
    required this.caption,
    required this.colors,
    required this.borderRadius,
    required this.isSelected,
    required this.onTap,
    required this.hint,
    this.geometry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;
    final fg = isSelected ? colors.background : colors.foreground;

    final tMorph = geometry?.tileMorph ?? 0.0;
    final detailsFactor = geometry?.detailsFactor ?? 1.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final padH = lerpDouble(
      AppDimensions.paddingLg,
      AppDimensions.paddingSm,
      tMorph,
    )!;
    final padV = lerpDouble(
      AppDimensions.paddingMd,
      AppDimensions.paddingXs,
      tMorph,
    )!;
    final labelStyle = TextStyle.lerp(
      isSelected ? emphasized.labelLarge : theme.textTheme.labelLarge,
      isSelected ? emphasized.labelSmall : theme.textTheme.labelSmall,
      tMorph,
    )?.copyWith(color: fg);
    final figureStyle = TextStyle.lerp(
      emphasized.titleLarge,
      emphasized.labelLarge,
      tMorph,
    )?.copyWith(color: fg);

    final body = Padding(
      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          _MorphingHeaderRow(
            label: label,
            labelStyle: labelStyle,
            count: count,
            countStyle: theme.textTheme.labelLarge?.copyWith(color: fg),
            detailsFactor: detailsFactor,
            detailsOpacity: detailsOpacity,
            foreground: fg,
            isSelected: isSelected,
            tickSize: lerpDouble(
              AppDimensions.iconSm,
              AppDimensions.iconXs,
              tMorph,
            )!,
          ),
          SizedBox(height: lerpDouble(AppDimensions.paddingXs, 0.0, tMorph)!),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: AnimatedFigure(
              value: figureValue,
              format: _formatRupees,
              style: figureStyle,
            ),
          ),
          if (detailsFactor > 0)
            _CollapsingDetail(
              factor: detailsFactor,
              opacity: detailsOpacity,
              topPadding: AppDimensions.paddingXxs,
              child: Text(
                caption,
                style: theme.textTheme.labelMedium?.copyWith(color: fg),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: strings.tileSemantics(
        label: label,
        amount: amount,
        caption: caption,
      ),
      hint: hint,
      child: ExcludeSemantics(
        child: AppGroupTile(
          borderRadius: borderRadius,
          selectedBorderRadius: geometry == null
              ? null
              : BorderRadius.circular(
                  lerpDouble(AppShapes.large, AppShapes.small, tMorph)!,
                ),
          selected: isSelected,
          color: colors.background,
          selectedColor: colors.foreground,
          onTap: onTap,
          child: body,
        ),
      ),
    );
  }
}

/// Live `Settled` (`✓ | ✓`) cell inside the live cluster: ratio + percentage + flat M3E bar.
///
/// Uses a single continuous widget tree driven by [RDHubDockGeometry.progress].
class _SettledClusterTile extends StatelessWidget {
  final int settledCount;
  final int totalCount;
  final ({Color background, Color foreground}) colors;
  final BorderRadiusGeometry borderRadius;
  final bool isSelected;
  final VoidCallback onTap;
  final RDHubDockGeometry? geometry;

  const _SettledClusterTile({
    required this.settledCount,
    required this.totalCount,
    required this.colors,
    required this.borderRadius,
    required this.isSelected,
    required this.onTap,
    this.geometry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;
    final fg = isSelected ? colors.background : colors.foreground;

    final ratio = totalCount > 0
        ? (settledCount / totalCount).clamp(0.0, 1.0)
        : 0.0;
    final percent = (ratio * 100).round();
    final ratioText = strings.settledOf(
      settled: settledCount,
      total: totalCount,
    );
    final percentText = strings.settledPercent(percent: percent);

    final tMorph = geometry?.tileMorph ?? 0.0;
    final detailsFactor = geometry?.detailsFactor ?? 1.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final padH = lerpDouble(
      AppDimensions.paddingLg,
      AppDimensions.paddingSm,
      tMorph,
    )!;
    final padV = lerpDouble(
      AppDimensions.paddingMd,
      AppDimensions.paddingXs,
      tMorph,
    )!;
    final labelStyle = TextStyle.lerp(
      isSelected ? emphasized.labelLarge : theme.textTheme.labelLarge,
      isSelected ? emphasized.labelSmall : theme.textTheme.labelSmall,
      tMorph,
    )?.copyWith(color: fg);
    final figureStyle = TextStyle.lerp(
      emphasized.titleLarge,
      emphasized.labelLarge,
      tMorph,
    )?.copyWith(color: fg);

    final body = Padding(
      padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          _MorphingHeaderRow(
            label: strings.settled,
            labelStyle: labelStyle,
            detailsFactor: detailsFactor,
            detailsOpacity: detailsOpacity,
            foreground: fg,
            isSelected: isSelected,
            tickSize: lerpDouble(
              AppDimensions.iconSm,
              AppDimensions.iconXs,
              tMorph,
            )!,
          ),
          SizedBox(height: lerpDouble(AppDimensions.paddingXs, 0.0, tMorph)!),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(ratioText, style: figureStyle, maxLines: 1),
                ),
              ),
              if (detailsFactor > 0)
                ClipRect(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    widthFactor: detailsFactor,
                    heightFactor: 1.0,
                    child: Opacity(
                      opacity: detailsOpacity,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: AppDimensions.paddingXs,
                        ),
                        child: Text(
                          percentText,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: fg,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (detailsFactor > 0)
            _CollapsingDetail(
              factor: detailsFactor,
              opacity: detailsOpacity,
              topPadding: AppDimensions.paddingSm,
              child: AppLinearProgress(
                value: ratio,
                wavy: false,
                color: fg,
                trackColor: fg.withValues(alpha: AppDimensions.opacityHairline),
              ),
            ),
        ],
      ),
    );

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: strings.tileSemantics(
        label: strings.settled,
        amount: ratioText,
        caption: percentText,
      ),
      hint: strings.filterHint(label: strings.settled),
      child: ExcludeSemantics(
        child: AppGroupTile(
          borderRadius: borderRadius,
          selectedBorderRadius: geometry == null
              ? null
              : BorderRadius.circular(
                  lerpDouble(AppShapes.large, AppShapes.small, tMorph)!,
                ),
          selected: isSelected,
          color: colors.background,
          selectedColor: colors.foreground,
          onTap: onTap,
          child: body,
        ),
      ),
    );
  }
}

/// Continuously morphing label row shared by live KPI tiles: label scales cleanly with
/// `FittedBox` (never truncating or swapping abbreviations) while the optional count fades
/// and collapses smoothly via [detailsFactor].
class _MorphingHeaderRow extends StatelessWidget {
  final String label;
  final TextStyle? labelStyle;
  final int? count;
  final TextStyle? countStyle;
  final double detailsFactor;
  final double detailsOpacity;
  final Color foreground;
  final bool isSelected;
  final double tickSize;

  const _MorphingHeaderRow({
    required this.label,
    required this.labelStyle,
    this.count,
    this.countStyle,
    required this.detailsFactor,
    required this.detailsOpacity,
    required this.foreground,
    required this.isSelected,
    required this.tickSize,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(label, style: labelStyle, maxLines: 1),
          ),
        ),
        if (count != null && detailsFactor > 0)
          ClipRect(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              widthFactor: detailsFactor,
              heightFactor: 1.0,
              child: Opacity(
                opacity: detailsOpacity,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppDimensions.paddingXs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        HugeIcons.strokeRoundedUser,
                        size: AppDimensions.iconXs,
                        color: foreground,
                      ),
                      AppSpacings.gapXxs,
                      Text('$count', style: countStyle, maxLines: 1),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (isSelected) ...[
          AppSpacings.gapXxs,
          AppIcon(
            HugeIcons.strokeRoundedTick02,
            size: tickSize,
            color: foreground,
            emphasized: true,
          ),
        ],
      ],
    );
  }
}

/// Smoothly fades and collapses a secondary detail block to zero height during scroll morph.
class _CollapsingDetail extends StatelessWidget {
  final double factor;
  final double opacity;
  final double topPadding;
  final Widget child;

  const _CollapsingDetail({
    required this.factor,
    required this.opacity,
    required this.topPadding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Align(
        alignment: AlignmentDirectional.topStart,
        heightFactor: factor,
        child: Opacity(
          opacity: opacity,
          child: Padding(
            padding: EdgeInsets.only(top: topPadding),
            child: child,
          ),
        ),
      ),
    );
  }
}

enum _HeroSlot { label, bar, figure }

/// Continuously positions the mobile `In hand` label, rupee figure, and 4-mode proportional
/// bar without diagonal crossovers:
/// * `In hand 👤 N` stays at the leading edge (`topStart → centerStart`).
/// * The rupee figure glides right beside `In hand 👤 N` (`labelW + 8dp`).
/// * The proportional bar keeps its trailing edge pinned while its leading edge pulls
///   clear of the figure (`easeOutCubic`) as it rises (`easeInOutCubic`), filling 100% of
///   the remaining trailing space.
class _HeroInHandMorphDelegate extends MultiChildLayoutDelegate {
  final double tMorph;
  final bool isRtl;
  final bool hasBar;

  _HeroInHandMorphDelegate({
    required this.tMorph,
    required this.isRtl,
    required this.hasBar,
  });

  @override
  void performLayout(Size size) {
    final labelMaxW = (size.width * lerpDouble(1.0, 0.42, tMorph)!).clamp(
      0.0,
      size.width,
    );
    final figureMaxW = (size.width * lerpDouble(1.0, 0.38, tMorph)!).clamp(
      0.0,
      size.width,
    );

    final labelSize = layoutChild(
      _HeroSlot.label,
      BoxConstraints(maxWidth: labelMaxW, maxHeight: size.height),
    );
    final expandedFigureTop = labelSize.height + AppDimensions.paddingXs;
    final figureMaxH =
        (size.height - lerpDouble(expandedFigureTop, 0.0, tMorph)!).clamp(
          0.0,
          size.height,
        );
    final figureSize = layoutChild(
      _HeroSlot.figure,
      BoxConstraints(maxWidth: figureMaxW, maxHeight: figureMaxH),
    );

    final labelTop = lerpDouble(
      0.0,
      (size.height - labelSize.height) / 2,
      tMorph,
    )!;
    final labelX = isRtl ? size.width - labelSize.width : 0.0;
    positionChild(_HeroSlot.label, Offset(labelX, labelTop));

    const labelToFigureGap = AppDimensions.paddingSm;
    final figureStart = lerpDouble(
      0.0,
      labelSize.width + labelToFigureGap,
      tMorph,
    )!;
    final figureTop = lerpDouble(
      expandedFigureTop,
      (size.height - figureSize.height) / 2,
      tMorph,
    )!;
    final figureX = isRtl
        ? (size.width - figureStart - figureSize.width).clamp(0.0, size.width)
        : figureStart;
    positionChild(_HeroSlot.figure, Offset(figureX, figureTop));

    if (hasBar && hasChild(_HeroSlot.bar)) {
      const barH = AppDimensions.progressBarThin;
      const figureToBarGap = AppDimensions.paddingMd;
      final condensedBarStart =
          labelSize.width +
          labelToFigureGap +
          figureSize.width +
          figureToBarGap;
      final barStart = lerpDouble(
        0.0,
        condensedBarStart,
        Curves.easeOutCubic.transform(tMorph),
      )!;
      final barWidth = (size.width - barStart).clamp(0.0, size.width);
      final barTop = lerpDouble(
        size.height - barH,
        (size.height - barH) / 2,
        Curves.easeInOutCubic.transform(tMorph),
      )!.clamp(0.0, size.height);
      final barX = isRtl ? 0.0 : barStart;
      layoutChild(
        _HeroSlot.bar,
        BoxConstraints.tightFor(width: barWidth, height: barH),
      );
      positionChild(_HeroSlot.bar, Offset(barX, barTop));
    }
  }

  @override
  bool shouldRelayout(covariant _HeroInHandMorphDelegate oldDelegate) =>
      oldDelegate.tMorph != tMorph ||
      oldDelegate.isRtl != isRtl ||
      oldDelegate.hasBar != hasBar;
}

/// Connected monthly PO counter strip: left = `‹ MMM yyyy ›` stepper (tap month to return
/// to current month when away), right = tappable `Paid to PO` filter tile.
class _PaidToPoStrip extends ConsumerWidget {
  const _PaidToPoStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final ops = t.recurringDeposits.monthlyOperations;
    final strings = ops.kpis;
    final largeText = RDHubLayout.isLargeText(context);

    final now = ref.watch(currentDateProvider);
    final poMonth = ref.watch(rDHubMonthProvider);
    final isCurrentMonth = poMonth == now.toMonthStart();
    final monthNotifier = ref.read(rDHubMonthProvider.notifier);
    final poSummary = ref.watch(paidToPoMonthSummaryProvider);
    final statusFilter = ref.watch(
      rDHubFiltersProvider.select((s) => s.status),
    );
    final isSelected = statusFilter == RDMonthlyFilter.paidToPo;
    final hasDeposits = poSummary.accountCount > 0;

    final monthLabel = DateFormat.yMMM(resolvedDateLocale()).format(poMonth);
    final selectedBg = hasDeposits
        ? financial.settled.onContainer
        : scheme.onSurfaceVariant;
    final selectedFg = hasDeposits
        ? financial.settled.container
        : scheme.raised;
    final fg = isSelected ? selectedFg : scheme.onSurface;
    final subFg = isSelected ? selectedFg : scheme.onSurfaceVariant;
    final amountText = poSummary.amount.toRupeeFormat();
    final caption = strings.accountsCount(n: poSummary.accountCount);

    void onTapTile() {
      AppHaptics.selection(context);
      ref
          .read(rDHubFiltersProvider.notifier)
          .setStatus(
            isSelected ? RDMonthlyFilter.all : RDMonthlyFilter.paidToPo,
          );
    }

    final monthText = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        monthLabel,
        style: emphasized.labelLarge?.copyWith(
          color: isCurrentMonth ? scheme.onSurface : scheme.primary,
        ),
        maxLines: 1,
      ),
    );

    final stepper = AppGroupTile(
      borderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.first)
          : AppShapes.horizontalSegment(isStart: true),
      color: scheme.raised,
      child: Row(
        mainAxisSize: largeText ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: ops.previousMonth,
            constraints: const BoxConstraints.tightFor(
              width: AppDimensions.actionButtonSize,
              height: AppDimensions.actionButtonSize,
            ),
            icon: const AppIcon(
              HugeIcons.strokeRoundedArrowLeft01,
              size: AppDimensions.iconSm,
            ),
            onPressed: () {
              AppHaptics.selection(context);
              monthNotifier.previousMonth();
            },
          ),
          Flexible(
            child: isCurrentMonth
                ? monthText
                : Tooltip(
                    message: ops.currentMonth,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppShapes.small),
                      onTap: () {
                        AppHaptics.selection(context);
                        monthNotifier.resetToCurrentMonth();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDimensions.paddingXs,
                          vertical: AppDimensions.paddingSm,
                        ),
                        child: monthText,
                      ),
                    ),
                  ),
          ),
          IconButton(
            tooltip: ops.nextMonth,
            constraints: const BoxConstraints.tightFor(
              width: AppDimensions.actionButtonSize,
              height: AppDimensions.actionButtonSize,
            ),
            icon: const AppIcon(
              HugeIcons.strokeRoundedArrowRight01,
              size: AppDimensions.iconSm,
            ),
            onPressed: () {
              AppHaptics.selection(context);
              monthNotifier.nextMonth();
            },
          ),
        ],
      ),
    );

    final amountFigure = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: largeText
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: AnimatedFigure(
        value: poSummary.amount,
        format: _formatRupees,
        of: poMonth,
        style: emphasized.titleMedium?.copyWith(color: fg),
      ),
    );

    final counterTile = Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: strings.tileSemanticsDetail(
        label: strings.paidToPo,
        amount: amountText,
        detail: monthLabel,
        caption: caption,
      ),
      hint: strings.filterHint(label: strings.paidToPo),
      child: ExcludeSemantics(
        child: AppGroupTile(
          borderRadius: largeText
              ? AppShapes.groupRadius(AppGroupPosition.last)
              : AppShapes.horizontalSegment(isStart: false),
          selected: isSelected,
          color: scheme.raised,
          selectedColor: selectedBg,
          onTap: onTapTile,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingSm,
            ),
            child: largeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TileHeaderRow(
                        label: strings.paidToPo,
                        count: poSummary.accountCount,
                        foreground: fg,
                        isSelected: isSelected,
                      ),
                      AppSpacings.gapXs,
                      amountFigure,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              strings.paidToPo,
                              style:
                                  (isSelected
                                          ? emphasized.labelLarge
                                          : theme.textTheme.labelLarge)
                                      ?.copyWith(color: subFg),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              caption,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: subFg,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      AppSpacings.gapSm,
                      Flexible(child: amountFigure),
                      if (isSelected) ...[
                        AppSpacings.gapXs,
                        AppIcon(
                          HugeIcons.strokeRoundedTick02,
                          size: AppDimensions.iconSm,
                          color: fg,
                          emphasized: true,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );

    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          stepper,
          const SizedBox(height: AppShapes.groupGap),
          counterTile,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          stepper,
          const SizedBox(width: AppShapes.groupGap),
          Expanded(child: counterTile),
        ],
      ),
    );
  }
}

class _TileHeaderRow extends StatelessWidget {
  final String label;
  final int? count;
  final Color foreground;
  final bool isSelected;

  const _TileHeaderRow({
    required this.label,
    this.count,
    required this.foreground,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style:
                (isSelected
                        ? emphasized.labelLarge
                        : theme.textTheme.labelLarge)
                    ?.copyWith(color: foreground),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (count != null) ...[
          AppSpacings.gapXs,
          AppIcon(
            HugeIcons.strokeRoundedUser,
            size: AppDimensions.iconXs,
            color: foreground,
          ),
          AppSpacings.gapXxs,
          Text(
            '$count',
            style: theme.textTheme.labelLarge?.copyWith(color: foreground),
            maxLines: 1,
          ),
        ],
        if (isSelected) ...[
          AppSpacings.gapXs,
          AppIcon(
            HugeIcons.strokeRoundedTick02,
            size: AppDimensions.iconSm,
            color: foreground,
            emphasized: true,
          ),
        ],
      ],
    );
  }
}

String _formatRupees(double value) => value.toRupeeFormat();
