part of '../rd_hub_header.dart';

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
