import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/domain/valuation_card_parts.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// The live projection under a deposit form: a tonal hero card whose figures follow the
/// form as it is filled in.
///
/// Three blocks, set apart by spacing and tone instead of divider lines: what goes in and
/// what it earns, the total on its own lighter tile as the largest figure, and the dates.
/// Every amount ends on the card's right edge.
class InvestmentProjectionCard extends StatelessWidget {
  final InvestmentProjection? projection;

  const InvestmentProjectionCard({super.key, this.projection});

  /// The card's padding around the total tile. The rows add [_rowInset] to it, which is
  /// also the tile's own padding, so labels and amounts line up down both edges.
  static const double _tileInset = AppDimensions.paddingSm;
  static const double _rowInset = AppDimensions.paddingLg;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final proj = projection;

    if (proj == null) {
      return const SizedBox.shrink();
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final onCard = scheme.onPrimaryContainer;
    final valueStyle = emphasized.titleMedium?.copyWith(color: onCard);

    Widget fadeIn(Widget child, {bool slide = false}) {
      if (disableAnimations) return child;
      final faded = child.animate().fade(
        duration: AppMotion.effectsDuration,
        curve: AppMotion.effectsCurve,
      );
      return slide
          ? faded.moveY(
              begin: AppMotion.slideDistance / 2,
              end: 0,
              duration: AppMotion.spatialFastDuration,
              curve: AppMotion.spatialFastCurve,
            )
          : faded;
    }

    Widget amountRow(String label, double value, {String prefix = ''}) =>
        ValuationAnimatedStatRow(
          label: label,
          value: value,
          labelColor: onCard,
          valueStyle: valueStyle,
          prefix: prefix,
        );

    final ({String label, double value}) total = switch (proj) {
      WealthAccumulation w => (
        label: t.projection.estimatedMaturity,
        value: w.maturityAmount,
      ),
      IncomeGeneration i => (
        label: t.projection.totalReturn,
        value: i.totalInvested + i.totalInterestEarned,
      ),
    };

    final card = Padding(
      padding: const EdgeInsets.only(top: AppDimensions.paddingLg),
      child: Material(
        color: scheme.primaryContainer,
        shape: AppShapes.rounded(AppShapes.extraLarge),
        child: Padding(
          padding: const EdgeInsets.all(_tileInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // What goes in and what it earns.
              Padding(
                padding: const EdgeInsets.all(_rowInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t.projection.title,
                      style: emphasized.titleMedium?.copyWith(color: onCard),
                    ),
                    AppSpacings.gapMd,
                    amountRow(t.projection.totalInvested, proj.totalInvested),
                    AppSpacings.gapSm,
                    amountRow(
                      t.projection.totalInterestEarned,
                      proj.totalInterestEarned,
                      prefix: '+ ',
                    ),
                    if (proj case final IncomeGeneration i) ...[
                      AppSpacings.gapSm,
                      fadeIn(
                        amountRow(
                          t.projection.payout(
                            frequency: i.payoutFrequency.displayName,
                          ),
                          i.periodicPayoutAmount,
                        ),
                        slide: true,
                      ),
                    ],
                  ],
                ),
              ),
              // The total.
              ValuationHeadlineTile(label: total.label, value: total.value),
              // When it is paid.
              Padding(
                padding: const EdgeInsets.all(_rowInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (proj case final IncomeGeneration i) ...[
                      amountRow(
                        t.projection.estimatedMaturity,
                        i.maturityAmount,
                      ),
                      AppSpacings.gapSm,
                    ],
                    ValuationKeyValueRow(
                      label: t.projection.maturityDate,
                      labelColor: onCard,
                      valueChild: Text(
                        proj.maturityDate.toAppFormat(),
                        style: valueStyle,
                      ),
                    ),
                    if (proj.note case final String note)
                      ...switch (proj) {
                        WealthAccumulation() => [
                          AppSpacings.gapSm,
                          fadeIn(
                            ValuationKeyValueRow(
                              label: t.projection.doublesIn,
                              labelColor: onCard,
                              valueChild: Text(note, style: valueStyle),
                            ),
                          ),
                        ],
                        IncomeGeneration() => [
                          AppSpacings.gapMd,
                          fadeIn(
                            Text(
                              note,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: onCard,
                                    fontStyle: FontStyle.italic,
                                  ),
                            ),
                          ),
                        ],
                      },
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return disableAnimations
        ? card
        : card
              .animate()
              .fade(
                duration: AppMotion.effectsDuration,
                curve: AppMotion.effectsCurve,
              )
              .moveY(
                begin: AppMotion.slideDistance / 2,
                end: 0,
                duration: AppMotion.spatialFastDuration,
                curve: AppMotion.spatialFastCurve,
              );
  }
}
