import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/domain/nominees_detail_section.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_fab.dart';
import 'package:postfolio/core/widgets/expressive/app_menu.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/shells/entity_detail_scaffold.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/customers/presentation/widgets/customer_detail_sections.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

class CustomerDetailScreen extends ConsumerWidget {
  final String customerId;

  /// Where the row that opened the screen is, when a row did (`EntityHero.tagFrom`).
  final String? openedFrom;

  /// True when displayed inside a [ListDetailScaffold] right pane.
  final bool embedded;

  /// Opens this customer on its standalone full-screen route when [embedded].
  final VoidCallback? onExpandFullScreen;

  const CustomerDetailScreen({
    super.key,
    required this.customerId,
    this.openedFrom,
    this.embedded = false,
    this.onExpandFullScreen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final record = ref.watch(customerByIdProvider(customerId));
    final maskSensitiveIds = ref.watch(
      appPreferencesProvider.select((p) => p.maskSensitiveIds),
    );
    final depositsSummary = ref.watch(customerDepositsProvider(customerId));
    final hasDeposits =
        depositsSummary.activeOneTime.isNotEmpty ||
        depositsSummary.closedOneTime.isNotEmpty ||
        depositsSummary.activeRecurring.isNotEmpty ||
        depositsSummary.closedRecurring.isNotEmpty;

    return AsyncSingleEntityBuilder<Customer>(
      state: record,
      // Opened from the list, the screen has the list's record of the customer at once.
      seed: ref.watch(customerInListProvider(customerId)),
      notFoundMessage: t.customers.customerNotFound,
      onRetry: () => ref.invalidate(customerByIdProvider(customerId)),
      dummyEntity: Customer.dummy,
      builder: (customer) {
        // The list's record or the full one. The placeholder of a cold start is neither.
        final isKnown = customer.id == customerId;
        final heroTag = isKnown
            ? EntityHero.tagFrom(openedFrom, customerId)
            : null;
        final isBodyLoading = isKnown && !record.hasValue;

        final bodySections = <Widget>[
          if ((customer.address != null &&
                  customer.address!.trim().isNotEmpty) ||
              customer.dateOfBirth != null) ...[
            CustomerPersonalInfoSection(customer: customer),
            AppSpacings.gapLg,
          ],
          if (customer.cifNumber != null ||
              customer.aadhaarNumber != null ||
              customer.panNumber != null) ...[
            CustomerIdentityDocumentsSection(
              customer: customer,
              maskSensitiveIds: maskSensitiveIds,
            ),
            AppSpacings.gapLg,
          ],
          if (customer.savingsAccount != null) ...[
            CustomerSavingsBankSection(customer: customer),
            AppSpacings.gapLg,
          ],
          if (customer.savingsAccount != null &&
              customer.savingsAccount!.nominees.isNotEmpty) ...[
            NomineesDetailSection(nominees: customer.savingsAccount!.nominees),
            AppSpacings.gapLg,
          ],
          if (customer.notes != null && customer.notes!.trim().isNotEmpty) ...[
            CustomerNotesSection(customer: customer),
            AppSpacings.gapLg,
          ],
          if (isBodyLoading && !hasDeposits)
            CustomerSavingsBankSection(customer: Customer.dummy),
        ];

        final showHeaderAdd =
            !AppDimensions.isLargeText(context) &&
            (embedded ||
                WindowLayout.widthClassOf(context) >=
                    WindowWidthClass.expanded);

        final scaffold = EntityDetailScaffold(
          appBarTitle: t.customers.customerDetails,
          embedded: embedded,
          onExpandFullScreen: onExpandFullScreen,
          headerActions: [
            if (showHeaderAdd)
              Center(
                child: AppMenu(
                  entries: [
                    AppMenuEntry(
                      label: t.recurringDeposits.newDeposit,
                      icon: const AppIcon(
                        HugeIcons.strokeRoundedTransaction,
                        size: AppDimensions.iconSm,
                      ),
                      onPressed: () =>
                          RecurringDepositCreateRoute(customerId: customerId)
                              .push(context),
                    ),
                    AppMenuEntry(
                      label: t.oneTimeDeposits.newDeposit,
                      icon: const AppIcon(
                        HugeIcons.strokeRoundedMoneyReceiveSquare,
                        size: AppDimensions.iconSm,
                      ),
                      onPressed: () =>
                          OneTimeDepositCreateRoute(customerId: customerId)
                              .push(context),
                    ),
                  ],
                  anchorBuilder: (context, open) => AppButton.tonal(
                    key: const ValueKey('customer_detail_add_deposit_button'),
                    label: t.common.add,
                    icon: HugeIcons.strokeRoundedAdd01,
                    size: AppButtonSize.small,
                    onPressed: open,
                  ),
                ),
              ),
          ],
          // The list's record lacks the savings account and its nominees.
          bodyLoading: isBodyLoading,
          onRefresh: () async {
            // The customer, and the deposits listed under them.
            ref.invalidate(customerByIdProvider(customerId));
            ref.invalidate(oneTimeDepositsControllerProvider);
            ref.invalidate(recurringDepositsControllerProvider);
            await ref.read(customerByIdProvider(customerId).future);
          },
          onEdit: () => CustomerEditRoute(customerId).push(context),
          deleteDialogTitle: t.customers.deleteCustomer,
          deleteDialogContent: t.customers.deleteCustomerConfirmation,
          onDelete: () async {
            final result = await ref
                .read(customersControllerProvider.notifier)
                .deleteCustomer(customerId);
            return result is Failure
                ? t.customers.failedToDeleteCustomer(
                    error: (result as Failure).error.toString(),
                  )
                : null;
          },
          header: EntityDetailHeader(
            heroTag: heroTag,
            avatarText: customer.name.isNotEmpty
                ? customer.name[0].toUpperCase()
                : '?',
            avatarShape: AppAvatarShape.forPerson(customer.name),
            title: customer.name,
            // A number or an address broken across two lines reads as two things, so each
            // stays on one line and shrinks when it has to.
            subtitle:
                (customer.phone?.trim().isNotEmpty ?? false) ||
                    (customer.email?.trim().isNotEmpty ?? false)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (customer.phone != null &&
                          customer.phone!.trim().isNotEmpty)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          // Around the text itself: a line of text changes style on its way.
                          child: EntityHero(
                            tag: heroTag,
                            part: EntityHeroPart.subtitle,
                            child: Text(
                              customer.phone!.toPhoneFormat(),
                              maxLines: 1,
                              softWrap: false,
                              style: textTheme.bodyLarge?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      if (customer.email != null &&
                          customer.email!.trim().isNotEmpty)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            customer.email!,
                            maxLines: 1,
                            softWrap: false,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  )
                : null,
            bottomActions: [
              if (customer.phone != null && customer.phone!.isNotEmpty) ...[
                AppButton(
                  label: t.customers.actions.call,
                  icon: HugeIcons.strokeRoundedCall02,
                  onPressed: () => ref
                      .read(intentServiceProvider)
                      .launchPhone(customer.phone!),
                ),
                AppButton.tonal(
                  label: t.customers.actions.sms,
                  icon: HugeIcons.strokeRoundedComment01,
                  onPressed: () => ref
                      .read(intentServiceProvider)
                      .launchSms(customer.phone!),
                ),
                AppButton.tonal(
                  label: t.customers.actions.whatsapp,
                  icon: HugeIcons.strokeRoundedWhatsapp,
                  onPressed: () => ref
                      .read(intentServiceProvider)
                      .launchWhatsApp(customer.phone!),
                ),
              ],
            ],
          ),
          floatingActionButton: showHeaderAdd
              ? null
              : AppFabMenu(
                  icon: HugeIcons.strokeRoundedAdd01,
                  closeIcon: HugeIcons.strokeRoundedCancel01,
                  actions: [
                    AppFabMenuAction(
                      label: t.recurringDeposits.newDeposit,
                      icon: HugeIcons.strokeRoundedTransaction,
                      onPressed: () =>
                          RecurringDepositCreateRoute(customerId: customerId)
                              .push(context),
                    ),
                    AppFabMenuAction(
                      label: t.oneTimeDeposits.newDeposit,
                      icon: HugeIcons.strokeRoundedMoneyReceiveSquare,
                      onPressed: () =>
                          OneTimeDepositCreateRoute(customerId: customerId)
                              .push(context),
                    ),
                  ],
                ),
          body: bodySections,
          secondaryBody: hasDeposits
              ? [CustomerDepositsSection(customerId: customerId)]
              : null,
        );

        if (embedded) return scaffold;

        return Title(
          color: colorScheme.primary,
          title: RouteTitle.format(
            isKnown ? customer.name : t.customers.customerDetails,
          ),
          child: scaffold,
        );
      },
    );
  }
}
