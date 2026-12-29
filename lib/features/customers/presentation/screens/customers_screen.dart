import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/screens/customer_detail_screen.dart';
import 'package:postfolio/features/customers/presentation/widgets/customer_card.dart';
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

import 'package:postfolio/features/customers/domain/customer_search_criteria.dart';
import 'package:postfolio/core/widgets/feedback/app_sort_bottom_sheet.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class CustomersScreen extends HookConsumerWidget {
  const CustomersScreen({super.key, this.selectedCustomerId});

  final String? selectedCustomerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Watch the derived filtered provider state
    final customersState = ref.watch(filteredCustomersProvider);
    final criteria = ref.watch(customerListCriteriaProvider);
    final fab = useAppExtendedFabController(resetOn: criteria);
    final scrollController = useTabScrollController(
      3,
      onScrollToTop: fab.expand,
      resetOn: criteria,
    );

    final isInitialLoading =
        customersState.isLoading && !customersState.hasValue;
    final customers = customersState.value ?? const <Customer>[];
    final fallbackId = customers.isNotEmpty ? customers.first.id : null;
    final isSelectedValid =
        selectedCustomerId != null &&
        customers.any((c) => c.id == selectedCustomerId);
    final effectiveSelectedId = isSelectedValid
        ? selectedCustomerId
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
              hintText: t.customers.searchHint,
              horizontalPadding: listHorizontalPadding,
              onChanged: (val) => ref
                  .read(customerListCriteriaProvider.notifier)
                  .updateSearch(val),
              trailing: [
                IconButton(
                  tooltip: t.sorting.title,
                  icon: Badge(
                    isLabelVisible:
                        criteria.sortField != CustomerSortField.name ||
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
                            customerListCriteriaProvider,
                          );
                          return AppSortBottomSheet<CustomerSortField>(
                            title: t.sorting.title,
                            fields: CustomerSortField.values,
                            selectedField: criteria.sortField,
                            selectedDirection: criteria.sortDirection,
                            fieldLabelBuilder: (f) => f.label,
                            directionLabelBuilder: (f, d) =>
                                f.directionLabel(d),
                            onSelected: (field, direction) {
                              ref
                                  .read(customerListCriteriaProvider.notifier)
                                  .updateSortField(field);
                              ref
                                  .read(customerListCriteriaProvider.notifier)
                                  .updateSortDirection(direction);
                            },
                            onReset: () => ref
                                .read(customerListCriteriaProvider.notifier)
                                .clearSort(),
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
                child: EntityListBody<Customer>(
                  state: customersState,
                  scrollController: scrollController,
                  horizontalPadding: listHorizontalPadding,
                  endPadding: listEndPadding,
                  emptyMessage: t.customers.noCustomersFound,
                  hasActiveFilters: criteria.searchQuery.isNotEmpty,
                  onClearFilters: () => ref
                      .read(customerListCriteriaProvider.notifier)
                      .clearAll(),
                  onRetry: () => ref.invalidate(customersControllerProvider),
                  onRefresh: () =>
                      ref.refresh(customersControllerProvider.future),
                  itemBuilder: (context, customer, position) => CustomerCard(
                    customer: customer,
                    position: position,
                    isSelected: isTwoPane && customer.id == effectiveSelectedId,
                    onSelect: isTwoPane
                        ? () =>
                              CustomersRoute(selected: customer.id).go(context)
                        : null,
                  ),
                  skeletonBuilder: (position) =>
                      CustomerCard.skeleton(position: position),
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
                label: t.customers.newCustomer,
                icon: HugeIcons.strokeRoundedAdd01,
                onPressed: () => const CustomerCreateRoute().push(context),
              ),
      );
    }

    return Scaffold(
      appBar: ShellAppBar(
        title: t.nav.customers,
        actions: [
          if (showHeaderCreate)
            AppButton(
              label: t.customers.newCustomer,
              icon: HugeIcons.strokeRoundedAdd01,
              size: AppButtonSize.small,
              onPressed: () => const CustomerCreateRoute().push(context),
            ),
        ],
      ),
      body: ListDetailScaffold(
        selectedId: selectedCustomerId,
        fallbackSelectedId: fallbackId,
        isSelectedIdValid: isSelectedValid,
        isLoading: isInitialLoading,
        listPaneBuilder: buildListPane,
        detailPaneBuilder: (context, id) => CustomerDetailScreen(
          customerId: id,
          embedded: true,
          onExpandFullScreen: () => CustomerDetailRoute(id).push(context),
        ),
        emptyDetailPlaceholder: EmptyStateView(
          message: t.customers.noCustomersFound,
        ),
      ),
    );
  }
}
