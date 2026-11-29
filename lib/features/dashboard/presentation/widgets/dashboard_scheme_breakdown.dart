import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/domain/deposit_list_tile.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Proportional One-Time Deposit scheme allocation card: a segmented bar backed by a
/// 2x2 expressive tonal grid (collapsing cleanly at large text scales).
class DashboardSchemeBreakdown extends StatelessWidget {
  const DashboardSchemeBreakdown({
    super.key,
    required this.metrics,
    this.onSchemeTap,
  });

  final DashboardMetrics metrics;
  final ValueChanged<OneTimeSchemeType>? onSchemeTap;

  static const double _barHeight = 10.0;
  static const double _barGap = AppShapes.groupGap;
  static const double _gridGap = AppDimensions.paddingSm;
  static const double _minTwoColumnWidth = 280.0;

  static Color _segmentColor(
    OneTimeSchemeType scheme,
    ColorScheme colors,
    AppFinancialColors financial,
  ) => switch (scheme) {
    OneTimeSchemeType.timeDeposit => colors.primary,
    OneTimeSchemeType.monthlyIncomeScheme => financial.receivable.accent,
    OneTimeSchemeType.kisanVikasPatra => financial.inHand.accent,
    OneTimeSchemeType.nationalSavingsCertificate => financial.settled.accent,
  };

  @override
  Widget build(BuildContext context) {
    final allocations = metrics.schemeAllocations;
    if (allocations.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final largeText = AppDimensions.isLargeText(context);
    final strings = t.dashboard.schemeMix;

    final activeAllocations = [
      for (final item in allocations)
        if (item.activePrincipal > 0) item,
    ];

    return Material(
      color: colors.raised,
      shape: AppShapes.rounded(AppShapes.extraLarge),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.title,
                    style: emphasized.titleMedium?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                AppSpacings.gapSm,
                Text(
                  strings.schemeCount(count: allocations.length),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (activeAllocations.isNotEmpty) ...[
              AppSpacings.gapSm,
              ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.extraExtraLarge),
                child: SizedBox(
                  height: _barHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < activeAllocations.length; i++) ...[
                        if (i > 0) const SizedBox(width: _barGap),
                        Expanded(
                          flex: math.max(
                            1,
                            activeAllocations[i].sharePercent.round(),
                          ),
                          child: ColoredBox(
                            color: _segmentColor(
                              activeAllocations[i].scheme,
                              colors,
                              financial,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            AppSpacings.gapSm,
            LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    (largeText || constraints.maxWidth < _minTwoColumnWidth)
                    ? 1
                    : 2;

                final tiles = [
                  for (final item in allocations)
                    _SchemeGridTile(
                      allocation: item,
                      accentColor: _segmentColor(
                        item.scheme,
                        colors,
                        financial,
                      ),
                      onTap: onSchemeTap == null
                          ? null
                          : () => onSchemeTap!(item.scheme),
                    ),
                ];

                if (columns == 1) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < tiles.length; i++) ...[
                        if (i > 0) const SizedBox(height: _gridGap),
                        tiles[i],
                      ],
                    ],
                  );
                }

                return Column(
                  children: [
                    for (var start = 0; start < tiles.length; start += 2) ...[
                      if (start > 0) const SizedBox(height: _gridGap),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: tiles[start]),
                            const SizedBox(width: _gridGap),
                            if (start + 1 < tiles.length)
                              Expanded(child: tiles[start + 1])
                            else
                              const Expanded(child: SizedBox.shrink()),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SchemeGridTile extends StatelessWidget {
  const _SchemeGridTile({
    required this.allocation,
    required this.accentColor,
    this.onTap,
  });

  final DashboardSchemeAllocation allocation;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.dashboard.schemeMix;
    final shape = AppShapes.rounded(AppShapes.large);
    final shareLabel = strings.sharePercent(
      percent: allocation.sharePercent.round(),
    );

    return Material(
      color: colors.inset,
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
            child: Row(
              children: [
                AppShapeAvatar(
                  shape: allocation.scheme.avatarShape,
                  size: AppDimensions.iconLg,
                  backgroundColor: colors.raised,
                  foregroundColor: accentColor,
                  child: Padding(
                    padding: const EdgeInsets.all(AppDimensions.paddingXxs),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        allocation.scheme.shortName,
                        style: emphasized.labelMedium?.copyWith(
                          color: accentColor,
                        ),
                      ),
                    ),
                  ),
                ),
                AppSpacings.gapSm,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                allocation.activePrincipal
                                    .toCompactRupeeFormat(),
                                style: emphasized.titleSmall?.copyWith(
                                  color: colors.onSurface,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                          AppSpacings.gapXs,
                          Text(
                            shareLabel,
                            style: emphasized.labelSmall?.copyWith(
                              color: accentColor,
                            ),
                            maxLines: 1,
                          ),
                        ],
                      ),
                      AppSpacings.gapXxs,
                      Text(
                        strings.activeOfTotal(
                          active: allocation.activeCount,
                          total: allocation.totalCount,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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
