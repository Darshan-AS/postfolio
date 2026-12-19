import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/core/enums/start_tab.dart';
import 'package:postfolio/core/env/env.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/theme_provider.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/feedback/app_sheet_header.dart';
import 'package:postfolio/core/widgets/layout/app_bar_title.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_models.dart';
import 'package:postfolio/features/contacts_sync/presentation/controllers/contacts_sync_controller.dart';
import 'package:postfolio/features/settings/presentation/controllers/settings_controller.dart';
import 'package:postfolio/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:postfolio/features/whats_new/data/changelog_entries.dart';
import 'package:postfolio/features/whats_new/presentation/widgets/whats_new_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final themeMode = ref.watch(themeModeProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final isAccessibleTheme = themeMode == AppThemeMode.accessibleSystem;
    final contactsSync = ref.watch(contactsSyncControllerProvider);
    final isDemoMode = ref.watch(demoModeProvider);
    final isActingAs = ref.watch(
      actingAsControllerProvider.select((s) => s.isActingAs),
    );
    final now = ref.watch(clockProvider)();
    final contactsSyncPaused = isDemoMode || isActingAs;

    return Scaffold(
      appBar: AppBar(title: AppBarTitle(t.settings.title)),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppDimensions.pageMargin,
            AppDimensions.paddingSm,
            AppDimensions.pageMargin,
            AppBottomPadding.of(context, minimum: AppDimensions.paddingXl),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimensions.maxFormWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DetailSectionTitle(t.settings.appearanceSection),
                  SettingsGroup(
                    itemBuilders: [
                      (position) => AppGroupTile(
                        position: position,
                        child: Padding(
                          padding: const EdgeInsets.all(
                            AppDimensions.paddingLg,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                t.common.theme.title,
                                style: AppTypography.emphasizedOf(
                                  context,
                                ).bodyLarge,
                              ),
                              AppSpacings.gapMd,
                              AppButtonGroup<AppThemeMode>(
                                selected: themeMode,
                                onChanged: (mode) => ref
                                    .read(themeModeProvider.notifier)
                                    .setThemeMode(mode),
                                segments: [
                                  AppSegment(
                                    value: AppThemeMode.system,
                                    label: t.settings.themeSystemShort,
                                  ),
                                  AppSegment(
                                    value: AppThemeMode.light,
                                    label: t.settings.themeLightShort,
                                  ),
                                  AppSegment(
                                    value: AppThemeMode.dark,
                                    label: t.settings.themeDarkShort,
                                  ),
                                  AppSegment(
                                    value: AppThemeMode.accessibleSystem,
                                    label: t.settings.themeAccessibleShort,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      (position) => SettingsSwitchRow(
                        key: const ValueKey('settings_dynamic_color_switch'),
                        position: position,
                        icon: HugeIcons.strokeRoundedEye,
                        title: t.settings.dynamicColorTitle,
                        subtitle: isAccessibleTheme
                            ? t.settings.dynamicColorDisabledForContrast
                            : t.settings.dynamicColorSubtitle,
                        value: !isAccessibleTheme && prefs.useDynamicColor,
                        onChanged: isAccessibleTheme
                            ? null
                            : (value) => ref
                                  .read(appPreferencesProvider.notifier)
                                  .setUseDynamicColor(value),
                      ),
                    ],
                  ),
                  AppSpacings.gapLg,
                  DetailSectionTitle(t.settings.preferencesSection),
                  SettingsGroup(
                    itemBuilders: [
                      (position) => SettingsRow(
                        key: const ValueKey('settings_start_tab_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedHome01,
                        title: t.settings.defaultStartScreen,
                        subtitle: prefs.startTab.displayName,
                        showChevron: true,
                        onTap: () =>
                            _showStartTabSheet(context, ref, prefs.startTab),
                      ),
                      (position) => SettingsSwitchRow(
                        key: const ValueKey('settings_mask_ids_switch'),
                        position: position,
                        icon: HugeIcons.strokeRoundedLockKey,
                        title: t.settings.maskSensitiveIdsTitle,
                        subtitle: t.settings.maskSensitiveIdsSubtitle,
                        value: prefs.maskSensitiveIds,
                        onChanged: (value) => ref
                            .read(appPreferencesProvider.notifier)
                            .setMaskSensitiveIds(value),
                      ),
                      (position) => SettingsSwitchRow(
                        key: const ValueKey('settings_haptics_switch'),
                        position: position,
                        icon: HugeIcons.strokeRoundedSmartPhone01,
                        title: t.settings.hapticsTitle,
                        subtitle: t.settings.hapticsSubtitle,
                        value: prefs.hapticsEnabled,
                        onChanged: (value) => ref
                            .read(appPreferencesProvider.notifier)
                            .setHapticsEnabled(value),
                      ),
                      if (contactsSync.isSupported)
                        (position) => SettingsSwitchRow(
                          key: const ValueKey('settings_contacts_sync_switch'),
                          position: position,
                          icon: HugeIcons.strokeRoundedUserMultiple,
                          title: t.settings.contactsSyncTitle,
                          subtitle: _contactsSyncSubtitle(
                            contactsSync: contactsSync,
                            isDemoMode: isDemoMode,
                            isActingAs: isActingAs,
                            now: now,
                          ),
                          value: contactsSync.enabled,
                          onChanged:
                              contactsSync.isSyncing || contactsSyncPaused
                              ? null
                              : (value) => _handleContactsSyncToggle(
                                  context,
                                  ref,
                                  value,
                                ),
                        ),
                      if (contactsSync.isSupported &&
                          contactsSync.enabled &&
                          !contactsSyncPaused)
                        (position) => SettingsRow(
                          key: const ValueKey('settings_contacts_sync_now_row'),
                          position: position,
                          icon: HugeIcons.strokeRoundedRefresh,
                          title: t.settings.contactsSyncNowTitle,
                          subtitle: t.settings.contactsSyncNowSubtitle,
                          enabled: !contactsSync.isSyncing,
                          onTap: contactsSync.isSyncing
                              ? null
                              : () async {
                                  final result = await ref
                                      .read(
                                        contactsSyncControllerProvider.notifier,
                                      )
                                      .syncNow();
                                  if (!context.mounted) return;
                                  switch (result) {
                                    case Success(:final value):
                                      AppFeedback.showSuccess(
                                        context,
                                        _syncedSuccessMessage(value.synced),
                                      );
                                    case Failure(:final error):
                                      AppFeedback.showError(context, error);
                                  }
                                },
                        ),
                      (position) => SettingsRow(
                        key: const ValueKey('settings_reset_filters_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedFilterRemove,
                        title: t.settings.resetFiltersTitle,
                        subtitle: t.settings.resetFiltersSubtitle,
                        onTap: () async {
                          await ref
                              .read(settingsControllerProvider.notifier)
                              .resetAllListCriteria();
                          if (context.mounted) {
                            AppFeedback.showSuccess(
                              context,
                              t.settings.filtersResetSuccess,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  AppSpacings.gapLg,
                  DetailSectionTitle(t.settings.supportSection),
                  SettingsGroup(
                    itemBuilders: [
                      (position) => SettingsRow(
                        key: const ValueKey('settings_contact_support_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedMail01,
                        title: t.settings.contactSupportTitle,
                        subtitle: t.settings.contactSupportSubtitle,
                        showChevron: true,
                        onTap: () async {
                          final launched = await ref
                              .read(intentServiceProvider)
                              .launchSupportEmail(
                                to: AppInfo.supportEmail,
                                subject: t.settings.supportEmailSubject(
                                  version: AppInfo.displayVersion,
                                ),
                                body: t.settings.supportEmailBody(
                                  platform: defaultTargetPlatform.name,
                                  version: AppInfo.fullVersion,
                                ),
                              );
                          if (!launched && context.mounted) {
                            AppFeedback.showInfo(
                              context,
                              t.settings.supportEmailFallback(
                                email: AppInfo.supportEmail,
                              ),
                              actionLabel: t.common.copy,
                              onAction: () {
                                AppHaptics.light(context);
                                Clipboard.setData(
                                  const ClipboardData(
                                    text: AppInfo.supportEmail,
                                  ),
                                );
                                AppFeedback.showSuccess(
                                  context,
                                  t.common.copiedToClipboard,
                                );
                              },
                            );
                          }
                        },
                      ),
                      (position) => SettingsRow(
                        key: const ValueKey('settings_whats_new_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedSparkles,
                        title: t.settings.whatsNewTitle,
                        subtitle: t.settings.whatsNewSubtitle,
                        showChevron: true,
                        onTap: () => WhatsNewSheet.show(
                          context,
                          entries: appChangelogEntries,
                        ),
                      ),
                      (position) => SettingsRow(
                        key: const ValueKey('settings_privacy_policy_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedFile01,
                        title: t.settings.privacyPolicy,
                        showChevron: true,
                        onTap: () => ref
                            .read(intentServiceProvider)
                            .launchExternalUrl(AppInfo.privacyPolicyUrl),
                      ),
                      (position) => SettingsRow(
                        key: const ValueKey('settings_licenses_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedInformationCircle,
                        title: t.settings.openSourceLicenses,
                        showChevron: true,
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: t.appTitle,
                          applicationVersion: AppInfo.displayVersion,
                          applicationIcon: Padding(
                            padding: const EdgeInsets.all(
                              AppDimensions.paddingSm,
                            ),
                            child: Image.asset(
                              AppConstants.appLogoMarkAsset,
                              width: AppDimensions.avatarMd,
                              height: AppDimensions.avatarMd,
                            ),
                          ),
                        ),
                      ),
                      (position) => SettingsRow(
                        key: const ValueKey('settings_version_row'),
                        position: position,
                        icon: HugeIcons.strokeRoundedTag01,
                        title: t.settings.appVersion,
                        subtitle: Env.isLocalBackend
                            ? '${AppInfo.displayVersion}${t.format.bulletSeparator}${t.settings.localBackendTag}'
                            : AppInfo.displayVersion,
                        trailing: IconButton(
                          key: const ValueKey('settings_copy_version_button'),
                          tooltip: t.common.copy,
                          icon: AppIcon(
                            HugeIcons.strokeRoundedCopy01,
                            size: AppDimensions.iconSm,
                            color: scheme.primary,
                          ),
                          onPressed: () {
                            AppHaptics.light(context);
                            Clipboard.setData(
                              const ClipboardData(text: AppInfo.fullVersion),
                            );
                            AppFeedback.showSuccess(
                              context,
                              t.common.copiedToClipboard,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  AppSpacings.gapLg,
                  Text(
                    t.settings.independentDisclaimer,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _syncedSuccessMessage(int count) {
    if (count <= 0) return t.settings.contactsSyncEnabledEmpty;
    if (count == 1) return t.settings.contactsSyncEnabledSingleSuccess;
    return t.settings.contactsSyncEnabledSuccess(count: count.toIndianCount());
  }

  String _contactsSyncSubtitle({
    required ContactSyncState contactsSync,
    required bool isDemoMode,
    required bool isActingAs,
    required DateTime now,
  }) {
    if (isDemoMode) return t.settings.contactsSyncPausedDemo;
    if (isActingAs) return t.settings.contactsSyncPausedActingAs;
    if (contactsSync.isSyncing) return t.settings.contactsSyncSyncingSubtitle;
    if (contactsSync.permissionPermanentlyDenied) {
      return t.settings.contactsSyncPermissionSettings;
    }
    if (contactsSync.lastError != null) return contactsSync.lastError!;
    if (contactsSync.enabled && contactsSync.lastSyncedAt != null) {
      final when = contactsSync.lastSyncedAt!.toRelativeOrAppFormat(now);
      return contactsSync.syncedCount == 1
          ? t.settings.contactsSyncSyncedSingleSubtitle(when: when)
          : t.settings.contactsSyncSyncedSubtitle(
              count: contactsSync.syncedCount.toIndianCount(),
              when: when,
            );
    }
    return t.settings.contactsSyncSubtitle;
  }

  Future<void> _handleContactsSyncToggle(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    final notifier = ref.read(contactsSyncControllerProvider.notifier);
    if (!enable) {
      final result = await notifier.disable();
      if (!context.mounted) return;
      switch (result) {
        case Success():
          AppFeedback.showSuccess(
            context,
            t.settings.contactsSyncDisabledSuccess,
          );
        case Failure(:final error):
          AppFeedback.showError(context, error);
      }
      return;
    }

    final outcome = await notifier.enable();
    if (!context.mounted) return;
    switch (outcome) {
      case ContactsSyncEnableOutcome.enabled:
        final count = ref.read(contactsSyncControllerProvider).syncedCount;
        AppFeedback.showSuccess(context, _syncedSuccessMessage(count));
      case ContactsSyncEnableOutcome.permissionDenied:
        AppFeedback.showInfo(context, t.settings.contactsSyncPermissionDenied);
      case ContactsSyncEnableOutcome.permissionPermanentlyDenied:
        AppFeedback.showInfo(
          context,
          t.settings.contactsSyncPermissionSettings,
          actionLabel: t.settings.contactsSyncOpenSettings,
          onAction: () => notifier.openAppSettings().ignore(),
        );
      case ContactsSyncEnableOutcome.pausedForDemoOrActingAs:
        break;
      case ContactsSyncEnableOutcome.failed:
        AppFeedback.showError(context, t.settings.contactsSyncFailed);
    }
  }

  Future<void> _showStartTabSheet(
    BuildContext context,
    WidgetRef ref,
    AppStartTab current,
  ) {
    return AppAdaptiveSheet.show<void>(
      context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.pageMargin,
            0,
            AppDimensions.pageMargin,
            AppDimensions.paddingLg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSheetHeader(title: t.settings.defaultStartScreen),
              AppSpacings.gapMd,
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < AppStartTab.values.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppShapes.groupGap),
                    StartTabOptionTile(
                      tab: AppStartTab.values[i],
                      selected: AppStartTab.values[i] == current,
                      position: AppGroupPosition.at(
                        i,
                        AppStartTab.values.length,
                      ),
                      onTap: () {
                        ref
                            .read(appPreferencesProvider.notifier)
                            .setStartTab(AppStartTab.values[i]);
                        Navigator.of(sheetCtx).pop();
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
