import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projection.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installment_tile.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Passbook month list: an optional collapsed Opening Balance section for pre-onboarding
/// baseline months, followed by one group per schedule year in chronological order. Each
/// year group is a header row (carrying the year's ending PO balance when deposited) and,
/// while open, its months as grouped tiles below it.
///
/// The year holding the next due month starts expanded; baseline and other years start
/// collapsed.
class RDYearlyAccordion extends HookWidget {
  final String rdId;
  final List<RDInstallment> installments;
  final DateTime now;

  /// The month the customer owes on next (`null` when everything is paid).
  final int? nextDueNo;
  final ValueChanged<RDInstallment> onTapMonth;

  const RDYearlyAccordion({
    super.key,
    required this.rdId,
    required this.installments,
    required this.now,
    required this.nextDueNo,
    required this.onTapMonth,
  });

  @override
  Widget build(BuildContext context) {
    final baseline = useMemoized(
      () => RDLedgerProjection.baselineSummaryOf(installments),
      [installments],
    );
    final postBaseline = useMemoized(
      () => baseline == null
          ? installments
          : installments
                .where((i) => !i.isOpeningBaseline)
                .toList(growable: false),
      [installments, baseline],
    );
    // Bucketing walks every post-baseline month; do it once per projection / clock tick.
    final years = useMemoized(
      () => RDLedgerProjection.yearlyBucketsAt(postBaseline, now),
      [postBaseline, now],
    );

    int? currentYearIndex;
    if (years.isNotEmpty) {
      if (nextDueNo == null) {
        currentYearIndex = years.last.yearIndex;
      } else {
        for (final y in years) {
          if (y.months.any((m) => m.installmentNo == nextDueNo)) {
            currentYearIndex = y.yearIndex;
            break;
          }
        }
        currentYearIndex ??= years.last.yearIndex;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (baseline != null)
          _OpeningBalanceSection(
            key: PageStorageKey<String>('rd_${rdId}_opening_balance'),
            baseline: baseline,
            now: now,
            onTapMonth: onTapMonth,
          ),
        for (final (i, year) in years.indexed) ...[
          if (i > 0 || baseline != null) AppSpacings.gapSm,
          _YearSection(
            // Keeps each year's open/closed state while the passbook tab is rebuilt.
            key: PageStorageKey<String>('rd_${rdId}_year_${year.yearIndex}'),
            bucket: year,
            now: now,
            initiallyExpanded: year.yearIndex == currentYearIndex,
            onTapMonth: onTapMonth,
          ),
        ],
      ],
    );
  }
}

/// Collapsed summary row for pre-onboarding baseline months (`#1..#initialPaidInstallments`),
/// expandable on tap to inspect individual baseline months and their running balances.
class _OpeningBalanceSection extends StatelessWidget {
  final RDBaselineSummary baseline;
  final DateTime now;
  final ValueChanged<RDInstallment> onTapMonth;

  const _OpeningBalanceSection({
    super.key,
    required this.baseline,
    required this.now,
    required this.onTapMonth,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final settledColor = AppFinancialColors.of(context).settled.onContainer;
    final schedule = t.recurringDeposits.ledger.schedule;
    final stacked = AppDimensions.isLargeText(context);

    final span = baseline.months.first.installmentDate.toShortMonthYearRangeTo(
      baseline.months.last.installmentDate,
    );
    final title = Text(
      schedule.openingBalanceTitle(n: baseline.count),
      style: emphasized.titleSmall?.copyWith(color: settledColor),
    );
    final subtitle = Text(
      schedule.openingBalanceSpan(span: span),
      style: theme.textTheme.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    );
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: stacked
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Text(
        baseline.totalAmount.toRupeeFormat(),
        maxLines: 1,
        style: emphasized.titleSmall?.copyWith(color: settledColor),
      ),
    );

    return _CollapsiblePassbookGroup(
      storageIdentifier: key,
      initiallyExpanded: false,
      leadingIcon: HugeIcons.strokeRoundedCheckmarkBadge01,
      leadingColor: settledColor,
      headerContent: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          title,
          subtitle,
          if (stacked) ...[AppSpacings.gapXxs, amount],
        ],
      ),
      headerTrailing: stacked ? null : amount,
      installments: baseline.months,
      now: now,
      onTapMonth: onTapMonth,
    );
  }
}

/// A year of the schedule: the header row toggles the month rows below it.
class _YearSection extends StatelessWidget {
  final RDScheduleYearBucket bucket;
  final DateTime now;
  final bool initiallyExpanded;
  final ValueChanged<RDInstallment> onTapMonth;

  const _YearSection({
    super.key,
    required this.bucket,
    required this.now,
    required this.initiallyExpanded,
    required this.onTapMonth,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settledColor = AppFinancialColors.of(context).settled.onContainer;
    final ledger = t.recurringDeposits.ledger;
    final installments = bucket.months;
    final isYearSettled = bucket.isSettled;
    final span = installments.first.installmentDate.toShortMonthYearRangeTo(
      installments.last.installmentDate,
    );
    final endingBalance = bucket.endingPoBalance;
    final headerText = endingBalance != null
        ? ledger.schedule.yearSummaryWithBalance(
            year: (bucket.yearIndex + 1).toString(),
            span: span,
            settled: bucket.settledCount.toString(),
            total: installments.length.toString(),
            balance: endingBalance.toRupeeFormat(),
          )
        : ledger.schedule.yearSummary(
            year: (bucket.yearIndex + 1).toString(),
            span: span,
            settled: bucket.settledCount.toString(),
            total: installments.length.toString(),
          );

    return _CollapsiblePassbookGroup(
      storageIdentifier: key,
      initiallyExpanded: initiallyExpanded,
      leadingIcon: isYearSettled
          ? HugeIcons.strokeRoundedCheckmarkBadge01
          : HugeIcons.strokeRoundedCalendar03,
      leadingColor: isYearSettled ? settledColor : scheme.onSurfaceVariant,
      headerContent: Text(
        headerText,
        style: AppTypography.emphasizedOf(context).titleSmall?.copyWith(
          color: isYearSettled ? settledColor : scheme.onSurface,
        ),
      ),
      installments: installments,
      now: now,
      onTapMonth: onTapMonth,
    );
  }
}

/// Shared collapsible M3E tile group for passbook sections (opening baseline and schedule years).
class _CollapsiblePassbookGroup extends HookWidget {
  final Key? storageIdentifier;
  final bool initiallyExpanded;
  final List<List<dynamic>> leadingIcon;
  final Color leadingColor;
  final Widget headerContent;
  final Widget? headerTrailing;
  final List<RDInstallment> installments;
  final DateTime now;
  final ValueChanged<RDInstallment> onTapMonth;

  const _CollapsiblePassbookGroup({
    required this.storageIdentifier,
    required this.initiallyExpanded,
    required this.leadingIcon,
    required this.leadingColor,
    required this.headerContent,
    this.headerTrailing,
    required this.installments,
    required this.now,
    required this.onTapMonth,
  });

  /// Half a turn: the chevron points up while the group is open.
  static const double _openChevronTurns = 0.5;

  @override
  Widget build(BuildContext context) {
    final storage = PageStorage.maybeOf(context);
    final isExpanded = useState(
      (storage?.readState(context, identifier: storageIdentifier) as bool?) ??
          initiallyExpanded,
    );
    final scheme = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final isOpen = isExpanded.value;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    void toggle() {
      isExpanded.value = !isOpen;
      storage?.writeState(context, !isOpen, identifier: storageIdentifier);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          expanded: isOpen,
          onTapHint: isOpen
              ? localizations.expansionTileExpandedTapHint
              : localizations.expansionTileCollapsedTapHint,
          child: AppGroupTile(
            position: isOpen ? AppGroupPosition.first : AppGroupPosition.single,
            onTap: toggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.paddingLg,
                vertical: AppDimensions.paddingMd,
              ),
              child: Row(
                children: [
                  AppIcon(
                    leadingIcon,
                    size: AppDimensions.iconMd,
                    color: leadingColor,
                  ),
                  AppSpacings.gapMd,
                  Expanded(child: headerContent),
                  if (headerTrailing case final trailing?) ...[
                    AppSpacings.gapSm,
                    trailing,
                  ],
                  AppSpacings.gapSm,
                  AnimatedRotation(
                    turns: isOpen ? _openChevronTurns : 0,
                    duration: disableAnimations
                        ? Duration.zero
                        : AppMotion.spatialFastDuration,
                    curve: AppMotion.spatialFastCurve,
                    child: AppIcon(
                      HugeIcons.strokeRoundedArrowDown01,
                      size: AppDimensions.iconMd,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // The months unroll from under the header and roll back up into it; a closed group
        // builds none of its rows.
        AnimatedSwitcher(
          duration: disableAnimations
              ? Duration.zero
              : AppMotion.spatialFastDuration,
          switchInCurve: AppMotion.spatialFastCurve,
          switchOutCurve: AppMotion.spatialFastCurve.flipped,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            alignment: Alignment.topCenter,
            child: child,
          ),
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: Alignment.topCenter,
            fit: StackFit.passthrough,
            children: [...previousChildren, ?currentChild],
          ),
          child: isOpen
              ? Column(
                  key: const ValueKey(true),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, inst) in installments.indexed) ...[
                      const SizedBox(height: AppShapes.groupGap),
                      RDInstallmentTile(
                        installment: inst,
                        now: now,
                        // The header is the group's first row, so a month is never first.
                        position: i == installments.length - 1
                            ? AppGroupPosition.last
                            : AppGroupPosition.middle,
                        onTap: () => onTapMonth(inst),
                      ),
                    ],
                  ],
                )
              : const SizedBox(key: ValueKey(false), width: double.infinity),
        ),
      ],
    );
  }
}
