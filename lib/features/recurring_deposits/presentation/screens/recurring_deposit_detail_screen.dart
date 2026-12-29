import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/domain/deposit_extensions_section.dart';
import 'package:postfolio/core/widgets/domain/deposit_lifecycle_section.dart';
import 'package:postfolio/core/widgets/domain/deposit_list_tile.dart';
import 'package:postfolio/core/widgets/domain/nominees_detail_section.dart';
import 'package:postfolio/core/widgets/domain/wealth_accumulation_grid.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/core/widgets/layout/entity_detail_scaffold.dart';
import 'package:postfolio/core/widgets/layout/entity_hero.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_detail_balance_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installments_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_transactions_section.dart';
import 'package:postfolio/i18n/strings.g.dart';

enum RDDetailTab {
  info('info'),
  ledger('schedule'),
  transactions('transactions');

  const RDDetailTab(this.queryValue);

  /// Value accepted by the `?tab=` query parameter.
  final String queryValue;

  static RDDetailTab? fromQuery(String? value) {
    for (final tab in values) {
      if (tab.queryValue == value) return tab;
    }
    return null;
  }
}

class RecurringDepositDetailScreen extends HookConsumerWidget {
  final String depositId;
  final String? initialTab;

  /// Where the row that opened the screen is, when a row did (`EntityHero.tagFrom`).
  final String? openedFrom;

  /// True when displayed inside a [ListDetailScaffold] right pane.
  final bool embedded;

  /// Opens this deposit on its standalone full-screen route when [embedded].
  final VoidCallback? onExpandFullScreen;

  const RecurringDepositDetailScreen({
    super.key,
    required this.depositId,
    this.initialTab,
    this.openedFrom,
    this.embedded = false,
    this.onExpandFullScreen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Deep link (`?tab=info|schedule|transactions`) wins on first build; the hook keeps
    // the user's subsequent choice. `maybeOf` keeps the screen usable outside a router.
    final tabFromRoute = RDDetailTab.fromQuery(
      initialTab ?? GoRouter.maybeOf(context)?.state.uri.queryParameters['tab'],
    );
    final activeTab = useState(tabFromRoute ?? RDDetailTab.info);
    final today = ref.watch(currentDateProvider);
    final projectionAsync = ref.watch(rdLedgerProjectionProvider(depositId));

    final record = ref.watch(recurringDepositByIdProvider(depositId));

    return AsyncSingleEntityBuilder<RecurringDeposit>(
      state: record,
      // Opened from a row, the screen has the list's record of the deposit at once. It
      // lacks only the nominees, so nothing here is a placeholder meanwhile: their section
      // arrives with the full record.
      seed: ref.watch(recurringDepositInListProvider(depositId)),
      notFoundMessage: t.recurringDeposits.depositNotFound,
      onRetry: () => ref.invalidate(recurringDepositByIdProvider(depositId)),
      dummyEntity: RecurringDeposit.dummy,
      builder: (deposit) {
        // The list's record or the full one. The placeholder of a cold start is neither.
        final isKnown = deposit.id == depositId;
        // The avatar, the customer's name, the account number and the installment travel
        // here from the row.
        final heroTag = isKnown
            ? EntityHero.tagFrom(openedFrom, depositId)
            : null;
        final accountNo = deposit.accountNo ?? t.common.notProvided;
        final theme = Theme.of(context);
        final tabs = t.recurringDeposits.detailTabs;
        final fields = t.recurringDeposits.fields;
        final customerName = (deposit.customerName?.isNotEmpty ?? false)
            ? deposit.customerName!
            : ref.watch(customerByIdProvider(deposit.customerId)).value?.name;
        final resolvedCustomerName = customerName ?? deposit.customerId;
        final rateLabel = fields.ratePercent(
          rate: deposit.interestRate.toStringAsFixed(2),
        );

        final rightPaneTab = activeTab.value == RDDetailTab.transactions
            ? RDDetailTab.transactions
            : RDDetailTab.ledger;

        final infoSections = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DetailStatRow(
              children: [
                DetailAmountCard(
                  title: t.recurringDeposits.fields.installmentAmount,
                  amount: deposit.installmentAmount,
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  textColor: theme.colorScheme.onSecondaryContainer,
                  heroTag: heroTag,
                ),
                DetailStatCard(
                  title: t.recurringDeposits.fields.interestRate,
                  value: rateLabel,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  textColor: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            AppSpacings.gapLg,
            switch (deposit.projection) {
              WealthAccumulation(
                :final totalInvested,
                :final maturityAmount,
                :final totalInterestEarned,
              ) =>
                WealthAccumulationGrid(
                  totalInvested: totalInvested,
                  projectedInterest: totalInterestEarned,
                  maturityAmount: maturityAmount,
                ),
              IncomeGeneration() => const SizedBox.shrink(),
            },
            AppSpacings.gapLg,
            DetailSection(
              title: t.recurringDeposits.sections.investmentDetails,
              children: [
                DetailItem(
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedCalendar01,
                    size: AppDimensions.iconMd,
                  ),
                  label: t.recurringDeposits.fields.termYears,
                  value: fields.termDisplay(
                    years: deposit.termYears.toString(),
                    months: deposit.termMonths.toString(),
                  ),
                ),
              ],
            ),
            AppSpacings.gapLg,
            DetailSection(
              title: t.recurringDeposits.sections.timeline,
              children: [
                DetailItem(
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedCalendar02,
                    size: AppDimensions.iconMd,
                  ),
                  label: t.recurringDeposits.fields.startDate,
                  value: deposit.startDate.toAppFormat(),
                ),
                DetailItem(
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedCalendar03,
                    size: AppDimensions.iconMd,
                  ),
                  label: t.recurringDeposits.fields.maturityDate,
                  value: deposit.maturityDate.toAppFormat(),
                ),
              ],
            ),
            AppSpacings.gapLg,
            DetailSection(
              title: t.recurringDeposits.sections.accountInformation,
              children: [
                if (deposit.accountNo != null &&
                    deposit.accountNo!.isNotEmpty) ...[
                  DetailItem(
                    icon: const AppIcon(
                      HugeIcons.strokeRoundedTicket01,
                      size: AppDimensions.iconMd,
                    ),
                    label: t.recurringDeposits.fields.accountNo,
                    value: deposit.accountNo,
                    copyValue: deposit.accountNo,
                  ),
                ],
                DetailItem(
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedTag01,
                    size: AppDimensions.iconMd,
                  ),
                  label: t.recurringDeposits.fields.serialNo,
                  value: deposit.serialNo,
                  copyValue: deposit.serialNo,
                  hideIfNull: true,
                ),
                DetailItem(
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedNote,
                    size: AppDimensions.iconMd,
                  ),
                  label: t.recurringDeposits.fields.notes,
                  value: deposit.notes,
                  hideIfNull: true,
                ),
                DetailItem(
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedUser,
                    size: AppDimensions.iconMd,
                  ),
                  label: t.recurringDeposits.fields.customerId,
                  value: resolvedCustomerName,
                  onTap: () =>
                      CustomerDetailRoute(deposit.customerId).push(context),
                ),
              ],
            ),
            if (deposit.extensions.isNotEmpty) ...[
              AppSpacings.gapLg,
              DepositExtensionsSection(
                extensions: deposit.extensions,
                onRemoveExtension: deposit.isActive
                    ? (extension) => ref
                          .read(recurringDepositsControllerProvider.notifier)
                          .deleteDepositExtension(deposit.id, extension.id)
                    : null,
              ),
            ],
            if (DepositLifecycleSection(
              isClosed: deposit.isClosed,
              isDiscontinued: deposit.isDiscontinued,
              discontinuedAt: deposit.discontinuedAt,
              closedAt: deposit.closedAt,
              closureReason: deposit.closureReason,
              closureNotes: deposit.closureNotes,
            ).hasMetadata) ...[
              AppSpacings.gapLg,
              DepositLifecycleSection(
                isClosed: deposit.isClosed,
                isDiscontinued: deposit.isDiscontinued,
                discontinuedAt: deposit.discontinuedAt,
                closedAt: deposit.closedAt,
                closureReason: deposit.closureReason,
                closureNotes: deposit.closureNotes,
              ),
            ],
            if (deposit.nominees.isNotEmpty) ...[
              AppSpacings.gapLg,
              NomineesDetailSection(nominees: deposit.nominees),
            ],
          ],
        );

        final detailContent = LayoutBuilder(
          builder: (context, constraints) {
            final isSplitWorkspace =
                !embedded &&
                !AppDimensions.isLargeText(context) &&
                constraints.maxWidth >= AppDimensions.breakpointExpanded;

            return EntityDetailScaffold(
              appBarTitle: t.common.depositDetails,
              embedded: embedded,
              onExpandFullScreen: onExpandFullScreen,
              onRefresh: () async {
                // The account and the three streams its ledger is projected from.
                ref.invalidate(recurringDepositByIdProvider(depositId));
                ref.invalidate(rdTransactionsStreamProvider(depositId));
                ref.invalidate(rdPoDepositsStreamProvider(depositId));
                ref.invalidate(rdFeeAbsorptionsStreamProvider(depositId));
                await ref.read(rdLedgerProjectionProvider(depositId).future);
              },
              // In the menu, with its label, as on the deposit's row in the list. It was a bare
              // seal icon in the app bar.
              menuActions: [
                if (DepositLifecyclePolicy.canExtend(deposit))
                  EntityAction(
                    icon: const AppIcon(
                      HugeIcons.strokeRoundedCalendarAdd01,
                      size: AppDimensions.iconSm,
                    ),
                    label: t.lifecycle.extendDeposit,
                    onTap: () =>
                        showExtendRecurringDepositSheet(context, ref, deposit),
                  ),
                if (deposit.isActive)
                  EntityAction(
                    icon: const AppIcon(
                      HugeIcons.strokeRoundedPause,
                      size: AppDimensions.iconSm,
                    ),
                    label: t.lifecycle.discontinueRd,
                    onTap: () => showDiscontinueRecurringDepositSheet(
                      context,
                      ref,
                      deposit,
                    ),
                  ),
                if (deposit.isDiscontinued)
                  EntityAction(
                    icon: const AppIcon(
                      HugeIcons.strokeRoundedPlay,
                      size: AppDimensions.iconSm,
                    ),
                    label: t.lifecycle.reviveRd,
                    onTap: () =>
                        confirmReviveRecurringDeposit(context, ref, deposit),
                  ),
                EntityAction(
                  icon: AppIcon(
                    !deposit.isClosed
                        ? HugeIcons.strokeRoundedCheckmarkBadge01
                        : HugeIcons.strokeRoundedArrowTurnBackward,
                    size: AppDimensions.iconSm,
                  ),
                  label: !deposit.isClosed
                      ? t.common.closeDeposit
                      : t.common.reopenDeposit,
                  onTap: () {
                    if (!deposit.isClosed) {
                      showCloseRecurringDepositSheet(context, ref, deposit);
                    } else {
                      confirmReopenRecurringDeposit(context, ref, deposit);
                    }
                  },
                ),
              ],
              onEdit: () => RecurringDepositEditRoute(depositId).push(context),
              deleteDialogTitle: t.recurringDeposits.deleteDeposit,
              deleteDialogContent:
                  t.recurringDeposits.deleteDepositConfirmation,
              onDelete: () async {
                final result = await ref
                    .read(recurringDepositsControllerProvider.notifier)
                    .deleteRecurringDeposit(depositId);
                return switch (result) {
                  Failure(:final error) =>
                    t.recurringDeposits.failedToDeleteDeposit(
                      error: error.toString(),
                    ),
                  Success() => null,
                };
              },
              header: EntityDetailHeader(
                heroTag: heroTag,
                avatarBackgroundColor: theme.colorScheme.secondaryContainer,
                avatarForegroundColor: theme.colorScheme.onSecondaryContainer,
                avatarText: deposit.avatarLabel,
                avatarShape: deposit.schemeType.avatarShape,
                // Headed as its row in the list is: whose deposit it is, then which. A deposit
                // without a named customer is titled by its number there too.
                title: customerName ?? accountNo,
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // An account number broken across two lines reads as two numbers.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: EntityHero(
                        tag: heroTag,
                        part: EntityHeroPart.subtitle,
                        child: Text(
                          accountNo,
                          maxLines: 1,
                          softWrap: false,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      deposit.schemeType.displayName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (deposit.isDiscontinued)
                      _RDMaturityUrgencyLine(deposit: deposit, now: today),
                    // The way to the customer from any tab. The title already says the name.
                    AppButton.text(
                      label: t.customers.customerDetails,
                      icon: HugeIcons.strokeRoundedUser,
                      size: AppButtonSize.extraSmall,
                      flushStart: true,
                      onPressed: () =>
                          CustomerDetailRoute(deposit.customerId).push(context),
                    ),
                  ],
                ),
                footer: RDDetailBalanceHeader(
                  deposit: deposit,
                  projectionAsync: projectionAsync,
                  poDeposits: ref.watch(
                    rdLedgerFactsProvider(deposit.id).select(
                      (async) =>
                          async.value?.poDeposits ?? const <RDPoDeposit>[],
                    ),
                  ),
                  isBusy: ref.watch(rDLedgerControllerProvider).isLoading,
                ),
                badge: StatusBadge(
                  status: deposit.statusDisplayName,
                  isClosed: deposit.isClosed,
                  isDiscontinued: deposit.isDiscontinued,
                  urgency: deposit.maturityUrgencyAt(today),
                  relativeTimeText: deposit.maturityRelativeTimeAt(today),
                ),
              ),
              body: isSplitWorkspace
                  ? [infoSections]
                  : [
                      AppButtonGroup<RDDetailTab>(
                        selected: activeTab.value,
                        onChanged: (tab) => activeTab.value = tab,
                        segments: [
                          AppSegment(value: RDDetailTab.info, label: tabs.info),
                          AppSegment(
                            value: RDDetailTab.ledger,
                            label: tabs.ledger,
                          ),
                          AppSegment(
                            value: RDDetailTab.transactions,
                            label: tabs.transactions,
                          ),
                        ],
                      ),
                      AppSpacings.gapLg,
                      switch (activeTab.value) {
                        RDDetailTab.ledger => RDInstallmentsSection(
                          deposit: deposit,
                          isEmbeddedTab: true,
                        ),
                        RDDetailTab.transactions => RDTransactionsSection(
                          deposit: deposit,
                          isEmbeddedTab: true,
                        ),
                        RDDetailTab.info => infoSections,
                      },
                    ],
              secondaryBody: isSplitWorkspace
                  ? [
                      AppButtonGroup<RDDetailTab>(
                        selected: rightPaneTab,
                        onChanged: (tab) => activeTab.value = tab,
                        segments: [
                          AppSegment(
                            value: RDDetailTab.ledger,
                            label: tabs.ledger,
                          ),
                          AppSegment(
                            value: RDDetailTab.transactions,
                            label: tabs.transactions,
                          ),
                        ],
                      ),
                      AppSpacings.gapLg,
                      switch (rightPaneTab) {
                        RDDetailTab.transactions => RDTransactionsSection(
                          deposit: deposit,
                          isEmbeddedTab: true,
                        ),
                        RDDetailTab.ledger ||
                        RDDetailTab.info => RDInstallmentsSection(
                          deposit: deposit,
                          isEmbeddedTab: true,
                        ),
                      },
                    ]
                  : null,
            );
          },
        );

        if (embedded) return detailContent;

        return Title(
          color: Theme.of(context).colorScheme.primary,
          title: RouteTitle.format(
            isKnown ? 'RD · $resolvedCustomerName' : t.common.depositDetails,
          ),
          child: detailContent,
        );
      },
    );
  }
}

/// Shows maturity date or relative urgency countdown for a discontinued RD in the detail
/// header so maturity urgency remains visible alongside the `Discontinued` status badge.
class _RDMaturityUrgencyLine extends StatelessWidget {
  final RecurringDeposit deposit;
  final DateTime now;

  const _RDMaturityUrgencyLine({required this.deposit, required this.now});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final urgency = deposit.maturityUrgencyAt(now);
    final relativeText = deposit.maturityRelativeTimeAt(now);
    final date = deposit.maturityDate.toAppFormat();

    final (label, color) = switch (urgency) {
      MaturityUrgency.matured => (
        relativeText.isNotEmpty ? relativeText : t.common.maturedOn(date: date),
        financial.overdue.onContainer,
      ),
      MaturityUrgency.maturingSoon => (
        relativeText.isNotEmpty ? relativeText : t.common.maturesOn(date: date),
        financial.warning.onContainer,
      ),
      _ => (t.common.maturesOn(date: date), scheme.onSurfaceVariant),
    };

    return Text(
      label,
      style: AppTypography.emphasizedOf(context).bodyMedium
          ?.copyWith(color: color),
    );
  }
}
