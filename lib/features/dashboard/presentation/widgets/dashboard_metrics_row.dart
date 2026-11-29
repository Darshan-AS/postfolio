import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Portfolio value hero (Active OTD Book + RD Monthly Book) paired with interactive
/// active/total book counters for Customers, RDs, and OTDs.
class DashboardMetricsRow extends StatelessWidget {
  const DashboardMetricsRow({
    super.key,
    required this.metrics,
    this.onTapOtdBook,
    this.onTapRdBook,
    this.onTapCustomers,
    this.onTapRds,
    this.onTapOtds,
  });

  final DashboardMetrics metrics;
  final VoidCallback? onTapOtdBook;
  final VoidCallback? onTapRdBook;
  final VoidCallback? onTapCustomers;
  final VoidCallback? onTapRds;
  final VoidCallback? onTapOtds;

  static const double _gap = AppDimensions.paddingSm;
  static const double _minSideBySideWidth = 280.0;
  static const double _minCountersSideBySideWidth = 300.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final largeText = AppDimensions.isLargeText(context);
    final portfolioStrings = t.dashboard.portfolio;
    final metricStrings = t.dashboard.metrics;

    final otdHero = _ValueHeroTile(
      title: portfolioStrings.activeOtdBook,
      value: metrics.activeOtdPrincipal.toCompactRupeeFormat(),
      subtitle: portfolioStrings.estMaturity(
        amount: metrics.activeOtdProjectedMaturity.toCompactRupeeFormat(),
      ),
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      onTap: onTapOtdBook,
    );

    final rdHero = _ValueHeroTile(
      title: portfolioStrings.rdMonthlyBook,
      value: metrics.activeRdMonthlyInstallment.toCompactRupeeFormat(),
      valueSuffix: portfolioStrings.perMonthSuffix,
      subtitle: portfolioStrings.committedBook(
        amount: metrics.activeRdTotalCommitted.toCompactRupeeFormat(),
      ),
      backgroundColor: scheme.secondaryContainer,
      foregroundColor: scheme.onSecondaryContainer,
      onTap: onTapRdBook,
    );

    final counters = [
      _BookCounterTile(
        title: metricStrings.customers,
        active: metrics.activeCustomers,
        total: metrics.totalCustomers,
        onTap: onTapCustomers,
      ),
      _BookCounterTile(
        title: metricStrings.rds,
        active: metrics.activeRds,
        total: metrics.totalRds,
        onTap: onTapRds,
      ),
      _BookCounterTile(
        title: metricStrings.otds,
        active: metrics.activeOtds,
        total: metrics.totalOtds,
        onTap: onTapOtds,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackHeroes =
            largeText || constraints.maxWidth < _minSideBySideWidth;
        final stackCounters =
            largeText || constraints.maxWidth < _minCountersSideBySideWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stackHeroes) ...[
              otdHero,
              const SizedBox(height: _gap),
              rdHero,
            ] else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: otdHero),
                    const SizedBox(width: _gap),
                    Expanded(child: rdHero),
                  ],
                ),
              ),
            const SizedBox(height: _gap),
            if (stackCounters)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < counters.length; i++) ...[
                    if (i > 0) const SizedBox(height: _gap),
                    counters[i],
                  ],
                ],
              )
            else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < counters.length; i++) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      Expanded(child: counters[i]),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ValueHeroTile extends StatelessWidget {
  const _ValueHeroTile({
    required this.title,
    required this.value,
    this.valueSuffix,
    required this.subtitle,
    required this.backgroundColor,
    required this.foregroundColor,
    this.onTap,
  });

  final String title;
  final String value;
  final String? valueSuffix;
  final String subtitle;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final shape = AppShapes.rounded(AppShapes.extraLarge);

    return Material(
      color: backgroundColor,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.paddingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: emphasized.titleSmall?.copyWith(
                        color: foregroundColor,
                      ),
                      maxLines: 2,
                    ),
                  ),
                  AppSpacings.gapXs,
                  AppIcon(
                    HugeIcons.strokeRoundedArrowRight01,
                    size: AppDimensions.iconSm,
                    color: foregroundColor,
                  ),
                ],
              ),
              AppSpacings.gapSm,
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text.rich(
                  TextSpan(
                    text: value,
                    style: emphasized.headlineLarge?.copyWith(
                      color: foregroundColor,
                    ),
                    children: [
                      if (valueSuffix != null)
                        TextSpan(
                          text: valueSuffix,
                          style: emphasized.labelLarge?.copyWith(
                            color: foregroundColor,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                ),
              ),
              AppSpacings.gapXs,
              Text(
                subtitle,
                style: textTheme.bodySmall?.copyWith(
                  color: foregroundColor.withValues(
                    alpha: AppDimensions.opacitySecondary,
                  ),
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookCounterTile extends StatelessWidget {
  const _BookCounterTile({
    required this.title,
    required this.active,
    required this.total,
    this.onTap,
  });

  final String title;
  final int active;
  final int total;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final shape = AppShapes.rounded(AppShapes.large);

    return Material(
      color: scheme.raised,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppDimensions.minTapTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingMd,
              vertical: AppDimensions.paddingSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                AppSpacings.gapXxs,
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text.rich(
                    TextSpan(
                      text: active.toIndianCount(),
                      style: emphasized.titleMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                      children: [
                        TextSpan(
                          text:
                              '${t.format.fractionSeparator}${total.toIndianCount()}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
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
