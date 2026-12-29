import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/mocks/fake_data_source.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/features/auth/data/auth_repository.dart';
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/features/customers/data/customer_repository.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/dashboard/domain/dashboard_models.dart';
import 'package:postfolio/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_chart_section.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_metrics_row.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_rd_progress_card.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_scheme_breakdown.dart';
import 'package:postfolio/features/one_time_deposits/data/one_time_deposit_repository.dart';
import 'package:postfolio/features/profile/data/profile_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/fake_rd_ledger_repository.dart';
import 'package:postfolio/features/recurring_deposits/data/rd_ledger_repository_provider.dart';
import 'package:postfolio/features/recurring_deposits/data/recurring_deposit_repository.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart' show SkeletonizerConfig;

/// Layout, spacing, responsive structure, conditional sections, and error handling on DashboardScreen.
void main() {
  final source = FakeDataSource();

  Future<ProviderContainer> pumpDashboard(
    WidgetTester tester, {
    required double width,
    double height = 1800,
    DateTime? clock,
    bool emptyOtds = false,
    bool emptyRds = false,
  }) async {
    tester.view.physicalSize = Size(width, height) * 2;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final effectiveNow = clock ?? FakeDataSource.defaultReferenceDate;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final authRepo = FakeAuthRepository(
      initialUser: const AuthUser(id: 'agent-1', email: 'agent@postfolio.dev'),
    );
    addTearDown(authRepo.dispose);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(() => effectiveNow),
        authRepositoryProvider.overrideWithValue(authRepo),
        profileRepositoryProvider.overrideWithValue(
          FakeProfileRepository.demo(today: effectiveNow),
        ),
        customerRepositoryProvider.overrideWithValue(
          FakeCustomerRepository(customers: source.customers),
        ),
        oneTimeDepositRepositoryProvider.overrideWithValue(
          FakeOneTimeDepositRepository(
            deposits: emptyOtds ? const [] : source.oneTimeDeposits,
          ),
        ),
        recurringDepositRepositoryProvider.overrideWithValue(
          FakeRecurringDepositRepository(
            deposits: emptyRds ? const [] : source.recurringDeposits,
          ),
        ),
        rdLedgerRepositoryProvider.overrideWithValue(
          FakeRDLedgerRepository(
            transactions: emptyRds ? const {} : source.rdTransactions,
            poDeposits: emptyRds ? const {} : source.rdPoDeposits,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: SkeletonizerConfig(
              data: AppTheme.skeletonizerConfig(Theme.of(context).colorScheme),
              child: child!,
            ),
          ),
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    return container;
  }

  group('Dashboard redesigned layout', () {
    testWidgets(
      'renders AppBar FY badge, RD progress, portfolio hero, compact 2x2 scheme mix, and FY chart in order on mobile',
      (tester) async {
        await pumpDashboard(tester, width: 412);

        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('FY 26-27'),
          ),
          findsOneWidget,
        );
        expect(find.byType(DashboardRdProgressCard), findsOneWidget);
        expect(find.byType(DashboardMetricsRow), findsOneWidget);
        expect(find.byType(DashboardSchemeBreakdown), findsOneWidget);
        expect(find.byType(DashboardChartSection), findsOneWidget);

        final rdPulseRect = tester.getRect(
          find.byType(DashboardRdProgressCard),
        );
        final heroRect = tester.getRect(find.byType(DashboardMetricsRow));
        final schemeRect = tester.getRect(
          find.byType(DashboardSchemeBreakdown),
        );
        final chartRect = tester.getRect(find.byType(DashboardChartSection));

        expect(heroRect.top, greaterThan(rdPulseRect.bottom - 1));
        expect(schemeRect.top, greaterThan(heroRect.bottom - 1));
        expect(chartRect.top, greaterThan(schemeRect.bottom - 1));
        expect(
          schemeRect.top - heroRect.bottom,
          closeTo(AppDimensions.paddingLg, 0.5),
        );
        expect(
          chartRect.top - schemeRect.bottom,
          closeTo(AppDimensions.paddingLg, 0.5),
        );
      },
    );

    testWidgets(
      'aligns portfolio + scheme mix beside FY chart on expanded desktop width',
      (tester) async {
        await pumpDashboard(tester, width: 1120);

        final rdPulseRect = tester.getRect(
          find.byType(DashboardRdProgressCard),
        );
        final heroRect = tester.getRect(find.byType(DashboardMetricsRow));
        final chartRect = tester.getRect(find.byType(DashboardChartSection));

        expect(
          chartRect.left,
          greaterThan(heroRect.right),
          reason: 'chart sits in right column beside portfolio on desktop',
        );
        expect(
          chartRect.top,
          closeTo(rdPulseRect.top, 0.5),
          reason: 'both desktop columns start on the same top baseline',
        );
      },
    );

    testWidgets('chart controls keep 48dp minimum interactive height', (
      tester,
    ) async {
      await pumpDashboard(tester, width: 700);
      final card = find.byType(DashboardChartSection);

      final aggregation = tester.getRect(
        find.descendant(
          of: card,
          matching: find.byType(AppButtonGroup<ChartAggregation>),
        ),
      );
      final scope = tester.getRect(
        find.descendant(
          of: card,
          matching: find.byType(AppButtonGroup<DashboardChartScope>),
        ),
      );

      expect(
        aggregation.height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );
      expect(scope.height, greaterThanOrEqualTo(kMinInteractiveDimension));
    });

    testWidgets('hides Scheme Allocation card when OTD portfolio is empty', (
      tester,
    ) async {
      await pumpDashboard(tester, width: 412, emptyOtds: true);

      expect(find.text(t.dashboard.portfolio.title), findsOneWidget);
      expect(find.text(t.dashboard.schemeMix.title), findsNothing);
      expect(find.byType(DashboardSchemeBreakdown), findsNothing);
    });

    testWidgets('hides RD progress card when RD portfolio is empty', (
      tester,
    ) async {
      await pumpDashboard(tester, width: 412, emptyRds: true);

      expect(find.byType(DashboardRdProgressCard), findsNothing);
      expect(find.byType(DashboardMetricsRow), findsOneWidget);
    });

    testWidgets('surfaces ErrorStateView on blocking provider failure', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final authRepo = FakeAuthRepository(
        initialUser: const AuthUser(
          id: 'agent-1',
          email: 'agent@postfolio.dev',
        ),
      );
      addTearDown(authRepo.dispose);

      final errorContainer = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(() => DateTime(2026, 4, 20)),
          authRepositoryProvider.overrideWithValue(authRepo),
          customersControllerProvider.overrideWithBuild(
            (_, _) => Stream.error('Network error'),
          ),
          oneTimeDepositRepositoryProvider.overrideWithValue(
            FakeOneTimeDepositRepository(deposits: const []),
          ),
          recurringDepositRepositoryProvider.overrideWithValue(
            FakeRecurringDepositRepository(deposits: const []),
          ),
          rdLedgerRepositoryProvider.overrideWithValue(
            FakeRDLedgerRepository(),
          ),
        ],
      );
      addTearDown(errorContainer.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: errorContainer,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorStateView), findsOneWidget);
      expect(find.textContaining('Network error'), findsOneWidget);
    });

    testWidgets(
      'DashboardSchemeBreakdown renders compact single-line header and all 4 scheme tiles',
      (tester) async {
        await pumpDashboard(tester, width: 412);
        final breakdown = find.byType(DashboardSchemeBreakdown);
        expect(
          find.descendant(
            of: breakdown,
            matching: find.text(t.dashboard.schemeMix.schemeCount(count: 4)),
          ),
          findsOneWidget,
        );
        for (final scheme in OneTimeSchemeType.values) {
          expect(
            find.descendant(
              of: breakdown,
              matching: find.text(scheme.shortName),
            ),
            findsOneWidget,
          );
        }
      },
    );
  });
}
