import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/features/app_version/domain/app_version_status.dart';
import 'package:postfolio/features/app_version/presentation/controllers/app_version_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Non-blocking root wrapper that overlays a full-screen M3E gate only when
/// [appVersionStatusProvider] resolves to [ForceUpdateRequired] or
/// [UnderMaintenance]. Loading, errors, [UpToDate], and [SoftUpdateAvailable]
/// render [child] uninterrupted.
class AppVersionGate extends ConsumerWidget {
  const AppVersionGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(appVersionStatusProvider).value;

    return switch (status) {
      ForceUpdateRequired(:final minVersion, :final storeUrl) =>
        _BlockingGateScaffold(
          icon: HugeIcons.strokeRoundedDownload04,
          title: t.appVersion.forceUpdateTitle,
          message: t.appVersion.forceUpdateMessage(version: minVersion),
          primaryLabel: storeUrl != null ? t.appVersion.updateNow : null,
          onPrimary: storeUrl != null
              ? () =>
                    ref.read(intentServiceProvider).launchExternalUrl(storeUrl)
              : null,
          onRetry: () => ref.invalidate(appVersionStatusProvider),
        ),
      UnderMaintenance(:final message) => _BlockingGateScaffold(
        icon: HugeIcons.strokeRoundedWrench01,
        title: t.appVersion.maintenanceTitle,
        message: message ?? t.appVersion.maintenanceDefaultMessage,
        onRetry: () => ref.invalidate(appVersionStatusProvider),
      ),
      _ => child,
    };
  }
}

class _BlockingGateScaffold extends StatelessWidget {
  const _BlockingGateScaffold({
    required this.icon,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    required this.onRetry,
  });

  final AppIconData icon;
  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.pageMargin),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppDimensions.maxLoginWidth,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppShapeAvatar(
                      size: AppDimensions.avatarXl,
                      shape: AppAvatarShape.softBurst,
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                      child: AppIcon(
                        icon,
                        size: AppDimensions.iconXl,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    AppSpacings.gapXl,
                    Text(
                      title,
                      style: emphasized.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    AppSpacings.gapSm,
                    Text(
                      message,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    AppSpacings.gapXl,
                    if (primaryLabel != null && onPrimary != null) ...[
                      AppButton(
                        label: primaryLabel!,
                        icon: HugeIcons.strokeRoundedDownload04,
                        expand: true,
                        onPressed: onPrimary,
                      ),
                      AppSpacings.gapSm,
                    ],
                    AppButton.tonal(
                      label: t.common.retry,
                      icon: HugeIcons.strokeRoundedRefresh,
                      expand: true,
                      onPressed: onRetry,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact dismissible notice displayed on Dashboard and Settings when a newer
/// optional release is available.
class SoftUpdateNotice extends ConsumerWidget {
  const SoftUpdateNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dismissed = ref.watch(softUpdateDismissedProvider);
    if (dismissed) return const SizedBox.shrink();

    final status = ref.watch(appVersionStatusProvider).value;
    if (status is! SoftUpdateAvailable) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);

    return Material(
      color: scheme.secondaryContainer,
      shape: AppShapes.rounded(AppShapes.large),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.paddingLg,
          AppDimensions.paddingMd,
          AppDimensions.paddingSm,
          AppDimensions.paddingMd,
        ),
        child: Row(
          children: [
            AppIcon(
              HugeIcons.strokeRoundedSparkles,
              size: AppDimensions.iconMd,
              color: scheme.onSecondaryContainer,
            ),
            AppSpacings.gapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.appVersion.softUpdateTitle(version: status.latestVersion),
                    style: emphasized.titleSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  Text(
                    t.appVersion.softUpdateSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            if (status.storeUrl != null)
              AppButton.text(
                label: t.appVersion.updateNow,
                size: AppButtonSize.extraSmall,
                onPressed: () => ref
                    .read(intentServiceProvider)
                    .launchExternalUrl(status.storeUrl!),
              ),
            IconButton(
              tooltip: t.common.close,
              icon: AppIcon(
                HugeIcons.strokeRoundedCancel01,
                size: AppDimensions.iconSm,
                color: scheme.onSecondaryContainer,
              ),
              onPressed: () =>
                  ref.read(softUpdateDismissedProvider.notifier).dismiss(),
            ),
          ],
        ),
      ),
    );
  }
}
