import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/routing/app_routes.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/features/profile/presentation/widgets/agent_avatar.dart';
import 'package:postfolio/i18n/strings.g.dart';

void main() {
  group('AgentAvatarPhoto', () {
    testWidgets('renders initials directly when photoUrl is empty or null', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SizedBox(
              width: 48,
              height: 48,
              child: AgentAvatarPhoto(initial: 'JG', photoUrl: null),
            ),
          ),
        ),
      );

      expect(find.text('JG'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets(
      'wraps NetworkImage in ResizeImage with cache dimensions and keeps initials fallback',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MediaQuery(
              data: MediaQueryData(devicePixelRatio: 2.0),
              child: Scaffold(
                body: SizedBox(
                  width: 48,
                  height: 48,
                  child: AgentAvatarPhoto(
                    initial: 'BW',
                    photoUrl: 'https://example.com/avatar.png',
                    cacheLogicalSize: 48,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('BW'), findsOneWidget);
        final image = tester.widget<Image>(find.byType(Image));
        expect(image.image, isA<ResizeImage>());
        final resized = image.image as ResizeImage;
        expect(resized.width, 96);
        expect(resized.height, 96);
      },
    );
  });

  group('RouteTitle', () {
    test('resolves localized titles for every app route', () {
      expect(
        RouteTitle.resolveForPath(AppRoutes.dashboard),
        '${t.nav.dashboard} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(AppRoutes.deposits),
        '${t.nav.oneTimeDeposits} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(AppRoutes.rd),
        '${t.nav.recurringDeposits} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(AppRoutes.customers),
        '${t.nav.customers} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(AppRoutes.settings),
        '${t.settings.title} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(AppRoutes.profile),
        '${t.settings.profileTitle} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(
          '${AppRoutes.profile}/${AppRoutes.editRoute}',
        ),
        '${t.settings.editProfile} — ${t.appTitle}',
      );
      expect(
        RouteTitle.resolveForPath(AppRoutes.login),
        '${t.auth.welcome} — ${t.appTitle}',
      );
      expect(RouteTitle.resolveForPath('/unknown'), t.appTitle);
      expect(RouteTitle.format('  '), t.appTitle);
    });

    testWidgets('updates Title widget when GoRouter navigates', (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.dashboard,
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (_, _) => const Scaffold(body: Text('Dash')),
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (_, _) => const Scaffold(body: Text('Set')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          builder: (context, child) =>
              RouteTitle(router: router, child: child!),
        ),
      );
      await tester.pumpAndSettle();

      var titleWidget = tester.widget<Title>(find.byType(Title).last);
      expect(titleWidget.title, '${t.nav.dashboard} — ${t.appTitle}');

      router.go(AppRoutes.settings);
      await tester.pumpAndSettle();

      titleWidget = tester.widget<Title>(find.byType(Title).last);
      expect(titleWidget.title, '${t.settings.title} — ${t.appTitle}');
    });
  });
}
