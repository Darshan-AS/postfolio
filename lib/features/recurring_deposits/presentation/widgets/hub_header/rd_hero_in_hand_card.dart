part of '../rd_hub_header.dart';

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
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          child: Text(
                                            bucket.label,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(color: fg),
                                          ),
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
