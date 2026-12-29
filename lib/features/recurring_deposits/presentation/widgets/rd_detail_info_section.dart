import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/domain/deposit_extensions_section.dart';
import 'package:postfolio/core/widgets/domain/deposit_lifecycle_section.dart';
import 'package:postfolio/core/widgets/domain/nominees_detail_section.dart';
import 'package:postfolio/core/widgets/domain/wealth_accumulation_grid.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

class RDDetailInfoSection extends ConsumerWidget {
  const RDDetailInfoSection({
    super.key,
    required this.deposit,
    required this.resolvedCustomerName,
    this.heroTag,
  });

  final RecurringDeposit deposit;
  final String resolvedCustomerName;
  final Object? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final fields = t.recurringDeposits.fields;
    final rateLabel = fields.ratePercent(
      rate: deposit.interestRate.toStringAsFixed(2),
    );
    final lifecycleSection = DepositLifecycleSection(
      isClosed: deposit.isClosed,
      isDiscontinued: deposit.isDiscontinued,
      discontinuedAt: deposit.discontinuedAt,
      closedAt: deposit.closedAt,
      closureReason: deposit.closureReason,
      closureNotes: deposit.closureNotes,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailStatRow(
          children: [
            DetailAmountCard(
              title: t.recurringDeposits.fields.installmentAmount,
              amount: deposit.installmentAmount,
              backgroundColor: theme.colorScheme.secondaryContainer,
              textColor: theme.colorScheme.onSecondaryContainer,
              heroTag: heroTag,
            ),
            DetailStatCard(
              title: t.recurringDeposits.fields.interestRate,
              value: rateLabel,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              textColor: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
        AppSpacings.gapLg,
        switch (deposit.projection) {
          WealthAccumulation(
            :final totalInvested,
            :final maturityAmount,
            :final totalInterestEarned,
          ) =>
            WealthAccumulationGrid(
              totalInvested: totalInvested,
              projectedInterest: totalInterestEarned,
              maturityAmount: maturityAmount,
            ),
          IncomeGeneration() => const SizedBox.shrink(),
        },
        AppSpacings.gapLg,
        DetailSection(
          title: t.recurringDeposits.sections.investmentDetails,
          children: [
            DetailItem(
              icon: const AppIcon(
                HugeIcons.strokeRoundedCalendar01,
                size: AppDimensions.iconMd,
              ),
              label: t.recurringDeposits.fields.termYears,
              value: fields.termDisplay(
                years: deposit.termYears.toString(),
                months: deposit.termMonths.toString(),
              ),
            ),
          ],
        ),
        AppSpacings.gapLg,
        DetailSection(
          title: t.recurringDeposits.sections.timeline,
          children: [
            DetailItem(
              icon: const AppIcon(
                HugeIcons.strokeRoundedCalendar02,
                size: AppDimensions.iconMd,
              ),
              label: t.recurringDeposits.fields.startDate,
              value: deposit.startDate.toAppFormat(),
            ),
            DetailItem(
              icon: const AppIcon(
                HugeIcons.strokeRoundedCalendar03,
                size: AppDimensions.iconMd,
              ),
              label: t.recurringDeposits.fields.maturityDate,
              value: deposit.maturityDate.toAppFormat(),
            ),
          ],
        ),
        AppSpacings.gapLg,
        DetailSection(
          title: t.recurringDeposits.sections.accountInformation,
          children: [
            if (deposit.accountNo != null && deposit.accountNo!.isNotEmpty)
              DetailItem(
                icon: const AppIcon(
                  HugeIcons.strokeRoundedTicket01,
                  size: AppDimensions.iconMd,
                ),
                label: t.recurringDeposits.fields.accountNo,
                value: deposit.accountNo,
                copyValue: deposit.accountNo,
              ),
            DetailItem(
              icon: const AppIcon(
                HugeIcons.strokeRoundedTag01,
                size: AppDimensions.iconMd,
              ),
              label: t.recurringDeposits.fields.serialNo,
              value: deposit.serialNo,
              copyValue: deposit.serialNo,
              hideIfNull: true,
            ),
            DetailItem(
              icon: const AppIcon(
                HugeIcons.strokeRoundedNote,
                size: AppDimensions.iconMd,
              ),
              label: t.recurringDeposits.fields.notes,
              value: deposit.notes,
              hideIfNull: true,
            ),
            DetailItem(
              icon: const AppIcon(
                HugeIcons.strokeRoundedUser,
                size: AppDimensions.iconMd,
              ),
              label: t.recurringDeposits.fields.customerId,
              value: resolvedCustomerName,
              onTap: () =>
                  CustomerDetailRoute(deposit.customerId).push(context),
            ),
          ],
        ),
        if (deposit.extensions.isNotEmpty) ...[
          AppSpacings.gapLg,
          DepositExtensionsSection(
            extensions: deposit.extensions,
            onRemoveExtension: deposit.isActive
                ? (extension) => ref
                      .read(recurringDepositsControllerProvider.notifier)
                      .deleteDepositExtension(deposit.id, extension.id)
                : null,
          ),
        ],
        if (lifecycleSection.hasMetadata) ...[
          AppSpacings.gapLg,
          lifecycleSection,
        ],
        if (deposit.nominees.isNotEmpty) ...[
          AppSpacings.gapLg,
          NomineesDetailSection(nominees: deposit.nominees),
        ],
      ],
    );
  }
}

/// Shows maturity date or relative urgency countdown for a discontinued RD in the detail
/// header so maturity urgency remains visible alongside the `Discontinued` status badge.
class RDMaturityUrgencyLine extends StatelessWidget {
  const RDMaturityUrgencyLine({
    super.key,
    required this.deposit,
    required this.now,
  });

  final RecurringDeposit deposit;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final urgency = deposit.maturityUrgencyAt(now);
    final relativeText = deposit.maturityRelativeTimeAt(now);
    final date = deposit.maturityDate.toAppFormat();

    final (label, color) = switch (urgency) {
      MaturityUrgency.matured => (
        relativeText.isNotEmpty ? relativeText : t.common.maturedOn(date: date),
        financial.overdue.onContainer,
      ),
      MaturityUrgency.maturingSoon => (
        relativeText.isNotEmpty ? relativeText : t.common.maturesOn(date: date),
        financial.warning.onContainer,
      ),
      _ => (t.common.maturesOn(date: date), scheme.onSurfaceVariant),
    };

    return Text(
      label,
      style: AppTypography.emphasizedOf(context).bodyMedium
          ?.copyWith(color: color),
    );
  }
}
