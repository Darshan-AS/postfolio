part of '../rd_hub_header.dart';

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
