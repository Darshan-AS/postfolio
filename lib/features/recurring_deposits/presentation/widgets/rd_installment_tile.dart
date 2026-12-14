import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_hub_capsule.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installment_status_theme.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// One passbook line:
/// * Row 1: `<Month> (#N)` on the left, clean deposit/due amount on the right.
/// * Row 2: left-aligned 2-step `RDHubStageCapsule` (`Paid <date> | PO <date>`, matching
///   the Monthly Hub) on the left, and `Bal ₹X` (when deposited at PO) or `Due <date>`
///   (when undeposited) on the right.
///
/// Purely declarative — every number comes from [installment]. Tapping opens the month
/// inspector sheet; per-month PO actions live in the PO strip because deposits are sequential.
class RDInstallmentTile extends StatelessWidget {
  final RDInstallment installment;
  final DateTime now;
  final VoidCallback? onTap;

  /// Where this month sits among the rows of its group.
  final AppGroupPosition position;

  const RDInstallmentTile({
    super.key,
    required this.installment,
    required this.now,
    this.onTap,
    this.position = AppGroupPosition.single,
  });

  /// Share of the row the amount may take before it starts to shrink.
  static const double _amountMaxWidthFraction = 0.6;

  static String _formatPassbookDate(DateTime date, DateTime referenceMonth) =>
      date.year == referenceMonth.year
      ? date.toDayMonthFormat()
      : date.toAppFormat();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final passbook = t.recurringDeposits.ledger.passbook;
    final inst = installment;
    final status = inst.displayStatusAt(now);
    final visual = status.visual(scheme, financial: financial);
    final stacked = AppDimensions.isLargeText(context);

    // Reserve the 4dp left stripe strictly for actionable/exception states so settled
    // passbook history stays calm and scannable.
    final Color? leftAccent = switch (status) {
      RDInstallmentDisplayStatus.overdue ||
      RDInstallmentDisplayStatus.collectedPendingPo ||
      RDInstallmentDisplayStatus.partiallyPaid ||
      RDInstallmentDisplayStatus.paidFromPocket => status.accent(
        scheme,
        financial: financial,
      ),
      RDInstallmentDisplayStatus.settled ||
      RDInstallmentDisplayStatus.baseline ||
      RDInstallmentDisplayStatus.dueToday ||
      RDInstallmentDisplayStatus.upcoming ||
      RDInstallmentDisplayStatus.stopped => null,
    };

    final String amountLabel;
    final Color amountColor;
    if (inst.isOpeningBaseline) {
      amountLabel = inst.installmentAmount.toRupeeFormat();
      amountColor = scheme.onSurfaceVariant;
    } else if (inst.isPaidFromPocket) {
      amountLabel = passbook.owes(
        amount: inst.outstandingAmount.toRupeeFormat(),
      );
      amountColor = visual.foreground;
    } else if (inst.isCustomerSettled) {
      // Show principal so running-balance arithmetic stays transparent; any default fee
      // is noted separately in the caption below.
      amountLabel = inst.installmentAmount.toRupeeFormat();
      amountColor = status == RDInstallmentDisplayStatus.settled
          ? visual.foreground
          : scheme.onSurface;
    } else if (inst.isPartiallyPaid) {
      amountLabel = passbook.amountPartial(
        paid: inst.customerPaidAmount.toRupeeFormat(),
        due: inst.dueAmount.toRupeeFormat(),
      );
      amountColor = visual.foreground;
    } else if (inst.customerFeeDue > 0) {
      amountLabel = passbook.amountWithFee(
        amount: inst.dueAmount.toRupeeFormat(),
        fee: inst.customerFeeDue.toRupeeFormat(),
      );
      amountColor = status == RDInstallmentDisplayStatus.overdue
          ? visual.foreground
          : scheme.onSurface;
    } else {
      amountLabel = inst.dueAmount.toRupeeFormat();
      amountColor = switch (status) {
        RDInstallmentDisplayStatus.overdue => visual.foreground,
        RDInstallmentDisplayStatus.upcoming ||
        RDInstallmentDisplayStatus.stopped => scheme.onSurfaceVariant,
        _ => scheme.onSurface,
      };
    }

    final customerDate = !inst.isOpeningBaseline && inst.customerPaidOn != null
        ? _formatPassbookDate(inst.customerPaidOn!, inst.installmentDate)
        : null;
    final poDate = !inst.isOpeningBaseline && inst.isPoDeposited
        ? _formatPassbookDate(inst.poDepositedOn!, inst.installmentDate)
        : null;

    final captions = <String>[
      if (inst.isCustomerSettled &&
          !inst.isOpeningBaseline &&
          inst.customerFeeDue > 0)
        passbook.feePaidCaption(amount: inst.customerFeeDue.toRupeeFormat()),
      if (inst.absorbedFee > 0)
        passbook.feeAbsorbed(amount: inst.absorbedFee.toRupeeFormat()),
      if (inst.agentDelayCost > 0)
        passbook.agentDelay(amount: inst.agentDelayCost.toRupeeFormat()),
    ];

    final month = Text(inst.fullMonthYearLabel, style: emphasized.bodyLarge);
    // Amounts never wrap or truncate: the figure shrinks to the room it has.
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: stacked
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Text(
        amountLabel,
        maxLines: 1,
        style: emphasized.bodyLarge?.copyWith(color: amountColor),
      ),
    );
    final capsule = RDHubStageCapsule(
      track: inst.stepTrackAt(now),
      customerDate: customerDate,
      poDate: poDate,
    );
    final runningBalance = inst.poRunningBalance;
    final trailingMeta = runningBalance != null
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: stacked
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: Text(
              passbook.balanceShort(amount: runningBalance.toRupeeFormat()),
              maxLines: 1,
              style: emphasized.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        : Text(
            passbook.dueOn(date: inst.dueDate.toDayMonthFormat()),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          );

    return AppGroupTile(
      position: position,
      onTap: onTap,
      child: Stack(
        children: [
          if (leftAccent != null)
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: AppDimensions.borderLg,
              child: ColoredBox(color: leftAccent),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingMd,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (stacked) ...[
                  month,
                  amount,
                ] else
                  LayoutBuilder(
                    builder: (context, rowConstraints) {
                      final maxAmountWidth = rowConstraints.maxWidth.isFinite
                          ? rowConstraints.maxWidth * _amountMaxWidthFraction
                          : double.infinity;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: month),
                          AppSpacings.gapSm,
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: maxAmountWidth,
                            ),
                            child: amount,
                          ),
                        ],
                      );
                    },
                  ),
                AppSpacings.gapSm,
                // Left-aligned 2-step capsule (matching Monthly Hub), with running balance
                // or due date on the right; wraps cleanly when both do not fit side by side.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppDimensions.paddingSm,
                  runSpacing: AppDimensions.paddingXs,
                  children: [capsule, trailingMeta],
                ),
                for (final caption in captions) ...[
                  AppSpacings.gapXs,
                  Text(
                    caption,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
