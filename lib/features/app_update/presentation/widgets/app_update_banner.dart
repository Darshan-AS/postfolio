import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/features/app_update/presentation/controllers/app_update_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Compact, dismissible M3E pill docked above the bottom navigation bar when a
/// Google Play flexible update has finished downloading and is ready to install.
///
/// Rendered inside the shell rather than the root banner frame so it never
/// shrinks the navigator viewport (preserving full-screen Android predictive
/// back corners) and never covers the navigation bar.
class AppUpdateBanner extends ConsumerWidget {
  const AppUpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(appUpdateControllerProvider);
    final isReady = updateState is AppUpdateReadyToInstall;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return AnimatedSize(
      duration: disableAnimations
          ? Duration.zero
          : AppMotion.effectsSlowDuration,
      curve: AppMotion.effectsSlowCurve,
      alignment: Alignment.bottomCenter,
      child: isReady
          ? const _AppUpdateBannerCard()
          : const SizedBox.shrink(key: ValueKey('app_update_banner_hidden')),
    );
  }
}

class _AppUpdateBannerCard extends ConsumerWidget {
  const _AppUpdateBannerCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isLargeText = AppDimensions.isLargeText(context);

    void handleRestart() {
      ref.read(appUpdateControllerProvider.notifier).completeUpdate().ignore();
    }

    void handleDismiss() {
      ref.read(appUpdateControllerProvider.notifier).dismissReadyPrompt();
    }

    final leadingIcon = AppIcon(
      HugeIcons.strokeRoundedSparkles,
      size: AppDimensions.iconMd,
      color: scheme.onPrimaryContainer,
    );

    final messageText = Text(
      t.appUpdate.readyToInstall,
      style: AppTypography.emphasizedOf(
        context,
      ).bodyMedium?.copyWith(color: scheme.onPrimaryContainer),
    );

    final restartButton = AppButton(
      key: const ValueKey('app_update_restart_button'),
      label: t.appUpdate.restart,
      onPressed: handleRestart,
    );

    final dismissButton = IconButton(
      key: const ValueKey('app_update_dismiss_button'),
      tooltip: t.common.close,
      onPressed: handleDismiss,
      icon: AppIcon(
        HugeIcons.strokeRoundedCancel01,
        size: AppDimensions.iconSm,
        color: scheme.onPrimaryContainer,
      ),
    );

    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.pageMargin,
          AppDimensions.paddingSm,
          AppDimensions.pageMargin,
          AppDimensions.paddingSm,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDimensions.maxFormWidth,
            ),
            child: Material(
              key: const ValueKey('app_update_banner'),
              color: scheme.primaryContainer,
              shape: AppShapes.rounded(AppShapes.large),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.paddingLg,
                  AppDimensions.paddingSm,
                  AppDimensions.paddingSm,
                  AppDimensions.paddingSm,
                ),
                child: isLargeText
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              leadingIcon,
                              AppSpacings.gapMd,
                              Expanded(child: messageText),
                              dismissButton,
                            ],
                          ),
                          AppSpacings.gapSm,
                          Align(
                            alignment: Alignment.centerRight,
                            child: restartButton,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          leadingIcon,
                          AppSpacings.gapMd,
                          Expanded(child: messageText),
                          AppSpacings.gapSm,
                          restartButton,
                          dismissButton,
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
