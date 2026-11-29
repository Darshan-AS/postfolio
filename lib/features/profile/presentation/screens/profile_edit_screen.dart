import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/enums/agency_type.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/feedback/unsaved_changes_pop_scope.dart';
import 'package:postfolio/core/widgets/forms/app_clipboard_suggestion.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/core/widgets/layout/entity_list_tile.dart';
import 'package:postfolio/core/widgets/layout/form_app_bar.dart';
import 'package:postfolio/core/widgets/layout/form_screen_body.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/controllers/profile_controller.dart';
import 'package:postfolio/features/profile/presentation/hooks/use_profile_form.dart';
import 'package:postfolio/features/profile/presentation/widgets/agent_avatar.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final fallbackUser = switch (authState) {
      AuthStateAuthenticated(:final user) => user,
      _ => null,
    };

    return profileAsync.when(
      loading: () => Scaffold(
        appBar: FormAppBar(title: t.settings.editProfile),
        body: const Center(child: AppLoadingIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: FormAppBar(title: t.settings.editProfile),
        body: ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(profileControllerProvider),
        ),
      ),
      data: (profile) => _ProfileForm(
        initialProfile: AgentProfile.effectiveFrom(profile, fallbackUser),
        fallbackUser: fallbackUser,
      ),
    );
  }
}

class _ProfileForm extends HookConsumerWidget {
  const _ProfileForm({required this.initialProfile, this.fallbackUser});

  final AgentProfile initialProfile;
  final AuthUser? fallbackUser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = useProfileForm(context, ref, initialProfile);
    final isDemoMode = ref.watch(demoModeProvider);
    final scheme = Theme.of(context).colorScheme;
    final stacked = AppDimensions.isLargeText(context);
    final avatarInitial = initialProfile.resolveInitial(
      fallbackUser: fallbackUser,
    );
    final photoUrl = isDemoMode ? null : fallbackUser?.photoUrl;
    final email = initialProfile.email?.trim() ?? '';
    final displayName = initialProfile.name?.trim() ?? '';
    final accountSubtitle = [
      if (email.isNotEmpty) email,
      t.settings.profileFields.emailManagedByGoogle,
    ].join(t.format.bulletSeparator);

    final panFocusNode = useFocusNode();
    final aadhaarFocusNode = useFocusNode();
    final sbFocusNode = useFocusNode();

    return UnsavedChangesPopScope(
      isDirty: form.isDirty && !form.isSaving.value,
      child: Scaffold(
        appBar: FormAppBar(title: t.settings.editProfile),
        body: FormScreenBody(
          isSaving: form.isSaving.value,
          submitLabel: t.common.saveChanges,
          isEnabled: form.isDirty,
          showUnsavedHint: form.isDirty,
          onSave: form.save,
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
                  key: form.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EntityListTile(
                        leading: AppShapeAvatar(
                          size: AppDimensions.avatarMd,
                          shape: AppAvatarShape.cookie9,
                          backgroundColor: scheme.primaryContainer,
                          foregroundColor: scheme.onPrimaryContainer,
                          child: AgentAvatarPhoto(
                            initial: avatarInitial,
                            photoUrl: photoUrl,
                          ),
                        ),
                        title: displayName.isNotEmpty
                            ? displayName
                            : avatarInitial,
                        subtitle: Text(accountSubtitle),
                      ),
                      AppSpacings.gapLg,
                      FormSection(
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
                          AppTextField(
                            controller: form.phoneController,
                            labelText: t.settings.profileFields.phone,
                            prefixIcon: const AppIcon(
                              HugeIcons.strokeRoundedCall02,
                              size: AppDimensions.iconMd,
                            ),
                            prefixText: '+91 ',
                            autocorrect: false,
                            autofillHints: const [
                              AutofillHints.telephoneNumberNational,
                            ],
                            inputFormatters: const [
                              IndianPhoneInputFormatter(),
                            ],
                            validator: AgentProfile.validatePhone,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                          ),
                          AppSpacings.gapLg,
                          AppDateField(
                            controller: form.dobController,
                            labelText: t.settings.profileFields.dateOfBirth,
                            onTap: () => form.pickDate(
                              state: form.dobDate,
                              controller: form.dobController,
                              firstDate: DateTime(
                                AppConstants.firstDatePickerYear,
                              ),
                              lastDate: ref.read(currentDateProvider),
                            ),
                            onClear: () => form.clearDate(
                              form.dobDate,
                              form.dobController,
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
                            autofillHints: const [
                              AutofillHints.fullStreetAddress,
                            ],
                            maxLines: AppConstants.addressMaxLines,
                          ),
                        ],
                      ),
                      AppSpacings.gapLg,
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
                          FormFieldSupportingText(
                            t.settings.profileFields.agencyTypeHint,
                          ),
                          AppSpacings.gapLg,
                          AppTextField(
                            controller: form.agencyCodeController,
                            labelText: t.settings.profileFields.dopAgentId,
                            prefixIcon: const AppIcon(
                              HugeIcons.strokeRoundedTicket01,
                              size: AppDimensions.iconMd,
                            ),
                            autocorrect: false,
                            textCapitalization: TextCapitalization.characters,
                            textInputAction: TextInputAction.next,
                          ),
                          AppSpacings.gapLg,
                          AppTextField(
                            controller: form.branchController,
                            labelText:
                                t.settings.profileFields.postOfficeBranch,
                            prefixIcon: const AppIcon(
                              HugeIcons.strokeRoundedBuilding03,
                              size: AppDimensions.iconMd,
                            ),
                            autocorrect: false,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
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
                          hasValidDate: form.mpkbyValidUntil.value != null,
                          onPickValid: () => form.pickDate(
                            state: form.mpkbyValidUntil,
                            controller: form.mpkbyValidController,
                            firstDate: DateTime(AppConstants.firstStartYear),
                            lastDate: DateTime(AppConstants.lastDatePickerYear),
                          ),
                          onClearValid: () => form.clearDate(
                            form.mpkbyValidUntil,
                            form.mpkbyValidController,
                          ),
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
                          hasValidDate: form.sasValidUntil.value != null,
                          onPickValid: () => form.pickDate(
                            state: form.sasValidUntil,
                            controller: form.sasValidController,
                            firstDate: DateTime(AppConstants.firstStartYear),
                            lastDate: DateTime(AppConstants.lastDatePickerYear),
                          ),
                          onClearValid: () => form.clearDate(
                            form.sasValidUntil,
                            form.sasValidController,
                          ),
                        ),
                      ),
                      AppSpacings.gapLg,
                      FormSection(
                        title: t.settings.profileFields.kycSection,
                        children: [
                          AppFormRow(
                            left: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppTextField(
                                  controller: form.panController,
                                  focusNode: panFocusNode,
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
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  textInputAction: TextInputAction.next,
                                ),
                                AppClipboardSuggestion(
                                  focusNode: panFocusNode,
                                  controller: form.panController,
                                  predicate: (text) => RegExp(
                                    r'^[A-Za-z]{5}[0-9]{4}[A-Za-z]$',
                                  ).hasMatch(text),
                                  transform: (text) => text.toUpperCase(),
                                  onApply: (val) =>
                                      form.panController.text = val,
                                ),
                              ],
                            ),
                            right: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppTextField(
                                  controller: form.aadhaarController,
                                  focusNode: aadhaarFocusNode,
                                  labelText:
                                      t.settings.profileFields.aadhaarNumber,
                                  prefixIcon: stacked
                                      ? const AppIcon(
                                          HugeIcons.strokeRoundedId,
                                          size: AppDimensions.iconMd,
                                        )
                                      : null,
                                  autocorrect: false,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: const [
                                    AadhaarInputFormatter(),
                                  ],
                                  validator: AgentProfile.validateAadhaar,
                                  textInputAction: TextInputAction.next,
                                ),
                                AppClipboardSuggestion(
                                  focusNode: aadhaarFocusNode,
                                  controller: form.aadhaarController,
                                  predicate: (text) =>
                                      text
                                          .replaceAll(RegExp(r'\D'), '')
                                          .length ==
                                      AppConstants.aadhaarLength,
                                  transform: AadhaarInputFormatter.formatDigits,
                                  onApply: (val) =>
                                      form.aadhaarController.text = val,
                                ),
                              ],
                            ),
                          ),
                          AppSpacings.gapLg,
                          AppTextField(
                            controller: form.commissionSbController,
                            focusNode: sbFocusNode,
                            labelText:
                                t.settings.profileFields.commissionSbAccount,
                            prefixIcon: const AppIcon(
                              HugeIcons.strokeRoundedBank,
                              size: AppDimensions.iconMd,
                            ),
                            autocorrect: false,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                          ),
                          AppClipboardSuggestion(
                            focusNode: sbFocusNode,
                            controller: form.commissionSbController,
                            predicate: (text) =>
                                RegExp(r'^[0-9]{8,20}$').hasMatch(text),
                            onApply: (val) =>
                                form.commissionSbController.text = val,
                          ),
                        ],
                      ),
                      AppSpacings.gapLg,
                      FormSection(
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
                      ),
                      if (isDemoMode) ...[
                        AppSpacings.gapMd,
                        Text(
                          t.settings.demoProfileNotice,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ],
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

class _LicenseFormSection extends StatelessWidget {
  const _LicenseFormSection({
    required this.title,
    required this.numberController,
    required this.numberLabel,
    required this.validController,
    required this.validLabel,
    required this.hasValidDate,
    required this.onPickValid,
    required this.onClearValid,
  });

  final String title;
  final TextEditingController numberController;
  final String numberLabel;
  final TextEditingController validController;
  final String validLabel;
  final bool hasValidDate;
  final VoidCallback onPickValid;
  final VoidCallback onClearValid;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSpacings.gapLg,
        FormSection(
          title: title,
          children: [
            AppTextField(
              controller: numberController,
              labelText: numberLabel,
              prefixIcon: const AppIcon(
                HugeIcons.strokeRoundedId,
                size: AppDimensions.iconMd,
              ),
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
            ),
            AppSpacings.gapLg,
            AppDateField(
              controller: validController,
              labelText: validLabel,
              prefixIcon: HugeIcons.strokeRoundedCalendar03,
              onTap: onPickValid,
              onClear: onClearValid,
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
