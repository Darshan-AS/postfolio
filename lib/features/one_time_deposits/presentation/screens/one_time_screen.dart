import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/screens/one_time_deposit_detail_screen.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/one_time_deposit_card.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/feedback/error_state_view.dart';
import 'package:postfolio/core/widgets/forms/app_search_bar.dart';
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
import 'package:postfolio/features/one_time_deposits/domain/otd_search_criteria.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class OneTimeDepositsScreen extends HookConsumerWidget {
  const OneTimeDepositsScreen({super.key, this.selectedDepositId});

  final String? selectedDepositId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final depositsState = ref.watch(filteredOneTimeDepositsProvider);
    final criteria = ref.watch(oneTimeListCriteriaProvider);
    final fab = useAppExtendedFabController(resetOn: criteria);
    final scrollController = useTabScrollController(
      1,
      onScrollToTop: fab.expand,
      resetOn: criteria,
    );

    int statusModifications = 0;
    if (!criteria.statusFilters.contains(OneTimeDepositStatus.active)) {
      statusModifications++;
    }
    if (criteria.statusFilters.contains(OneTimeDepositStatus.closed)) {
      statusModifications++;
    }

    final activeFilterCount =
        statusModifications +
        criteria.urgencyFilters.length +
        criteria.schemeFilters.length;

    final isInitialLoading = depositsState.isLoading && !depositsState.hasValue;
    final deposits = depositsState.value ?? const <OneTimeDeposit>[];
    final fallbackId = deposits.isNotEmpty ? deposits.first.id : null;
    final isSelectedValid =
        selectedDepositId != null &&
        deposits.any((d) => d.id == selectedDepositId);
    final effectiveSelectedId = isSelectedValid
        ? selectedDepositId
        : fallbackId;
    final showHeaderCreate =
        !AppDimensions.isLargeText(context) &&
        WindowLayout.widthClassOf(context) >= WindowWidthClass.expanded;

    Widget buildListPane(BuildContext context, bool isTwoPane) {
      final listHorizontalPadding = isTwoPane
          ? AppDimensions.paddingNone
          : null;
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
              hintText: t.oneTimeDeposits.searchHint,
              horizontalPadding: listHorizontalPadding,
              onChanged: (val) => ref
                  .read(oneTimeListCriteriaProvider.notifier)
                  .updateSearch(val),
              trailing: [
                IconButton(
                  tooltip: t.sorting.title,
                  icon: Badge(
                    isLabelVisible:
                        criteria.sortField != OTDSortField.maturityDate ||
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
                            oneTimeListCriteriaProvider,
                          );
                          return AppSortBottomSheet<OTDSortField>(
                            title: t.sorting.title,
                            fields: OTDSortField.values,
                            selectedField: criteria.sortField,
                            selectedDirection: criteria.sortDirection,
                            fieldLabelBuilder: (f) => f.label,
                            directionLabelBuilder: (f, d) =>
                                f.directionLabel(d),
                            onSelected: (field, direction) {
                              ref
                                  .read(oneTimeListCriteriaProvider.notifier)
                                  .updateSortField(field);
                              ref
                                  .read(oneTimeListCriteriaProvider.notifier)
                                  .updateSortDirection(direction);
                            },
                            onReset: () => ref
                                .read(oneTimeListCriteriaProvider.notifier)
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
                            oneTimeListCriteriaProvider,
                          );
                          return AppFilterBottomSheet(
                            title: t.filters.title,
                            onClearAll: () => ref
                                .read(oneTimeListCriteriaProvider.notifier)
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
                                    .read(oneTimeListCriteriaProvider.notifier)
                                    .toggleUrgencyFilter(urgency),
                              ),
                              AppFilterSection<OneTimeDepositStatus>(
                                title: t.filters.sections.status,
                                options: OneTimeDepositStatus.values,
                                selectedOptions: criteria.statusFilters,
                                labelBuilder: (status) => status.displayName,
                                onSelected: (status) => ref
                                    .read(oneTimeListCriteriaProvider.notifier)
                                    .toggleStatusFilter(status),
                              ),
                              AppFilterSection<OneTimeSchemeType>(
                                title: t.filters.sections.scheme,
                                options: OneTimeSchemeType.values,
                                selectedOptions: criteria.schemeFilters,
                                labelBuilder: (type) => type.shortName,
                                onSelected: (type) => ref
                                    .read(oneTimeListCriteriaProvider.notifier)
                                    .toggleSchemeFilter(type),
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
                child: EntityListBody<OneTimeDeposit>(
                  state: depositsState,
                  scrollController: scrollController,
                  horizontalPadding: listHorizontalPadding,
                  endPadding: listEndPadding,
                  emptyMessage: t.oneTimeDeposits.noDepositsFound,
                  hasActiveFilters:
                      criteria.searchQuery.isNotEmpty || activeFilterCount > 0,
                  onClearFilters: () =>
                      ref.read(oneTimeListCriteriaProvider.notifier).clearAll(),
                  onRetry: () =>
                      ref.invalidate(oneTimeDepositsControllerProvider),
                  onRefresh: () =>
                      ref.refresh(oneTimeDepositsControllerProvider.future),
                  itemBuilder: (context, deposit, position) =>
                      OneTimeDepositCard(
                        deposit: deposit,
                        position: position,
                        isSelected:
                            isTwoPane && deposit.id == effectiveSelectedId,
                        onSelect: isTwoPane
                            ? () =>
                                  OneTimeDepositsRoute(selected: deposit.id)
                                      .go(context)
                            : null,
                      ),
                  skeletonBuilder: (position) =>
                      OneTimeDepositCard.skeleton(position: position),
                ),
              ),
            ),
          ),
        ],
      );

      final paneBody = isTwoPane
          ? content
          : AppPageContainer(width: AppPageWidth.wide, child: content);

      return Scaffold(
        backgroundColor: Colors.transparent,
        body: paneBody,
        floatingActionButton: showHeaderCreate
            ? null
            : AppExtendedFab(
                controller: fab,
                label: t.oneTimeDeposits.newDeposit,
                icon: HugeIcons.strokeRoundedAdd01,
                onPressed: () =>
                    const OneTimeDepositCreateRoute().push(context),
              ),
      );
    }

    return Scaffold(
      appBar: ShellAppBar(
        title: t.oneTimeDeposits.title,
        actions: [
          if (showHeaderCreate)
            AppButton(
              label: t.oneTimeDeposits.newDeposit,
              icon: HugeIcons.strokeRoundedAdd01,
              size: AppButtonSize.small,
              onPressed: () => const OneTimeDepositCreateRoute().push(context),
            ),
        ],
      ),
      body: ListDetailScaffold(
        selectedId: selectedDepositId,
        fallbackSelectedId: fallbackId,
        isSelectedIdValid: isSelectedValid,
        isLoading: isInitialLoading,
        listPaneBuilder: buildListPane,
        detailPaneBuilder: (context, id) => OneTimeDepositDetailScreen(
          depositId: id,
          embedded: true,
          onExpandFullScreen: () => OneTimeDepositDetailRoute(id).push(context),
        ),
        emptyDetailPlaceholder: EmptyStateView(
          message: t.oneTimeDeposits.noDepositsFound,
        ),
      ),
    );
  }
}
