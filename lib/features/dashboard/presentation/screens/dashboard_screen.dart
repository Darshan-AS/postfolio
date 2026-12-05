import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_refresh_indicator.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/core/widgets/layout/shell_app_bar.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';
import 'package:postfolio/features/admin/presentation/controllers/acting_as_controller.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_chart_section.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_metrics_row.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_rd_progress_card.dart';
import 'package:postfolio/features/dashboard/presentation/widgets/dashboard_scheme_breakdown.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/profile/presentation/controllers/profile_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:skeletonizer/skeletonizer.dart';

class DashboardScreen extends HookConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scrollController = useTabScrollController(0);

    useEffect(() {
      Future.microtask(
        () => ref
            .read(rDMonthlyOperationsActionsProvider.notifier)
            .ensureSummaries(month: ref.read(currentDateProvider)),
      );
      return null;
    }, const []);

    final customersState = ref.watch(customersControllerProvider);
    final otdsState = ref.watch(oneTimeDepositsControllerProvider);
    final rdsState = ref.watch(recurringDepositsControllerProvider);
    final now = ref.watch(currentDateProvider);

    final metrics = ref.watch(dashboardMetricsDataProvider);
    final rdProgress = ref.watch(dashboardRdProgressProvider);

    final isInitialLoading =
        (customersState.isLoading && !customersState.hasValue) ||
        (otdsState.isLoading && !otdsState.hasValue) ||
        (rdsState.isLoading && !rdsState.hasValue);

    final hasBlockingError =
        !isInitialLoading &&
        ((customersState.hasError && !customersState.hasValue) ||
            (otdsState.hasError && !otdsState.hasValue) ||
            (rdsState.hasError && !rdsState.hasValue));
    final firstError =
        customersState.error ?? otdsState.error ?? rdsState.error;

    final showRdPulse = isInitialLoading || rdProgress.totalCount > 0;
    final showSchemes =
        isInitialLoading || metrics.schemeAllocations.isNotEmpty;

    Future<void> refreshAll() async {
      ref.invalidate(isAdminProvider);
      ref.invalidate(profileControllerProvider);
      ref.invalidate(customersControllerProvider);
      ref.invalidate(oneTimeDepositsControllerProvider);
      ref.invalidate(recurringDepositsControllerProvider);
      ref.invalidate(rdLedgerSummariesProvider);
      await Future.wait([
        ref.read(customersControllerProvider.future),
        ref.read(oneTimeDepositsControllerProvider.future),
        ref.read(recurringDepositsControllerProvider.future),
      ]);
    }

    void openOtds({List<OneTimeSchemeType> schemeFilters = const []}) {
      ref
          .read(oneTimeListCriteriaProvider.notifier)
          .applyPreset(
            statusFilters: const [OneTimeDepositStatus.active],
            schemeFilters: schemeFilters,
          );
      const OneTimeDepositsRoute().go(context);
    }

    void openRdAccounts() {
      ref
          .read(recurringListCriteriaProvider.notifier)
          .applyPreset(statusFilters: const [RecurringDepositStatus.active]);
      ref
          .read(rDViewModeControllerProvider.notifier)
          .setMode(RDViewMode.accounts);
      RecurringDepositsRoute(view: RDViewMode.accounts.queryValue).go(context);
    }

    void openRdHub() {
      ref.read(rDHubMonthProvider.notifier).resetToCurrentMonth();
      ref.read(rDHubFiltersProvider.notifier).applyPreset();
      ref
          .read(rDViewModeControllerProvider.notifier)
          .setMode(RDViewMode.monthlyHub);
      RecurringDepositsRoute(
        view: RDViewMode.monthlyHub.queryValue,
      ).go(context);
    }

    final portfolioCards = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardMetricsRow(
          metrics: metrics,
          onTapOtdBook: openOtds,
          onTapRdBook: openRdAccounts,
          onTapCustomers: () => const CustomersRoute().go(context),
          onTapRds: openRdAccounts,
          onTapOtds: openOtds,
        ),
        if (showSchemes) ...[
          AppSpacings.gapLg,
          DashboardSchemeBreakdown(
            metrics: metrics,
            onSchemeTap: (scheme) => openOtds(schemeFilters: [scheme]),
          ),
        ],
      ],
    );

    return PrimaryScrollController(
      controller: scrollController,
      child: Scaffold(
        appBar: ShellAppBar(
          title: t.nav.dashboard,
          actions: [_FyBadge(label: now.financialYearLabel)],
        ),
        body: SafeArea(
          bottom: false,
          child: hasBlockingError
              ? ErrorStateView(
                  message: firstError.toString(),
                  onRetry: refreshAll,
                )
              : AppRefreshIndicator(
                  onRefresh: refreshAll,
                  child: SingleChildScrollView(
                    controller: scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      AppDimensions.pageMargin,
                      AppDimensions.paddingSm,
                      AppDimensions.pageMargin,
                      AppBottomPadding.of(
                        context,
                        minimum: AppDimensions.paddingXl,
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppDimensions.maxContentWidth,
                        ),
                        child: Skeletonizer(
                          enabled: isInitialLoading,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isExpanded =
                                  constraints.maxWidth >=
                                  AppDimensions.breakpointExpanded;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (showRdPulse) ...[
                                    DashboardRdProgressCard(
                                      progress: rdProgress,
                                      onOpenHub: openRdHub,
                                    ),
                                    // DetailSectionTitle carries 8dp top padding, so 8dp here yields
                                    // a uniform 16dp gap above the Portfolio section.
                                    AppSpacings.gapSm,
                                  ],
                                  DetailSectionTitle(
                                    t.dashboard.portfolio.title,
                                  ),
                                  if (isExpanded)
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: portfolioCards),
                                        AppSpacings.gapLg,
                                        const Expanded(
                                          child: DashboardChartSection(),
                                        ),
                                      ],
                                    )
                                  else ...[
                                    portfolioCards,
                                    AppSpacings.gapLg,
                                    const DashboardChartSection(),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _FyBadge extends StatelessWidget {
  const _FyBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);

    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: AppDimensions.paddingXs),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppDimensions.largeTextScale,
          child: Material(
            color: scheme.secondaryContainer,
            shape: AppShapes.pill,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.paddingMd,
                vertical: AppDimensions.paddingXs,
              ),
              child: Text(
                label,
                style: emphasized.labelMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                ),
                maxLines: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
