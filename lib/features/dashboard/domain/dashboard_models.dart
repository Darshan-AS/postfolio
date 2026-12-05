import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:intl/intl.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_monthly_operation_item.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';

part 'dashboard_models.freezed.dart';

/// Unified filter scope for the Dashboard Indian FY New Business bar chart.
enum DashboardChartScope {
  otd,
  rd,
  td,
  mis,
  nsc,
  kvp;

  OneTimeSchemeType? get oneTimeScheme => switch (this) {
    DashboardChartScope.td => OneTimeSchemeType.timeDeposit,
    DashboardChartScope.mis => OneTimeSchemeType.monthlyIncomeScheme,
    DashboardChartScope.nsc => OneTimeSchemeType.nationalSavingsCertificate,
    DashboardChartScope.kvp => OneTimeSchemeType.kisanVikasPatra,
    DashboardChartScope.otd || DashboardChartScope.rd => null,
  };
}

/// Active principal allocation for a single One-Time Deposit scheme.
@freezed
sealed class DashboardSchemeAllocation with _$DashboardSchemeAllocation {
  const factory DashboardSchemeAllocation({
    required OneTimeSchemeType scheme,
    required int activeCount,
    required int totalCount,
    required double activePrincipal,
    required double sharePercent,
  }) = _DashboardSchemeAllocation;
}

@freezed
sealed class DashboardMetrics with _$DashboardMetrics {
  const factory DashboardMetrics({
    required int totalCustomers,
    required int activeCustomers,
    required int totalRds,
    required int activeRds,
    required int totalOtds,
    required int activeOtds,
    required Map<OneTimeSchemeType, int> activeOtdsByScheme,
    required Map<OneTimeSchemeType, int> totalOtdsByScheme,
    @Default(0.0) double activeOtdPrincipal,
    @Default(0.0) double activeOtdProjectedMaturity,
    @Default(0.0) double activeRdMonthlyInstallment,
    @Default(0.0) double activeRdTotalCommitted,
    @Default(<DashboardSchemeAllocation>[])
    List<DashboardSchemeAllocation> schemeAllocations,
  }) = _DashboardMetrics;
}

/// Current-calendar-month RD collection progress shown on the Dashboard.
@freezed
sealed class DashboardRdProgress with _$DashboardRdProgress {
  const DashboardRdProgress._();

  const factory DashboardRdProgress({
    required DateTime month,
    @Default(0) int settledCount,
    @Default(0) int totalCount,
    @Default(0.0) double inHandAmount,
    @Default(0) int overdueCount,
  }) = _DashboardRdProgress;

  double get progress =>
      totalCount <= 0 ? 0.0 : (settledCount / totalCount).clamp(0.0, 1.0);

  int get progressPercent => (progress * 100).round();
}

@freezed
sealed class ChartDataPoint with _$ChartDataPoint {
  const factory ChartDataPoint({
    required int id,
    required String label,
    required double amount,
    required int count,
  }) = _ChartDataPoint;
}

/// Current vs previous Indian Financial Year headline summary for the chart card.
@freezed
sealed class DashboardFySummary with _$DashboardFySummary {
  const DashboardFySummary._();

  const factory DashboardFySummary({
    required int currentFyStart,
    required String currentFyLabel,
    required String previousFyLabel,
    @Default(0.0) double currentFyAmount,
    @Default(0) int currentFyCount,
    @Default(0.0) double previousFyAmount,
    @Default(0) int previousFyCount,
  }) = _DashboardFySummary;

  double? get amountDeltaPercent => previousFyAmount > 0
      ? ((currentFyAmount - previousFyAmount) / previousFyAmount) * 100
      : null;

  int get countDelta => currentFyCount - previousFyCount;
}

/// Pure calculations backing the Dashboard overview metrics, RD pulse, and FY charts.
abstract final class DashboardCalculator {
  static DashboardMetrics computeMetrics({
    required List<Customer> customers,
    required List<OneTimeDeposit> otds,
    required List<RecurringDeposit> rds,
  }) {
    final activeOtds = otds
        .where((d) => d.status == OneTimeDepositStatus.active)
        .toList();
    final activeRds = rds
        .where((d) => d.status == RecurringDepositStatus.active)
        .toList();

    final activeCustomerIds = <String>{};
    var activeOtdPrincipal = 0.0;
    var activeOtdProjectedMaturity = 0.0;
    for (final otd in activeOtds) {
      activeCustomerIds.add(otd.customerId);
      activeOtdPrincipal += otd.principalAmount;
      activeOtdProjectedMaturity += otd.maturityAmount;
    }

    var activeRdMonthlyInstallment = 0.0;
    var activeRdTotalCommitted = 0.0;
    for (final rd in activeRds) {
      activeCustomerIds.add(rd.customerId);
      if (rd.isCollectingMonthly) {
        activeRdMonthlyInstallment += rd.installmentAmount;
      }
      activeRdTotalCommitted += rd.totalScheduledAmount;
    }
    for (final rd in rds) {
      if (rd.status == RecurringDepositStatus.discontinued) {
        activeCustomerIds.add(rd.customerId);
      }
    }

    final activeCustomersCount = customers
        .where((c) => activeCustomerIds.contains(c.id))
        .length;

    final activeOtdsByScheme = <OneTimeSchemeType, int>{};
    final totalOtdsByScheme = <OneTimeSchemeType, int>{};
    final activePrincipalByScheme = <OneTimeSchemeType, double>{};

    for (final type in OneTimeSchemeType.values) {
      activeOtdsByScheme[type] = 0;
      totalOtdsByScheme[type] = 0;
      activePrincipalByScheme[type] = 0.0;
    }

    for (final otd in otds) {
      totalOtdsByScheme[otd.schemeType] =
          (totalOtdsByScheme[otd.schemeType] ?? 0) + 1;
      if (otd.status == OneTimeDepositStatus.active) {
        activeOtdsByScheme[otd.schemeType] =
            (activeOtdsByScheme[otd.schemeType] ?? 0) + 1;
        activePrincipalByScheme[otd.schemeType] =
            (activePrincipalByScheme[otd.schemeType] ?? 0.0) +
            otd.principalAmount;
      }
    }

    final schemeAllocations =
        <DashboardSchemeAllocation>[
          for (final type in OneTimeSchemeType.values)
            if ((totalOtdsByScheme[type] ?? 0) > 0)
              DashboardSchemeAllocation(
                scheme: type,
                activeCount: activeOtdsByScheme[type] ?? 0,
                totalCount: totalOtdsByScheme[type] ?? 0,
                activePrincipal: activePrincipalByScheme[type] ?? 0.0,
                sharePercent: activeOtdPrincipal > 0
                    ? ((activePrincipalByScheme[type] ?? 0.0) /
                              activeOtdPrincipal) *
                          100
                    : 0.0,
              ),
        ]..sort((a, b) {
          final byPrincipal = b.activePrincipal.compareTo(a.activePrincipal);
          if (byPrincipal != 0) return byPrincipal;
          return a.scheme.index.compareTo(b.scheme.index);
        });

    return DashboardMetrics(
      totalCustomers: customers.length,
      activeCustomers: activeCustomerIds.length > activeCustomersCount
          ? activeCustomerIds.length
          : activeCustomersCount,
      totalRds: rds.length,
      activeRds: activeRds.length,
      totalOtds: otds.length,
      activeOtds: activeOtds.length,
      activeOtdsByScheme: activeOtdsByScheme,
      totalOtdsByScheme: totalOtdsByScheme,
      activeOtdPrincipal: activeOtdPrincipal,
      activeOtdProjectedMaturity: activeOtdProjectedMaturity,
      activeRdMonthlyInstallment: activeRdMonthlyInstallment,
      activeRdTotalCommitted: activeRdTotalCommitted,
      schemeAllocations: schemeAllocations,
    );
  }

  static DashboardRdProgress computeCurrentMonthRdProgress({
    required List<RecurringDeposit> rds,
    required Map<String, RDLedgerSummary> summaries,
    required DateTime now,
  }) {
    final month = now.toMonthStart();
    var settledCount = 0;
    var totalCount = 0;
    var inHandAmount = 0.0;
    var overdueCount = 0;

    for (final rd in rds) {
      if (!rd.isCollectingMonthly) continue;
      final no = RDScheduleFactory.installmentNoFor(rd.startDate, month);
      if (no < 1 || no > rd.totalMonths) continue;

      final summary = summaries[rd.id] ?? RDLedgerSummary.pristine(rd, now);
      final installment = summary.installmentFor(rd, no, now);
      final priors = summary.priorOpenInstallments(rd, no, now);
      final item = RDMonthlyOperationItem(
        deposit: rd,
        installment: installment,
        summary: summary,
        priorOpen: priors,
        hasSummary: summaries.containsKey(rd.id),
      );

      totalCount++;
      if (item.isSettled) settledCount++;
      if (item.hasReadyForPo) inHandAmount += item.readyForPoAmount;
      if (item.hasOverdueDebt(now)) overdueCount++;
    }

    return DashboardRdProgress(
      month: month,
      settledCount: settledCount,
      totalCount: totalCount,
      inHandAmount: inHandAmount,
      overdueCount: overdueCount,
    );
  }

  static ({List<OneTimeDeposit> otds, List<RecurringDeposit> rds})
  _filterByScope({
    required List<OneTimeDeposit> otds,
    required List<RecurringDeposit> rds,
    required DashboardChartScope scope,
  }) {
    return switch (scope) {
      DashboardChartScope.otd => (otds: otds, rds: const <RecurringDeposit>[]),
      DashboardChartScope.rd => (otds: const <OneTimeDeposit>[], rds: rds),
      DashboardChartScope.td ||
      DashboardChartScope.mis ||
      DashboardChartScope.nsc ||
      DashboardChartScope.kvp => (
        otds: otds.where((d) => d.schemeType == scope.oneTimeScheme).toList(),
        rds: const <RecurringDeposit>[],
      ),
    };
  }

  static List<ChartDataPoint> computeChartSeries({
    required List<OneTimeDeposit> otds,
    required List<RecurringDeposit> rds,
    required DashboardChartScope scope,
    required int? selectedYear,
  }) {
    final scoped = _filterByScope(otds: otds, rds: rds, scope: scope);
    final filteredOtds = scoped.otds;
    final includedRds = scoped.rds;

    if (selectedYear == null) {
      final amountByYear = <int, double>{};
      final countByYear = <int, int>{};
      final labelByYear = <int, String>{};

      for (final otd in filteredOtds) {
        final year = otd.startDate.financialYearStart;
        amountByYear[year] = (amountByYear[year] ?? 0) + otd.principalAmount;
        countByYear[year] = (countByYear[year] ?? 0) + 1;
        labelByYear[year] = otd.startDate.financialYearLabel;
      }

      for (final rd in includedRds) {
        final year = rd.startDate.financialYearStart;
        amountByYear[year] = (amountByYear[year] ?? 0) + rd.installmentAmount;
        countByYear[year] = (countByYear[year] ?? 0) + 1;
        labelByYear[year] = rd.startDate.financialYearLabel;
      }

      final sortedYears = amountByYear.keys.toList()..sort();
      return [
        for (final year in sortedYears)
          ChartDataPoint(
            id: year,
            label: labelByYear[year]!,
            amount: amountByYear[year]!,
            count: countByYear[year]!,
          ),
      ];
    }

    final formatter = DateFormat('MMM yy', resolvedDateLocale());
    final fyMonths = List.generate(
      12,
      (index) => DateTime(selectedYear, 4 + index),
    );
    final amountByMonthYear = <int, double>{};
    final countByMonthYear = <int, int>{};

    for (final date in fyMonths) {
      final key = date.year * 100 + date.month;
      amountByMonthYear[key] = 0.0;
      countByMonthYear[key] = 0;
    }

    for (final otd in filteredOtds.where(
      (d) => d.startDate.financialYearStart == selectedYear,
    )) {
      final key = otd.startDate.year * 100 + otd.startDate.month;
      amountByMonthYear[key] =
          (amountByMonthYear[key] ?? 0) + otd.principalAmount;
      countByMonthYear[key] = (countByMonthYear[key] ?? 0) + 1;
    }

    for (final rd in includedRds.where(
      (d) => d.startDate.financialYearStart == selectedYear,
    )) {
      final key = rd.startDate.year * 100 + rd.startDate.month;
      amountByMonthYear[key] =
          (amountByMonthYear[key] ?? 0) + rd.installmentAmount;
      countByMonthYear[key] = (countByMonthYear[key] ?? 0) + 1;
    }

    return [
      for (final date in fyMonths)
        ChartDataPoint(
          id: date.year * 100 + date.month,
          label: formatter.format(date),
          amount: amountByMonthYear[date.year * 100 + date.month]!,
          count: countByMonthYear[date.year * 100 + date.month]!,
        ),
    ];
  }

  static DashboardFySummary computeFySummary({
    required List<OneTimeDeposit> otds,
    required List<RecurringDeposit> rds,
    required DashboardChartScope scope,
    required DateTime now,
  }) {
    final scoped = _filterByScope(otds: otds, rds: rds, scope: scope);
    final currentFyStart = now.financialYearStart;
    final previousFyStart = currentFyStart - 1;

    var currentAmount = 0.0;
    var currentCount = 0;
    var previousAmount = 0.0;
    var previousCount = 0;

    for (final otd in scoped.otds) {
      final fy = otd.startDate.financialYearStart;
      if (fy == currentFyStart) {
        currentAmount += otd.principalAmount;
        currentCount++;
      } else if (fy == previousFyStart) {
        previousAmount += otd.principalAmount;
        previousCount++;
      }
    }

    for (final rd in scoped.rds) {
      final fy = rd.startDate.financialYearStart;
      if (fy == currentFyStart) {
        currentAmount += rd.installmentAmount;
        currentCount++;
      } else if (fy == previousFyStart) {
        previousAmount += rd.installmentAmount;
        previousCount++;
      }
    }

    return DashboardFySummary(
      currentFyStart: currentFyStart,
      currentFyLabel: DateTime(currentFyStart, 4).financialYearLabel,
      previousFyLabel: DateTime(previousFyStart, 4).financialYearLabel,
      currentFyAmount: currentAmount,
      currentFyCount: currentCount,
      previousFyAmount: previousAmount,
      previousFyCount: previousCount,
    );
  }
}
