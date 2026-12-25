part of '../rd_hub_header.dart';

/// Connected 2-row Hero group of the Monthly Hub:
/// * **Top tile (`In hand`)**: pure account filter matching `Due`/`Overdue`/`Receivable`/`Settled`.
///   Displays total undeposited funds + account count; tapping toggles `RDMonthlyFilter.inHand`.
/// * **Connected bottom strip (Physical Custody — NOT a filter)**: displays `Cash bag`, `In bank`
///   (plus `Cheques` when non-zero), and a clear `Move ›` pill; tapping anywhere on the strip
///   opens the bidirectional `Transfer funds` sheet.
/// * On scroll, the Custody strip collapses smoothly away, leaving the 5 pure account filters
///   pinned cleanly in the 2-row micro-dock.
class _HeroInHandCard extends ConsumerWidget {
  final RDHubDockGeometry? geometry;
  final RDHubDockTileSlot? slot;

  const _HeroInHandCard({this.geometry, this.slot});

  static const double _custodyHitOpacityThreshold = 0.2;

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
    final cashBagFormatted = custody.cashBag.toRupeeFormat();
    final inBankFormatted = custody.inBank.toRupeeFormat();
    final hasCheques = Money.toPaise(custody.cheques) != 0;

    final breakdownParts = <String>[
      strings.cashBagLabel(amount: cashBagFormatted),
      strings.inBankLabel(amount: inBankFormatted),
      if (hasCheques)
        strings.chequesLabel(amount: custody.cheques.toRupeeFormat()),
    ];
    final breakdownDetail = breakdownParts.join(t.format.bulletSeparator);

    void onTapInHand() {
      AppHaptics.selection(context);
      ref
          .read(rDHubFiltersProvider.notifier)
          .setStatus(isSelected ? RDMonthlyFilter.all : RDMonthlyFilter.inHand);
    }

    void onTapCustody() {
      AppHaptics.selection(context);
      showRDCashTransferSheet(context);
    }

    final tMorph = geometry?.tileMorph ?? 0.0;
    final isExpandedWide = geometry?.isExpandedWide ?? false;
    final detailsFactor = geometry?.detailsFactor ?? 1.0;
    final detailsOpacity = geometry?.detailsOpacity ?? 1.0;
    final showCustodyStrip = geometry == null || detailsFactor > 0;

    final padH = lerpDouble(
      AppDimensions.paddingLg,
      AppDimensions.paddingMd,
      tMorph,
    )!;
    final padV = lerpDouble(
      geometry == null ? AppDimensions.paddingLg : AppDimensions.paddingSm,
      AppDimensions.paddingXs,
      tMorph,
    )!;

    final labelStyle = TextStyle.lerp(
      isSelected ? emphasized.labelLarge : theme.textTheme.labelLarge,
      isSelected ? emphasized.labelSmall : theme.textTheme.labelSmall,
      tMorph,
    )?.copyWith(color: fg);
    final countStyle = TextStyle.lerp(
      theme.textTheme.labelMedium,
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

    final topOuterR = Radius.circular(
      lerpDouble(AppShapes.extraLarge, AppShapes.large, tMorph)!,
    );
    final bottomMorphR = Radius.circular(
      lerpDouble(AppShapes.groupInner, AppShapes.large, 1.0 - detailsFactor)!,
    );
    final trailingTopR = isExpandedWide
        ? Radius.circular(
            lerpDouble(AppShapes.extraLarge, AppShapes.groupInner, tMorph)!,
          )
        : topOuterR;
    final trailingBottomR = isExpandedWide
        ? const Radius.circular(AppShapes.groupInner)
        : bottomMorphR;

    final BorderRadiusGeometry inHandRadius;
    if (geometry == null) {
      inHandRadius = AppShapes.groupRadius(AppGroupPosition.first);
    } else {
      inHandRadius = BorderRadiusDirectional.only(
        topStart: topOuterR,
        topEnd: trailingTopR,
        bottomStart: bottomMorphR,
        bottomEnd: trailingBottomR,
      );
    }

    final custodyRadius = geometry == null
        ? AppShapes.groupRadius(AppGroupPosition.last)
        : BorderRadiusDirectional.only(
            topStart: const Radius.circular(AppShapes.groupInner),
            topEnd: const Radius.circular(AppShapes.groupInner),
            bottomStart: topOuterR,
            bottomEnd: trailingTopR,
          );

    final Widget inHandHeaderRow = Row(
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
        if (hasInHand && (!isExpandedWide || detailsFactor > 0)) ...[
          AppSpacings.gapXs,
          AppIcon(
            HugeIcons.strokeRoundedUser,
            size: AppDimensions.iconXs,
            color: fg,
          ),
          AppSpacings.gapXxs,
          Text('${kpis.inHandCount}', style: countStyle, maxLines: 1),
        ],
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
    );

    final Widget inHandFigure = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: geometry == null
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: AnimatedFigure(
        value: kpis.inHandAmount,
        format: _formatRupees,
        style: figureStyle,
      ),
    );

    final Widget inHandTile = Semantics(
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
          borderRadius: inHandRadius,
          selectedBorderRadius: geometry == null
              ? null
              : BorderRadius.circular(
                  lerpDouble(AppShapes.large, AppShapes.medium, tMorph)!,
                ),
          selected: isSelected,
          color: baseBg,
          selectedColor: baseFg,
          onTap: onTapInHand,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
            child: geometry == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      inHandHeaderRow,
                      AppSpacings.gapXs,
                      inHandFigure,
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: inHandHeaderRow),
                      AppSpacings.gapSm,
                      Flexible(child: inHandFigure),
                    ],
                  ),
          ),
        ),
      ),
    );

    Widget bucketColumn({
      required Color dotColor,
      required String label,
      required double amount,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: AppDimensions.badgeSizeSm,
              height: AppDimensions.badgeSizeSm,
              child: Material(color: dotColor, shape: AppShapes.pill),
            ),
            AppSpacings.gapXs,
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
            style: emphasized.titleSmall?.copyWith(
              color: Money.toPaise(amount) < 0
                  ? scheme.error
                  : scheme.onSurface,
            ),
          ),
        ),
      ],
    );

    final Widget movePill = DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.secondaryContainer,
        shape: AppShapes.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingMd,
          vertical: AppDimensions.paddingXs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings.moveAction,
              style: emphasized.labelMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
              maxLines: 1,
            ),
            AppSpacings.gapXxs,
            AppIcon(
              HugeIcons.strokeRoundedArrowRight01,
              size: AppDimensions.iconXs,
              color: scheme.onSecondaryContainer,
            ),
          ],
        ),
      ),
    );

    final Widget custodyTile = Semantics(
      container: true,
      button: true,
      label: breakdownDetail,
      hint: strings.transferTooltip,
      child: ExcludeSemantics(
        child: AppGroupTile(
          key: const ValueKey('rd_hub_transfer_funds_button'),
          borderRadius: custodyRadius,
          color: scheme.raised,
          onTap: onTapCustody,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingSm,
            ),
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
                      movePill,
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
                      AppSpacings.gapSm,
                      Expanded(
                        child: bucketColumn(
                          dotColor: scheme.primary,
                          label: strings.inBank,
                          amount: custody.inBank,
                        ),
                      ),
                      if (hasCheques) ...[
                        AppSpacings.gapSm,
                        Expanded(
                          child: bucketColumn(
                            dotColor: scheme.tertiary,
                            label: t.enums.rdCustodyBucket['cheque']!,
                            amount: custody.cheques,
                          ),
                        ),
                      ],
                      AppSpacings.gapSm,
                      movePill,
                    ],
                  ),
          ),
        ),
      ),
    );

    if (geometry == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          inHandTile,
          const SizedBox(height: AppShapes.groupGap),
          custodyTile,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: inHandTile),
        if (showCustodyStrip)
          IgnorePointer(
            ignoring: detailsOpacity < _custodyHitOpacityThreshold,
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: detailsFactor,
                child: Opacity(
                  opacity: detailsOpacity,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppShapes.groupGap),
                    child: custodyTile,
                  ),
                ),
              ),
            ),
          ),
      ],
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
