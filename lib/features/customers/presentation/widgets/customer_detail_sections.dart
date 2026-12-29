import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/features/one_time_deposits/presentation/widgets/one_time_deposit_card.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/recurring_deposit_card.dart';
import 'package:postfolio/i18n/strings.g.dart';

class CustomerPersonalInfoSection extends ConsumerWidget {
  const CustomerPersonalInfoSection({super.key, required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasAddress =
        customer.address != null && customer.address!.trim().isNotEmpty;
    return DetailSection(
      title: t.customers.sections.personalInfo,
      children: [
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
      ],
    );
  }
}

class CustomerIdentityDocumentsSection extends StatelessWidget {
  const CustomerIdentityDocumentsSection({
    super.key,
    required this.customer,
    this.maskSensitiveIds = false,
  });

  final Customer customer;
  final bool maskSensitiveIds;

  @override
  Widget build(BuildContext context) {
    return DetailSection(
      title: t.customers.sections.identityDocuments,
      children: [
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
        if (customer.aadhaarNumber != null &&
            customer.aadhaarNumber!.isNotEmpty)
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
      ],
    );
  }
}

class CustomerSavingsBankSection extends StatelessWidget {
  const CustomerSavingsBankSection({super.key, required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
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
}

class CustomerNotesSection extends StatelessWidget {
  const CustomerNotesSection({super.key, required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final hasNotes = customer.notes != null && customer.notes!.isNotEmpty;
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
              hasNotes ? customer.notes! : t.common.notProvided,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: hasNotes
                    ? Theme.of(context).colorScheme.onSurface
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: hasNotes ? FontStyle.normal : FontStyle.italic,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CustomerDepositsSection extends ConsumerWidget {
  const CustomerDepositsSection({super.key, required this.customerId});

  final String customerId;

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
  const _DepositCategorySection({
    required this.title,
    required this.activeDeposits,
    required this.closedDeposits,
    required this.itemBuilder,
  });

  final String title;
  final List<T> activeDeposits;
  final List<T> closedDeposits;
  final Widget Function(T deposit, AppGroupPosition position) itemBuilder;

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
