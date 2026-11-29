import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/features/dashboard/domain/dashboard_models.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Compact current-month RD collection progress card linking straight into Monthly Hub.
class DashboardRdProgressCard extends StatelessWidget {
  const DashboardRdProgressCard({
    super.key,
    required this.progress,
    required this.onOpenHub,
  });

  final DashboardRdProgress progress;
  final VoidCallback onOpenHub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final largeText = AppDimensions.isLargeText(context);
    final strings = t.dashboard.rdPulse;

    final monthLabel = DateFormat(
      'MMM yyyy',
      resolvedDateLocale(),
    ).format(progress.month);
    final allSettled =
        progress.totalCount > 0 && progress.settledCount == progress.totalCount;

    final progressColor = allSettled
        ? financial.settled.accent
        : scheme.primary;
    final percentBg = allSettled
        ? financial.settled.container
        : scheme.primaryContainer;
    final percentFg = allSettled
        ? financial.settled.onContainer
        : scheme.onPrimaryContainer;

    final headerInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          strings.title(month: monthLabel),
          style: emphasized.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        AppSpacings.gapXs,
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppDimensions.paddingSm,
          runSpacing: AppDimensions.paddingXs,
          children: [
            Text(
              strings.settledOf(
                settled: progress.settledCount,
                total: progress.totalCount,
              ),
              style: emphasized.titleLarge?.copyWith(color: scheme.onSurface),
            ),
            Material(
              color: percentBg,
              shape: AppShapes.pill,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.paddingSm,
                  vertical: AppDimensions.paddingXxs,
                ),
                child: Text(
                  strings.percentSettled(percent: progress.progressPercent),
                  style: emphasized.labelMedium?.copyWith(color: percentFg),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final openHubButton = AppButton.tonal(
      label: strings.openHub,
      onPressed: onOpenHub,
    );

    final cueWidgets = <Widget>[];
    if (allSettled) {
      cueWidgets.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              HugeIcons.strokeRoundedCheckmarkCircle02,
              size: AppDimensions.iconSm,
              color: financial.settled.accent,
            ),
            AppSpacings.gapXs,
            Flexible(
              child: Text(
                strings.allSettled,
                style: emphasized.labelMedium?.copyWith(
                  color: financial.settled.onContainer,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      if (progress.inHandAmount > 0) {
        cueWidgets.add(
          Text(
            strings.inHand(
              amount: progress.inHandAmount.toCompactRupeeFormat(),
            ),
            style: emphasized.labelMedium?.copyWith(
              color: financial.inHand.accent,
            ),
          ),
        );
      }
      if (progress.overdueCount > 0) {
        cueWidgets.add(
          Text(
            strings.overdue(count: progress.overdueCount),
            style: emphasized.labelMedium?.copyWith(
              color: financial.overdue.accent,
            ),
          ),
        );
      }
    }

    return Material(
      color: scheme.raised,
      shape: AppShapes.rounded(AppShapes.extraLarge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenHub,
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.paddingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (largeText) ...[
                headerInfo,
                AppSpacings.gapSm,
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: openHubButton,
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: headerInfo),
                    AppSpacings.gapSm,
                    openHubButton,
                  ],
                ),
              if (largeText) AppSpacings.gapMd else AppSpacings.gapSm,
              AppLinearProgress(
                value: progress.progress,
                wavy: false,
                color: progressColor,
                trackColor: scheme.inset,
                semanticsLabel: strings.settledOf(
                  settled: progress.settledCount,
                  total: progress.totalCount,
                ),
              ),
              if (cueWidgets.isNotEmpty) ...[
                AppSpacings.gapSm,
                Wrap(
                  spacing: AppDimensions.paddingMd,
                  runSpacing: AppDimensions.paddingXs,
                  children: cueWidgets,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
