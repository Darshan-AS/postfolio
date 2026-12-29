import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/routing/route_title.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_fab.dart';
import 'package:postfolio/core/widgets/entity/entity_list_tile.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/core/widgets/feedback/async_entity_builder.dart';
import 'package:postfolio/core/widgets/shells/entity_detail_scaffold.dart';
import 'package:postfolio/core/widgets/domain/nominees_detail_section.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/one_time_deposit_card.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/recurring_deposit_card.dart';
import 'package:postfolio/i18n/strings.g.dart';

import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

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
            _buildPersonalInfo(context, ref, customer),
            AppSpacings.gapLg,
          ],
          if (customer.cifNumber != null ||
              customer.aadhaarNumber != null ||
              customer.panNumber != null) ...[
            _buildIdentityDocuments(
              customer,
              maskSensitiveIds: maskSensitiveIds,
            ),
            AppSpacings.gapLg,
          ],
          if (customer.savingsAccount != null) ...[
            _buildSavingsBank(customer),
            AppSpacings.gapLg,
          ],
          if (customer.savingsAccount != null &&
              customer.savingsAccount!.nominees.isNotEmpty) ...[
            NomineesDetailSection(nominees: customer.savingsAccount!.nominees),
            AppSpacings.gapLg,
          ],
          if (customer.notes != null && customer.notes!.trim().isNotEmpty) ...[
            _buildNotes(customer),
            AppSpacings.gapLg,
          ],
          if (isBodyLoading && !hasDeposits) _buildSavingsBank(Customer.dummy),
        ];

        final scaffold = EntityDetailScaffold(
          appBarTitle: t.customers.customerDetails,
          embedded: embedded,
          onExpandFullScreen: onExpandFullScreen,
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
          floatingActionButton: AppFabMenu(
            icon: HugeIcons.strokeRoundedAdd01,
            closeIcon: HugeIcons.strokeRoundedCancel01,
            actions: [
              AppFabMenuAction(
                label: t.recurringDeposits.title,
                icon: HugeIcons.strokeRoundedTransaction,
                onPressed: () =>
                    RecurringDepositCreateRoute(customerId: customerId)
                        .push(context),
              ),
              AppFabMenuAction(
                label: t.oneTimeDeposits.title,
                icon: HugeIcons.strokeRoundedMoneyReceiveSquare,
                onPressed: () =>
                    OneTimeDepositCreateRoute(customerId: customerId)
                        .push(context),
              ),
            ],
          ),
          body: bodySections,
          secondaryBody: hasDeposits
              ? [_CustomerDepositsSection(customerId: customerId)]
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

Widget _buildPersonalInfo(
  BuildContext context,
  WidgetRef ref,
  Customer customer,
) {
  final hasAddress =
      customer.address != null && customer.address!.trim().isNotEmpty;
  final items = <Widget>[
    DetailItem(
      icon: const AppIcon(
        HugeIcons.strokeRoundedLocation01,
        size: AppDimensions.iconMd,
      ),
      label: t.customers.fields.homeAddress,
      value: customer.address,
      hideIfNull: true,
      onTap: hasAddress
          ? () => ref
                .read(intentServiceProvider)
                .launchMapSearch(customer.address!)
          : null,
    ),
    if (customer.dateOfBirth != null)
      DetailItem(
        icon: const AppIcon(
          HugeIcons.strokeRoundedCalendar01,
          size: AppDimensions.iconMd,
        ),
        label: t.customers.fields.dateOfBirth,
        value: customer.dateOfBirth!.toAppFormat(),
      ),
  ];

  return DetailSection(
    title: t.customers.sections.personalInfo,
    children: items,
  );
}

Widget _buildNotes(Customer customer) {
  return Builder(
    builder: (context) {
      return DetailSection(
        title: t.customers.fields.notes,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingMd,
            ),
            child: SizedBox(
              width: double.infinity,
              child: Text(
                (customer.notes != null && customer.notes!.isNotEmpty)
                    ? customer.notes!
                    : t.common.notProvided,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: (customer.notes != null && customer.notes!.isNotEmpty)
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontStyle:
                      (customer.notes != null && customer.notes!.isNotEmpty)
                      ? FontStyle.normal
                      : FontStyle.italic,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget _buildIdentityDocuments(
  Customer customer, {
  bool maskSensitiveIds = false,
}) {
  final items = <Widget>[
    if (customer.cifNumber != null && customer.cifNumber!.isNotEmpty)
      DetailItem(
        icon: const AppIcon(
          HugeIcons.strokeRoundedTicket01,
          size: AppDimensions.iconMd,
        ),
        label: t.customers.fields.cif,
        value: customer.cifNumber,
        copyValue: customer.cifNumber,
        hideIfNull: true,
      ),
    if (customer.aadhaarNumber != null && customer.aadhaarNumber!.isNotEmpty)
      DetailItem(
        icon: const AppIcon(
          HugeIcons.strokeRoundedId,
          size: AppDimensions.iconMd,
        ),
        label: t.customers.fields.aadhaarNumber,
        value: customer.aadhaarNumber!.toAadhaarFormat(),
        masked: maskSensitiveIds,
        maskedValue: customer.aadhaarNumber!.toMaskedAadhaarFormat(),
        copyValue: customer.aadhaarNumber,
        hideIfNull: true,
      ),
    if (customer.panNumber != null && customer.panNumber!.isNotEmpty)
      DetailItem(
        icon: const AppIcon(
          HugeIcons.strokeRoundedCreditCard,
          size: AppDimensions.iconMd,
        ),
        label: t.customers.fields.panNumber,
        value: customer.panNumber!.toPanFormat(),
        masked: maskSensitiveIds,
        maskedValue: customer.panNumber!.toMaskedPanFormat(),
        copyValue: customer.panNumber,
        hideIfNull: true,
      ),
  ];

  return DetailSection(
    title: t.customers.sections.identityDocuments,
    children: items,
  );
}

Widget _buildSavingsBank(Customer customer) {
  final sbAccountNo = customer.savingsAccount?.accountNumber;
  return DetailSection(
    title: t.customers.sections.savingsBank,
    children: [
      DetailItem(
        icon: const AppIcon(
          HugeIcons.strokeRoundedBank,
          size: AppDimensions.iconMd,
        ),
        label: t.customers.fields.sbAccountNumber,
        value: sbAccountNo,
        copyValue: sbAccountNo,
        hideIfNull: true,
      ),
    ],
  );
}

class _CustomerDepositsSection extends ConsumerWidget {
  final String customerId;

  const _CustomerDepositsSection({required this.customerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(customerDepositsProvider(customerId));
    final hasOtd =
        summary.activeOneTime.isNotEmpty || summary.closedOneTime.isNotEmpty;
    final hasRd =
        summary.activeRecurring.isNotEmpty ||
        summary.closedRecurring.isNotEmpty;

    if (!hasOtd && !hasRd) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasOtd)
          _DepositCategorySection(
            title: t.oneTimeDeposits.title,
            activeDeposits: summary.activeOneTime,
            closedDeposits: summary.closedOneTime,
            // Titled by account number. The customer is the screen, and the scheme is
            // on the avatar; as a title "Monthly Income Scheme" was cut beside the amount.
            itemBuilder: (deposit, position) => OneTimeDepositCard(
              deposit: deposit,
              titleByAccount: true,
              heroOrigin: EntityHero.customerDetail,
              position: position,
            ),
          ),
        if (hasRd)
          _DepositCategorySection(
            title: t.recurringDeposits.title,
            activeDeposits: summary.activeRecurring,
            closedDeposits: summary.closedRecurring,
            itemBuilder: (deposit, position) => RecurringDepositCard(
              deposit: deposit,
              titleByAccount: true,
              heroOrigin: EntityHero.customerDetail,
              position: position,
            ),
          ),
      ],
    );
  }
}

/// One kind of deposit held by the customer: the active accounts as a group of rows, and
/// the closed ones behind a toggle so they do not crowd the list.
class _DepositCategorySection<T> extends HookWidget {
  final String title;
  final List<T> activeDeposits;
  final List<T> closedDeposits;
  final Widget Function(T deposit, AppGroupPosition position) itemBuilder;

  const _DepositCategorySection({
    required this.title,
    required this.activeDeposits,
    required this.closedDeposits,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (activeDeposits.isEmpty && closedDeposits.isEmpty) {
      return const SizedBox.shrink();
    }

    final showClosed = useState(false);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    List<Widget> rows(List<T> deposits) => [
      for (var i = 0; i < deposits.length; i++) ...[
        if (i > 0) const SizedBox(height: AppShapes.groupGap),
        itemBuilder(deposits[i], AppGroupPosition.at(i, deposits.length)),
      ],
    ];

    final closedContent = showClosed.value
        ? Opacity(
            opacity: AppDimensions.opacityMuted,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows(closedDeposits),
            ),
          )
        : const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailSectionTitle(title),
        ...rows(activeDeposits),
        if (closedDeposits.isNotEmpty) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.text(
              label: t.common.countWithLabel(
                label: OneTimeDepositStatus.closed.displayName,
                count: closedDeposits.length,
              ),
              icon: showClosed.value
                  ? HugeIcons.strokeRoundedArrowUp01
                  : HugeIcons.strokeRoundedArrowDown01,
              flushStart: true,
              onPressed: () => showClosed.value = !showClosed.value,
            ),
          ),
          disableAnimations
              ? closedContent
              : AnimatedSize(
                  duration: AppMotion.effectsSlowDuration,
                  curve: AppMotion.effectsSlowCurve,
                  alignment: Alignment.topCenter,
                  child: closedContent,
                ),
        ],
        AppSpacings.gapLg,
      ],
    );
  }
}
