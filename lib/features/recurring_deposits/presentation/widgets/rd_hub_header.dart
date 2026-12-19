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
/// Rebuilds only on KPI / status-filter / pulse changes — never on a search keystroke or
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
          return Skeletonizer(
            enabled: isLoading,
            child: SizedBox(
              width: constraints.maxWidth,
              height: geometry.currentHeight,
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
    final pulse = ref.watch(
      rDHubKpiPulseProvider.select(
        (p) => p == null
            ? null
            : (sequence: p.sequence, delta: p.deltas[RDMonthlyFilter.inHand]),
      ),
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

    final isCondensed = geometry?.isCondensed ?? false;
    final isWideCondensed = isCondensed && (geometry?.isExpandedWide ?? false);
    final tMorph = geometry?.progress ?? 0.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final Widget proportionalBar = ClipRRect(
      borderRadius: BorderRadius.circular(AppShapes.extraSmall),
      child: SizedBox(
        height: AppDimensions.progressBarThin,
        child: Row(
          children: [
            for (var i = 0; i < buckets.length; i++) ...[
              if (i > 0) const SizedBox(width: AppShapes.groupGap),
              Expanded(
                flex: Money.toPaise(buckets[i].amount),
                child: ColoredBox(color: buckets[i].color),
              ),
            ],
          ],
        ),
      ),
    );

    final Widget deltaChip = pulse?.delta == null
        ? const SizedBox.shrink()
        : _PulseDeltaChip(
            label: pulse!.delta!,
            background: fg,
            foreground: isSelected ? baseFg : baseBg,
          );

    final Widget body;
    if (isCondensed && !isWideCondensed) {
      // 2-Row Micro-Dock Row 1: full-width slim bar with label + count + mini bar + figure.
      body = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingMd,
          vertical: AppDimensions.paddingXs,
        ),
        child: Row(
          children: [
            Text(
              strings.inHand,
              style:
                  (isSelected
                          ? emphasized.labelMedium
                          : theme.textTheme.labelMedium)
                      ?.copyWith(color: fg),
              maxLines: 1,
            ),
            AppSpacings.gapXs,
            Text(
              '${kpis.inHandCount}',
              style: theme.textTheme.labelSmall?.copyWith(color: fg),
              maxLines: 1,
            ),
            if (isSelected) ...[
              AppSpacings.gapXxs,
              AppIcon(
                HugeIcons.strokeRoundedTick02,
                size: AppDimensions.iconXs,
                color: fg,
                emphasized: true,
              ),
            ],
            if (buckets.isNotEmpty && pulse?.delta == null) ...[
              AppSpacings.gapSm,
              Expanded(child: proportionalBar),
              AppSpacings.gapSm,
            ] else
              const Spacer(),
            Flexible(
              flex: pulse?.delta != null ? 2 : 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedFigure(
                      value: kpis.inHandAmount,
                      format: _formatRupees,
                      style: emphasized.titleSmall?.copyWith(color: fg),
                    ),
                    if (pulse?.delta != null) ...[AppSpacings.gapXs, deltaChip],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    } else if (isWideCondensed) {
      // Desktop 1-Row 5-Tile Dock slot 1.
      body = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingMd,
          vertical: AppDimensions.paddingXs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    strings.inHand,
                    style:
                        (isSelected
                                ? emphasized.labelSmall
                                : theme.textTheme.labelSmall)
                            ?.copyWith(color: fg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (pulse?.delta != null) ...[AppSpacings.gapXs, deltaChip],
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedFigure(
                value: kpis.inHandAmount,
                format: _formatRupees,
                style: emphasized.titleSmall?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      );
    } else {
      final padH = lerpDouble(
        AppDimensions.paddingLg,
        AppDimensions.paddingMd,
        tMorph,
      )!;
      final padV = lerpDouble(
        AppDimensions.paddingLg,
        AppDimensions.paddingXs,
        tMorph,
      )!;
      final expandedContent = Padding(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _TileHeaderRow(
                  label: strings.inHand,
                  count: kpis.inHandCount,
                  foreground: fg,
                  isSelected: isSelected,
                ),
                AppSpacings.gapXs,
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: AnimatedFigure(
                          value: kpis.inHandAmount,
                          format: _formatRupees,
                          style: emphasized.headlineSmall?.copyWith(color: fg),
                        ),
                      ),
                    ),
                    if (pulse?.delta != null) ...[AppSpacings.gapSm, deltaChip],
                  ],
                ),
              ],
            ),
            AppSpacings.gapSm,
            Opacity(
              opacity: detailsOpacity,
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
                        ),
                      ],
                    ),
            ),
          ],
        ),
      );
      body = geometry != null && tMorph > 0
          ? _SafeMorphViewport(child: expandedContent)
          : expandedContent;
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
        child: _PulseTileShell(
          sequence: pulse?.delta != null ? pulse!.sequence : null,
          child: AppGroupTile(
            borderRadius:
                slot?.borderRadius ??
                BorderRadius.circular(AppShapes.extraLarge),
            selected: isSelected,
            color: baseBg,
            selectedColor: baseFg,
            onTap: onTap,
            child: body,
          ),
        ),
      ),
    );
  }
}

/// Hosts one of the 4 live cluster tiles (`Due`, `Overdue`, `Receivable`, `Settled`) with
/// isolated Riverpod subscriptions. Used both inside the morphing [Stack] and the large-text
/// vertical fallback so colors, captions, semantics, and KPI pulse logic live in one place.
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
    final pulse = ref.watch(
      rDHubKpiPulseProvider.select(
        (p) =>
            p == null ? null : (sequence: p.sequence, delta: p.deltas[filter]),
      ),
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
    final isCondensed = geometry?.isCondensed ?? false;
    final useShortReceivable =
        isCondensed && !(geometry?.isExpandedWide ?? false);
    final borderRadius =
        slot?.borderRadius ??
        fallbackBorderRadius ??
        AppShapes.groupRadius(AppGroupPosition.single);

    return _PulseTileShell(
      sequence: pulse?.delta != null ? pulse!.sequence : null,
      child: switch (filter) {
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
          deltaLabel: pulse?.delta,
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
          deltaLabel: pulse?.delta,
        ),
        RDMonthlyFilter.receivable => _ClusterMetricTile(
          label: useShortReceivable
              ? strings.receivableShort
              : strings.receivable,
          semanticsLabel: strings.receivable,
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
          deltaLabel: pulse?.delta,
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
          deltaLabel: pulse?.delta,
        ),
        RDMonthlyFilter.all ||
        RDMonthlyFilter.inHand ||
        RDMonthlyFilter.paidToPo => const SizedBox.shrink(),
      },
    );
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

/// One money tile inside the 2×2 live cluster (`Due`, `Overdue`, `Receivable`).
class _ClusterMetricTile extends StatelessWidget {
  final String label;
  final String? semanticsLabel;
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
  final String? deltaLabel;

  const _ClusterMetricTile({
    required this.label,
    this.semanticsLabel,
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
    this.deltaLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;
    final fg = isSelected ? colors.background : colors.foreground;
    final isCondensed = geometry?.isCondensed ?? false;
    final tMorph = geometry?.progress ?? 0.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final Widget body;
    if (isCondensed) {
      body = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingSm,
          vertical: AppDimensions.paddingXs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style:
                        (isSelected
                                ? emphasized.labelSmall
                                : theme.textTheme.labelSmall)
                            ?.copyWith(color: fg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSelected)
                  AppIcon(
                    HugeIcons.strokeRoundedTick02,
                    size: AppDimensions.iconXs,
                    color: fg,
                    emphasized: true,
                  ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedFigure(
                    value: figureValue,
                    format: _formatRupees,
                    style: emphasized.labelLarge?.copyWith(color: fg),
                  ),
                  if (deltaLabel != null) ...[
                    AppSpacings.gapXxs,
                    _PulseDeltaChip(
                      label: deltaLabel!,
                      background: fg,
                      foreground: isSelected
                          ? colors.foreground
                          : colors.background,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    } else {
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
      final expandedContent = Padding(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _TileHeaderRow(
              label: label,
              count: count,
              foreground: fg,
              isSelected: isSelected,
            ),
            AppSpacings.gapXs,
            Row(
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: AnimatedFigure(
                      value: figureValue,
                      format: _formatRupees,
                      style: emphasized.titleLarge?.copyWith(color: fg),
                    ),
                  ),
                ),
                if (deltaLabel != null) ...[
                  AppSpacings.gapXs,
                  _PulseDeltaChip(
                    label: deltaLabel!,
                    background: fg,
                    foreground: isSelected
                        ? colors.foreground
                        : colors.background,
                  ),
                ],
              ],
            ),
            AppSpacings.gapXxs,
            Opacity(
              opacity: detailsOpacity,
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
      body = geometry != null && tMorph > 0
          ? _SafeMorphViewport(child: expandedContent)
          : expandedContent;
    }

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: strings.tileSemantics(
        label: semanticsLabel ?? label,
        amount: amount,
        caption: caption,
      ),
      hint: hint,
      child: ExcludeSemantics(
        child: AppGroupTile(
          borderRadius: borderRadius,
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

/// Live `Settled` (`✓ | ✓`) cell inside the 2×2 cluster: ratio + percentage + flat M3E bar.
class _SettledClusterTile extends StatelessWidget {
  final int settledCount;
  final int totalCount;
  final ({Color background, Color foreground}) colors;
  final BorderRadiusGeometry borderRadius;
  final bool isSelected;
  final VoidCallback onTap;
  final RDHubDockGeometry? geometry;
  final String? deltaLabel;

  const _SettledClusterTile({
    required this.settledCount,
    required this.totalCount,
    required this.colors,
    required this.borderRadius,
    required this.isSelected,
    required this.onTap,
    this.geometry,
    this.deltaLabel,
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
    final compactRatioText = strings.settledCompact(
      settled: settledCount,
      total: totalCount,
    );
    final percentText = strings.settledPercent(percent: percent);
    final isCondensed = geometry?.isCondensed ?? false;
    final tMorph = geometry?.progress ?? 0.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final Widget body;
    if (isCondensed) {
      body = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingSm,
          vertical: AppDimensions.paddingXs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.settled,
                    style:
                        (isSelected
                                ? emphasized.labelSmall
                                : theme.textTheme.labelSmall)
                            ?.copyWith(color: fg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSelected)
                  AppIcon(
                    HugeIcons.strokeRoundedTick02,
                    size: AppDimensions.iconXs,
                    color: fg,
                    emphasized: true,
                  ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    compactRatioText,
                    style: emphasized.labelLarge?.copyWith(color: fg),
                    maxLines: 1,
                  ),
                  if (deltaLabel != null) ...[
                    AppSpacings.gapXxs,
                    _PulseDeltaChip(
                      label: deltaLabel!,
                      background: fg,
                      foreground: isSelected
                          ? colors.foreground
                          : colors.background,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    } else {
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
      final expandedContent = Padding(
        padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            _TileHeaderRow(
              label: strings.settled,
              foreground: fg,
              isSelected: isSelected,
            ),
            AppSpacings.gapXs,
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      ratioText,
                      style: emphasized.titleLarge?.copyWith(color: fg),
                      maxLines: 1,
                    ),
                  ),
                ),
                AppSpacings.gapXs,
                if (deltaLabel != null)
                  _PulseDeltaChip(
                    label: deltaLabel!,
                    background: fg,
                    foreground: isSelected
                        ? colors.foreground
                        : colors.background,
                  )
                else
                  Text(
                    percentText,
                    style: theme.textTheme.labelMedium?.copyWith(color: fg),
                    maxLines: 1,
                  ),
              ],
            ),
            AppSpacings.gapSm,
            Opacity(
              opacity: detailsOpacity,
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
      body = geometry != null && tMorph > 0
          ? _SafeMorphViewport(child: expandedContent)
          : expandedContent;
    }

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

/// Clips intermediate mid-morph frames cleanly so fading expanded details never throw a
/// `RenderFlex` overflow while the tile height interpolates toward the micro-dock.
class _SafeMorphViewport extends StatelessWidget {
  final Widget child;

  const _SafeMorphViewport({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: OverflowBox(
        alignment: AlignmentDirectional.topStart,
        minHeight: 0,
        maxHeight: double.infinity,
        child: child,
      ),
    );
  }
}

/// Plays a 1-beat M3E scale pulse (`1.0 → 1.035 → 1.0`) whenever [sequence] changes,
/// coming cleanly to rest so `pumpAndSettle` always terminates.
class _PulseTileShell extends StatelessWidget {
  final int? sequence;
  final Widget child;

  const _PulseTileShell({required this.sequence, required this.child});

  static const double _peakScale = 1.035;
  static const double _riseFraction = 0.35;

  @override
  Widget build(BuildContext context) {
    if (sequence == null || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey<int>(sequence!),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: AppMotion.spatialFastDuration,
      builder: (context, t, child) {
        final double scale;
        if (t < _riseFraction) {
          final rise = AppMotion.effectsFastCurve.transform(
            (t / _riseFraction).clamp(0.0, 1.0),
          );
          scale = lerpDouble(1.0, _peakScale, rise)!;
        } else {
          final fall = AppMotion.effectsCurve.transform(
            ((t - _riseFraction) / (1.0 - _riseFraction)).clamp(0.0, 1.0),
          );
          scale = lerpDouble(_peakScale, 1.0, fall)!;
        }
        return Transform.scale(scale: scale, child: child);
      },
      child: child,
    );
  }
}

/// High-contrast transient delta chip (`+₹2,500`, `-₹2,500`, `+1`) rendered on a pulsed KPI.
class _PulseDeltaChip extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const _PulseDeltaChip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: AppShapes.pill,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingXs,
          vertical: AppDimensions.paddingXxs,
        ),
        child: Text(
          label,
          style: AppTypography.emphasizedOf(
            context,
          ).labelSmall?.copyWith(color: foreground),
          maxLines: 1,
        ),
      ),
    );
  }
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
