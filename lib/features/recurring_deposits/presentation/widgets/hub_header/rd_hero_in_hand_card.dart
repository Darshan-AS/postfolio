part of '../rd_hub_header.dart';

String _formatCustodyBreakdown({
  required double cashBag,
  required double inBank,
  required double cheques,
}) {
  final strings = t.recurringDeposits.monthlyOperations.kpis;
  return <String>[
    strings.cashBagLabel(amount: cashBag.toRupeeFormat()),
    strings.inBankLabel(amount: inBank.toRupeeFormat()),
    if (Money.toPaise(cheques) != 0)
      strings.chequesLabel(amount: cheques.toRupeeFormat()),
  ].join(t.format.bulletSeparator);
}

/// Pure account-filter hero tile (`In hand`): displays total undeposited funds + account count.
///
/// Uses the exact same single-tree continuous morphing structure as `_ClusterMetricTile`
/// (`_MorphingHeaderRow` over `AnimatedFigure`), so scrolling smoothly compacts it into Row 1's
/// leading slot beside `_CustodyStripTile` with zero layout swaps.
class _HeroInHandTile extends ConsumerWidget {
  final RDHubDockGeometry? geometry;
  final RDHubDockTileSlot? slot;

  const _HeroInHandTile({this.geometry, this.slot});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;

    final kpis = ref.watch(monthlyOperationsKpiProvider);
    final custody = ref.watch(rdCustodySummaryProvider);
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
    final breakdownDetail = _formatCustodyBreakdown(
      cashBag: custody.cashBag,
      inBank: custody.inBank,
      cheques: custody.cheques,
    );

    void onTapInHand() {
      AppHaptics.selection(context);
      ref
          .read(rDHubFiltersProvider.notifier)
          .setStatus(isSelected ? RDMonthlyFilter.all : RDMonthlyFilter.inHand);
    }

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
      emphasized.headlineSmall,
      emphasized.labelLarge,
      tMorph,
    )?.copyWith(color: fg);
    final tickSize = lerpDouble(
      AppDimensions.iconSm,
      AppDimensions.iconXs,
      tMorph,
    )!;

    final borderRadius =
        slot?.borderRadius ?? AppShapes.groupRadius(AppGroupPosition.first);

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: strings.tileSemanticsDetail(
        label: strings.inHand,
        amount: amountText,
        detail: breakdownDetail,
        caption: caption,
      ),
      hint: strings.filterHint(label: strings.inHand),
      child: ExcludeSemantics(
        child: AppGroupTile(
          borderRadius: borderRadius,
          selectedBorderRadius: geometry == null
              ? null
              : BorderRadius.circular(
                  lerpDouble(AppShapes.large, AppShapes.small, tMorph)!,
                ),
          selected: isSelected,
          color: baseBg,
          selectedColor: baseFg,
          onTap: onTapInHand,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                _MorphingHeaderRow(
                  label: strings.inHand,
                  labelStyle: labelStyle,
                  count: hasInHand ? kpis.inHandCount : null,
                  countStyle: theme.textTheme.labelLarge?.copyWith(color: fg),
                  detailsFactor: detailsFactor,
                  detailsOpacity: detailsOpacity,
                  foreground: fg,
                  isSelected: isSelected,
                  tickSize: tickSize,
                ),
                SizedBox(
                  height: lerpDouble(AppDimensions.paddingXxs, 0.0, tMorph)!,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedFigure(
                    value: kpis.inHandAmount,
                    format: _formatRupees,
                    style: figureStyle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Physical custody strip (NOT a filter): displays live `Cash bag` & `In bank` (plus `Cheques`
/// when non-zero) and opens the bidirectional `Transfer funds` sheet on tap.
///
/// Continuously hero-morphs from the expanded bottom hero strip into Row 1's center slot
/// beside `_HeroInHandTile`, collapsing its `Move ›` pill smoothly into a crisp `›` chevron
/// so both custody buckets remain live and interactive while scrolled.
class _CustodyStripTile extends ConsumerWidget {
  final RDHubDockGeometry? geometry;
  final RDHubDockTileSlot? slot;

  const _CustodyStripTile({this.geometry, this.slot});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;

    final custody = ref.watch(rdCustodySummaryProvider);
    final hasCheques = Money.toPaise(custody.cheques) != 0;
    final breakdownDetail = _formatCustodyBreakdown(
      cashBag: custody.cashBag,
      inBank: custody.inBank,
      cheques: custody.cheques,
    );

    void onTapCustody() {
      AppHaptics.selection(context);
      showRDCashTransferSheet(context);
    }

    final tMorph = geometry?.tileMorph ?? 0.0;
    final detailsFactor = geometry?.detailsFactor ?? 1.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;

    final padH = lerpDouble(
      AppDimensions.paddingLg,
      AppDimensions.paddingSm,
      tMorph,
    )!;
    final padV = lerpDouble(
      AppDimensions.paddingSm,
      AppDimensions.paddingXs,
      tMorph,
    )!;
    final bucketGap = lerpDouble(
      AppDimensions.paddingSm,
      AppDimensions.paddingXs,
      tMorph,
    )!;
    final dotSize = lerpDouble(
      AppDimensions.badgeSizeSm,
      AppDimensions.badgeSizeXs,
      tMorph,
    )!;
    final amountStyle = TextStyle.lerp(
      emphasized.titleSmall,
      emphasized.labelLarge,
      tMorph,
    );

    Widget bucketColumn({
      required Color dotColor,
      required String label,
      required double amount,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: dotSize,
              height: dotSize,
              child: Material(color: dotColor, shape: AppShapes.pill),
            ),
            SizedBox(
              width: lerpDouble(
                AppDimensions.paddingXs,
                AppDimensions.paddingXxs,
                tMorph,
              )!,
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: AnimatedFigure(
            value: amount,
            format: _formatRupees,
            style: amountStyle?.copyWith(
              color: Money.toPaise(amount) < 0
                  ? scheme.error
                  : scheme.onSurface,
            ),
          ),
        ),
      ],
    );

    final pillBg = Color.lerp(
      scheme.secondaryContainer,
      scheme.secondaryContainer.withValues(alpha: 0.0),
      tMorph,
    )!;
    final pillPadH = lerpDouble(AppDimensions.paddingMd, 0.0, tMorph)!;
    final pillPadV = lerpDouble(AppDimensions.paddingXs, 0.0, tMorph)!;
    final chevronColor = Color.lerp(
      scheme.onSecondaryContainer,
      scheme.onSurfaceVariant,
      tMorph,
    )!;

    final Widget moveIndicator = DecoratedBox(
      decoration: ShapeDecoration(color: pillBg, shape: AppShapes.pill),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: pillPadH, vertical: pillPadV),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                        end: AppDimensions.paddingXxs,
                      ),
                      child: Text(
                        strings.moveAction,
                        style: emphasized.labelMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
              ),
            AppIcon(
              HugeIcons.strokeRoundedArrowRight01,
              size: AppDimensions.iconXs,
              color: chevronColor,
            ),
          ],
        ),
      ),
    );

    final borderRadius =
        slot?.borderRadius ?? AppShapes.groupRadius(AppGroupPosition.last);

    return Semantics(
      container: true,
      button: true,
      label: breakdownDetail,
      hint: strings.transferTooltip,
      child: ExcludeSemantics(
        child: AppGroupTile(
          key: const ValueKey('rd_hub_transfer_funds_button'),
          borderRadius: borderRadius,
          color: scheme.raised,
          onTap: onTapCustody,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
            child: geometry == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      bucketColumn(
                        dotColor: financial.inHand.accent,
                        label: strings.cashBag,
                        amount: custody.cashBag,
                      ),
                      AppSpacings.gapSm,
                      bucketColumn(
                        dotColor: scheme.primary,
                        label: strings.inBank,
                        amount: custody.inBank,
                      ),
                      if (hasCheques) ...[
                        AppSpacings.gapSm,
                        bucketColumn(
                          dotColor: scheme.tertiary,
                          label: t.enums.rdCustodyBucket['cheque']!,
                          amount: custody.cheques,
                        ),
                      ],
                      AppSpacings.gapSm,
                      moveIndicator,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: bucketColumn(
                          dotColor: financial.inHand.accent,
                          label: strings.cashBag,
                          amount: custody.cashBag,
                        ),
                      ),
                      SizedBox(width: bucketGap),
                      Expanded(
                        child: bucketColumn(
                          dotColor: scheme.primary,
                          label: strings.inBank,
                          amount: custody.inBank,
                        ),
                      ),
                      if (hasCheques) ...[
                        SizedBox(width: bucketGap),
                        Expanded(
                          child: bucketColumn(
                            dotColor: scheme.tertiary,
                            label: t.enums.rdCustodyBucket['cheque']!,
                            amount: custody.cheques,
                          ),
                        ),
                      ],
                      SizedBox(width: bucketGap),
                      moveIndicator,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Trailing M3E tonal search & filter toggle tile in Row 1 of the condensed micro-dock.
///
/// Appears smoothly during Phase 2 of the scroll morph (`reveal: 0 → 1`), displays an active
/// [Badge] dot whenever a search query, sort, due window, or in-hand payment-mode filter is
/// active, and toggles the inline search & filter drawer without losing list scroll position.
class _DockSearchToggleTile extends ConsumerWidget {
  final RDHubDockTileSlot slot;
  final double reveal;
  final bool isOpen;
  final VoidCallback? onTap;

  const _DockSearchToggleTile({
    required this.slot,
    required this.reveal,
    required this.isOpen,
    required this.onTap,
  });

  static const double _hitThreshold = 0.2;
  static const double _minRevealScale = 0.76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final toolbar = t.recurringDeposits.monthlyOperations.toolbar;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final hasToolbarFilters = ref.watch(
      rDHubFiltersProvider.select(
        (s) =>
            s.searchQuery.isNotEmpty ||
            s.dueWindow != RDDueWindowFilter.all ||
            s.inHandMode != null ||
            s.sortField != RDHubSortField.serialNo ||
            s.sortDirection != SortDirection.asc,
      ),
    );

    final tooltip = isOpen ? toolbar.closeSearch : toolbar.searchAndFilter;
    final fg = isOpen ? scheme.onPrimary : scheme.onSecondaryContainer;
    final interactive = reveal >= _hitThreshold;

    final icon = AnimatedSwitcher(
      duration: disableAnimations
          ? Duration.zero
          : AppMotion.effectsFastDuration,
      switchInCurve: AppMotion.effectsFastCurve,
      switchOutCurve: AppMotion.effectsFastCurve,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: animation, child: child),
      ),
      child: isOpen
          ? AppIcon(
              HugeIcons.strokeRoundedCancel01,
              key: const ValueKey('rd_hub_search_close_icon'),
              size: AppDimensions.iconMd,
              color: fg,
              emphasized: true,
            )
          : Badge(
              key: const ValueKey('rd_hub_search_open_icon'),
              isLabelVisible: hasToolbarFilters,
              smallSize: AppDimensions.badgeSizeSm,
              child: AppIcon(
                HugeIcons.strokeRoundedSearch01,
                size: AppDimensions.iconMd,
                color: fg,
              ),
            ),
    );

    final tile = Tooltip(
      message: tooltip,
      child: Semantics(
        container: true,
        button: true,
        toggled: isOpen,
        label: tooltip,
        child: ExcludeSemantics(
          child: AppGroupTile(
            key: const ValueKey('rd_hub_dock_search_toggle'),
            borderRadius: slot.borderRadius,
            selectedBorderRadius: BorderRadius.circular(AppShapes.small),
            selected: isOpen,
            color: scheme.secondaryContainer,
            selectedColor: scheme.primary,
            onTap: onTap == null
                ? null
                : () {
                    AppHaptics.selection(context);
                    onTap!();
                  },
            child: Center(child: icon),
          ),
        ),
      ),
    );

    return IgnorePointer(
      ignoring: !interactive,
      child: ExcludeSemantics(
        excluding: !interactive,
        child: Opacity(
          opacity: reveal,
          child: Transform.scale(
            scale: lerpDouble(_minRevealScale, 1.0, reveal)!,
            child: tile,
          ),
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
