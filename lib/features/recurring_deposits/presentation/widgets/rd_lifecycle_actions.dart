import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/domain/close_deposit_sheet.dart';
import 'package:postfolio/core/widgets/domain/extend_deposit_sheet.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_payment_bottom_sheets.dart';
import 'package:postfolio/i18n/strings.g.dart';

String? _rdSubtitle(RecurringDeposit deposit) {
  final customerName = deposit.customerName?.trim() ?? '';
  final accountNo = deposit.accountNo?.trim() ?? '';
  final parts = <String>[
    if (customerName.isNotEmpty) customerName,
    if (accountNo.isNotEmpty) accountNo,
  ];
  return parts.isEmpty ? null : parts.join(t.format.bulletSeparator);
}

/// Opens the shared Extend Deposit sheet configured for an active RD [deposit].
Future<bool?> showExtendRecurringDepositSheet(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
) {
  final defaults = DepositLifecyclePolicy.buildNextExtensionDefaults(deposit);
  return showExtendDepositSheet(
    context,
    deposit: deposit,
    defaults: defaults,
    subtitle: _rdSubtitle(deposit),
    onConfirmExtend: (extension) => ref
        .read(recurringDepositsControllerProvider.notifier)
        .saveDepositExtension(deposit.id, extension),
  );
}

/// Opens the shared Close Account sheet configured for [deposit], with live RD
/// receivable / cash-in-hand warnings and inline receivable settlement.
Future<bool?> showCloseRecurringDepositSheet(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
) {
  final today = ref.read(currentDateProvider);
  final paidInstallments = ref
      .read(rdLedgerProjectionProvider(deposit.id))
      .value
      ?.summary
      .paidThroughNo;

  return showCloseDepositSheet(
    context,
    subtitle: _rdSubtitle(deposit),
    initialReason: DepositLifecyclePolicy.suggestedClosureReason(
      deposit,
      asOf: today,
      paidInstallments: paidInstallments,
    ),
    initialDate: today,
    advisoryForDate: (closedAt) =>
        DepositLifecyclePolicy.prematureAdvisory(deposit, asOf: closedAt),
    watchRdClosureCheck: (sheetRef) {
      final projection = sheetRef
          .watch(rdLedgerProjectionProvider(deposit.id))
          .value;
      return projection != null ? RDClosureCheck.evaluate(projection) : null;
    },
    onSettleReceivable: (sheetContext, receivableAmount) async {
      await showRDLogPaymentSheet(
        sheetContext,
        rdId: deposit.id,
        initialAmount: receivableAmount,
      );
    },
    onConfirmClose: ({required closedAt, required reason, String? notes}) {
      return ref
          .read(recurringDepositsControllerProvider.notifier)
          .toggleDepositStatus(
            deposit.id,
            RecurringDepositStatus.closed,
            deposit: deposit,
            closedAt: closedAt,
            closureReason: reason,
            closureNotes: notes,
          );
    },
  );
}

/// Opens the Discontinue RD sheet for an active [deposit].
Future<bool?> showDiscontinueRecurringDepositSheet(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
) {
  final today = ref.read(currentDateProvider);
  return AppAdaptiveSheet.show<bool>(
    context,
    isScrollable: true,
    builder: (_) => _DiscontinueRDSheet(
      hostContext: context,
      deposit: deposit,
      initialDate: today,
    ),
  );
}

/// Prompts for confirmation and revives a discontinued [RecurringDeposit] back to `active`.
Future<void> confirmReviveRecurringDeposit(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
) async {
  final confirmed = await AppDialogs.confirmAction(
    context,
    title: t.lifecycle.reviveRdConfirmTitle,
    content: t.lifecycle.reviveRdConfirmContent,
    confirmText: t.lifecycle.revive,
  );
  if (confirmed != true || !context.mounted) return;

  final result = await ref
      .read(recurringDepositsControllerProvider.notifier)
      .toggleDepositStatus(
        deposit.id,
        RecurringDepositStatus.active,
        deposit: deposit,
      );
  if (!context.mounted) return;
  switch (result) {
    case Success():
      AppHaptics.success(context);
      AppFeedback.showSuccess(context, t.lifecycle.feedback.revivedSuccess);
    case Failure(:final error):
      AppFeedback.showError(context, error);
  }
}

/// Prompts for confirmation and reopens a closed [RecurringDeposit] back to `active`.
Future<void> confirmReopenRecurringDeposit(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
) async {
  final confirmed = await AppDialogs.confirmAction(
    context,
    title: t.common.reopenDeposit,
    content: t.recurringDeposits.reopenDepositConfirmation,
    confirmText: t.common.reopen,
  );
  if (confirmed != true || !context.mounted) return;

  final result = await ref
      .read(recurringDepositsControllerProvider.notifier)
      .toggleDepositStatus(
        deposit.id,
        RecurringDepositStatus.active,
        deposit: deposit,
      );
  if (!context.mounted) return;
  switch (result) {
    case Success():
      AppHaptics.success(context);
      AppFeedback.showSuccess(context, t.lifecycle.feedback.reopenedSuccess);
    case Failure(:final error):
      AppFeedback.showError(context, error);
  }
}

class _DiscontinueRDSheet extends HookConsumerWidget {
  const _DiscontinueRDSheet({
    required this.hostContext,
    required this.deposit,
    required this.initialDate,
  });

  final BuildContext hostContext;
  final RecurringDeposit deposit;
  final DateTime initialDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discontinuedDate = useState(initialDate);
    final dateController = useTextEditingController(
      text: initialDate.toAppFormat(),
    );
    final isSaving = useState(false);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final subtitle = _rdSubtitle(deposit);

    final projection = ref.watch(rdLedgerProjectionProvider(deposit.id)).value;
    final rdCheck = projection != null
        ? RDClosureCheck.evaluate(projection)
        : null;
    final hasWarnings = rdCheck?.hasWarnings ?? false;

    Future<void> pickDate() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final picked = await showDatePicker(
        context: context,
        initialDate: discontinuedDate.value,
        firstDate: DateTime(1990),
        lastDate: DateTime(2100),
      );
      if (picked != null && context.mounted) {
        discontinuedDate.value = picked;
        dateController.text = picked.toAppFormat();
      }
    }

    Future<void> submit() async {
      if (isSaving.value) return;
      FocusManager.instance.primaryFocus?.unfocus();
      isSaving.value = true;
      final result = await ref
          .read(recurringDepositsControllerProvider.notifier)
          .toggleDepositStatus(
            deposit.id,
            RecurringDepositStatus.discontinued,
            deposit: deposit,
            discontinuedAt: discontinuedDate.value,
          );
      if (!context.mounted) return;
      switch (result) {
        case Success():
          AppHaptics.success(context);
          Navigator.of(context).pop(true);
          if (hostContext.mounted) {
            AppFeedback.showSuccess(
              hostContext,
              t.lifecycle.feedback.discontinuedSuccess,
            );
          }
        case Failure(:final error):
          isSaving.value = false;
          AppFeedback.showError(context, error);
      }
    }

    return PopScope(
      canPop: !isSaving.value,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppDimensions.pageMargin,
              AppAdaptiveSheet.isCompact(context)
                  ? AppDimensions.paddingNone
                  : AppDimensions.paddingLg,
              AppDimensions.paddingSm,
              AppDimensions.paddingSm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          t.lifecycle.discontinueRd,
                          style: emphasized.titleLarge,
                        ),
                      ),
                      if (subtitle != null && subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                AppSpacings.gapSm,
                IconButton(
                  tooltip: t.common.close,
                  icon: const AppIcon(
                    HugeIcons.strokeRoundedCancel01,
                    size: AppDimensions.iconMd,
                  ),
                  onPressed: isSaving.value
                      ? null
                      : () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.pageMargin,
                vertical: AppDimensions.paddingSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.secondaryContainer,
                      shape: AppShapes.rounded(AppShapes.groupOuter),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppDimensions.paddingMd),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppIcon(
                            HugeIcons.strokeRoundedInformationCircle,
                            size: AppDimensions.iconMd,
                            color: scheme.onSecondaryContainer,
                          ),
                          AppSpacings.gapMd,
                          Expanded(
                            child: Text(
                              t.lifecycle.discontinueInfo(
                                maturityDate: deposit.maturityDate
                                    .toAppFormat(),
                              ),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AppSpacings.gapLg,
                  AppDateField(
                    controller: dateController,
                    labelText: t.lifecycle.discontinuedDateLabel,
                    onTap: pickDate,
                    enabled: !isSaving.value,
                  ),
                  if (rdCheck != null && rdCheck.hasWarnings) ...[
                    AppSpacings.gapLg,
                    RDFinancialWarningBanner(
                      check: rdCheck,
                      note: t.lifecycle.rdWarnings.discontinueNote,
                      onSettleReceivable:
                          Money.toPaise(rdCheck.receivableAmount) > 0 &&
                              !isSaving.value
                          ? () => showRDLogPaymentSheet(
                              context,
                              rdId: deposit.id,
                              initialAmount: rdCheck.receivableAmount,
                            )
                          : null,
                    ),
                  ],
                  AppSpacings.gapSm,
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            bottom: AppAdaptiveSheet.isCompact(context),
            minimum: const EdgeInsets.fromLTRB(
              AppDimensions.pageMargin,
              AppDimensions.paddingSm,
              AppDimensions.pageMargin,
              AppDimensions.paddingLg,
            ),
            child: AppButton(
              label: hasWarnings
                  ? t.lifecycle.discontinueAnyway
                  : t.lifecycle.discontinueRd,
              icon: HugeIcons.strokeRoundedPause,
              size: AppButtonSize.medium,
              expand: true,
              isLoading: isSaving.value,
              onPressed: isSaving.value ? null : submit,
            ),
          ),
        ],
      ),
    );
  }
}
