import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/entity/entity_list_tile.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/feedback/unsaved_changes_pop_scope.dart';
import 'package:postfolio/core/widgets/layout/adaptive_pair.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/shells/app_scroll_page.dart';
import 'package:postfolio/core/widgets/shells/form_app_bar.dart';
import 'package:postfolio/core/widgets/shells/form_screen_body.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/controllers/profile_controller.dart';
import 'package:postfolio/features/profile/presentation/hooks/use_profile_form.dart';
import 'package:postfolio/features/profile/presentation/widgets/agent_avatar.dart';
import 'package:postfolio/features/profile/presentation/widgets/profile_form_sections.dart';
import 'package:postfolio/i18n/strings.g.dart';

class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final AuthUser? authUser = switch (authState) {
      AuthStateAuthenticated(:final user) => user,
      _ => null,
    };

    if (profileAsync.isLoading && !profileAsync.hasValue) {
      return Scaffold(
        appBar: FormAppBar(title: t.settings.editProfile),
        body: const Center(child: AppLoadingIndicator()),
      );
    }

    if (profileAsync.hasError && !profileAsync.hasValue) {
      return Scaffold(
        appBar: FormAppBar(title: t.settings.editProfile),
        body: ErrorStateView(
          message: profileAsync.error.toString(),
          onRetry: () => ref.invalidate(profileControllerProvider),
        ),
      );
    }

    final effective = AgentProfile.effectiveFrom(profileAsync.value, authUser);
    return _ProfileForm(initialProfile: effective, authUser: authUser);
  }
}

class _ProfileForm extends HookConsumerWidget {
  const _ProfileForm({required this.initialProfile, this.authUser});

  final AgentProfile initialProfile;
  final AuthUser? authUser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDemoMode = ref.watch(demoModeProvider);
    final form = useProfileForm(context, ref, initialProfile);
    final scheme = Theme.of(context).colorScheme;
    final email = (initialProfile.email ?? '').trim();
    final photoUrl = isDemoMode ? null : authUser?.photoUrl?.trim();
    final avatarInitial = initialProfile.resolveInitial(fallbackUser: authUser);
    final displayName = initialProfile.name?.trim() ?? '';
    final accountSubtitle = [
      if (email.isNotEmpty) email,
      t.settings.profileFields.emailManagedByGoogle,
    ].join(t.format.bulletSeparator);

    final paneGap = WindowLayout.paneGapOf(context);
    return UnsavedChangesPopScope(
      isDirty: form.isDirty && !form.isSaving.value,
      child: Scaffold(
        appBar: FormAppBar(title: t.settings.editProfile),
        body: FormScreenBody(
          isSaving: form.isSaving.value,
          submitLabel: t.common.saveChanges,
          isEnabled: form.isDirty,
          showUnsavedHint: form.isDirty,
          hasSupportingPane: true,
          expandedFooterWidth: AppPageWidth.workspace,
          minSplitWidth: AppDimensions.minTwoPaneFormWidth,
          onSave: form.save,
          child: AppScrollPage(
            width: AppPageWidth.workspace,
            safeArea: false,
            bottomPadding: AppDimensions.paddingLg,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                    title: displayName.isNotEmpty ? displayName : avatarInitial,
                    subtitle: Text(accountSubtitle),
                  ),
                  AppSpacings.gapLg,
                  AdaptivePair(
                    minPairWidth: AppDimensions.minTwoPaneFormWidth,
                    spacing: paneGap,
                    stackedSpacing: AppDimensions.paddingLg,
                    left: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ProfilePersonalFormSection(form: form),
                        AppSpacings.gapLg,
                        ProfileNotesFormSection(form: form),
                      ],
                    ),
                    right: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ProfileAgencyFormSection(form: form),
                        AppSpacings.gapLg,
                        ProfileKycFormSection(form: form),
                      ],
                    ),
                  ),
                  if (isDemoMode) ...[
                    AppSpacings.gapMd,
                    Text(
                      t.settings.demoProfileNotice,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
    );
  }
}
