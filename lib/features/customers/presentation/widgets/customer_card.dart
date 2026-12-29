import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:postfolio/core/widgets/entity/entity_list_tile.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/features/customers/domain/customer_model.dart';
import 'package:postfolio/features/customers/presentation/controllers/customers_controller.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class _CustomerCardView extends StatelessWidget {
  final String name;
  final String? phone;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onPhoneTapped;
  final VoidCallback? onWhatsAppTapped;
  final AppGroupPosition position;
  final bool isSelected;

  /// Identifies the customer and this row (`EntityHero.tagFrom`). Null for a placeholder.
  final Object? heroTag;

  const _CustomerCardView({
    required this.name,
    required this.position,
    this.isSelected = false,
    this.heroTag,
    this.phone,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onPhoneTapped,
    this.onWhatsAppTapped,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhone = phone != null && phone!.isNotEmpty;

    return EntityListTile(
      position: position,
      isSelected: isSelected,
      heroTag: heroTag,
      leadingText: name.isNotEmpty ? name[0].toUpperCase() : '?',
      leadingShape: AppAvatarShape.forPerson(name),
      title: name,
      subtitle: EntityHero(
        tag: heroTag,
        part: EntityHeroPart.subtitle,
        child: Text(
          hasPhone ? phone!.toPhoneFormat() : t.common.notProvided,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
      onTap: onTap,
      actions: [
        if (hasPhone && onPhoneTapped != null)
          EntityAction(
            label: t.customers.actions.call,
            icon: const AppIcon(
              HugeIcons.strokeRoundedCall02,
              size: AppDimensions.iconMd,
            ),
            onTap: onPhoneTapped!,
            isInline: true,
          ),
        // In the row's menu, not on the row: two inline actions left the text a third of
        // a phone's width, and the phone number broke in two.
        if (hasPhone && onWhatsAppTapped != null)
          EntityAction(
            label: t.customers.actions.whatsapp,
            icon: const AppIcon(
              HugeIcons.strokeRoundedWhatsapp,
              size: AppDimensions.iconMd,
            ),
            onTap: onWhatsAppTapped!,
          ),
        if (onEdit != null) EntityAction.edit(onTap: onEdit!),
        if (onDelete != null) EntityAction.delete(onTap: onDelete!),
      ],
    );
  }
}

class CustomerCard extends ConsumerWidget {
  final Customer customer;

  /// Where this row sits in its list (see [EntityListTile.position]).
  final AppGroupPosition position;

  /// Highlights the row when active inside a two-pane [ListDetailScaffold].
  final bool isSelected;

  /// Overrides default route push when selecting inside a two-pane [ListDetailScaffold].
  final VoidCallback? onSelect;

  const CustomerCard({
    super.key,
    required this.customer,
    this.position = AppGroupPosition.single,
    this.isSelected = false,
    this.onSelect,
  });

  static Widget skeleton({
    AppGroupPosition position = AppGroupPosition.single,
  }) {
    final dummy = Customer.dummy;
    return _CustomerCardView(
      name: dummy.name,
      phone: dummy.phone,
      position: position,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _CustomerCardView(
      name: customer.name,
      phone: customer.phone,
      position: position,
      isSelected: isSelected,
      // The avatar, the name and the phone number travel to the head of the screen
      // when pushing a standalone detail route (omitted inside two-pane selection).
      heroTag: onSelect == null
          ? EntityHero.tagFrom(EntityHero.ownList, customer.id)
          : null,
      onTap:
          onSelect ??
          () => CustomerDetailRoute(
            customer.id,
            $extra: EntityHero.ownList,
          ).push(context),
      onEdit: () => CustomerEditRoute(customer.id).push(context),
      onPhoneTapped: () =>
          ref.read(intentServiceProvider).launchPhone(customer.phone ?? ''),
      onWhatsAppTapped: () =>
          ref.read(intentServiceProvider).launchWhatsApp(customer.phone ?? ''),
      onDelete: () async {
        final confirmed = await AppDialogs.confirmDelete(
          context,
          title: t.customers.deleteCustomer,
          content: t.customers.deleteCustomerConfirmation,
        );
        if (confirmed == true && context.mounted) {
          final result = await ref
              .read(customersControllerProvider.notifier)
              .deleteCustomer(customer.id);

          if (result is Failure && context.mounted) {
            AppFeedback.showError(
              context,
              t.customers.failedToDeleteCustomer(
                error: (result as Failure).error.toString(),
              ),
            );
          }
        }
      },
    );
  }
}
