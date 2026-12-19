import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installment_status_theme.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_status_pill.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// M3E uniform-tonal 2-step flipbook track (`Customer | PO`) on Monthly Hub and Passbook rows.
///
/// Colors follow System 1 (`PO` is strictly binary Grey vs Green; `Customer` carries urgency,
/// `Partial`, `Paid`, or `Receivable` `Unpaid`) with zero borders across all states.
/// Pass [customerDate] / [poDate] on Passbook rows to embed the actual dates directly inside
/// each half of the capsule (e.g. `Paid 10 Jan | PO 12 Jan`).
class RDHubStageCapsule extends StatelessWidget {
  const RDHubStageCapsule({
    super.key,
    required this.track,
    this.customerDate,
    this.poDate,
  });

  final RDHubStepTrack track;
  final String? customerDate;
  final String? poDate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final ops = t.recurringDeposits.monthlyOperations;
    final card = ops.card;
    final ledger = t.recurringDeposits.ledger;
    final statuses = ledger.statuses;
    final passbook = ledger.passbook;

    switch (track) {
      case RDHubBaselineTrack():
        return ExcludeSemantics(
          child: RDStatusPill(
            visual: RDInstallmentDisplayStatus.baseline.visual(
              scheme,
              financial: financial,
            ),
          ),
        );
      case RDHubTwoStepTrack(:final customer, :final po):
        final mutedBg = scheme.surfaceContainerHighest;
        final mutedFg = scheme.onSurfaceVariant;

        final (s1Bg, s1Fg, s1Icon, s1BaseLabel) = switch (customer) {
          RDCustomerOverdue(:final months) => (
            financial.overdue.container,
            financial.overdue.onContainer,
            HugeIcons.strokeRoundedAlert01,
            months > 1 ? card.lateMonthsShort(n: months) : statuses.overdue,
          ),
          RDCustomerDueToday() => (
            scheme.primaryContainer,
            scheme.onPrimaryContainer,
            HugeIcons.strokeRoundedTimer02,
            statuses.dueToday,
          ),
          RDCustomerUpcoming() => (
            mutedBg,
            mutedFg,
            HugeIcons.strokeRoundedCoins01,
            card.stepUnpaid,
          ),
          RDCustomerPartial() => (
            financial.partial.container,
            financial.partial.onContainer,
            HugeIcons.strokeRoundedChartRing,
            card.partialShort,
          ),
          RDCustomerReceivable() => (
            financial.receivable.container,
            financial.receivable.onContainer,
            HugeIcons.strokeRoundedCoins01,
            card.stepUnpaid,
          ),
          RDCustomerPaid() => (
            financial.settled.container,
            financial.settled.onContainer,
            HugeIcons.strokeRoundedTick02,
            card.stepPaid,
          ),
          RDCustomerStopped() => (
            mutedBg,
            mutedFg,
            HugeIcons.strokeRoundedPauseCircle,
            t.lifecycle.stoppedInstallment,
          ),
        };

        final s1Label = customerDate != null
            ? passbook.stepWithDate(step: s1BaseLabel, date: customerDate!)
            : s1BaseLabel;

        final (s2Bg, s2Fg, s2Icon) = switch (po) {
          RDPoStep.pending => (
            mutedBg,
            mutedFg,
            HugeIcons.strokeRoundedBuilding03,
          ),
          RDPoStep.deposited => (
            financial.settled.container,
            financial.settled.onContainer,
            HugeIcons.strokeRoundedTick02,
          ),
        };

        final s2Label = po == RDPoStep.deposited && poDate != null
            ? passbook.stepWithDate(step: card.stepPo, date: poDate!)
            : card.stepPo;

        const rOuter = Radius.circular(AppShapes.large);
        const rInner = Radius.circular(AppShapes.extraSmall);

        return ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: _StepChip(
                  label: s1Label,
                  icon: s1Icon,
                  background: s1Bg,
                  foreground: s1Fg,
                  borderRadius: const BorderRadius.horizontal(
                    left: rOuter,
                    right: rInner,
                  ),
                  textStyle: emphasized.labelSmall,
                ),
              ),
              const SizedBox(width: AppShapes.groupGap),
              Flexible(
                child: _StepChip(
                  label: s2Label,
                  icon: s2Icon,
                  background: s2Bg,
                  foreground: s2Fg,
                  borderRadius: const BorderRadius.horizontal(
                    left: rInner,
                    right: rOuter,
                  ),
                  textStyle: emphasized.labelSmall,
                ),
              ),
            ],
          ),
        );
    }
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.borderRadius,
    required this.textStyle,
  });

  final String label;
  final AppIconData icon;
  final Color background;
  final Color foreground;
  final BorderRadius borderRadius;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final iconSize = MediaQuery.textScalerOf(
      context,
    ).scale(AppDimensions.iconXs);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppDimensions.stepChipMinHeight,
      ),
      child: AnimatedContainer(
        duration: disableAnimations ? Duration.zero : AppMotion.effectsDuration,
        curve: AppMotion.effectsCurve,
        decoration: BoxDecoration(
          color: background,
          borderRadius: borderRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.paddingSm,
            vertical: AppDimensions.paddingXs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: iconSize, color: foreground),
              AppSpacings.gapXs,
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle?.copyWith(color: foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
