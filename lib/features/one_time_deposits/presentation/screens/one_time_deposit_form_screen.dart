import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/enums/deposit_status.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/customers/presentation/widgets/customer_selection_field.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/domain/deposit_list_tile.dart';
import 'package:postfolio/core/widgets/domain/nominees_input_section.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/feedback/unsaved_changes_pop_scope.dart';
import 'package:postfolio/core/widgets/forms/app_clipboard_suggestion.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/core/widgets/layout/entity_list_tile.dart';
import 'package:postfolio/core/widgets/layout/form_app_bar.dart';
import 'package:postfolio/core/widgets/layout/form_screen_body.dart';
import 'package:postfolio/core/widgets/forms/app_duration_input.dart';
import 'package:postfolio/core/widgets/domain/investment_projection_card.dart';
import 'package:postfolio/core/models/investment_projection.dart';

import 'package:postfolio/features/one_time_deposits/presentation/hooks/use_one_time_deposit_form.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class OneTimeDepositFormScreen extends ConsumerWidget {
  final String? depositId;
  final String? initialCustomerId;

  const OneTimeDepositFormScreen({
    super.key,
    this.depositId,
    this.initialCustomerId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (depositId == null) {
      return _OneTimeDepositForm(initialCustomerId: initialCustomerId);
    }
    return AsyncSingleEntityBuilder<OneTimeDeposit>(
      state: ref.watch(oneTimeDepositByIdProvider(depositId!)),
      notFoundMessage: t.oneTimeDeposits.depositNotFound,
      onRetry: () => ref.invalidate(oneTimeDepositByIdProvider(depositId!)),
      builder: (deposit) => _OneTimeDepositForm(
        existingDeposit: deposit,
        initialCustomerId: initialCustomerId,
      ),
    );
  }
}

class _OneTimeDepositForm extends HookConsumerWidget {
  final OneTimeDeposit? existingDeposit;
  final String? initialCustomerId;

  const _OneTimeDepositForm({this.existingDeposit, this.initialCustomerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = useOneTimeDepositForm(
      context: context,
      ref: ref,
      deposit: existingDeposit,
      initialCustomerId: initialCustomerId,
    );
    final isDirty = useIsFormDirty(
      [
        state.selectedCustomerId,
        state.accountNoController,
        state.selectedStatus,
        state.selectedScheme,
        state.selectedTermYears,
        state.selectedTermMonths,
        state.principalAmountController,
        state.interestRateController,
        state.startDate,
        state.nominees,
      ],
      () => [
        state.selectedCustomerId.value ?? '',
        state.accountNoController.text,
        state.selectedStatus.value.name,
        state.selectedScheme.value.name,
        state.selectedTermYears.value.toString(),
        state.selectedTermMonths.value.toString(),
        state.principalAmountController.text,
        state.interestRateController.text,
        state.startDate.value.toIso8601String(),
        state.nominees.value.toString(),
      ].join('\u0000'),
    );

    final editDeposit = existingDeposit;
    final editCustomerName = editDeposit == null
        ? null
        : (editDeposit.customerName?.isNotEmpty ?? false)
        ? editDeposit.customerName!
        : ref.watch(customerByIdProvider(editDeposit.customerId)).value?.name;

    final accountNoFocusNode = useFocusNode();

    return UnsavedChangesPopScope(
      isDirty: isDirty && !state.isSaving.value,
      child: Scaffold(
        appBar: FormAppBar(
          title: state.isUpdating
              ? t.oneTimeDeposits.editDeposit
              : t.oneTimeDeposits.newDeposit,
        ),
        body: FormScreenBody(
          isSaving: state.isSaving.value,
          submitLabel: state.isUpdating
              ? t.common.saveChanges
              : t.oneTimeDeposits.createDeposit,
          isEnabled: !state.isUpdating || isDirty,
          showUnsavedHint: state.isUpdating && isDirty,
          onSave: state.save,
          child: Form(
            key: state.formKey,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pageMargin,
                AppDimensions.paddingSm,
                AppDimensions.pageMargin,
                AppDimensions.paddingLg,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppDimensions.maxFormWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (editDeposit != null) ...[
                        EntityListTile(
                          leadingText: editDeposit.schemeType.shortName,
                          leadingSubtext: editDeposit.schemeTermLabel,
                          leadingShape: editDeposit.schemeType.avatarShape,
                          title:
                              editCustomerName ??
                              editDeposit.schemeType.displayName,
                          subtitle: Text(
                            [
                              if (editDeposit.accountNo?.trim().isNotEmpty ??
                                  false)
                                editDeposit.accountNo!.trim(),
                              editDeposit.status.displayName,
                            ].join(t.format.bulletSeparator),
                          ),
                        ),
                        AppSpacings.gapLg,
                      ],
                      _buildAccountInformation(
                        selectedCustomerId: state.selectedCustomerId,
                        accountNoController: state.accountNoController,
                        accountNoFocusNode: accountNoFocusNode,
                        selectedStatus: state.selectedStatus,
                      ),
                      AppSpacings.gapLg,
                      _buildInvestmentDetails(
                        context,
                        selectedScheme: state.selectedScheme,
                        selectedTermYears: state.selectedTermYears,
                        selectedTermMonths: state.selectedTermMonths,
                        principalAmountController:
                            state.principalAmountController,
                        interestRateController: state.interestRateController,
                        startDate: state.startDate,
                        startDateController: state.startDateController,
                        projection: state.projection,
                        state: state,
                      ),
                      InvestmentProjectionCard(projection: state.projection),
                      AppSpacings.gapLg,
                      NomineesInputSection(
                        nominees: state.nominees.value,
                        onChanged: (newNominees) {
                          state.nominees.value = newNominees;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buildAccountInformation({
  required ValueNotifier<String?> selectedCustomerId,
  required TextEditingController accountNoController,
  required FocusNode accountNoFocusNode,
  required ValueNotifier<DepositStatus> selectedStatus,
}) {
  return FormSection(
    title: t.oneTimeDeposits.sections.accountInformation,
    children: [
      CustomerSelectionField(
        initialCustomerId: selectedCustomerId.value,
        onCustomerSelected: (customer) {
          selectedCustomerId.value = customer?.id;
        },
      ),
      AppSpacings.gapLg,
      AppTextField(
        controller: accountNoController,
        focusNode: accountNoFocusNode,
        labelText: t.oneTimeDeposits.fields.accountNo,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedTicket01,
          size: AppDimensions.iconMd,
        ),
        autocorrect: false,
        validator: OneTimeDeposit.validateAccountNo,
        textInputAction: TextInputAction.next,
      ),
      AppClipboardSuggestion(
        focusNode: accountNoFocusNode,
        controller: accountNoController,
        predicate: (text) => RegExp(r'^[0-9]{8,20}$').hasMatch(text),
        onApply: (val) => accountNoController.text = val,
      ),
      AppSpacings.gapLg,
      AppSegmentedButtonField<DepositStatus>(
        value: selectedStatus.value,
        labelText: t.oneTimeDeposits.fields.status,
        segments: DepositStatus.values
            .map(
              (status) => AppSegment(value: status, label: status.displayName),
            )
            .toList(),
        onChanged: (status) {
          selectedStatus.value = status;
        },
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedActivity01,
          size: AppDimensions.iconMd,
        ),
      ),
    ],
  );
}

Widget _buildInvestmentDetails(
  BuildContext context, {
  required ValueNotifier<OneTimeSchemeType> selectedScheme,
  required ValueNotifier<int> selectedTermYears,
  required ValueNotifier<int> selectedTermMonths,
  required TextEditingController principalAmountController,
  required TextEditingController interestRateController,
  required ValueNotifier<DateTime> startDate,
  required TextEditingController startDateController,
  required InvestmentProjection projection,
  required OneTimeDepositFormState state,
}) {
  final scheme = Theme.of(context).colorScheme;
  final emphasized = AppTypography.emphasizedOf(context);
  final stacked = AppDimensions.isLargeText(context);

  return FormSection(
    title: t.oneTimeDeposits.sections.investmentDetails,
    children: [
      AppSegmentedButtonField<OneTimeSchemeType>(
        value: selectedScheme.value,
        labelText: t.oneTimeDeposits.fields.schemeType,
        segments: OneTimeSchemeType.values
            .map((s) => AppSegment(value: s, label: s.shortName))
            .toList(),
        onChanged: state.onSchemeChanged,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedLayers01,
          size: AppDimensions.iconMd,
        ),
      ),
      FormFieldSupportingText(selectedScheme.value.displayName, isEcho: true),
      AppSpacings.gapLg,
      AppTextField(
        controller: principalAmountController,
        labelText: t.oneTimeDeposits.fields.principalAmount,
        prefixText: '${t.format.currencySymbol} ',
        style: emphasized.headlineMedium?.copyWith(color: scheme.onSurface),
        prefixStyle: emphasized.titleLarge?.copyWith(color: scheme.primary),
        isRequired: true,
        keyboardType: TextInputType.number,
        inputFormatters: [state.amountFormatter],
        validator: (val) {
          if (val == null || val.trim().isEmpty) {
            return t.errors.requiredField(
              field: t.oneTimeDeposits.fields.principalAmount,
            );
          }
          return OneTimeDeposit.validateAmount(
            state.amountFormatter.getUnformattedValue().toDouble(),
            t.oneTimeDeposits.fields.principalAmount,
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
          labelText: t.oneTimeDeposits.fields.startDate,
          isRequired: true,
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
          labelText: t.oneTimeDeposits.fields.interestRate,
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
          onChanged: state.onInterestRateChanged,
          validator: (val) => OneTimeDeposit.validateInterestRate(
            double.tryParse(val ?? ''),
            t.oneTimeDeposits.fields.interestRate,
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
        derivedString: projection is WealthAccumulation
            ? projection.note
            : null,
        onChanged: state.onDurationChanged,
      ),
    ],
  );
}
