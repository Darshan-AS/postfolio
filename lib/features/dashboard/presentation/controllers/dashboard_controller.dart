import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/dashboard/domain/dashboard_models.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:postfolio/features/dashboard/domain/dashboard_models.dart'
    show
        ChartDataPoint,
        DashboardChartScope,
        DashboardFySummary,
        DashboardMetrics,
        DashboardRdProgress,
        DashboardSchemeAllocation;

part 'dashboard_controller.g.dart';

@riverpod
DashboardMetrics dashboardMetricsData(Ref ref) {
  final customers =
      ref.watch(customersControllerProvider).value ?? <Customer>[];
  final otds =
      ref.watch(oneTimeDepositsControllerProvider).value ?? <OneTimeDeposit>[];
  final rds =
      ref.watch(recurringDepositsControllerProvider).value ??
      <RecurringDeposit>[];

  return DashboardCalculator.computeMetrics(
    customers: customers,
    otds: otds,
    rds: rds,
  );
}

@riverpod
DashboardRdProgress dashboardRdProgress(Ref ref) {
  final rds =
      ref.watch(recurringDepositsControllerProvider).value ??
      <RecurringDeposit>[];
  final summaries =
      ref.watch(rdLedgerSummariesProvider).value ??
      const <String, RDLedgerSummary>{};
  final now = ref.watch(currentDateProvider);

  return DashboardCalculator.computeCurrentMonthRdProgress(
    rds: rds,
    summaries: summaries,
    now: now,
  );
}

@riverpod
class DashboardChartSelectedYear extends _$DashboardChartSelectedYear {
  @override
  int? build() => null;

  void setYear(int? year) => state = year;
}

@riverpod
class DashboardChartScopeController extends _$DashboardChartScopeController {
  @override
  DashboardChartScope build() => DashboardChartScope.otd;

  void setScope(DashboardChartScope scope) => state = scope;

  void toggleScope(DashboardChartScope scope) {
    state = state == scope ? DashboardChartScope.otd : scope;
  }
}

@riverpod
List<ChartDataPoint> dashboardChartSeries(Ref ref) {
  final otds =
      ref.watch(oneTimeDepositsControllerProvider).value ?? <OneTimeDeposit>[];
  final rds =
      ref.watch(recurringDepositsControllerProvider).value ??
      <RecurringDeposit>[];
  final scope = ref.watch(dashboardChartScopeControllerProvider);
  final selectedYear = ref.watch(dashboardChartSelectedYearProvider);

  return DashboardCalculator.computeChartSeries(
    otds: otds,
    rds: rds,
    scope: scope,
    selectedYear: selectedYear,
  );
}

@riverpod
DashboardFySummary dashboardFySummary(Ref ref) {
  final otds =
      ref.watch(oneTimeDepositsControllerProvider).value ?? <OneTimeDeposit>[];
  final rds =
      ref.watch(recurringDepositsControllerProvider).value ??
      <RecurringDeposit>[];
  final scope = ref.watch(dashboardChartScopeControllerProvider);
  final now = ref.watch(currentDateProvider);

  return DashboardCalculator.computeFySummary(
    otds: otds,
    rds: rds,
    scope: scope,
    now: now,
  );
}
