import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_entrance.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/layout/progressive_fade.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:hugeicons/hugeicons.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  static const double _logoSize = 76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final isSigningIn = authState is AuthStateLoading;

    final heroItems = <Widget>[
      // The brand mark on a large Material shape: the welcome's focal point.
      AppShapeAvatar(
        shape: AppAvatarShape.softBurst,
        // Opens from a circle as the screen arrives: once, then it is still.
        opensFrom: AppAvatarShape.circle,
        size: AppDimensions.avatarXl,
        child: Image.asset(
          'assets/branding/app_logo_mark.png',
          width: _logoSize,
          height: _logoSize,
          semanticLabel: t.appTitle,
        ),
      ),
      AppSpacings.gapXl,
      Text(
        t.auth.welcome,
        style: AppTypography.emphasizedOf(context).displaySmall,
        textAlign: TextAlign.center,
      ),
      AppSpacings.gapSm,
      Text(
        t.auth.signInSubtitle,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        textAlign: TextAlign.center,
      ),
    ];

    final heroBlock = Column(
      mainAxisSize: MainAxisSize.min,
      children: () {
        var staggerIndex = 0;
        return <Widget>[
          for (final item in heroItems)
            if (item is SizedBox && item.child == null)
              item
            else
              AppEntrance(
                delay: AppMotion.stagger * staggerIndex++,
                child: item,
              ),
        ];
      }(),
    );

    final actionsBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // While signing in, the main button carries the loading indicator and the
        // demo entry is unavailable, as both were while a spinner replaced them.
        AppButton(
          label: t.auth.signInWithGoogle,
          icon: HugeIcons.strokeRoundedGoogle,
          size: AppButtonSize.medium,
          expand: true,
          isLoading: isSigningIn,
          onPressed: () {
            ref.read(authControllerProvider.notifier).signInWithGoogle();
          },
        ),
        // Only in a build that talks to the local Supabase stack: one tap signs in
        // as the agent the seed file creates, who owns the seed data.
        if (ref.watch(seededAgentSignInAvailableProvider)) ...[
          AppSpacings.gapSm,
          AppButton.tonal(
            label: t.auth.signInAsSeededAgent,
            icon: HugeIcons.strokeRoundedDatabase,
            size: AppButtonSize.medium,
            expand: true,
            onPressed: isSigningIn
                ? null
                : () {
                    ref
                        .read(authControllerProvider.notifier)
                        .signInAsSeededAgent();
                  },
          ),
        ],
        AppSpacings.gapSm,
        Center(
          child: AppButton.text(
            label: t.auth.tryDemoMode,
            icon: HugeIcons.strokeRoundedPlay,
            onPressed: isSigningIn
                ? null
                : () {
                    ref.read(demoModeProvider.notifier).enable();
                  },
          ),
        ),
        if (authState case AuthStateError(:final message)) ...[
          AppSpacings.gapMd,
          Material(
            color: theme.colorScheme.errorContainer,
            shape: AppShapes.rounded(AppShapes.medium),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.paddingLg,
                vertical: AppDimensions.paddingMd,
              ),
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
        AppSpacings.gapXxl,
        Text(
          t.settings.independentDisclaimer,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacings.gapXs,
        Center(
          child: AppButton.text(
            label: t.settings.privacyPolicy,
            size: AppButtonSize.extraSmall,
            onPressed: () => ref
                .read(intentServiceProvider)
                .launchExternalUrl(AppInfo.privacyPolicyUrl),
          ),
        ),
      ],
    );

    final viewPadding = MediaQuery.viewPaddingOf(context);
    final pageMargin = WindowLayout.pageMarginOf(context);
    final isWideSplit =
        WindowLayout.widthClassOf(context) >= WindowWidthClass.expanded &&
        !AppDimensions.isLargeText(context);

    return Scaffold(
      body: ProgressiveFade(
        inset: viewPadding.top,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              pageMargin + viewPadding.left,
              pageMargin + viewPadding.top,
              pageMargin + viewPadding.right,
              AppBottomPadding.of(context, minimum: pageMargin),
            ),
            child: isWideSplit
                ? ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppDimensions.maxLoginWideWidth,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: heroBlock),
                        const SizedBox(width: AppDimensions.paddingXxl),
                        SizedBox(
                          width: AppDimensions.maxLoginWidth,
                          child: Material(
                            color: theme.colorScheme.raised,
                            shape: AppShapes.rounded(AppShapes.extraLarge),
                            child: Padding(
                              padding: const EdgeInsets.all(
                                AppDimensions.paddingXl,
                              ),
                              child: actionsBlock,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : AppPageContainer(
                    width: AppPageWidth.login,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [heroBlock, AppSpacings.gapXxl, actionsBlock],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
