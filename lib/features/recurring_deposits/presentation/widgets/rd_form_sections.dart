import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/forms/app_duration_input.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/features/customers/presentation/widgets/customer_selection_field.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/hooks/use_recurring_deposit_form.dart';
import 'package:postfolio/i18n/strings.g.dart';

class RDAccountInfoFormSection extends StatelessWidget {
  const RDAccountInfoFormSection({
    super.key,
    required this.selectedCustomerId,
    required this.serialNoController,
    required this.accountNoController,
    required this.notesController,
  });

  final ValueNotifier<String?> selectedCustomerId;
  final TextEditingController serialNoController;
  final TextEditingController accountNoController;
  final TextEditingController notesController;

  @override
  Widget build(BuildContext context) {
    final stacked = AppDimensions.isLargeText(context);
    return FormSection(
      title: t.recurringDeposits.sections.accountInformation,
      children: [
        CustomerSelectionField(
          initialCustomerId: selectedCustomerId.value,
          onCustomerSelected: (customer) {
            selectedCustomerId.value = customer?.id;
          },
        ),
        AppSpacings.gapLg,
        AppFormRow(
          left: AppTextField(
            controller: serialNoController,
            labelText: t.recurringDeposits.fields.serialNo,
            prefixIcon: stacked
                ? const AppIcon(
                    HugeIcons.strokeRoundedTag01,
                    size: AppDimensions.iconMd,
                  )
                : null,
            autocorrect: false,
            textInputAction: TextInputAction.next,
          ),
          right: AppTextField(
            controller: accountNoController,
            labelText: t.recurringDeposits.fields.accountNo,
            prefixIcon: stacked
                ? const AppIcon(
                    HugeIcons.strokeRoundedTicket01,
                    size: AppDimensions.iconMd,
                  )
                : null,
            autocorrect: false,
            validator: RecurringDeposit.validateAccountNo,
            textInputAction: TextInputAction.next,
          ),
        ),
        AppSpacings.gapLg,
        AppTextField(
          controller: notesController,
          labelText: t.recurringDeposits.fields.notes,
          hintText: t.recurringDeposits.fields.notesHint,
          prefixIcon: const AppIcon(
            HugeIcons.strokeRoundedNote,
            size: AppDimensions.iconMd,
          ),
          inputFormatters: [
            LengthLimitingTextInputFormatter(BaseDeposit.maxNoteLength),
          ],
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
        ),
      ],
    );
  }
}

class RDLockedFinancialTermsSection extends StatelessWidget {
  const RDLockedFinancialTermsSection({
    super.key,
    required this.deposit,
    required this.projection,
  });

  final RecurringDeposit deposit;
  final InvestmentProjection projection;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailSectionTitle(t.recurringDeposits.sections.lockedFinancialTerms),
        AppGroup(
          children: [
            DetailItem(
              label: t.recurringDeposits.fields.installmentAmount,
              value: [
                deposit.installmentAmount.toRupeeFormat(),
                t.recurringDeposits.fields.ratePercent(
                  rate: deposit.interestRate.toStringAsFixed(2),
                ),
                t.common.duration.yearAbbreviation(
                  n: deposit.effectiveTermMonths % 12 == 0
                      ? deposit.effectiveTermMonths ~/ 12
                      : deposit.termYears,
                ),
              ].join(t.format.bulletSeparator),
              icon: const AppIcon(HugeIcons.strokeRoundedCoins01),
            ),
            DetailItem(
              label: t.recurringDeposits.fields.startDate,
              value: [
                deposit.startDate.toAppFormat(),
                t.common.maturesOn(date: projection.maturityDate.toAppFormat()),
              ].join(t.format.bulletSeparator),
              icon: const AppIcon(HugeIcons.strokeRoundedCalendar01),
            ),
            if (deposit.initialPaidInstallments > 0 ||
                deposit.openingReceivable > 0)
              DetailItem(
                label: t.recurringDeposits.fields.initialPaidInstallments,
                value: [
                  if (deposit.initialPaidInstallments > 0)
                    t.recurringDeposits.fields.initialPaidThrough(
                      count: deposit.initialPaidInstallments.toString(),
                      month: RDScheduleFactory.installmentDateFor(
                        deposit.startDate,
                        deposit.initialPaidInstallments,
                      ).toShortMonthYearFormat(),
                    ),
                  if (deposit.openingReceivable > 0)
                    '${t.recurringDeposits.fields.openingReceivable}: ${deposit.openingReceivable.toRupeeFormat()}',
                ].join(t.format.bulletSeparator),
                icon: const AppIcon(HugeIcons.strokeRoundedCheckmarkCircle02),
              ),
          ],
        ),
        AppSpacings.gapSm,
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.paddingLg,
          ),
          child: Row(
            children: [
              AppIcon(
                HugeIcons.strokeRoundedLockKey,
                size: AppDimensions.iconSm,
                color: scheme.onSurfaceVariant,
              ),
              AppSpacings.gapSm,
              Expanded(
                child: Text(
                  t.recurringDeposits.fields.financialTermsLocked,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class RDInvestmentDetailsFormSection extends StatelessWidget {
  const RDInvestmentDetailsFormSection({
    super.key,
    required this.selectedScheme,
    required this.selectedTermYears,
    required this.selectedTermMonths,
    required this.installmentAmountController,
    required this.interestRateController,
    required this.startDate,
    required this.startDateController,
    required this.showOnboarding,
    required this.state,
    this.isExtensionLocked = false,
  });

  final ValueNotifier<RecurringSchemeType> selectedScheme;
  final ValueNotifier<int> selectedTermYears;
  final ValueNotifier<int> selectedTermMonths;
  final TextEditingController installmentAmountController;
  final TextEditingController interestRateController;
  final ValueNotifier<DateTime> startDate;
  final TextEditingController startDateController;
  final ValueNotifier<bool> showOnboarding;
  final RecurringDepositFormState state;
  final bool isExtensionLocked;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final stacked = AppDimensions.isLargeText(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final onboardingFields = showOnboarding.value
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSpacings.gapMd,
              AppTextField(
                controller: state.initialPaidInstallmentsController,
                labelText: t.recurringDeposits.fields.initialPaidInstallments,
                prefixIcon: const AppIcon(
                  HugeIcons.strokeRoundedCheckmarkCircle02,
                  size: AppDimensions.iconMd,
                ),
                autocorrect: false,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  MaxNumericInputFormatter(
                    max:
                        (selectedTermYears.value * 12 +
                                selectedTermMonths.value +
                                state.extraCollectingMonths)
                            .toDouble(),
                    maxDecimals: 0,
                  ),
                ],
                validator: (val) =>
                    RecurringDeposit.validateInitialPaidInstallments(
                      val,
                      selectedTermYears.value,
                      selectedTermMonths.value,
                      extraCollectingMonths: state.extraCollectingMonths,
                    ),
                textInputAction: TextInputAction.next,
              ),
              if (state.initialPaidPreview != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppDimensions.paddingLg,
                    end: AppDimensions.paddingLg,
                    top: AppDimensions.paddingXs,
                  ),
                  child: Text(
                    state.initialPaidPreview!,
                    style: emphasized.bodySmall?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
              FormFieldSupportingText(
                t.recurringDeposits.fields.initialPaidInstallmentsHelper,
              ),
              AppSpacings.gapLg,
              AppTextField(
                controller: state.openingReceivableController,
                labelText: t.recurringDeposits.fields.openingReceivable,
                prefixIcon: const AppIcon(
                  HugeIcons.strokeRoundedWallet02,
                  size: AppDimensions.iconMd,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: RecurringDeposit.validateOpeningReceivable,
                textInputAction: TextInputAction.next,
              ),
              FormFieldSupportingText(
                t.recurringDeposits.fields.openingReceivableHelper,
              ),
            ],
          )
        : const SizedBox.shrink();

    return FormSection(
      title: t.recurringDeposits.sections.investmentDetails,
      children: [
        AppTextField(
          controller: installmentAmountController,
          labelText: t.recurringDeposits.fields.installmentAmount,
          prefixText: '${t.format.currencySymbol} ',
          style: emphasized.headlineMedium?.copyWith(color: scheme.onSurface),
          prefixStyle: emphasized.titleLarge?.copyWith(color: scheme.primary),
          isRequired: true,
          keyboardType: TextInputType.number,
          inputFormatters: [state.amountFormatter],
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return t.errors.requiredField(
                field: t.recurringDeposits.fields.installmentAmount,
              );
            }
            return RecurringDeposit.validateAmount(
              state.amountFormatter.getUnformattedValue().toDouble(),
              t.recurringDeposits.fields.installmentAmount,
            );
          },
          textInputAction: TextInputAction.next,
        ),
        if (state.amountInWords.isNotEmpty)
          FormFieldSupportingText(
            t.common.amountInWords(amount: state.amountInWords),
            isEcho: true,
          ),
        AppSpacings.gapLg,
        AppFormRow(
          left: AppDateField(
            controller: startDateController,
            labelText: t.recurringDeposits.fields.startDate,
            isRequired: true,
            enabled: !isExtensionLocked,
            showPrefixIcon: stacked,
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: startDate.value,
                firstDate: DateTime(AppConstants.firstStartYear),
                lastDate: DateTime(AppConstants.lastDatePickerYear),
              );
              if (picked != null && context.mounted) {
                state.onStartDateChanged(picked);
              }
            },
          ),
          right: AppTextField(
            controller: interestRateController,
            labelText: t.recurringDeposits.fields.interestRate,
            suffixText: '%',
            prefixIcon: stacked
                ? const AppIcon(
                    HugeIcons.strokeRoundedPercent,
                    size: AppDimensions.iconMd,
                  )
                : null,
            isRequired: true,
            autocorrect: false,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [
              MaxNumericInputFormatter(max: 50, maxDecimals: 2),
            ],
            validator: (val) => RecurringDeposit.validateInterestRate(
              double.tryParse(val ?? ''),
              t.recurringDeposits.fields.interestRate,
            ),
            textInputAction: TextInputAction.next,
          ),
        ),
        AppSpacings.gapLg,
        AppDurationInput(
          tenureInputType: selectedScheme.value.tenureInputType,
          allowedTenuresInYears: selectedScheme.value.allowedTenuresInYears,
          selectedYears: selectedTermYears.value,
          selectedMonths: selectedTermMonths.value,
          enabled: !isExtensionLocked,
          onChanged: (years, months) {
            selectedTermYears.value = years;
            selectedTermMonths.value = months;
          },
        ),
        if (isExtensionLocked) ...[
          AppSpacings.gapXs,
          FormFieldSupportingText(t.lifecycle.extensions.rdBaseTermsLocked),
        ],
        AppSpacings.gapMd,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.text(
            label: t.recurringDeposits.fields.existingAccountDetails,
            icon: showOnboarding.value
                ? HugeIcons.strokeRoundedArrowUp01
                : HugeIcons.strokeRoundedArrowDown01,
            flushStart: true,
            onPressed: () => showOnboarding.value = !showOnboarding.value,
          ),
        ),
        if (!showOnboarding.value)
          FormFieldSupportingText(
            t.recurringDeposits.fields.existingAccountDetailsHint,
          ),
        disableAnimations
            ? onboardingFields
            : AnimatedSize(
                duration: AppMotion.effectsSlowDuration,
                curve: AppMotion.effectsSlowCurve,
                alignment: Alignment.topCenter,
                clipBehavior: Clip.hardEdge,
                child: onboardingFields,
              ),
      ],
    );
  }
}
