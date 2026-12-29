import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/expressive/app_menu.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_projection.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_ledger_summary.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_deposit_sheet.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_passbook_po_strip.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_payment_bottom_sheets.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Unified M3E Passbook Balance & Quick Action group in the RD Detail header (at most 2 tiles,
/// matching the Monthly Hub's 1-primary-action grammar):
/// * Row 1: hero deposited balance vs full tenure, progress bar, and deduplicated status pills.
/// * Row 2 (active accounts): either the `Collect` row (with `Deposit`, `Deposit from pocket`,
///   and `Undo last PO deposit` in its `⋮` menu) or the tonal `Deposit` strip when every month
///   is collected and waiting for PO deposit.
class RDDetailBalanceHeader extends ConsumerWidget {
  final RecurringDeposit deposit;
  final AsyncValue<RDLedgerProjection> projectionAsync;
  final List<RDPoDeposit> poDeposits;
  final bool isBusy;

  const RDDetailBalanceHeader({
    super.key,
    required this.deposit,
    required this.projectionAsync,
    required this.poDeposits,
    required this.isBusy,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final tabs = t.recurringDeposits.detailTabs;
    final passbook = t.recurringDeposits.ledger.passbook;
    final projection = projectionAsync.value;
    final isFirstLoad = projectionAsync.isLoading && projection == null;
    final summary = projection?.summary;
    final paidThrough = summary?.paidThroughNo ?? 0;
    final depositedThrough = summary?.depositedThroughNo ?? 0;
    final inHandMonths = summary?.readyForPoCount ?? 0;
    final fromPocketMonths = summary?.fromPocketMonths ?? 0;
    final total = deposit.totalMonths > 0
        ? deposit.totalMonths
        : (projection?.installments.length ?? 0);
    final progress = total > 0
        ? (depositedThrough / total).clamp(0.0, 1.0)
        : 0.0;

    final totalPrincipal =
        projection?.totalScheduledPrincipal ?? deposit.totalScheduledAmount;
    final depositedPrincipal = isFirstLoad
        ? totalPrincipal
        : (projection?.poDepositedPrincipal ?? 0.0);

    final owed = summary?.owedByCustomer ?? 0.0;
    final credit = summary?.customerCredit ?? 0.0;
    final isSettled =
        projection != null && projection.nextDue == null && owed <= 0;

    final nextDue = projection?.nextDue;
    final readiness = projection?.poReadiness ?? const RDPoReadiness();
    final hasSchedule =
        deposit.isActive &&
        projection != null &&
        projection.installments.isNotEmpty;
    final showCollectRow = hasSchedule && nextDue != null;
    final showDepositOnlyRow =
        hasSchedule && nextDue == null && readiness.hasReady;

    final owedInfo = switch (summary?.owedBreakdown ?? const RDOwedNone()) {
      RDOwedNone() => null,
      RDOwedAllFromPocket(:final amount, :final feeDue) => (
        text: feeDue > 0
            ? tabs.owesFromPocketWithFee(
                amount: amount.toRupeeFormat(),
                fee: feeDue.toRupeeFormat(),
              )
            : tabs.owesFromPocket(amount: amount.toRupeeFormat()),
        bg: financial.receivable.container,
        fg: financial.receivable.onContainer,
      ),
      RDOwedMixed(:final amount, :final fromPocket, :final feeDue) => (
        text: feeDue > 0
            ? tabs.owesWithFeeAndFromPocket(
                amount: amount.toRupeeFormat(),
                fee: feeDue.toRupeeFormat(),
                fromPocket: fromPocket.toRupeeFormat(),
              )
            : tabs.owesPartFromPocket(
                amount: amount.toRupeeFormat(),
                fromPocket: fromPocket.toRupeeFormat(),
              ),
        bg: financial.overdue.container,
        fg: financial.overdue.onContainer,
      ),
      RDOwedStandard(:final amount, :final feeDue) => (
        text: feeDue > 0
            ? tabs.owesWithFee(
                amount: amount.toRupeeFormat(),
                fee: feeDue.toRupeeFormat(),
              )
            : tabs.owes(amount: amount.toRupeeFormat()),
        bg: financial.overdue.container,
        fg: financial.overdue.onContainer,
      ),
    };

    // Deduplicate milestone status: one calm "Through <month>" pill when customer & PO match.
    // Omit Owes when the Collect row displays it, and omit In hand when the Deposit row displays it.
    final pills = <({String text, Color bg, Color fg})>[];
    if (isFirstLoad) {
      pills.add((
        text: tabs.notStartedYet,
        bg: scheme.inset,
        fg: scheme.onSurfaceVariant,
      ));
    } else {
      if (paidThrough == 0 && depositedThrough == 0) {
        pills.add((
          text: tabs.notStartedYet,
          bg: scheme.inset,
          fg: scheme.onSurfaceVariant,
        ));
      } else if (paidThrough == depositedThrough) {
        pills.add((
          text: tabs.throughMonth(
            month: projection.formatInstallmentOrNo(depositedThrough),
          ),
          bg: scheme.inset,
          fg: scheme.onSurfaceVariant,
        ));
      } else {
        pills.add((
          text: depositedThrough > 0
              ? tabs.atPo(
                  month: projection.formatInstallmentOrNo(depositedThrough),
                )
              : tabs.noneAtPo,
          bg: scheme.inset,
          fg: scheme.onSurfaceVariant,
        ));
        if (inHandMonths > 0 && !showDepositOnlyRow) {
          pills.add((
            text: tabs.inHandMonths(n: inHandMonths),
            bg: financial.inHand.container,
            fg: financial.inHand.onContainer,
          ));
        }
        if (fromPocketMonths > 0) {
          pills.add((
            text: tabs.monthsFromPocket(n: fromPocketMonths),
            bg: financial.receivable.container,
            fg: financial.receivable.onContainer,
          ));
        }
      }
      if (owedInfo != null && !showCollectRow) pills.add(owedInfo);
      if (credit > 0) {
        pills.add((
          text: tabs.credit(amount: credit.toRupeeFormat()),
          bg: scheme.primaryContainer,
          fg: scheme.onPrimaryContainer,
        ));
      }
      if (isSettled) {
        pills.add((
          text: tabs.allSettled,
          bg: financial.settled.container,
          fg: financial.settled.onContainer,
        ));
      }
    }

    final metaStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final stacked = AppDimensions.isLargeText(context);
    final heroAmount = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        depositedPrincipal.toRupeeFormat(),
        maxLines: 1,
        style: emphasized.titleMedium?.copyWith(color: scheme.onSurface),
      ),
    );
    final ofTotal = Text(
      tabs.ofTotal(total: totalPrincipal.toRupeeFormat()),
      maxLines: 1,
      style: theme.textTheme.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    );
    final monthsLabel = Text(
      tabs.monthsProgress(
        done: (isFirstLoad ? total : depositedThrough).toString(),
        total: total.toString(),
      ),
      maxLines: 1,
      style: metaStyle,
    );

    final hasSecondTile = showCollectRow || showDepositOnlyRow;
    final balanceTile = AppGroupTile(
      position: hasSecondTile
          ? AppGroupPosition.first
          : AppGroupPosition.single,
      color: scheme.raised,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingLg,
          vertical: AppDimensions.paddingSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (total > 0) ...[
              ExcludeSemantics(
                excluding: isFirstLoad,
                child: Skeletonizer(
                  enabled: isFirstLoad,
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(tabs.passbookBalanceLabel, style: metaStyle),
                            heroAmount,
                            Wrap(
                              spacing: AppDimensions.paddingSm,
                              runSpacing: AppDimensions.paddingXxs,
                              children: [ofTotal, monthsLabel],
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(child: heroAmount),
                                  AppSpacings.gapXs,
                                  ofTotal,
                                ],
                              ),
                            ),
                            AppSpacings.gapSm,
                            monthsLabel,
                          ],
                        ),
                ),
              ),
              AppSpacings.gapXxs,
            ],
            AppLinearProgress(
              value: isFirstLoad ? null : progress,
              semanticsLabel: tabs.passbookBalanceLabel,
            ),
            if (pills.isNotEmpty) ...[
              AppSpacings.gapXs,
              ExcludeSemantics(
                excluding: isFirstLoad,
                child: Skeletonizer(
                  enabled: isFirstLoad,
                  child: Wrap(
                    spacing: AppDimensions.paddingXs,
                    runSpacing: AppDimensions.paddingXs,
                    children: [
                      for (final pill in pills)
                        Skeleton.leaf(
                          enabled: isFirstLoad,
                          child: _HeaderStatusPill(
                            label: pill.text,
                            backgroundColor: pill.bg,
                            foregroundColor: pill.fg,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final latestPoVisit = projection?.poVisitEntries(poDeposits).firstOrNull;
    final latestPoMonthsLabel = latestPoVisit == null || projection == null
        ? null
        : projection.formatInstallmentRange(
            latestPoVisit.startInstallmentNo,
            latestPoVisit.endInstallmentNo,
          );

    Widget? secondTile;
    if (showCollectRow) {
      final collectAmount =
          projection.collectPrefillAmount ?? nextDue.outstandingAmount;
      final headlineText =
          owedInfo?.text ??
          passbook.nextDueCollect(amount: collectAmount.toRupeeFormat());
      final headlineColor = owedInfo?.fg ?? scheme.onSurface;
      final dueLine = passbook.nextDueLine(
        month: nextDue.monthYearLabel,
        date: nextDue.dueDate.toDayMonthFormat(),
      );

      Future<void> handleCollect() async {
        final outcome = await showRDLogPaymentSheet(
          context,
          rdId: deposit.id,
          initialAmount: projection.collectPrefillAmount,
          showDepositFromPocketShortcut:
              projection.canDepositFromPocket && !isBusy,
        );
        if (outcome == RDLogPaymentOutcome.depositFromPocket &&
            context.mounted) {
          await showRDDepositSheet(
            context,
            rdId: deposit.id,
            initialCount: readiness.readyCount + 1,
          );
        }
      }

      final collectButton = AppButton(
        label: passbook.collect,
        size: stacked ? AppButtonSize.medium : AppButtonSize.small,
        expand: stacked,
        onPressed: isBusy ? null : handleCollect,
      );

      final overflowMenu = AppMenu(
        entries: [
          if (readiness.hasReady)
            AppMenuEntry(
              label: passbook.deposit,
              icon: const AppIcon(
                HugeIcons.strokeRoundedBuilding03,
                size: AppDimensions.iconSm,
              ),
              onPressed: () => showRDDepositSheet(
                context,
                rdId: deposit.id,
                initialCount: readiness.readyCount,
              ),
            ),
          AppMenuEntry(
            label: passbook.depositFromPocket,
            icon: const AppIcon(
              HugeIcons.strokeRoundedWallet02,
              size: AppDimensions.iconSm,
            ),
            onPressed: projection.canDepositFromPocket
                ? () => showRDDepositSheet(
                    context,
                    rdId: deposit.id,
                    initialCount: readiness.readyCount + 1,
                  )
                : null,
          ),
          AppMenuEntry(
            label: passbook.undoLastDeposit,
            icon: const AppIcon(
              HugeIcons.strokeRoundedArrowTurnBackward,
              size: AppDimensions.iconSm,
            ),
            isDestructive: true,
            onPressed: latestPoVisit != null
                ? () => confirmAndUndoLatestPoDeposit(
                    context,
                    ref,
                    rdId: deposit.id,
                    latest: latestPoVisit.deposit,
                    monthsLabel: latestPoMonthsLabel,
                  )
                : null,
          ),
        ],
        anchorBuilder: (context, open) => IconButton(
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            minimumSize: const Size(
              AppDimensions.minTapTarget,
              AppDimensions.minTapTarget,
            ),
            maximumSize: const Size(
              AppDimensions.minTapTarget,
              AppDimensions.minTapTarget,
            ),
            padding: EdgeInsets.zero,
          ),
          icon: const AppIcon(
            HugeIcons.strokeRoundedMoreVertical,
            size: AppDimensions.iconMd,
          ),
          tooltip: passbook.poActionsTooltip,
          onPressed: isBusy ? null : open,
        ),
      );

      secondTile = AppGroupTile(
        position: AppGroupPosition.last,
        color: scheme.raised,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppDimensions.paddingLg,
            end: AppDimensions.paddingXs,
            top: AppDimensions.paddingSm,
            bottom: AppDimensions.paddingSm,
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: AppDimensions.paddingMd,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            headlineText,
                            style: emphasized.labelLarge?.copyWith(
                              color: headlineColor,
                            ),
                          ),
                          Text(
                            dueLine,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppSpacings.gapSm,
                    Row(
                      children: [
                        Expanded(child: collectButton),
                        overflowMenu,
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            headlineText,
                            style: emphasized.labelLarge?.copyWith(
                              color: headlineColor,
                            ),
                          ),
                          Text(
                            dueLine,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppSpacings.gapSm,
                    collectButton,
                    overflowMenu,
                  ],
                ),
        ),
      );
    } else if (showDepositOnlyRow) {
      secondTile = RDPassbookPoStrip(
        rdId: deposit.id,
        readiness: readiness,
        latestPoDeposit: latestPoVisit?.deposit,
        latestPoMonthsLabel: latestPoMonthsLabel,
        canDepositFromPocket: projection.canDepositFromPocket,
        isBusy: isBusy,
        position: AppGroupPosition.last,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        balanceTile,
        if (secondTile != null) ...[
          const SizedBox(height: AppShapes.groupGap),
          secondTile,
        ],
      ],
    );
  }
}

class _HeaderStatusPill extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _HeaderStatusPill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Material(
        color: backgroundColor,
        shape: AppShapes.pill,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.paddingSm,
            vertical: AppDimensions.paddingXxs,
          ),
          child: Text(
            label,
            maxLines: 1,
            style: AppTypography.emphasizedOf(context).labelSmall
                ?.copyWith(color: foregroundColor),
          ),
        ),
      ),
    );
  }
}
