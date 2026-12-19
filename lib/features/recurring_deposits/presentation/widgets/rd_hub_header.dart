import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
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

/// Scroll-away header of the Monthly Hub:
/// 1. Hero `In hand` (`✓ | ○`) live float card with proportional Cash / UPI / Bank / Cheque bar.
/// 2. 2×2 M3E grouped live cluster (`Due`, `Overdue`, `Receivable`, `Settled`).
/// 3. Connected `‹ MMM yyyy › | Paid to PO` monthly counter strip.
///
/// Rebuilds only on KPI / month / status-filter changes — never on a search keystroke.
/// Stepping `Paid to PO` months only rebuilds `_PaidToPoStrip`, never the 5 Live KPIs.
class RDHubHeader extends ConsumerWidget {
  const RDHubHeader({super.key});

  static const int _expandedHeroFlex = 5;
  static const int _expandedClusterFlex = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(
      monthlyOperationItemsProvider.select((a) => a.isLoading && !a.hasValue),
    );
    final largeText = RDHubLayout.isLargeText(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide =
            !largeText &&
            constraints.maxWidth >= AppDimensions.breakpointExpanded;
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.pageMargin,
          ),
          child: Skeletonizer(
            enabled: isLoading,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSpacings.gapSm,
                if (sideBySide)
                  const IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: _expandedHeroFlex,
                          child: _HeroInHandCard(),
                        ),
                        AppSpacings.gapSm,
                        Expanded(
                          flex: _expandedClusterFlex,
                          child: _LiveCluster(),
                        ),
                      ],
                    ),
                  )
                else
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeroInHandCard(),
                      AppSpacings.gapSm,
                      _LiveCluster(),
                    ],
                  ),
                AppSpacings.gapSm,
                const _PaidToPoStrip(),
                AppSpacings.gapSm,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Live global Hero `In hand` card (`✓ | ○`): single tap target with a 4-color proportional
/// bar and display-only Cash / UPI / Bank / Cheque legend.
class _HeroInHandCard extends ConsumerWidget {
  const _HeroInHandCard();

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
          borderRadius: BorderRadius.circular(AppShapes.extraLarge),
          selected: isSelected,
          color: baseBg,
          selectedColor: baseFg,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.paddingLg),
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
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: AnimatedFigure(
                        value: kpis.inHandAmount,
                        format: _formatRupees,
                        style: emphasized.headlineSmall?.copyWith(color: fg),
                      ),
                    ),
                  ],
                ),
                AppSpacings.gapSm,
                if (buckets.isEmpty)
                  Text(
                    strings.nothingToDeposit,
                    style: theme.textTheme.labelMedium?.copyWith(color: fg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppShapes.extraSmall,
                        ),
                        child: SizedBox(
                          height: AppDimensions.progressBarThin,
                          child: Row(
                            children: [
                              for (var i = 0; i < buckets.length; i++) ...[
                                if (i > 0)
                                  const SizedBox(width: AppShapes.groupGap),
                                Expanded(
                                  flex: Money.toPaise(buckets[i].amount),
                                  child: ColoredBox(color: buckets[i].color),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 2×2 M3E grouped live cluster (`Due`, `Overdue`, `Receivable`, `Settled`).
/// Stacks to a 1-column grouped list at `AppDimensions.isLargeText`.
class _LiveCluster extends ConsumerWidget {
  const _LiveCluster();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;
    final largeText = RDHubLayout.isLargeText(context);

    final kpis = ref.watch(monthlyOperationsKpiProvider);
    final statusFilter = ref.watch(
      rDHubFiltersProvider.select((s) => s.status),
    );
    final filters = ref.read(rDHubFiltersProvider.notifier);

    void toggle(RDMonthlyFilter filter) {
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

    final dueTile = _ClusterMetricTile(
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
      borderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.first)
          : AppShapes.gridCell(topStart: true),
      isSelected: statusFilter == RDMonthlyFilter.due,
      onTap: () => toggle(RDMonthlyFilter.due),
      hint: strings.filterHint(label: strings.due),
    );

    final overdueTile = _ClusterMetricTile(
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
      borderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.middle)
          : AppShapes.gridCell(topEnd: true),
      isSelected: statusFilter == RDMonthlyFilter.overdue,
      onTap: () => toggle(RDMonthlyFilter.overdue),
      hint: strings.filterHint(label: strings.overdue),
    );

    final receivableTile = _ClusterMetricTile(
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
      borderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.middle)
          : AppShapes.gridCell(bottomStart: true),
      isSelected: statusFilter == RDMonthlyFilter.receivable,
      onTap: () => toggle(RDMonthlyFilter.receivable),
      hint: strings.filterHint(label: strings.receivable),
    );

    final settledTile = _SettledClusterTile(
      settledCount: kpis.settledCount,
      totalCount: kpis.totalCollectingCount,
      colors: activeOrMuted(
        kpis.settledCount > 0,
        background: financial.settled.container,
        foreground: financial.settled.onContainer,
      ),
      borderRadius: largeText
          ? AppShapes.groupRadius(AppGroupPosition.last)
          : AppShapes.gridCell(bottomEnd: true),
      isSelected: statusFilter == RDMonthlyFilter.settled,
      onTap: () => toggle(RDMonthlyFilter.settled),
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
  final String amount;
  final double figureValue;
  final int count;
  final String caption;
  final ({Color background, Color foreground}) colors;
  final BorderRadiusGeometry borderRadius;
  final bool isSelected;
  final VoidCallback onTap;
  final String hint;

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
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.recurringDeposits.monthlyOperations.kpis;
    final fg = isSelected ? colors.background : colors.foreground;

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
          selected: isSelected,
          color: colors.background,
          selectedColor: colors.foreground,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingMd,
            ),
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
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AnimatedFigure(
                    value: figureValue,
                    format: _formatRupees,
                    style: emphasized.titleLarge?.copyWith(color: fg),
                  ),
                ),
                AppSpacings.gapXxs,
                Text(
                  caption,
                  style: theme.textTheme.labelMedium?.copyWith(color: fg),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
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

  const _SettledClusterTile({
    required this.settledCount,
    required this.totalCount,
    required this.colors,
    required this.borderRadius,
    required this.isSelected,
    required this.onTap,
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
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingMd,
            ),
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
                    Text(
                      percentText,
                      style: theme.textTheme.labelMedium?.copyWith(color: fg),
                      maxLines: 1,
                    ),
                  ],
                ),
                AppSpacings.gapSm,
                AppLinearProgress(
                  value: ratio,
                  wavy: false,
                  color: fg,
                  trackColor: fg.withValues(
                    alpha: AppDimensions.opacityHairline,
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
