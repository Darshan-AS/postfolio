import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/animated_figure.dart';

/// Shared key-value row for live projection, extension, and closure payout cards.
///
/// Stacks cleanly at large text (`> 1.3x`) and scales down wide amounts so
/// rupee figures are never clipped with an ellipsis.
class ValuationKeyValueRow extends StatelessWidget {
  const ValuationKeyValueRow({
    super.key,
    required this.label,
    required this.labelColor,
    required this.valueChild,
  });

  final String label;
  final Color labelColor;
  final Widget valueChild;

  @override
  Widget build(BuildContext context) {
    final labelText = Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(color: labelColor),
    );

    if (AppDimensions.isLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          labelText,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: valueChild,
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxValueWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth * 0.55
            : double.infinity;
        return Row(
          children: [
            Expanded(child: labelText),
            AppSpacings.gapSm,
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxValueWidth),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: valueChild,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Animated rupee figure row built on [ValuationKeyValueRow].
class ValuationAnimatedStatRow extends StatelessWidget {
  const ValuationAnimatedStatRow({
    super.key,
    required this.label,
    required this.value,
    required this.labelColor,
    this.valueStyle,
    this.prefix = '',
  });

  final String label;
  final double value;
  final Color labelColor;
  final TextStyle? valueStyle;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return ValuationKeyValueRow(
      label: label,
      labelColor: labelColor,
      valueChild: AnimatedFigure(
        value: value,
        format: (v) => '$prefix${v.toRupeeFormat()}',
        style: valueStyle,
      ),
    );
  }
}

/// Concentric lighter headline tile inside a tonal valuation card.
class ValuationHeadlineTile extends StatelessWidget {
  const ValuationHeadlineTile({
    super.key,
    required this.label,
    required this.value,
    this.supportingLine,
    this.supportingColor,
    this.alignAmountStartWhenStacked = false,
  });

  final String label;
  final double value;
  final String? supportingLine;
  final Color? supportingColor;
  final bool alignAmountStartWhenStacked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLargeText = AppDimensions.isLargeText(context);

    final labelText = Text(
      label,
      style: theme.textTheme.labelLarge?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    );
    Widget buildAmount({required AlignmentGeometry alignment}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: AnimatedFigure(
        value: value,
        format: (v) => v.toRupeeFormat(),
        style: AppTypography.emphasizedOf(
          context,
        ).headlineMedium?.copyWith(color: scheme.onSurface),
      ),
    );

    return Material(
      color: scheme.raised,
      shape: AppShapes.rounded(AppShapes.largeIncreased),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingLg,
          vertical: AppDimensions.paddingMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final inline =
                    constraints.maxWidth >= AppDimensions.breakpointTablet &&
                    !isLargeText;
                return inline
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: labelText),
                          AppSpacings.gapSm,
                          Flexible(
                            child: buildAmount(
                              alignment: AlignmentDirectional.centerEnd,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          labelText,
                          AppSpacings.gapXs,
                          buildAmount(
                            alignment: alignAmountStartWhenStacked
                                ? AlignmentDirectional.centerStart
                                : AlignmentDirectional.centerEnd,
                          ),
                        ],
                      );
              },
            ),
            if (supportingLine != null) ...[
              AppSpacings.gapXs,
              Text(
                supportingLine!,
                style: AppTypography.emphasizedOf(context).labelMedium
                    ?.copyWith(
                      color: supportingColor ?? scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
