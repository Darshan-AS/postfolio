import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/domain/deposit_list_tile.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/shells/entity_detail_scaffold.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_po_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_detail_balance_header.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_detail_info_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_installments_section.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_lifecycle_actions.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_transactions_section.dart';
import 'package:postfolio/i18n/strings.g.dart';

enum RDDetailTab {
  info('info'),
  ledger('schedule'),
  transactions('transactions'),
  poDeposits('po-deposits');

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
    // Deep link (`?tab=info|schedule|transactions|po-deposits`) wins on first
    // build; the hook keeps the user's subsequent choice. `maybeOf` keeps the
    // screen usable outside a router.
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
        final customerName = (deposit.customerName?.isNotEmpty ?? false)
            ? deposit.customerName!
            : ref.watch(customerByIdProvider(deposit.customerId)).value?.name;
        final resolvedCustomerName = customerName ?? deposit.customerId;
        final rightPaneTab = switch (activeTab.value) {
          RDDetailTab.transactions => RDDetailTab.transactions,
          RDDetailTab.poDeposits => RDDetailTab.poDeposits,
          RDDetailTab.ledger || RDDetailTab.info => RDDetailTab.ledger,
        };
        final stackedTab = activeTab.value == RDDetailTab.poDeposits
            ? RDDetailTab.transactions
            : activeTab.value;
        final txCount = ref.watch(
          rdTransactionsStreamProvider(depositId)
              .select((async) => async.value?.length ?? 0),
        );
        final visitCount = ref.watch(
          rdLedgerFactsProvider(depositId)
              .select((async) => async.value?.poDeposits.length ?? 0),
        );
        final passbookLabels = t.recurringDeposits.ledger.passbook;

        final infoSection = RDDetailInfoSection(
          deposit: deposit,
          resolvedCustomerName: resolvedCustomerName,
          heroTag: heroTag,
        );

        final detailContent = EntityDetailScaffold(
          appBarTitle: t.common.depositDetails,
          embedded: embedded,
          onExpandFullScreen: onExpandFullScreen,
          expandedWidth: AppPageWidth.workspace,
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
                onTap: () =>
                    showDiscontinueRecurringDepositSheet(context, ref, deposit),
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
          deleteDialogContent: t.recurringDeposits.deleteDepositConfirmation,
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
                  RDMaturityUrgencyLine(deposit: deposit, now: today),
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
                  (async) => async.value?.poDeposits ?? const <RDPoDeposit>[],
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
          body: [infoSection],
          stackedBody: [
            AppButtonGroup<RDDetailTab>(
              selected: stackedTab,
              onChanged: (tab) => activeTab.value = tab,
              segments: [
                AppSegment(value: RDDetailTab.info, label: tabs.info),
                AppSegment(value: RDDetailTab.ledger, label: tabs.ledger),
                AppSegment(
                  value: RDDetailTab.transactions,
                  label: tabs.transactions,
                ),
              ],
            ),
            AppSpacings.gapLg,
            switch (stackedTab) {
              RDDetailTab.ledger => RDInstallmentsSection(
                deposit: deposit,
                isEmbeddedTab: true,
              ),
              RDDetailTab.transactions ||
              RDDetailTab.poDeposits => RDTransactionsSection(
                deposit: deposit,
                isEmbeddedTab: true,
                initialSubTab: activeTab.value == RDDetailTab.poDeposits
                    ? RDTransactionsTab.poDeposits
                    : RDTransactionsTab.payments,
              ),
              RDDetailTab.info => infoSection,
            },
          ],
          secondaryBody: [
            AppButtonGroup<RDDetailTab>(
              selected: rightPaneTab,
              onChanged: (tab) => activeTab.value = tab,
              segments: [
                AppSegment(value: RDDetailTab.ledger, label: tabs.ledger),
                AppSegment(
                  value: RDDetailTab.transactions,
                  label: passbookLabels.paymentsSegment(
                    count: txCount.toString(),
                  ),
                ),
                AppSegment(
                  value: RDDetailTab.poDeposits,
                  label: passbookLabels.poDepositsSegment(
                    count: visitCount.toString(),
                  ),
                ),
              ],
            ),
            AppSpacings.gapLg,
            switch (rightPaneTab) {
              RDDetailTab.transactions => RDTransactionsSection(
                deposit: deposit,
                isEmbeddedTab: true,
                forcedTab: RDTransactionsTab.payments,
              ),
              RDDetailTab.poDeposits => RDTransactionsSection(
                deposit: deposit,
                isEmbeddedTab: true,
                forcedTab: RDTransactionsTab.poDeposits,
              ),
              RDDetailTab.ledger || RDDetailTab.info => RDInstallmentsSection(
                deposit: deposit,
                isEmbeddedTab: true,
              ),
            },
          ],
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
