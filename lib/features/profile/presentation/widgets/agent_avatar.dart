import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/core/widgets/layout/entity_hero.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/controllers/profile_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Shared network-photo-with-initial content used by both [AgentAvatarButton]
/// and `ProfileScreen` headers.
class AgentAvatarPhoto extends StatelessWidget {
  const AgentAvatarPhoto({
    super.key,
    required this.initial,
    required this.photoUrl,
    this.textStyle,
    this.cacheLogicalSize,
  });

  final String initial;
  final String? photoUrl;
  final TextStyle? textStyle;

  /// Logical diameter of the avatar used to cap decoded image memory via
  /// [ResizeImage]. Defaults to [AppDimensions.avatarLg].
  final double? cacheLogicalSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Text(
      initial,
      style:
          textStyle ??
          AppTypography.emphasizedOf(context).labelLarge
              ?.copyWith(color: scheme.onPrimaryContainer),
    );
    final url = photoUrl?.trim();
    if (url == null || url.isEmpty) return fallback;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final logicalSize = cacheLogicalSize ?? AppDimensions.avatarLg;
    final cachePx = (logicalSize * dpr).round().clamp(1, 1024);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final provider = ResizeImage.resizeIfNeeded(
      cachePx,
      cachePx,
      NetworkImage(url),
    );

    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(child: fallback),
          Image(
            image: provider,
            fit: BoxFit.cover,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || disableAnimations) {
                return frame == null ? const SizedBox.shrink() : child;
              }
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: AppMotion.effectsDuration,
                curve: AppMotion.effectsCurve,
                child: child,
              );
            },
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Trailing avatar button in [ShellAppBar] and [AppNavigationRail] that opens Profile.
class AgentAvatarButton extends HookConsumerWidget {
  const AgentAvatarButton({super.key, this.showLabel = false});

  /// When true (expanded navigation rail), renders a full-width pill row with
  /// the agent's name beside the shaped avatar.
  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final origin = useMemoized(() => UniqueKey().toString());
    final heroTag = EntityHero.tagFrom(origin, AppConstants.selfHeroId);

    AuthUser? authUser;
    try {
      final authState = ref.watch(authControllerProvider);
      authUser = switch (authState) {
        AuthStateAuthenticated(:final user) => user,
        _ => null,
      };
    } catch (_) {
      // Standalone widget tests may mount ShellAppBar without Supabase/AuthRepository.
    }

    AgentProfile? profile;
    try {
      profile = ref.watch(profileControllerProvider).value;
    } catch (_) {
      // Gracefully fall back to AuthUser or default initial.
    }

    bool isDemoMode = false;
    try {
      isDemoMode = ref.watch(demoModeProvider);
    } catch (_) {
      // Isolated tests may omit SharedPreferences overrides.
    }

    final effective = AgentProfile.effectiveFrom(profile, authUser);
    final initial = effective.resolveInitial(fallbackUser: authUser);
    final photoUrl = isDemoMode ? null : authUser?.photoUrl;
    final scheme = Theme.of(context).colorScheme;

    final avatar = EntityHero(
      tag: heroTag,
      part: EntityHeroPart.avatar,
      child: AppShapeAvatar(
        size: AppDimensions.iconLg,
        shape: AppAvatarShape.cookie9,
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        child: AgentAvatarPhoto(
          initial: initial,
          photoUrl: photoUrl,
          cacheLogicalSize: AppDimensions.iconLg,
        ),
      ),
    );

    if (showLabel) {
      final displayName = effective.name?.trim();
      final label = (displayName != null && displayName.isNotEmpty)
          ? displayName
          : t.settings.profileTitle;
      return Tooltip(
        message: t.settings.profileTitle,
        child: Material(
          color: Colors.transparent,
          shape: AppShapes.pill,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('shell_account_avatar_button'),
            onTap: () => ProfileRoute($extra: origin).push(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppDimensions.minTapTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.paddingSm,
                ),
                child: Row(
                  children: [
                    avatar,
                    AppSpacings.gapMd,
                    Expanded(
                      child: Text(
                        label,
                        style: AppTypography.emphasizedOf(context).labelLarge
                            ?.copyWith(color: scheme.onSurface),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return IconButton(
      key: const ValueKey('shell_account_avatar_button'),
      tooltip: t.settings.profileTitle,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(
        width: AppDimensions.actionButtonSize,
        height: AppDimensions.actionButtonSize,
      ),
      onPressed: () => ProfileRoute($extra: origin).push(context),
      icon: avatar,
    );
  }
}
