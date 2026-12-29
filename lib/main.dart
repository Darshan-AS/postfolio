import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/bootstrap/bootstrap.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/providers/app_provider_observer.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/theme_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_scroll_behavior.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/supabase_error_mapper.dart';
import 'package:postfolio/core/widgets/common/app_resume_listener.dart';
import 'package:postfolio/core/widgets/common/demo_banner.dart';
import 'package:postfolio/core/widgets/common/local_backend_banner.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/admin/presentation/widgets/acting_as_banner.dart';
import 'package:postfolio/features/app_update/presentation/controllers/app_update_controller.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart' show SkeletonizerConfig;

Future<void> main() {
  return Bootstrap.run(
    (prefs) => ProviderScope(
      retry: postfolioProviderRetry,
      observers: [
        AppProviderObserver(
          onUnexpectedError: (error, stackTrace) {
            SupabaseErrorMapper.onUnexpected?.call(error, stackTrace);
          },
        ),
      ],
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: TranslationProvider(child: const PostfolioApp()),
    ),
  );
}

class PostfolioApp extends HookConsumerWidget {
  const PostfolioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goRouter = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final prefs = ref.watch(appPreferencesProvider);
    AppHaptics.enabled = prefs.hapticsEnabled;
    final clock = ref.watch(clockProvider);

    // Precache the brand mark once on first frame so Login/Settings never pop in.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        precacheImage(
          const AssetImage(AppConstants.appLogoMarkAsset),
          context,
        ).ignore();
      });
      return null;
    }, const []);

    void handleQuietResume() {
      ref.read(currentDateProvider.notifier).refresh();
      final isDemo = ref.read(demoModeProvider);
      final authState = ref.read(authControllerProvider);
      if (isDemo || authState is! AuthStateAuthenticated) return;
      ref.invalidate(customersControllerProvider);
      ref.invalidate(oneTimeDepositsControllerProvider);
      ref.invalidate(recurringDepositsControllerProvider);
      ref.invalidate(rdLedgerSummariesProvider);
    }

    void handleUpdateResume() {
      ref.read(appUpdateControllerProvider.notifier).checkForUpdate().ignore();
    }

    final (materialThemeMode, lightTheme, darkTheme) = switch (themeMode) {
      AppThemeMode.light => (
        ThemeMode.light,
        AppTheme.lightTheme,
        AppTheme.darkTheme,
      ),
      AppThemeMode.dark => (
        ThemeMode.dark,
        AppTheme.lightTheme,
        AppTheme.darkTheme,
      ),
      AppThemeMode.accessibleSystem => (
        ThemeMode.system,
        AppTheme.accessibleLightTheme,
        AppTheme.accessibleDarkTheme,
      ),
      AppThemeMode.system => (
        ThemeMode.system,
        AppTheme.lightTheme,
        AppTheme.darkTheme,
      ),
    };

    return AppResumeListener(
      now: clock,
      minAwayDuration: Duration.zero,
      onResume: handleUpdateResume,
      child: AppResumeListener(
        now: clock,
        onResume: handleQuietResume,
        child: DynamicColorBuilder(
          builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
            ThemeData effectiveLightTheme = lightTheme;
            ThemeData effectiveDarkTheme = darkTheme;

            // If the user explicitly wants the accessible theme or disables wallpaper colors,
            // ignore Monet so strict high-contrast / brand colors stay intact.
            if (themeMode != AppThemeMode.accessibleSystem &&
                prefs.useDynamicColor) {
              if (lightDynamic != null) {
                effectiveLightTheme = AppTheme.buildTheme(
                  lightDynamic.harmonized(),
                );
              }
              if (darkDynamic != null) {
                effectiveDarkTheme = AppTheme.buildTheme(
                  darkDynamic.harmonized(),
                );
              }
            }

            return MaterialApp.router(
              title: t.appTitle,
              theme: effectiveLightTheme,
              darkTheme: effectiveDarkTheme,
              themeMode: materialThemeMode,
              scrollBehavior: const AppScrollBehavior(),
              routerConfig: goRouter,
              builder: (context, child) {
                final scheme = Theme.of(context).colorScheme;
                return RouteTitle(
                  router: goRouter,
                  child: AppExpressiveTheme(
                    child: SkeletonizerConfig(
                      data: AppTheme.skeletonizerConfig(scheme),
                      child: _AppBannerFrame(
                        child: child ?? const SizedBox.shrink(),
                      ),
                    ),
                  ),
                );
              },
              locale: TranslationProvider.of(context).flutterLocale,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocaleUtils.supportedLocales,
            );
          },
        ),
      ),
    );
  }
}

/// Overlays environment/mode banners ([ActingAsBanner], [DemoBanner], [LocalBackendBanner])
/// at the top of the viewport while keeping the root navigator full-screen.
///
/// Keeping the navigator full-screen (instead of shrinking it below a [Column]) preserves
/// native Android predictive-back corner geometry so exiting pages never curve underneath a
/// flat banner edge, while injecting the banner's measured height into [MediaQuery.padding.top]
/// so app bars and [SafeArea]s lay out cleanly below it.
class _AppBannerFrame extends ConsumerStatefulWidget {
  const _AppBannerFrame({required this.child});

  final Widget child;

  @override
  ConsumerState<_AppBannerFrame> createState() => _AppBannerFrameState();
}

class _AppBannerFrameState extends ConsumerState<_AppBannerFrame> {
  double _bannerHeight = 0;

  void _handleHeightChanged(double height) {
    if ((height - _bannerHeight).abs() < 0.5) return;
    if (!mounted) return;
    setState(() => _bannerHeight = height);
  }

  @override
  Widget build(BuildContext context) {
    final isActingAs = ref.watch(
      actingAsControllerProvider.select((state) => state.isActingAs),
    );
    final isDemoMode = ref.watch(demoModeProvider);
    final showLocalBanner = ref.watch(localBackendBannerVisibleProvider);
    final hasAnyBanner = isActingAs || isDemoMode || showLocalBanner;

    final mq = MediaQuery.of(context);
    final effectiveTop = hasAnyBanner
        ? math.max(mq.padding.top, _bannerHeight)
        : mq.padding.top;
    final effectiveViewTop = hasAnyBanner
        ? math.max(mq.viewPadding.top, _bannerHeight)
        : mq.viewPadding.top;

    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: mq.copyWith(
              padding: mq.padding.copyWith(top: effectiveTop),
              viewPadding: mq.viewPadding.copyWith(top: effectiveViewTop),
            ),
            child: WindowLayoutHost(child: widget.child),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _BannerHeightMeasurer(
            onHeightChanged: _handleHeightChanged,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ActingAsBanner(),
                MediaQuery.removePadding(
                  context: context,
                  removeTop: isActingAs,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [DemoBanner(), LocalBackendBanner()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BannerHeightMeasurer extends SingleChildRenderObjectWidget {
  const _BannerHeightMeasurer({required this.onHeightChanged, super.child});

  final ValueChanged<double> onHeightChanged;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBannerHeightMeasurer(onHeightChanged);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBannerHeightMeasurer renderObject,
  ) {
    renderObject.onHeightChanged = onHeightChanged;
  }
}

class _RenderBannerHeightMeasurer extends RenderProxyBox {
  _RenderBannerHeightMeasurer(this.onHeightChanged);

  ValueChanged<double> onHeightChanged;
  double? _lastReportedHeight;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (_lastReportedHeight == height) return;
    _lastReportedHeight = height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onHeightChanged(height);
    });
  }
}
