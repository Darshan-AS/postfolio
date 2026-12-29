import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/domain/investment_projection_card.dart';
import 'package:postfolio/core/widgets/domain/nominees_input_section.dart';
import 'package:postfolio/core/widgets/entity/entity_list_tile.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/feedback/unsaved_changes_pop_scope.dart';
import 'package:postfolio/core/widgets/shells/form_app_bar.dart';
import 'package:postfolio/core/widgets/shells/form_screen_body.dart';
import 'package:postfolio/core/widgets/shells/supporting_pane_scaffold.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/hooks/use_recurring_deposit_form.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_form_sections.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart';

class RecurringDepositFormScreen extends ConsumerWidget {
  final String? depositId;
  final String? initialCustomerId;

  const RecurringDepositFormScreen({
    super.key,
    this.depositId,
    this.initialCustomerId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (depositId == null) {
      return _RecurringDepositForm(initialCustomerId: initialCustomerId);
    }
    return AsyncSingleEntityBuilder<RecurringDeposit>(
      state: ref.watch(recurringDepositByIdProvider(depositId!)),
      notFoundMessage: t.recurringDeposits.depositNotFound,
      onRetry: () => ref.invalidate(recurringDepositByIdProvider(depositId!)),
      builder: (deposit) => _RecurringDepositForm(
        existingDeposit: deposit,
        initialCustomerId: initialCustomerId,
      ),
    );
  }
}

class _RecurringDepositForm extends HookConsumerWidget {
  final RecurringDeposit? existingDeposit;
  final String? initialCustomerId;

  const _RecurringDepositForm({this.existingDeposit, this.initialCustomerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = useRecurringDepositForm(
      context: context,
      ref: ref,
      deposit: existingDeposit,
      initialCustomerId: initialCustomerId,
    );
    final isDirty = useIsFormDirty(
      [
        state.selectedCustomerId,
        state.serialNoController,
        state.accountNoController,
        state.notesController,
        state.selectedStatus,
        state.selectedTermYears,
        state.selectedTermMonths,
        state.installmentAmountController,
        state.interestRateController,
        state.startDate,
        state.initialPaidInstallmentsController,
        state.openingReceivableController,
        state.nominees,
      ],
      () => [
        state.selectedCustomerId.value ?? '',
        state.serialNoController.text,
        state.accountNoController.text,
        state.notesController.text,
        state.selectedStatus.value.name,
        state.selectedTermYears.value.toString(),
        state.selectedTermMonths.value.toString(),
        state.installmentAmountController.text,
        state.interestRateController.text,
        state.startDate.value.toIso8601String(),
        state.initialPaidInstallmentsController.text,
        state.openingReceivableController.text,
        state.nominees.value.toString(),
      ].join('\u0000'),
    );

    final editDeposit = existingDeposit;
    final editCustomerName = editDeposit == null
        ? null
        : (editDeposit.customerName?.isNotEmpty ?? false)
        ? editDeposit.customerName!
        : ref.watch(customerByIdProvider(editDeposit.customerId)).value?.name;
    final showOnboarding = useState(
      state.isUpdating ||
          (editDeposit?.initialPaidInstallments ?? 0) > 0 ||
          (editDeposit?.openingReceivable ?? 0) > 0,
    );
    final scheme = Theme.of(context).colorScheme;

    return UnsavedChangesPopScope(
      isDirty: isDirty && !state.isSaving.value,
      child: Scaffold(
        appBar: FormAppBar(
          title: state.isUpdating
              ? t.recurringDeposits.editDeposit
              : t.recurringDeposits.newDeposit,
        ),
        body: FormScreenBody(
          isSaving: state.isSaving.value,
          submitLabel: state.isUpdating
              ? t.common.saveChanges
              : t.recurringDeposits.createDeposit,
          isEnabled: !state.isUpdating || isDirty,
          showUnsavedHint: state.isUpdating && isDirty,
          hasSupportingPane: true,
          onSave: state.save,
          child: Form(
            key: state.formKey,
            child: SupportingPaneScaffold(
              bottomPadding: AppDimensions.paddingLg,
              primary: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (editDeposit != null) ...[
                    EntityListTile(
                      leadingText: editDeposit.avatarLabel,
                      leadingShape: AppAvatarShape.neutral,
                      leadingBackgroundColor: scheme.secondaryContainer,
                      leadingForegroundColor: scheme.onSecondaryContainer,
                      title:
                          editCustomerName ??
                          t.recurringDeposits.unnamedCustomer,
                      subtitle: Text(
                        [
                          if (editDeposit.accountNo?.trim().isNotEmpty ?? false)
                            editDeposit.accountNo!.trim(),
                          editDeposit.status.displayName,
                        ].join(t.format.bulletSeparator),
                      ),
                    ),
                    AppSpacings.gapLg,
                  ],
                  RDAccountInfoFormSection(
                    selectedCustomerId: state.selectedCustomerId,
                    serialNoController: state.serialNoController,
                    accountNoController: state.accountNoController,
                    notesController: state.notesController,
                  ),
                  AppSpacings.gapLg,
                  // While the ledger lock state resolves the terms are treated as locked
                  // (fail safe) and the section is skeletonized so it never looks editable.
                  Skeletonizer(
                    enabled: state.isFinancialTermsLockLoading,
                    child: state.isFinancialTermsLocked && editDeposit != null
                        ? RDLockedFinancialTermsSection(
                            deposit: editDeposit,
                            projection: state.projection,
                          )
                        : RDInvestmentDetailsFormSection(
                            selectedScheme: state.selectedScheme,
                            selectedTermYears: state.selectedTermYears,
                            selectedTermMonths: state.selectedTermMonths,
                            installmentAmountController:
                                state.installmentAmountController,
                            interestRateController:
                                state.interestRateController,
                            startDate: state.startDate,
                            startDateController: state.startDateController,
                            showOnboarding: showOnboarding,
                            state: state,
                            isExtensionLocked: editDeposit?.isExtended ?? false,
                          ),
                  ),
                  AppSpacings.gapLg,
                  NomineesInputSection(
                    nominees: state.nominees.value,
                    onChanged: (newNominees) {
                      state.nominees.value = newNominees;
                    },
                  ),
                ],
              ),
              supporting: Skeletonizer(
                enabled: state.isFinancialTermsLockLoading,
                child: InvestmentProjectionCard(
                  projection: state.projection,
                  includeTopMargin: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
