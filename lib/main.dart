import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/bootstrap/bootstrap.dart';
import 'package:postfolio/core/constants/app_constants.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/providers/theme_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_scroll_behavior.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/widgets/common/app_resume_listener.dart';
import 'package:postfolio/core/widgets/common/demo_banner.dart';
import 'package:postfolio/core/widgets/common/local_backend_banner.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/admin/presentation/widgets/acting_as_banner.dart';
import 'package:postfolio/features/app_version/presentation/widgets/app_version_gate.dart';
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

    ThemeData lightTheme = AppTheme.lightTheme;
    ThemeData darkTheme = AppTheme.darkTheme;
    ThemeMode materialThemeMode = ThemeMode.system;

    switch (themeMode) {
      case AppThemeMode.light:
        materialThemeMode = ThemeMode.light;
        break;
      case AppThemeMode.dark:
        materialThemeMode = ThemeMode.dark;
        break;
      case AppThemeMode.accessibleSystem:
        materialThemeMode = ThemeMode.system;
        lightTheme = AppTheme.accessibleLightTheme;
        darkTheme = AppTheme.accessibleDarkTheme;
        break;
      case AppThemeMode.system:
        materialThemeMode = ThemeMode.system;
        break;
    }

    return AppResumeListener(
      now: clock,
      onResume: handleQuietResume,
      child: DynamicColorBuilder(
        builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
          ThemeData effectiveLightTheme = lightTheme;
          ThemeData effectiveDarkTheme = darkTheme;

          // If the user explicitly wants the accessible theme or disables wallpaper colors,
          // ignore Monet so strict high-contrast / brand colors stay intact.
          if (themeMode == AppThemeMode.accessibleSystem) {
            effectiveLightTheme = AppTheme.accessibleLightTheme;
            effectiveDarkTheme = AppTheme.accessibleDarkTheme;
          } else if (prefs.useDynamicColor) {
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
                    child: AppVersionGate(
                      child: _AppBannerFrame(
                        child: child ?? const SizedBox.shrink(),
                      ),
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
    );
  }
}

/// Pins environment/mode banners ([ActingAsBanner], [DemoBanner], [LocalBackendBanner]) above
/// the root navigator so they stay visible on pushed detail, form, profile, and settings
/// routes, removing redundant top safe-area padding below each visible banner while keeping
/// the router subtree topology invariant.
class _AppBannerFrame extends ConsumerWidget {
  const _AppBannerFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActingAs = ref.watch(
      actingAsControllerProvider.select((state) => state.isActingAs),
    );
    final isDemoMode = ref.watch(demoModeProvider);
    final showLocalBanner = ref.watch(localBackendBannerVisibleProvider);
    final hasAnyBanner = isActingAs || isDemoMode || showLocalBanner;

    return Column(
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
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: hasAnyBanner,
            child: child,
          ),
        ),
      ],
    );
  }
}
