import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/providers/session_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/screens/recurring_deposit_detail_screen.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/recurring_deposit_card.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/forms/app_search_bar.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_button_group.dart';
import 'package:postfolio/core/widgets/expressive/app_fab.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/shells/entity_list_body.dart';
import 'package:postfolio/core/widgets/shells/list_detail_scaffold.dart';
import 'package:postfolio/core/widgets/shells/shell_app_bar.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';
import 'package:postfolio/i18n/strings.g.dart';

import 'package:postfolio/core/widgets/feedback/app_sort_bottom_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_filter_bottom_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_filter_section.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_search_criteria.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_monthly_operations_view.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class RecurringDepositsScreen extends HookConsumerWidget {
  const RecurringDepositsScreen({
    super.key,
    this.initialView,
    this.initialMonth,
    this.selectedDepositId,
  });

  final String? initialView;
  final String? initialMonth;
  final String? selectedDepositId;

  static final RegExp _yearMonthPattern = RegExp(r'^(\d{4})-(\d{2})$');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useEffect(() {
      if (initialView != null || initialMonth != null) {
        Future.microtask(() {
          if (initialView == RDViewMode.monthlyHub.queryValue) {
            ref
                .read(rDViewModeControllerProvider.notifier)
                .setMode(RDViewMode.monthlyHub);
          } else if (initialView == RDViewMode.accounts.queryValue) {
            ref
                .read(rDViewModeControllerProvider.notifier)
                .setMode(RDViewMode.accounts);
          }
          if (initialMonth != null) {
            final match = _yearMonthPattern.firstMatch(initialMonth!.trim());
            if (match != null) {
              final year = int.parse(match.group(1)!);
              final month = int.parse(match.group(2)!);
              if (month >= 1 && month <= 12) {
                ref
                    .read(rDHubMonthProvider.notifier)
                    .setMonth(DateTime(year, month));
              }
            }
          }
        });
      }
      return null;
    }, [initialView, initialMonth]);

    final viewMode = ref.watch(rDViewModeControllerProvider);
    final sessionKey = ref.watch(activeSessionKeyProvider);
    final depositsState = ref.watch(filteredRecurringDepositsProvider);
    final criteria = ref.watch(recurringListCriteriaProvider);
    final fab = useAppExtendedFabController(resetOn: criteria);
    final scrollController = useTabScrollController(
      2,
      onScrollToTop: fab.expand,
      resetOn: criteria,
    );

    int statusModifications = 0;
    if (!criteria.statusFilters.contains(RecurringDepositStatus.active)) {
      statusModifications++;
    }
    if (!criteria.statusFilters.contains(RecurringDepositStatus.discontinued)) {
      statusModifications++;
    }
    if (criteria.statusFilters.contains(RecurringDepositStatus.closed)) {
      statusModifications++;
    }

    final activeFilterCount =
        statusModifications + criteria.urgencyFilters.length;

    final isInitialLoading = depositsState.isLoading && !depositsState.hasValue;
    final deposits = depositsState.value ?? const <RecurringDeposit>[];
    final fallbackId = deposits.isNotEmpty ? deposits.first.id : null;
    final isSelectedValid =
        selectedDepositId != null &&
        deposits.any((d) => d.id == selectedDepositId);
    final effectiveSelectedId = isSelectedValid
        ? selectedDepositId
        : fallbackId;
    final showHeaderCreate =
        viewMode == RDViewMode.accounts &&
        !AppDimensions.isLargeText(context) &&
        WindowLayout.widthClassOf(context) >= WindowWidthClass.expanded;

    return Scaffold(
      appBar: ShellAppBar(
        title: t.recurringDeposits.title,
        actions: [
          if (showHeaderCreate)
            AppButton(
              label: t.recurringDeposits.newDeposit,
              icon: HugeIcons.strokeRoundedAdd01,
              size: AppButtonSize.small,
              onPressed: () =>
                  const RecurringDepositCreateRoute().push(context),
            ),
        ],
        // The Accounts ⇄ Hub switch is the way into the app's main workflow, so it says
        // what it switches to. It sits where the title was, which the navigation bar
        // repeats, so it takes no height from the list.
        titleControl: AppButtonGroup<RDViewMode>(
          expand: false,
          selected: viewMode,
          onChanged: (mode) =>
              ref.read(rDViewModeControllerProvider.notifier).setMode(mode),
          segments: [
            AppSegment(
              value: RDViewMode.accounts,
              label: t.recurringDeposits.views.accounts,
            ),
            AppSegment(
              value: RDViewMode.monthlyHub,
              label: t.recurringDeposits.views.monthlyHub,
            ),
          ],
        ),
      ),
      body: viewMode == RDViewMode.accounts
          ? ListDetailScaffold(
              selectedId: selectedDepositId,
              fallbackSelectedId: fallbackId,
              isSelectedIdValid: isSelectedValid,
              isLoading: isInitialLoading,
              listPaneBuilder: (context, isTwoPane) => _buildAccountsView(
                context,
                ref,
                depositsState,
                criteria,
                activeFilterCount,
                fab,
                scrollController,
                sessionKey,
                isTwoPane: isTwoPane,
                showHeaderCreate: showHeaderCreate,
                effectiveSelectedId: effectiveSelectedId,
              ),
              detailPaneBuilder: (context, id) => RecurringDepositDetailScreen(
                depositId: id,
                embedded: true,
                onExpandFullScreen: () =>
                    RecurringDepositDetailRoute(id).push(context),
              ),
              emptyDetailPlaceholder: EmptyStateView(
                message: t.recurringDeposits.noDepositsFound,
              ),
            )
          : const RDMonthlyOperationsView(),
    );
  }

  Widget _buildAccountsView(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<RecurringDeposit>> depositsState,
    RDSearchCriteria criteria,
    int activeFilterCount,
    AppExtendedFabController fab,
    ScrollController scrollController,
    String? sessionKey, {
    required bool isTwoPane,
    required bool showHeaderCreate,
    required String? effectiveSelectedId,
  }) {
    final listHorizontalPadding = isTwoPane ? AppDimensions.paddingNone : null;
    final listEndPadding = isTwoPane ? AppDimensions.paddingMd : null;
    final content = Column(
      children: [
        AppSpacings.gapSm,
        Padding(
          padding: EdgeInsetsDirectional.only(
            end: listEndPadding ?? AppDimensions.paddingNone,
          ),
          child: AppSearchBar(
            query: criteria.searchQuery,
            hintText: t.recurringDeposits.searchHint,
            horizontalPadding: listHorizontalPadding,
            onChanged: (val) => ref
                .read(recurringListCriteriaProvider.notifier)
                .updateSearch(val),
            trailing: [
              IconButton(
                tooltip: t.sorting.title,
                icon: Badge(
                  isLabelVisible:
                      criteria.sortField != RDSortField.serialNo ||
                      criteria.sortDirection != SortDirection.asc,
                  smallSize: AppDimensions.badgeSizeSm,
                  child: const AppIcon(
                    HugeIcons.strokeRoundedSorting01,
                    size: AppDimensions.iconMd,
                  ),
                ),
                onPressed: () {
                  AppSortBottomSheet.show(
                    context: context,
                    builder: (context) => Consumer(
                      builder: (context, ref, _) {
                        final criteria = ref.watch(
                          recurringListCriteriaProvider,
                        );
                        return AppSortBottomSheet<RDSortField>(
                          title: t.sorting.title,
                          fields: RDSortField.values,
                          selectedField: criteria.sortField,
                          selectedDirection: criteria.sortDirection,
                          fieldLabelBuilder: (f) => f.label,
                          directionLabelBuilder: (f, d) => f.directionLabel(d),
                          onSelected: (field, direction) {
                            ref
                                .read(recurringListCriteriaProvider.notifier)
                                .updateSortField(field);
                            ref
                                .read(recurringListCriteriaProvider.notifier)
                                .updateSortDirection(direction);
                          },
                          onReset: () => ref
                              .read(recurringListCriteriaProvider.notifier)
                              .clearSort(),
                        );
                      },
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: t.filters.title,
                icon: Badge(
                  isLabelVisible: activeFilterCount > 0,
                  label: Text('$activeFilterCount'),
                  child: const AppIcon(
                    HugeIcons.strokeRoundedFilter,
                    size: AppDimensions.iconMd,
                  ),
                ),
                onPressed: () {
                  AppFilterBottomSheet.show(
                    context: context,
                    builder: (context) => Consumer(
                      builder: (context, ref, child) {
                        final criteria = ref.watch(
                          recurringListCriteriaProvider,
                        );
                        return AppFilterBottomSheet(
                          title: t.filters.title,
                          onClearAll: () => ref
                              .read(recurringListCriteriaProvider.notifier)
                              .clearFilters(),
                          filterSections: [
                            AppFilterSection<MaturityUrgency>(
                              title: t.filters.sections.urgency,
                              options: const [
                                MaturityUrgency.matured,
                                MaturityUrgency.maturingSoon,
                              ],
                              selectedOptions: criteria.urgencyFilters,
                              labelBuilder: (urgency) => urgency.displayName,
                              onSelected: (urgency) => ref
                                  .read(recurringListCriteriaProvider.notifier)
                                  .toggleUrgencyFilter(urgency),
                            ),
                            AppFilterSection<RecurringDepositStatus>(
                              title: t.filters.sections.status,
                              options: RecurringDepositStatus.values,
                              selectedOptions: criteria.statusFilters,
                              labelBuilder: (status) => status.displayName,
                              onSelected: (status) => ref
                                  .read(recurringListCriteriaProvider.notifier)
                                  .toggleFilter(status),
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        AppSpacings.gapMd,
        Expanded(
          child: PrimaryScrollController(
            controller: scrollController,
            child: AppExtendedFabScrollArea(
              controller: fab,
              child: EntityListBody<RecurringDeposit>(
                state: depositsState,
                scrollController: scrollController,
                horizontalPadding: listHorizontalPadding,
                endPadding: listEndPadding,
                listKey: PageStorageKey<String>(
                  'rd_accounts_scroll_$sessionKey',
                ),
                emptyMessage: t.recurringDeposits.noDepositsFound,
                hasActiveFilters:
                    criteria.searchQuery.isNotEmpty || activeFilterCount > 0,
                onClearFilters: () =>
                    ref.read(recurringListCriteriaProvider.notifier).clearAll(),
                onRetry: () =>
                    ref.invalidate(recurringDepositsControllerProvider),
                onRefresh: () =>
                    ref.refresh(recurringDepositsControllerProvider.future),
                itemBuilder: (context, deposit, position) =>
                    RecurringDepositCard(
                      deposit: deposit,
                      position: position,
                      isSelected:
                          isTwoPane && deposit.id == effectiveSelectedId,
                      onSelect: isTwoPane
                          ? () => RecurringDepositsRoute(
                              view: RDViewMode.accounts.queryValue,
                              selected: deposit.id,
                            ).go(context)
                          : null,
                    ),
                skeletonBuilder: (position) =>
                    RecurringDepositCard.skeleton(position: position),
              ),
            ),
          ),
        ),
      ],
    );

    final paneBody = isTwoPane
        ? content
        : AppPageContainer(width: AppPageWidth.wide, child: content);

    // The "New RD" FAB belongs to the Accounts list pane on compact/medium screens
    // and promotes to ShellAppBar on Expanded+ (>= 840dp) so it never occludes rows.
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: paneBody,
      floatingActionButton: showHeaderCreate
          ? null
          : AppExtendedFab(
              controller: fab,
              label: t.recurringDeposits.newDeposit,
              icon: HugeIcons.strokeRoundedAdd01,
              onPressed: () =>
                  const RecurringDepositCreateRoute().push(context),
            ),
    );
  }
}
