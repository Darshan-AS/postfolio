import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/models/closure_valuation.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/widgets/domain/valuation_card_parts.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Live closure payout & hold-to-maturity persuasion card rendered inside
/// `CloseDepositSheet` as the agent changes the closure date or reason.
class ClosurePayoutCard extends StatelessWidget {
  const ClosurePayoutCard({super.key, required this.valuation});

  final ClosureValuation valuation;

  String _ruleDescription(
    ClosureRuleKind kind, {
    double? appliedRatePercent,
    double? penaltyPercent,
  }) {
    final rules = t.lifecycle.valuation.rules;
    final rateStr = (appliedRatePercent ?? 0).toStringAsFixed(1);
    final penaltyStr = (penaltyPercent ?? 0).toStringAsFixed(0);
    return switch (kind) {
      ClosureRuleKind.maturedFull => rules.maturedFull,
      ClosureRuleKind.maturedDiscontinuedRd => rules.maturedDiscontinuedRd,
      ClosureRuleKind.rdPosaRate => rules.rdPosaRate(rate: rateStr),
      ClosureRuleKind.rdExtendedPremature => rules.rdExtendedPremature(
        rate: rateStr,
      ),
      ClosureRuleKind.rdBeforeThreeYears => rules.rdBeforeThreeYears,
      ClosureRuleKind.tdBeforeSixMonths => rules.tdBeforeSixMonths,
      ClosureRuleKind.tdFiveYearBeforeFourYears =>
        rules.tdFiveYearBeforeFourYears,
      ClosureRuleKind.tdPosaRateBeforeOneYear => rules.tdPosaRateBeforeOneYear(
        rate: rateStr,
      ),
      ClosureRuleKind.tdPosaRate => rules.tdPosaRate(rate: rateStr),
      ClosureRuleKind.tdPenaltyTwoPercent => rules.tdPenaltyTwoPercent(
        rate: rateStr,
        penalty: penaltyStr,
      ),
      ClosureRuleKind.misBeforeOneYear => rules.misBeforeOneYear,
      ClosureRuleKind.misTwoPercentDeduction => rules.misTwoPercentDeduction(
        penalty: penaltyStr,
      ),
      ClosureRuleKind.misOnePercentDeduction => rules.misOnePercentDeduction(
        penalty: penaltyStr,
      ),
      ClosureRuleKind.kvpBeforeThirtyMonths => rules.kvpBeforeThirtyMonths,
      ClosureRuleKind.kvpSurrenderEstimate => rules.kvpSurrenderEstimate(
        rate: rateStr,
      ),
      ClosureRuleKind.nscLockedUntilMaturity => rules.nscLockedUntilMaturity,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final strings = t.lifecycle.valuation;

    final Widget card = switch (valuation) {
      MaturedClosureValuation m => _ValuationCardShell(
        containerColor: scheme.primaryContainer,
        headline: ValuationHeadlineTile(
          label: strings.estimatedMaturityPayoutTitle,
          value: m.estimatedPayout,
          alignAmountStartWhenStacked: true,
        ),
        body: [
          ValuationAnimatedStatRow(
            label: strings.principalDeposited,
            value: m.principalDeposited,
            labelColor: scheme.onPrimaryContainer,
            valueStyle: emphasized.titleSmall?.copyWith(
              color: scheme.onPrimaryContainer,
            ),
          ),
          if (Money.toPaise(m.interestEarned) > 0) ...[
            AppSpacings.gapXs,
            ValuationAnimatedStatRow(
              label: strings.interestEarned,
              value: m.interestEarned,
              labelColor: scheme.onPrimaryContainer,
              valueStyle: emphasized.titleSmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
              prefix: '+ ',
            ),
          ],
          AppSpacings.gapSm,
          Text(
            _ruleDescription(m.ruleKind),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
      PrematureClosureValuation p => _buildPremature(
        context,
        p,
        containerColor: scheme.surfaceContainerHigh,
        onContainer: scheme.onSurface,
        secondaryTextColor: scheme.onSurfaceVariant,
        accentColor: financial.warning.accent,
        emphasized: emphasized,
      ),
      LockedInClosureValuation l => _ValuationCardShell(
        containerColor: scheme.secondaryContainer,
        headline: ValuationHeadlineTile(
          label: strings.fullMaturityValue,
          value: l.fullMaturityPayout,
          supportingLine: l.lockInEndsOn != null
              ? strings.lockInEndsOn(date: l.lockInEndsOn!.toAppFormat())
              : null,
          alignAmountStartWhenStacked: true,
        ),
        body: [
          ValuationAnimatedStatRow(
            label: strings.principalDeposited,
            value: l.principalDeposited,
            labelColor: scheme.onSecondaryContainer,
            valueStyle: emphasized.titleSmall?.copyWith(
              color: scheme.onSecondaryContainer,
            ),
          ),
          AppSpacings.gapSm,
          Text(
            _ruleDescription(l.ruleKind),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSecondaryContainer,
            ),
          ),
          if (l.ruleKind == ClosureRuleKind.rdBeforeThreeYears) ...[
            AppSpacings.gapXs,
            Text(
              strings.rdLockInDiscontinueHint,
              style: emphasized.labelMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
          ],
        ],
      ),
    };

    return Semantics(liveRegion: true, child: card);
  }

  Widget _buildPremature(
    BuildContext context,
    PrematureClosureValuation p, {
    required Color containerColor,
    required Color onContainer,
    required Color secondaryTextColor,
    required Color accentColor,
    required TextTheme emphasized,
  }) {
    final valueStyle = emphasized.titleSmall?.copyWith(color: onContainer);
    final strings = t.lifecycle.valuation;
    final holdLine = Money.toPaise(p.holdToMaturityGain) > 0
        ? (p.remainingMonths == 1
              ? strings.holdToMaturityGainSingle(
                  amount: p.holdToMaturityGain.toRupeeFormat(),
                )
              : strings.holdToMaturityGain(
                  amount: p.holdToMaturityGain.toRupeeFormat(),
                  months: p.remainingMonths,
                ))
        : null;

    return _ValuationCardShell(
      containerColor: containerColor,
      headline: ValuationHeadlineTile(
        label: strings.estimatedPayoutTitle,
        value: p.estimatedPayout,
        supportingLine: holdLine,
        supportingColor: accentColor,
        alignAmountStartWhenStacked: true,
      ),
      body: [
        ValuationAnimatedStatRow(
          label: strings.principalDeposited,
          value: p.principalDeposited,
          labelColor: onContainer,
          valueStyle: valueStyle,
        ),
        if (Money.toPaise(p.grossInterestEarned) > 0) ...[
          AppSpacings.gapXs,
          ValuationAnimatedStatRow(
            label: strings.interestEarned,
            value: p.grossInterestEarned,
            labelColor: onContainer,
            valueStyle: valueStyle,
            prefix: '+ ',
          ),
        ],
        if (Money.toPaise(p.principalDeduction) > 0) ...[
          AppSpacings.gapXs,
          ValuationAnimatedStatRow(
            label: strings.principalDeduction(
              percent: (p.penaltyPercent ?? 0).toStringAsFixed(0),
            ),
            value: p.principalDeduction,
            labelColor: onContainer,
            valueStyle: valueStyle,
            prefix: '- ',
          ),
        ],
        if (Money.toPaise(p.priorPayoutsRecovered) > 0) ...[
          AppSpacings.gapXs,
          ValuationAnimatedStatRow(
            label: strings.priorPayoutsAdjusted,
            value: p.priorPayoutsRecovered,
            labelColor: onContainer,
            valueStyle: valueStyle,
            prefix: '- ',
          ),
        ],
        AppSpacings.gapXs,
        ValuationAnimatedStatRow(
          label: strings.holdToMaturityTitle(
            date: p.maturityDate.toAppFormat(),
          ),
          value: p.fullMaturityPayout,
          labelColor: onContainer,
          valueStyle: valueStyle,
        ),
        AppSpacings.gapSm,
        Text(
          _ruleDescription(
            p.ruleKind,
            appliedRatePercent: p.appliedRatePercent,
            penaltyPercent: p.penaltyPercent,
          ),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: secondaryTextColor),
        ),
        AppSpacings.gapXxs,
        Text(
          strings.estimateDisclaimer,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: secondaryTextColor),
        ),
      ],
    );
  }
}

class _ValuationCardShell extends StatelessWidget {
  const _ValuationCardShell({
    required this.containerColor,
    required this.headline,
    required this.body,
  });

  final Color containerColor;
  final Widget headline;
  final List<Widget> body;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: containerColor,
      shape: AppShapes.rounded(AppShapes.extraLarge),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            headline,
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.paddingLg,
                vertical: AppDimensions.paddingMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
