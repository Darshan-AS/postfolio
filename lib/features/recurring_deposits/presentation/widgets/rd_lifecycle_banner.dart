import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_payment_bottom_sheets.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Calm tonal banner displayed in RD Passbook and Transactions tabs when an RD is
/// `closed` (read-only notice + Reopen), `discontinued` (maturity tracking notice +
/// Settle Receivable / Revive / Close actions), or active but extended without monthly
/// deposits (calm info notice explaining exclusion from Monthly Hub).
class RDLifecycleBanner extends ConsumerWidget {
  const RDLifecycleBanner({
    super.key,
    required this.deposit,
    this.receivableAmount = 0.0,
    this.isBusy = false,
  });

  final RecurringDeposit deposit;
  final double receivableAmount;
  final bool isBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (deposit.status) {
      RecurringDepositStatus.active when !deposit.isCollectingMonthly =>
        _ExtendedWithoutDepositsBanner(deposit: deposit),
      RecurringDepositStatus.active => const SizedBox.shrink(),
      RecurringDepositStatus.closed => _ClosedBanner(
        deposit: deposit,
        isBusy: isBusy,
      ),
      RecurringDepositStatus.discontinued => _DiscontinuedBanner(
        deposit: deposit,
        receivableAmount: receivableAmount,
        isBusy: isBusy,
      ),
    };
  }
}

class _ExtendedWithoutDepositsBanner extends StatelessWidget {
  const _ExtendedWithoutDepositsBanner({required this.deposit});

  final RecurringDeposit deposit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final banners = t.lifecycle.banners;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.secondaryContainer,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIcon(
              HugeIcons.strokeRoundedInformationCircle,
              size: AppDimensions.iconMd,
              color: scheme.onSecondaryContainer,
            ),
            AppSpacings.gapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    banners.extendedWithoutDepositsTitle(
                      maturityDate: deposit.maturityDate.toAppFormat(),
                    ),
                    style: emphasized.titleSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  AppSpacings.gapXxs,
                  Text(
                    banners.extendedWithoutDepositsSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClosedBanner extends ConsumerWidget {
  const _ClosedBanner({required this.deposit, required this.isBusy});

  final RecurringDeposit deposit;
  final bool isBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final banners = t.lifecycle.banners;

    final String title;
    if (deposit.closedAt != null && deposit.closureReason != null) {
      title = banners.closedTitle(
        date: deposit.closedAt!.toAppFormat(),
        reason: deposit.closureReason!.displayName,
      );
    } else if (deposit.closedAt != null) {
      title = banners.closedTitleDateOnly(
        date: deposit.closedAt!.toAppFormat(),
      );
    } else {
      title = banners.closedTitleNoDate;
    }

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHighest,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(
                  HugeIcons.strokeRoundedCheckmarkBadge01,
                  size: AppDimensions.iconMd,
                  color: scheme.onSurfaceVariant,
                ),
                AppSpacings.gapMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: emphasized.titleSmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      AppSpacings.gapXxs,
                      Text(
                        banners.closedSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppSpacings.gapMd,
            Wrap(
              spacing: AppDimensions.paddingSm,
              runSpacing: AppDimensions.paddingSm,
              children: [
                AppButton.tonal(
                  label: t.common.reopen,
                  icon: HugeIcons.strokeRoundedArrowTurnBackward,
                  onPressed: isBusy
                      ? null
                      : () => confirmReopenRecurringDeposit(
                          context,
                          ref,
                          deposit,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscontinuedBanner extends ConsumerWidget {
  const _DiscontinuedBanner({
    required this.deposit,
    required this.receivableAmount,
    required this.isBusy,
  });

  final RecurringDeposit deposit;
  final double receivableAmount;
  final bool isBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final banners = t.lifecycle.banners;
    final maturityFormatted = deposit.maturityDate.toAppFormat();
    final hasReceivable = Money.toPaise(receivableAmount) > 0;

    final title = deposit.discontinuedAt != null
        ? banners.discontinuedWithDate(
            date: deposit.discontinuedAt!.toAppFormat(),
            maturityDate: maturityFormatted,
          )
        : banners.discontinuedTitle(maturityDate: maturityFormatted);

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: financial.warning.container,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(
                  HugeIcons.strokeRoundedPause,
                  size: AppDimensions.iconMd,
                  color: financial.warning.onContainer,
                ),
                AppSpacings.gapMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: emphasized.titleSmall?.copyWith(
                          color: financial.warning.onContainer,
                        ),
                      ),
                      AppSpacings.gapXxs,
                      Text(
                        banners.discontinuedSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: financial.warning.onContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AppSpacings.gapMd,
            Wrap(
              spacing: AppDimensions.paddingSm,
              runSpacing: AppDimensions.paddingSm,
              children: [
                if (hasReceivable)
                  AppButton(
                    label: banners.settleReceivable(
                      amount: receivableAmount.toRupeeFormat(),
                    ),
                    icon: HugeIcons.strokeRoundedCoins01,
                    onPressed: isBusy
                        ? null
                        : () => showRDLogPaymentSheet(
                            context,
                            rdId: deposit.id,
                            initialAmount: receivableAmount,
                          ),
                  ),
                AppButton.tonal(
                  label: t.lifecycle.revive,
                  icon: HugeIcons.strokeRoundedPlay,
                  onPressed: isBusy
                      ? null
                      : () => confirmReviveRecurringDeposit(
                          context,
                          ref,
                          deposit,
                        ),
                ),
                AppButton.outlined(
                  label: t.common.close,
                  icon: HugeIcons.strokeRoundedCheckmarkBadge01,
                  onPressed: isBusy
                      ? null
                      : () => showCloseRecurringDepositSheet(
                          context,
                          ref,
                          deposit,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
