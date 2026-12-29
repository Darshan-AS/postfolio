import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/features/profile/domain/agency_type.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/hooks/use_profile_form.dart';
import 'package:postfolio/i18n/strings.g.dart';

class ProfilePersonalFormSection extends ConsumerWidget {
  const ProfilePersonalFormSection({super.key, required this.form});

  final ProfileFormState form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stacked = AppDimensions.isLargeText(context);
    return FormSection(
      title: t.settings.profileFields.personalSection,
      children: [
        AppTextField(
          controller: form.nameController,
          labelText: t.settings.profileFields.displayName,
          prefixIcon: const AppIcon(
            HugeIcons.strokeRoundedUser,
            size: AppDimensions.iconMd,
          ),
          isRequired: true,
          autocorrect: false,
          keyboardType: TextInputType.name,
          autofillHints: const [AutofillHints.name],
          inputFormatters: NameInputFormatters.list,
          validator: AgentProfile.validateName,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
        ),
        AppSpacings.gapLg,
        AppFormRow(
          minPairWidth: AppDimensions.minWideFormPairWidth,
          left: AppTextField(
            controller: form.phoneController,
            labelText: t.settings.profileFields.phone,
            prefixIcon: stacked
                ? const AppIcon(
                    HugeIcons.strokeRoundedCall02,
                    size: AppDimensions.iconMd,
                  )
                : null,
            prefixText: '+91 ',
            autocorrect: false,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            inputFormatters: const [IndianPhoneInputFormatter()],
            validator: AgentProfile.validatePhone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
          ),
          right: AppDateField(
            controller: form.dobController,
            labelText: t.settings.profileFields.dateOfBirth,
            showPrefixIcon: stacked,
            onTap: () => form.pickDate(
              state: form.dobDate,
              controller: form.dobController,
              firstDate: DateTime(AppConstants.firstDatePickerYear),
              lastDate: ref.read(currentDateProvider),
            ),
            onClear: () => form.clearDate(form.dobDate, form.dobController),
          ),
        ),
        AppSpacings.gapLg,
        AppTextField(
          controller: form.addressController,
          labelText: t.settings.profileFields.address,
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
}

class ProfileAgencyFormSection extends StatelessWidget {
  const ProfileAgencyFormSection({super.key, required this.form});

  final ProfileFormState form;

  @override
  Widget build(BuildContext context) {
    final stacked = AppDimensions.isLargeText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormSection(
          title: t.settings.profileFields.agencySection,
          children: [
            AppSegmentedButtonField<AgencyType>.multi(
              key: const ValueKey('profile_agency_types_group'),
              selected: form.selectedAgencyTypes.value,
              labelText: t.settings.profileFields.agencyType,
              prefixIcon: const AppIcon(
                HugeIcons.strokeRoundedLayers01,
                size: AppDimensions.iconMd,
              ),
              onToggled: form.toggleAgencyType,
              segments: [
                AppSegment(
                  value: AgencyType.mpkby,
                  label: AgencyType.mpkby.displayName,
                ),
                AppSegment(
                  value: AgencyType.sas,
                  label: AgencyType.sas.displayName,
                ),
              ],
            ),
            FormFieldSupportingText(t.settings.profileFields.agencyTypeHint),
            AppSpacings.gapLg,
            AppFormRow(
              minPairWidth: AppDimensions.minWideFormPairWidth,
              left: AppTextField(
                controller: form.agencyCodeController,
                labelText: t.settings.profileFields.dopAgentId,
                prefixIcon: stacked
                    ? const AppIcon(
                        HugeIcons.strokeRoundedTicket01,
                        size: AppDimensions.iconMd,
                      )
                    : null,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
              ),
              right: AppTextField(
                controller: form.branchController,
                labelText: t.settings.profileFields.postOfficeBranch,
                prefixIcon: stacked
                    ? const AppIcon(
                        HugeIcons.strokeRoundedBuilding03,
                        size: AppDimensions.iconMd,
                      )
                    : null,
                autocorrect: false,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        _AnimatedFormSection(
          visible: form.showMpkby,
          child: _LicenseFormSection(
            title: t.settings.profileFields.mpkbySection,
            numberController: form.mpkbyLicenseController,
            numberLabel: t.settings.profileFields.mpkbyLicenseNo,
            validController: form.mpkbyValidController,
            validLabel: t.settings.profileFields.mpkbyValidUntil,
            onPickValid: () => form.pickDate(
              state: form.mpkbyValidUntil,
              controller: form.mpkbyValidController,
              firstDate: DateTime(AppConstants.firstStartYear),
              lastDate: DateTime(AppConstants.lastDatePickerYear),
            ),
            onClearValid: () =>
                form.clearDate(form.mpkbyValidUntil, form.mpkbyValidController),
          ),
        ),
        _AnimatedFormSection(
          visible: form.showSas,
          child: _LicenseFormSection(
            title: t.settings.profileFields.sasSection,
            numberController: form.sasLicenseController,
            numberLabel: t.settings.profileFields.sasLicenseNo,
            validController: form.sasValidController,
            validLabel: t.settings.profileFields.sasValidUntil,
            onPickValid: () => form.pickDate(
              state: form.sasValidUntil,
              controller: form.sasValidController,
              firstDate: DateTime(AppConstants.firstStartYear),
              lastDate: DateTime(AppConstants.lastDatePickerYear),
            ),
            onClearValid: () =>
                form.clearDate(form.sasValidUntil, form.sasValidController),
          ),
        ),
      ],
    );
  }
}

class ProfileKycFormSection extends StatelessWidget {
  const ProfileKycFormSection({super.key, required this.form});

  final ProfileFormState form;

  @override
  Widget build(BuildContext context) {
    final stacked = AppDimensions.isLargeText(context);
    return FormSection(
      title: t.settings.profileFields.kycSection,
      children: [
        AppFormRow(
          left: AppTextField(
            controller: form.panController,
            labelText: t.settings.profileFields.panNumber,
            prefixIcon: stacked
                ? const AppIcon(
                    HugeIcons.strokeRoundedCreditCard,
                    size: AppDimensions.iconMd,
                  )
                : null,
            autocorrect: false,
            inputFormatters: PanInputFormatters.list,
            validator: AgentProfile.validatePan,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
          ),
          right: AppTextField(
            controller: form.aadhaarController,
            labelText: t.settings.profileFields.aadhaarNumber,
            prefixIcon: stacked
                ? const AppIcon(
                    HugeIcons.strokeRoundedId,
                    size: AppDimensions.iconMd,
                  )
                : null,
            autocorrect: false,
            keyboardType: TextInputType.number,
            inputFormatters: const [AadhaarInputFormatter()],
            validator: AgentProfile.validateAadhaar,
            textInputAction: TextInputAction.next,
          ),
        ),
        AppSpacings.gapLg,
        AppTextField(
          controller: form.commissionSbController,
          labelText: t.settings.profileFields.commissionSbAccount,
          prefixIcon: const AppIcon(
            HugeIcons.strokeRoundedBank,
            size: AppDimensions.iconMd,
          ),
          autocorrect: false,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
        ),
      ],
    );
  }
}

class ProfileNotesFormSection extends StatelessWidget {
  const ProfileNotesFormSection({super.key, required this.form});

  final ProfileFormState form;

  @override
  Widget build(BuildContext context) {
    return FormSection(
      title: t.settings.profileFields.notes,
      children: [
        AppTextField(
          controller: form.notesController,
          labelText: t.settings.profileFields.notes,
          prefixIcon: const AppIcon(
            HugeIcons.strokeRoundedNote01,
            size: AppDimensions.iconMd,
          ),
          minLines: AppConstants.notesMinLines,
          maxLines: AppConstants.notesMaxLines,
        ),
      ],
    );
  }
}

class _LicenseFormSection extends StatelessWidget {
  const _LicenseFormSection({
    required this.title,
    required this.numberController,
    required this.numberLabel,
    required this.validController,
    required this.validLabel,
    required this.onPickValid,
    required this.onClearValid,
  });

  final String title;
  final TextEditingController numberController;
  final String numberLabel;
  final TextEditingController validController;
  final String validLabel;
  final VoidCallback onPickValid;
  final VoidCallback onClearValid;

  @override
  Widget build(BuildContext context) {
    final stacked = AppDimensions.isLargeText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSpacings.gapLg,
        FormSection(
          title: title,
          children: [
            AppFormRow(
              minPairWidth: AppDimensions.minWideFormPairWidth,
              left: AppTextField(
                controller: numberController,
                labelText: numberLabel,
                prefixIcon: stacked
                    ? const AppIcon(
                        HugeIcons.strokeRoundedId,
                        size: AppDimensions.iconMd,
                      )
                    : null,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
              ),
              right: AppDateField(
                controller: validController,
                labelText: validLabel,
                prefixIcon: HugeIcons.strokeRoundedCalendar03,
                showPrefixIcon: stacked,
                onTap: onPickValid,
                onClear: onClearValid,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AnimatedFormSection extends StatelessWidget {
  const _AnimatedFormSection({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = visible ? child : const SizedBox.shrink();
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return AnimatedSize(
      duration: AppMotion.effectsSlowDuration,
      curve: AppMotion.effectsSlowCurve,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.hardEdge,
      child: content,
    );
  }
}
