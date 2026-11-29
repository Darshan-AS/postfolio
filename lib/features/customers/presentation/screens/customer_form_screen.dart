import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/domain/nominees_input_section.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/feedback/unsaved_changes_pop_scope.dart';
import 'package:postfolio/core/widgets/forms/app_clipboard_suggestion.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/core/widgets/layout/entity_list_tile.dart';
import 'package:postfolio/core/widgets/layout/form_app_bar.dart';
import 'package:postfolio/core/widgets/layout/form_screen_body.dart';

import 'package:postfolio/features/customers/presentation/hooks/use_customer_form.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class CustomerFormScreen extends ConsumerWidget {
  final String? customerId;

  const CustomerFormScreen({super.key, this.customerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (customerId == null) {
      return const _CustomerForm();
    }
    return AsyncSingleEntityBuilder<Customer>(
      state: ref.watch(customerByIdProvider(customerId!)),
      notFoundMessage: t.customers.customerNotFound,
      onRetry: () => ref.invalidate(customerByIdProvider(customerId!)),
      builder: (customer) => _CustomerForm(existingCustomer: customer),
    );
  }
}

class _CustomerForm extends HookConsumerWidget {
  final Customer? existingCustomer;

  const _CustomerForm({this.existingCustomer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = useCustomerForm(ref: ref, customer: existingCustomer);
    final isDirty = useIsFormDirty(
      [
        state.nameController,
        state.emailController,
        state.phoneController,
        state.addressController,
        state.cifNumberController,
        state.aadhaarNumberController,
        state.panNumberController,
        state.savingsAccountNumberController,
        state.dateOfBirthController,
        state.notesController,
        state.nominees,
      ],
      () => [
        state.nameController.text,
        state.emailController.text,
        state.phoneController.text,
        state.addressController.text,
        state.cifNumberController.text,
        state.aadhaarNumberController.text,
        state.panNumberController.text,
        state.savingsAccountNumberController.text,
        state.dateOfBirthController.text,
        state.notesController.text,
        state.nominees.value.toString(),
      ].join('\u0000'),
    );

    final editCustomer = existingCustomer;
    final editSubtitle = editCustomer == null
        ? null
        : (editCustomer.cifNumber != null &&
              editCustomer.cifNumber!.trim().isNotEmpty)
        ? '${t.customers.fields.cif}: ${editCustomer.cifNumber!.trim()}'
        : editCustomer.phone?.toPhoneFormat();

    final cifFocusNode = useFocusNode();
    final aadhaarFocusNode = useFocusNode();
    final panFocusNode = useFocusNode();
    final sbFocusNode = useFocusNode();

    return UnsavedChangesPopScope(
      isDirty: isDirty && !state.isSaving.value,
      child: Scaffold(
        appBar: FormAppBar(
          title: state.isUpdating
              ? t.customers.editCustomer
              : t.customers.newCustomer,
        ),
        body: FormScreenBody(
          isSaving: state.isSaving.value,
          submitLabel: state.isUpdating
              ? t.common.saveChanges
              : t.customers.createCustomer,
          isEnabled: !state.isUpdating || isDirty,
          showUnsavedHint: state.isUpdating && isDirty,
          onSave: () => state.save(context),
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
                child: Form(
                  key: state.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (editCustomer != null) ...[
                        EntityListTile(
                          leadingText: editCustomer.name.isNotEmpty
                              ? editCustomer.name[0].toUpperCase()
                              : '?',
                          leadingShape: AppAvatarShape.forPerson(
                            editCustomer.name,
                          ),
                          title: editCustomer.name,
                          subtitle:
                              editSubtitle != null && editSubtitle.isNotEmpty
                              ? Text(editSubtitle)
                              : null,
                        ),
                        AppSpacings.gapLg,
                      ],
                      _buildPersonalInfo(
                        nameController: state.nameController,
                        phoneController: state.phoneController,
                        emailController: state.emailController,
                        dateOfBirthController: state.dateOfBirthController,
                        addressController: state.addressController,
                        onSelectDate: () => state.selectDate(context),
                        onClearDate: state.clearDate,
                      ),
                      AppSpacings.gapLg,
                      _buildIdentityDocuments(
                        context,
                        cifNumberController: state.cifNumberController,
                        aadhaarNumberController: state.aadhaarNumberController,
                        panNumberController: state.panNumberController,
                        cifFocusNode: cifFocusNode,
                        aadhaarFocusNode: aadhaarFocusNode,
                        panFocusNode: panFocusNode,
                      ),
                      AppSpacings.gapLg,
                      _buildSavingsBank(
                        savingsAccountNumberController:
                            state.savingsAccountNumberController,
                        nominees: state.nominees,
                        sbFocusNode: sbFocusNode,
                      ),
                      AppSpacings.gapLg,
                      NomineesInputSection(
                        nominees: state.nominees.value,
                        onChanged: (newNominees) {
                          state.nominees.value = newNominees;
                        },
                      ),
                      AppSpacings.gapLg,
                      _buildNotes(notesController: state.notesController),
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

Widget _buildPersonalInfo({
  required TextEditingController nameController,
  required TextEditingController phoneController,
  required TextEditingController emailController,
  required TextEditingController dateOfBirthController,
  required TextEditingController addressController,
  required VoidCallback onSelectDate,
  required VoidCallback onClearDate,
}) {
  return FormSection(
    title: t.customers.sections.personalInfo,
    children: [
      AppTextField(
        controller: nameController,
        labelText: t.customers.fields.fullName,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedUser,
          size: AppDimensions.iconMd,
        ),
        isRequired: true,
        autocorrect: false,
        keyboardType: TextInputType.name,
        autofillHints: const [AutofillHints.name],
        inputFormatters: NameInputFormatters.list,
        validator: Customer.validateName,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
      ),
      AppSpacings.gapLg,
      AppTextField(
        controller: phoneController,
        labelText: t.customers.fields.phoneNumber,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedCall02,
          size: AppDimensions.iconMd,
        ),
        prefixText: '+91 ',
        autocorrect: false,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        inputFormatters: const [IndianPhoneInputFormatter()],
        validator: Customer.validatePhone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
      ),
      AppSpacings.gapLg,
      AppTextField(
        controller: emailController,
        labelText: t.customers.fields.emailAddress,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedMail01,
          size: AppDimensions.iconMd,
        ),
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        validator: Customer.validateEmail,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
      ),
      AppSpacings.gapLg,
      AppDateField(
        controller: dateOfBirthController,
        labelText: t.customers.fields.dateOfBirth,
        onTap: onSelectDate,
        onClear: onClearDate,
      ),
      AppSpacings.gapLg,
      AppTextField(
        controller: addressController,
        labelText: t.customers.fields.homeAddress,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedHome01,
          size: AppDimensions.iconMd,
        ),
        autofillHints: const [AutofillHints.fullStreetAddress],
        maxLines: AppConstants.addressMaxLines,
      ),
    ],
  );
}

Widget _buildIdentityDocuments(
  BuildContext context, {
  required TextEditingController cifNumberController,
  required TextEditingController aadhaarNumberController,
  required TextEditingController panNumberController,
  required FocusNode cifFocusNode,
  required FocusNode aadhaarFocusNode,
  required FocusNode panFocusNode,
}) {
  final stacked = AppDimensions.isLargeText(context);
  return FormSection(
    title: t.customers.sections.identityDocuments,
    children: [
      AppTextField(
        controller: cifNumberController,
        focusNode: cifFocusNode,
        labelText: t.customers.fields.cif,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedTicket01,
          size: AppDimensions.iconMd,
        ),
        autocorrect: false,
        validator: Customer.validateCif,
        textInputAction: TextInputAction.next,
      ),
      AppClipboardSuggestion(
        focusNode: cifFocusNode,
        controller: cifNumberController,
        predicate: (text) => RegExp(r'^[A-Za-z0-9]{6,20}$').hasMatch(text),
        onApply: (val) => cifNumberController.text = val,
      ),
      AppSpacings.gapLg,
      AppFormRow(
        left: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: aadhaarNumberController,
              focusNode: aadhaarFocusNode,
              labelText: t.customers.fields.aadhaarNumber,
              prefixIcon: stacked
                  ? const AppIcon(
                      HugeIcons.strokeRoundedId,
                      size: AppDimensions.iconMd,
                    )
                  : null,
              autocorrect: false,
              validator: Customer.validateAadhaar,
              keyboardType: TextInputType.number,
              inputFormatters: const [AadhaarInputFormatter()],
              textInputAction: TextInputAction.next,
            ),
            AppClipboardSuggestion(
              focusNode: aadhaarFocusNode,
              controller: aadhaarNumberController,
              predicate: (text) =>
                  text.replaceAll(RegExp(r'\D'), '').length ==
                  AppConstants.aadhaarLength,
              transform: AadhaarInputFormatter.formatDigits,
              onApply: (val) => aadhaarNumberController.text = val,
            ),
          ],
        ),
        right: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: panNumberController,
              focusNode: panFocusNode,
              labelText: t.customers.fields.panNumber,
              prefixIcon: stacked
                  ? const AppIcon(
                      HugeIcons.strokeRoundedCreditCard,
                      size: AppDimensions.iconMd,
                    )
                  : null,
              autocorrect: false,
              validator: Customer.validatePan,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: PanInputFormatters.list,
              textInputAction: TextInputAction.next,
            ),
            AppClipboardSuggestion(
              focusNode: panFocusNode,
              controller: panNumberController,
              predicate: (text) =>
                  RegExp(r'^[A-Za-z]{5}[0-9]{4}[A-Za-z]$').hasMatch(text),
              transform: (text) => text.toUpperCase(),
              onApply: (val) => panNumberController.text = val,
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _buildSavingsBank({
  required TextEditingController savingsAccountNumberController,
  required ValueNotifier<List<Nominee>> nominees,
  required FocusNode sbFocusNode,
}) {
  return FormSection(
    title: t.customers.sections.savingsBank,
    children: [
      AppTextField(
        controller: savingsAccountNumberController,
        focusNode: sbFocusNode,
        labelText: t.customers.fields.sbAccountNumber,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedBank,
          size: AppDimensions.iconMd,
        ),
        autocorrect: false,
        validator: (val) =>
            Customer.validateSavingsAccount(val, nominees.value),
        textInputAction: TextInputAction.next,
      ),
      AppClipboardSuggestion(
        focusNode: sbFocusNode,
        controller: savingsAccountNumberController,
        predicate: (text) => RegExp(r'^[0-9]{8,20}$').hasMatch(text),
        onApply: (val) => savingsAccountNumberController.text = val,
      ),
    ],
  );
}

Widget _buildNotes({required TextEditingController notesController}) {
  return FormSection(
    title: t.customers.fields.notes,
    children: [
      AppTextField(
        controller: notesController,
        labelText: t.customers.fields.notes,
        prefixIcon: const AppIcon(
          HugeIcons.strokeRoundedNote01,
          size: AppDimensions.iconMd,
        ),
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        minLines: AppConstants.notesMinLines,
        maxLines: AppConstants.notesMaxLines,
      ),
    ],
  );
}
