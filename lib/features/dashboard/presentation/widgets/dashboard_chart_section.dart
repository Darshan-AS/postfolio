import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/layout/progressive_fade.dart';
import 'package:postfolio/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

enum ChartAggregation { count, amount }

/// Upgraded Indian Financial Year "New Business" card: current FY headline + YoY delta,
/// unified scheme/product filter row, amount/count toggle, and tap-to-drill-down bar chart.
class DashboardChartSection extends HookConsumerWidget {
  const DashboardChartSection({super.key});

  static const EdgeInsets _cardInsets = EdgeInsets.symmetric(
    horizontal: AppDimensions.paddingLg,
  );

  /// Axis labels stop growing at this text scale. The plot has a fixed size, so larger tick
  /// labels would collide with each other; the bar tooltip carries the exact figures.
  static const double _maxAxisTextScale = AppDimensions.largeTextScale;

  static String _scopeLabel(DashboardChartScope scope) => switch (scope) {
    DashboardChartScope.otd => t.dashboard.chart.otd,
    DashboardChartScope.rd => t.dashboard.chart.rd,
    DashboardChartScope.td ||
    DashboardChartScope.mis ||
    DashboardChartScope.nsc ||
    DashboardChartScope.kvp => scope.oneTimeScheme!.shortName,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aggregationState = useState<ChartAggregation>(
      ChartAggregation.amount,
    );
    final aggregation = aggregationState.value;

    final chartData = ref.watch(dashboardChartSeriesProvider);
    final currentScope = ref.watch(dashboardChartScopeControllerProvider);
    final selectedYear = ref.watch(dashboardChartSelectedYearProvider);
    final fySummary = ref.watch(dashboardFySummaryProvider);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final largeText = AppDimensions.isLargeText(context);
    final chartStrings = t.dashboard.chart;

    var title = chartStrings.newBusiness;
    if (selectedYear != null) {
      final startStr = selectedYear.toString().substring(2);
      final endStr = (selectedYear + 1).toString().substring(2);
      title = chartStrings.newBusinessForFy(start: startStr, end: endStr);
    }

    final isMonthlyFlow = currentScope == DashboardChartScope.rd;
    final amountSuffix = isMonthlyFlow
        ? t.dashboard.portfolio.perMonthSuffix
        : '';
    final headlineValue = aggregation == ChartAggregation.amount
        ? '${fySummary.currentFyAmount.toCompactRupeeFormat()}$amountSuffix'
        : t.common.countWithLabel(
            label: fySummary.currentFyCount.toIndianCount(),
            count: fySummary.currentFyCount,
          );

    String? deltaText;
    var deltaPositive = true;
    if (aggregation == ChartAggregation.amount) {
      final pct = fySummary.amountDeltaPercent;
      if (pct != null) {
        deltaPositive = pct >= 0;
        final sign = pct >= 0 ? '+' : '';
        deltaText = chartStrings.vsPreviousFy(
          delta: '$sign${pct.toStringAsFixed(1)}%',
          fy: fySummary.previousFyLabel,
        );
      }
    } else if (fySummary.previousFyCount > 0 || fySummary.currentFyCount > 0) {
      final diff = fySummary.countDelta;
      deltaPositive = diff >= 0;
      final sign = diff >= 0 ? '+' : '-';
      deltaText = chartStrings.vsPreviousFy(
        delta: '$sign${diff.abs().toIndianCount()}',
        fy: fySummary.previousFyLabel,
      );
    }

    final deltaPalette = deltaPositive ? financial.settled : financial.warning;

    final headerInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: emphasized.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        AppSpacings.gapXxs,
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppDimensions.paddingSm,
          runSpacing: AppDimensions.paddingXs,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                headlineValue,
                style: emphasized.headlineSmall?.copyWith(
                  color: scheme.onSurface,
                ),
                maxLines: 1,
              ),
            ),
            if (deltaText != null)
              Material(
                color: deltaPalette.container,
                shape: AppShapes.pill,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.paddingSm,
                    vertical: AppDimensions.paddingXxs,
                  ),
                  child: Text(
                    deltaText,
                    style: emphasized.labelSmall?.copyWith(
                      color: deltaPalette.onContainer,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
          ],
        ),
      ],
    );

    final aggregationSwitch = AppButtonGroup<ChartAggregation>(
      expand: false,
      segments: [
        AppSegment(
          value: ChartAggregation.amount,
          icon: HugeIcons.strokeRoundedRupee,
          tooltip: t.dashboard.byAmount,
        ),
        AppSegment(
          value: ChartAggregation.count,
          icon: HugeIcons.strokeRoundedHashtag,
          tooltip: t.dashboard.byCount,
        ),
      ],
      selected: aggregation,
      onChanged: (value) => aggregationState.value = value,
    );

    final Widget drillUp = selectedYear == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: _cardInsets.copyWith(top: AppDimensions.paddingXs),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.tonal(
                label: t.dashboard.backToYears,
                icon: HugeIcons.strokeRoundedArrowLeft01,
                onPressed: () {
                  ref
                      .read(dashboardChartSelectedYearProvider.notifier)
                      .setYear(null);
                },
              ),
            ),
          );

    return Material(
      color: scheme.raised,
      shape: AppShapes.rounded(AppShapes.extraLarge),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: _cardInsets,
              child: largeText
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        headerInfo,
                        AppSpacings.gapSm,
                        aggregationSwitch,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: headerInfo),
                        AppSpacings.gapSm,
                        aggregationSwitch,
                      ],
                    ),
            ),
            if (disableAnimations)
              drillUp
            else
              AnimatedSize(
                duration: AppMotion.effectsSlowDuration,
                curve: AppMotion.effectsSlowCurve,
                alignment: AlignmentDirectional.topStart,
                child: drillUp,
              ),
            AppSpacings.gapXs,
            // Unified single-row scope selector (OTD | RD | TD | MIS | NSC | KVP).
            HorizontalEdgeFade(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: _cardInsets,
                child: AppButtonGroup<DashboardChartScope>(
                  expand: false,
                  segments: [
                    for (final scope in DashboardChartScope.values)
                      AppSegment(value: scope, label: _scopeLabel(scope)),
                  ],
                  selected: currentScope,
                  onChanged: (scope) => ref
                      .read(dashboardChartScopeControllerProvider.notifier)
                      .setScope(scope),
                ),
              ),
            ),
            AppSpacings.gapXs,
            Padding(
              padding: _cardInsets,
              child: Text(
                selectedYear == null
                    ? chartStrings.tapBarHint
                    : chartStrings.monthlyBreakdown,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Padding(
              padding: _cardInsets,
              child: LayoutBuilder(
                builder: (context, constraints) => SizedBox(
                  height:
                      constraints.maxWidth >= AppDimensions.minWideChartWidth
                      ? AppDimensions.chartHeightWide
                      : AppDimensions.chartHeight,
                  child: chartData.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                HugeIcons.strokeRoundedAnalytics01,
                                size: AppDimensions.iconLg,
                                color: scheme.onSurfaceVariant,
                              ),
                              AppSpacings.gapSm,
                              Text(
                                t.dashboard.noDataForFilter,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : _buildBarChart(
                          context,
                          ref,
                          chartData,
                          aggregation,
                          selectedYear,
                          fySummary.currentFyStart,
                          animate: !disableAnimations,
                          isMonthlyFlow: isMonthlyFlow,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarChart(
    BuildContext context,
    WidgetRef ref,
    List<ChartDataPoint> data,
    ChartAggregation aggregation,
    int? selectedYear,
    int currentFyStart, {
    required bool animate,
    required bool isMonthlyFlow,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final axisTextScale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, _maxAxisTextScale);
    final mutedBarColor =
        Color.lerp(colorScheme.primary, colorScheme.raised, 0.55) ??
        colorScheme.primaryContainer;

    double maxY = 0;
    for (final dp in data) {
      final value = aggregation == ChartAggregation.amount
          ? dp.amount
          : dp.count.toDouble();
      if (value > maxY) maxY = value;
    }

    if (maxY == 0) maxY = 10;

    final chart = BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        barTouchData: BarTouchData(
          enabled: true,
          touchCallback: (FlTouchEvent event, barTouchResponse) {
            if (selectedYear == null &&
                event is FlTapUpEvent &&
                barTouchResponse?.spot != null) {
              final index = barTouchResponse!.spot!.touchedBarGroupIndex;
              if (index >= 0 && index < data.length) {
                final yearId = data[index].id;
                ref
                    .read(dashboardChartSelectedYearProvider.notifier)
                    .setYear(yearId);
              }
            }
          },
          touchTooltipData: BarTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            tooltipBorderRadius: BorderRadius.circular(AppShapes.small),
            getTooltipColor: (group) => colorScheme.inverseSurface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final dp = data[groupIndex];
              final amountSuffix = isMonthlyFlow
                  ? t.dashboard.portfolio.perMonthSuffix
                  : '';
              final valueStr = aggregation == ChartAggregation.amount
                  ? '${dp.amount.toRupeeFormat()}$amountSuffix'
                  : t.common.countWithLabel(
                      label: dp.count.toIndianCount(),
                      count: dp.count,
                    );
              return BarTooltipItem(
                '${dp.label}\n$valueStr',
                AppTypography.emphasizedOf(context).labelLarge!
                    .copyWith(color: colorScheme.onInverseSurface),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize:
                  AppDimensions.chartXAxisReservedSize +
                  AppDimensions.chartXAxisSlantedExtraSpace,
              getTitlesWidget: (double value, TitleMeta meta) {
                if (value.toInt() >= 0 && value.toInt() < data.length) {
                  final dp = data[value.toInt()];
                  final isCurrent =
                      selectedYear == null && dp.id == currentFyStart;
                  return SideTitleWidget(
                    meta: meta,
                    space: AppDimensions.paddingLg,
                    angle: -math.pi / 4,
                    child: Text(
                      dp.label,
                      style:
                          (isCurrent
                                  ? AppTypography.emphasizedOf(context)
                                        .labelSmall
                                  : textTheme.labelSmall)
                              ?.copyWith(
                                fontSize: AppDimensions.fontXs,
                                color: isCurrent
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                              ),
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize:
                  AppDimensions.chartYAxisReservedSize * axisTextScale,
              getTitlesWidget: (double value, TitleMeta meta) {
                if (value == 0 || value == maxY) {
                  return const SizedBox.shrink();
                }

                String label;
                if (aggregation == ChartAggregation.amount) {
                  label = NumberFormat.compactCurrency(
                    locale: AppConstants.defaultLocale,
                    symbol: t.format.currencySymbol,
                    decimalDigits: 0,
                  ).format(value);
                } else {
                  label = value.toInt().toString();
                }

                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    label,
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                  ),
                );
              },
            ),
          ),
          topTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: AppDimensions.chartTooltipReservedHeight,
              getTitlesWidget: (double value, TitleMeta meta) {
                return const SizedBox.shrink();
              },
            ),
          ),
          rightTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: AppDimensions.paddingMd,
              getTitlesWidget: (double value, TitleMeta meta) {
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 4 == 0 ? 1 : maxY / 4,
          getDrawingHorizontalLine: (value) => FlLine(
            color: colorScheme.outlineVariant,
            strokeWidth: AppDimensions.borderSm,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(data.length, (index) {
          final dp = data[index];
          final value = aggregation == ChartAggregation.amount
              ? dp.amount
              : dp.count.toDouble();
          final isHighlighted = selectedYear != null || dp.id == currentFyStart;

          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: value,
                color: isHighlighted ? colorScheme.primary : mutedBarColor,
                width: AppDimensions.chartBarWidth,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppShapes.small),
                ),
              ),
            ],
          );
        }),
      ),
      duration: animate ? AppMotion.effectsSlowDuration : Duration.zero,
      curve: AppMotion.effectsSlowCurve,
    );

    return ClipRect(
      key: ValueKey(aggregation),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxAxisTextScale,
        child: chart,
      ),
    );
  }
}
