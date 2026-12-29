import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:go_router/go_router.dart';

import 'package:postfolio/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_form_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_detail_screen.dart';
import 'package:postfolio/features/main_shell/presentation/screens/main_shell_scaffold.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposits_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_form_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/customers/presentation/screens/customer_detail_screen.dart';
import 'package:postfolio/features/customers/presentation/screens/customer_form_screen.dart';
import 'package:postfolio/features/customers/presentation/screens/customers_screen.dart';
import 'package:postfolio/features/auth/domain/auth_state.dart';
import 'package:postfolio/features/auth/presentation/screens/login_screen.dart';
import 'package:postfolio/features/auth/presentation/controllers/auth_controller.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/routing/app_routes.dart';
import 'package:postfolio/core/widgets/layout/entity_hero.dart';
import 'package:postfolio/features/profile/presentation/screens/profile_edit_screen.dart';
import 'package:postfolio/features/profile/presentation/screens/profile_screen.dart';
import 'package:postfolio/features/settings/presentation/screens/settings_screen.dart';

part 'app_router.g.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _dashboardNavigatorKey =
    GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _depositsNavigatorKey =
    GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _rdNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _customersNavigatorKey =
    GlobalKey<NavigatorState>();

bool _isSafeInternalRedirect(String? target) =>
    target != null &&
    target.startsWith('/') &&
    !target.startsWith('//') &&
    !target.startsWith(AppRoutes.login);

String _defaultStartLocation(Ref ref) {
  try {
    return ref.read(appPreferencesProvider).startTab.routeLocation;
  } catch (_) {
    return AppRoutes.dashboard;
  }
}

@Riverpod(keepAlive: true)
GoRouter goRouter(Ref ref) {
  final listenable = ValueNotifier<bool>(false);

  ref.listen(authControllerProvider, (prev, next) {
    listenable.value = !listenable.value;
  });

  final initialStartLocation = _defaultStartLocation(ref);

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    // The detail screens are pages of this navigator.
    observers: [EntityHeroBackSwipe()],
    initialLocation: initialStartLocation,
    routes: [
      GoRoute(
        path: '/',
        redirect: (context, state) {
          if (state.uri.queryParameters.isNotEmpty) {
            return Uri(
              path: AppRoutes.login,
              queryParameters: state.uri.queryParameters,
            ).toString();
          }
          return _defaultStartLocation(ref);
        },
      ),
      ...$appRoutes,
    ],
    refreshListenable: listenable,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final isAuth = authState is AuthStateAuthenticated;
      final isLoggingIn = state.matchedLocation == AppRoutes.login;
      final defaultStart = _defaultStartLocation(ref);

      if (!isAuth && !isLoggingIn) {
        final query = state.uri.queryParameters;
        // Preserve OAuth PKCE callback params (`?code=...` / `?error=...`) directly on /login.
        if (query.containsKey('code') || query.containsKey('error')) {
          return Uri(path: AppRoutes.login, queryParameters: query).toString();
        }
        final requested = state.uri.toString();
        if (requested != '/' && requested != defaultStart) {
          return Uri(
            path: AppRoutes.login,
            queryParameters: {'redirect': requested},
          ).toString();
        }
        return AppRoutes.login;
      }

      if (isAuth && isLoggingIn) {
        final target = state.uri.queryParameters['redirect'];
        if (_isSafeInternalRedirect(target)) {
          return target;
        }
        return defaultStart;
      }

      return null;
    },
  );

  ref.onDispose(() {
    listenable.dispose();
    router.dispose();
  });

  return router;
}

@TypedStatefulShellRoute<MainShellRoute>(
  branches: <TypedStatefulShellBranch<StatefulShellBranchData>>[
    TypedStatefulShellBranch<DashboardBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<DashboardRoute>(path: AppRoutes.dashboard),
      ],
    ),
    TypedStatefulShellBranch<DepositsBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<OneTimeDepositsRoute>(
          path: AppRoutes.deposits,
          routes: [
            TypedGoRoute<OneTimeDepositCreateRoute>(path: AppRoutes.newRoute),
            TypedGoRoute<OneTimeDepositDetailRoute>(
              path: AppRoutes.otdIdParam,
              routes: [
                TypedGoRoute<OneTimeDepositEditRoute>(
                  path: AppRoutes.editRoute,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    TypedStatefulShellBranch<RdBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<RecurringDepositsRoute>(
          path: AppRoutes.rd,
          routes: [
            TypedGoRoute<RecurringDepositCreateRoute>(path: AppRoutes.newRoute),
            TypedGoRoute<RecurringDepositDetailRoute>(
              path: AppRoutes.rdIdParam,
              routes: [
                TypedGoRoute<RecurringDepositEditRoute>(
                  path: AppRoutes.editRoute,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    TypedStatefulShellBranch<CustomersBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<CustomersRoute>(
          path: AppRoutes.customers,
          routes: [
            TypedGoRoute<CustomerCreateRoute>(path: AppRoutes.newRoute),
            TypedGoRoute<CustomerDetailRoute>(
              path: AppRoutes.customerIdParam,
              routes: [
                TypedGoRoute<CustomerEditRoute>(path: AppRoutes.editRoute),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
)
class MainShellRoute extends StatefulShellRouteData {
  const MainShellRoute();

  @override
  Widget builder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) {
    return MainShellScaffold(navigationShell: navigationShell);
  }
}

class DashboardBranch extends StatefulShellBranchData {
  const DashboardBranch();

  static final GlobalKey<NavigatorState> $navigatorKey = _dashboardNavigatorKey;
}

class DepositsBranch extends StatefulShellBranchData {
  const DepositsBranch();

  static final GlobalKey<NavigatorState> $navigatorKey = _depositsNavigatorKey;
}

class RdBranch extends StatefulShellBranchData {
  const RdBranch();

  static final GlobalKey<NavigatorState> $navigatorKey = _rdNavigatorKey;
}

class CustomersBranch extends StatefulShellBranchData {
  const CustomersBranch();

  static final GlobalKey<NavigatorState> $navigatorKey = _customersNavigatorKey;
}

class DashboardRoute extends GoRouteData with $DashboardRoute {
  const DashboardRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return const DashboardScreen();
  }
}

class OneTimeDepositsRoute extends GoRouteData with $OneTimeDepositsRoute {
  final String? selected;
  const OneTimeDepositsRoute({this.selected});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return OneTimeDepositsScreen(selectedDepositId: selected);
  }
}

class OneTimeDepositCreateRoute extends GoRouteData
    with $OneTimeDepositCreateRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String? customerId;
  const OneTimeDepositCreateRoute({this.customerId});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return OneTimeDepositFormScreen(initialCustomerId: customerId);
  }
}

class OneTimeDepositDetailRoute extends GoRouteData
    with $OneTimeDepositDetailRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String otdId;

  /// Where the row that opened the screen is (`EntityHero.tagFrom`). Not part of the URL.
  final String? $extra;
  const OneTimeDepositDetailRoute(this.otdId, {this.$extra});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return OneTimeDepositDetailScreen(depositId: otdId, openedFrom: $extra);
  }
}

class OneTimeDepositEditRoute extends GoRouteData
    with $OneTimeDepositEditRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String otdId;
  const OneTimeDepositEditRoute(this.otdId);

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return OneTimeDepositFormScreen(depositId: otdId);
  }
}

class RecurringDepositsRoute extends GoRouteData with $RecurringDepositsRoute {
  final String? view;
  final String? month;
  final String? selected;
  const RecurringDepositsRoute({this.view, this.month, this.selected});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return RecurringDepositsScreen(
      initialView: view,
      initialMonth: month,
      selectedDepositId: selected,
    );
  }
}

class RecurringDepositCreateRoute extends GoRouteData
    with $RecurringDepositCreateRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String? customerId;
  const RecurringDepositCreateRoute({this.customerId});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return RecurringDepositFormScreen(initialCustomerId: customerId);
  }
}

class RecurringDepositDetailRoute extends GoRouteData
    with $RecurringDepositDetailRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String rdId;
  final String? tab;

  /// Where the row that opened the screen is (`EntityHero.tagFrom`). Not part of the URL.
  final String? $extra;
  const RecurringDepositDetailRoute(this.rdId, {this.tab, this.$extra});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return RecurringDepositDetailScreen(
      depositId: rdId,
      initialTab: tab,
      openedFrom: $extra,
    );
  }
}

class RecurringDepositEditRoute extends GoRouteData
    with $RecurringDepositEditRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String rdId;
  const RecurringDepositEditRoute(this.rdId);

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return RecurringDepositFormScreen(depositId: rdId);
  }
}

class CustomersRoute extends GoRouteData with $CustomersRoute {
  final String? selected;
  const CustomersRoute({this.selected});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return CustomersScreen(selectedCustomerId: selected);
  }
}

class CustomerCreateRoute extends GoRouteData with $CustomerCreateRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  const CustomerCreateRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return const CustomerFormScreen();
  }
}

class CustomerDetailRoute extends GoRouteData with $CustomerDetailRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String customerId;

  /// Where the row that opened the screen is (`EntityHero.tagFrom`). Not part of the URL.
  final String? $extra;
  const CustomerDetailRoute(this.customerId, {this.$extra});

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return CustomerDetailScreen(customerId: customerId, openedFrom: $extra);
  }
}

class CustomerEditRoute extends GoRouteData with $CustomerEditRoute {
  static final GlobalKey<NavigatorState> $parentNavigatorKey =
      _rootNavigatorKey;

  final String customerId;
  const CustomerEditRoute(this.customerId);

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return CustomerFormScreen(customerId: customerId);
  }
}

@TypedGoRoute<LoginRoute>(path: AppRoutes.login)
class LoginRoute extends GoRouteData with $LoginRoute {
  const LoginRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const LoginScreen();
}

@TypedGoRoute<ProfileRoute>(
  path: AppRoutes.profile,
  routes: [TypedGoRoute<ProfileEditRoute>(path: AppRoutes.editRoute)],
)
class ProfileRoute extends GoRouteData with $ProfileRoute {
  /// Where the avatar button that opened the screen sits (`EntityHero.tagFrom`). Not part of the URL.
  final String? $extra;
  const ProfileRoute({this.$extra});

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      ProfileScreen(openedFrom: $extra);
}

class ProfileEditRoute extends GoRouteData with $ProfileEditRoute {
  const ProfileEditRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const ProfileEditScreen();
}

@TypedGoRoute<SettingsRoute>(path: AppRoutes.settings)
class SettingsRoute extends GoRouteData with $SettingsRoute {
  const SettingsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const SettingsScreen();
}
