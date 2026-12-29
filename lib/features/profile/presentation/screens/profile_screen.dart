import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_entrance.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/layout/app_bar_title.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/shells/entity_detail_scaffold.dart';
import 'package:postfolio/core/widgets/shells/supporting_pane_scaffold.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/admin/presentation/widgets/admin_agent_picker_sheet.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/features/profile/domain/agency_type.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/controllers/profile_controller.dart';
import 'package:postfolio/features/profile/presentation/widgets/agent_avatar.dart';
import 'package:postfolio/features/profile/presentation/widgets/profile_cards.dart';
import 'package:postfolio/features/profile/presentation/widgets/profile_detail_sections.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.openedFrom});

  /// Where the [AgentAvatarButton] that opened this screen sits (`EntityHero.tagFrom`).
  final String? openedFrom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heroTag = EntityHero.tagFrom(openedFrom, AppConstants.selfHeroId);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final authState = ref.watch(authControllerProvider);
    final AuthUser? authUser = switch (authState) {
      AuthStateAuthenticated(:final user) => user,
      _ => null,
    };
    final profileAsync = ref.watch(profileControllerProvider);
    final profile = profileAsync.value;
    final isDemoMode = ref.watch(demoModeProvider);
    final isAdmin = ref.watch(isAdminProvider).value ?? false;
    final actingAs = ref.watch(actingAsControllerProvider);
    final maskSensitiveIds = ref.watch(
      appPreferencesProvider.select((p) => p.maskSensitiveIds),
    );
    final today = ref.watch(currentDateProvider);

    Future<void> refresh() async {
      ref.invalidate(profileControllerProvider);
      ref.invalidate(isAdminProvider);
      await Future.wait([
        ref.read(profileControllerProvider.future),
        ref.read(isAdminProvider.future),
      ]);
    }

    if (profileAsync.hasError && !profileAsync.hasValue) {
      return Scaffold(
        appBar: _buildAppBar(context, scheme),
        body: ErrorStateView(
          message: profileAsync.error.toString(),
          onRetry: refresh,
        ),
      );
    }

    final effective = AgentProfile.effectiveFrom(profile, authUser);
    final displayName = effective.resolveDisplayName(fallbackUser: authUser);
    final email = effective.email?.trim();
    final phone = effective.phone?.trim();
    final initial = effective.resolveInitial(fallbackUser: authUser);
    final photoUrl = isDemoMode ? null : authUser?.photoUrl?.trim();
    final roleBadge = isDemoMode
        ? t.settings.profileFields.roleDemo
        : (isAdmin ? t.settings.profileFields.roleAdmin : null);
    final isLoading = profileAsync.isLoading && !profileAsync.hasValue;
    final viewProfile = isLoading
        ? AgentProfile(
            id: effective.id,
            name: displayName,
            phone: phone,
            email: email,
            agencyCode: effective.agencyCode ?? 'DOP123456',
            postOfficeBranch: effective.postOfficeBranch ?? 'Head Post Office',
            agencyTypes: effective.agencyTypes.isNotEmpty
                ? effective.agencyTypes
                : const [AgencyType.mpkby],
            mpkbyLicenseNo: effective.mpkbyLicenseNo ?? 'MPKBY-0000',
            mpkbyValidUntil: effective.mpkbyValidUntil ?? today,
            panNumber: effective.panNumber ?? 'ABCDE1234F',
          )
        : effective;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    final heroSubtitleText =
        viewProfile.agencySummaryLabel ??
        (email != null && email.isNotEmpty && email != displayName
            ? email
            : null);

    final header = EntityDetailHeader(
      heroTag: heroTag,
      avatarShape: AppAvatarShape.cookie9,
      avatarOpensFrom: heroTag == null ? AppAvatarShape.circle : null,
      avatarText: hasPhoto ? null : initial,
      avatarChild: hasPhoto
          ? AgentAvatarPhoto(
              initial: initial,
              photoUrl: photoUrl,
              textStyle: AppTypography.emphasizedOf(context).titleLarge
                  ?.copyWith(color: scheme.onPrimaryContainer),
            )
          : null,
      title: displayName,
      subtitle: heroSubtitleText == null
          ? null
          : Text(
              heroSubtitleText,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
      badge: roleBadge != null ? ProfilePill(label: roleBadge) : null,
      footer: viewProfile.agencyTypes.isNotEmpty
          ? Wrap(
              spacing: AppDimensions.paddingXs,
              runSpacing: AppDimensions.paddingXs,
              children: [
                for (final type in viewProfile.agencyTypes)
                  ProfilePill(
                    label: type.displayName,
                    backgroundColor: scheme.tertiaryContainer,
                    foregroundColor: scheme.onTertiaryContainer,
                  ),
              ],
            )
          : null,
      bottomActions: [
        if (isDemoMode) ...[
          AppButton.tonal(
            key: const ValueKey('settings_reset_demo_button'),
            label: t.common.reset,
            icon: HugeIcons.strokeRoundedRefresh,
            size: AppButtonSize.small,
            onPressed: () {
              ref.read(demoSessionEpochProvider.notifier).reset();
              AppFeedback.showSuccess(context, t.common.demoDataReset);
            },
          ),
          AppButton.outlined(
            key: const ValueKey('settings_exit_demo_button'),
            label: t.common.exitDemoMode,
            icon: HugeIcons.strokeRoundedLogout01,
            size: AppButtonSize.small,
            onPressed: () => ref.read(demoModeProvider.notifier).disable(),
          ),
        ],
      ],
    );

    final hasContactOrPersonal =
        (phone != null && phone.isNotEmpty) ||
        (email != null && email.isNotEmpty) ||
        (effective.address != null && effective.address!.trim().isNotEmpty) ||
        effective.dateOfBirth != null;
    final hasNotes =
        effective.notes != null && effective.notes!.trim().isNotEmpty;

    final sections = <Widget>[
      if (isAdmin && !isDemoMode) ...[
        AdminSwitchCard(
          actingAs: actingAs,
          onTap: () => AdminAgentPickerSheet.show(context),
        ),
        AppSpacings.gapLg,
      ],
      if (hasContactOrPersonal) ...[
        ProfileContactSection(profile: effective, phone: phone, email: email),
        AppSpacings.gapLg,
      ],
      if (viewProfile.hasSharedAgencyDetails) ...[
        ProfileAgencySection(profile: viewProfile),
        AppSpacings.gapLg,
      ],
      if (viewProfile.hasLicenses) ...[
        ProfileLicensesSection(profile: viewProfile, today: today),
        AppSpacings.gapLg,
      ],
      if (viewProfile.hasKycOrCommissionDetails) ...[
        ProfileKycSection(
          profile: viewProfile,
          maskSensitiveIds: maskSensitiveIds,
        ),
        AppSpacings.gapLg,
      ],
      if (hasNotes) ...[
        ProfileNotesSection(notes: effective.notes!.trim()),
        AppSpacings.gapLg,
      ],
    ];

    // When arriving via an avatar Hero flight, `EntityHeroFollower` holds opacity at 0
    // until landing; skip the competing entrance stagger so motion does not race.
    final staggerEntrance =
        heroTag == null && !MediaQuery.disableAnimationsOf(context);
    var staggerIndex = 0;
    final animatedSections = <Widget>[
      for (final section in sections)
        if (!staggerEntrance || (section is SizedBox && section.child == null))
          section
        else
          AppEntrance(
            delay: AppMotion.stagger * staggerIndex++,
            child: section,
          ),
    ];

    return Scaffold(
      appBar: _buildAppBar(context, scheme),
      body: SelectionArea(
        child: SafeArea(
          bottom: false,
          child: SupportingPaneScaffold(
            supportingPosition: SupportingPanePosition.start,
            supportingFirstWhenStacked: true,
            expandedWidth: AppPageWidth.workspace,
            onRefresh: refresh,
            bottomPadding: AppBottomPadding.of(
              context,
              minimum: AppDimensions.paddingXl,
            ),
            supporting: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                if (!isDemoMode) ...[
                  AppSpacings.gapLg,
                  EntityHeroFollower(
                    tag: heroTag,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton.tonal(
                        key: const ValueKey('settings_sign_out_button'),
                        label: t.auth.signOut,
                        icon: HugeIcons.strokeRoundedLogout01,
                        isDestructive: true,
                        size: AppButtonSize.medium,
                        onPressed: () => _confirmSignOut(context, ref),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            primary: EntityHeroFollower(
              tag: heroTag,
              child: Skeletonizer(
                enabled: isLoading,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: animatedSections,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context, ColorScheme scheme) => AppBar(
    title: AppBarTitle(t.settings.profileTitle),
    actions: [
      IconButton.filledTonal(
        key: const ValueKey('profile_edit_button'),
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSecondaryContainer,
        ),
        tooltip: t.settings.editProfile,
        icon: const AppIcon(
          HugeIcons.strokeRoundedEdit02,
          size: AppDimensions.iconMd,
        ),
        onPressed: () => const ProfileEditRoute().push(context),
      ),
      IconButton(
        key: const ValueKey('profile_settings_button'),
        tooltip: t.settings.title,
        icon: const AppIcon(
          HugeIcons.strokeRoundedSettings01,
          size: AppDimensions.iconMd,
        ),
        onPressed: () => const SettingsRoute().push(context),
      ),
      const SizedBox(width: AppDimensions.paddingXs),
    ],
  );

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppDialogs.confirmAction(
      context,
      title: t.settings.signOutConfirmTitle,
      content: t.settings.signOutConfirmContent,
      confirmText: t.auth.signOut,
      isDestructive: true,
      icon: HugeIcons.strokeRoundedLogout01,
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }
}
