import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/domain/close_deposit_sheet.dart';
import 'package:postfolio/core/widgets/domain/extend_deposit_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

String? _otdSubtitle(OneTimeDeposit deposit) {
  final customerName = deposit.customerName?.trim() ?? '';
  final accountNo = deposit.accountNo?.trim() ?? '';
  final subtitleParts = <String>[
    if (customerName.isNotEmpty) customerName,
    if (accountNo.isNotEmpty) accountNo,
  ];
  return subtitleParts.isEmpty
      ? null
      : subtitleParts.join(t.format.bulletSeparator);
}

/// Opens the shared Extend Deposit sheet configured for an active TD [deposit].
Future<bool?> showExtendOneTimeDepositSheet(
  BuildContext context,
  WidgetRef ref,
  OneTimeDeposit deposit,
) async {
  final defaults = DepositLifecyclePolicy.buildNextExtensionDefaults(deposit);
  final result = await showExtendDepositSheet(
    context,
    deposit: deposit,
    defaults: defaults,
    subtitle: _otdSubtitle(deposit),
    onConfirmExtend: (extension) => ref
        .read(oneTimeDepositsControllerProvider.notifier)
        .saveDepositExtension(deposit.id, extension),
  );
  if (result == true && context.mounted) {
    AppFeedback.showSuccess(context, t.lifecycle.extensions.saveSuccess);
  }
  return result;
}

/// Opens the shared Close Account sheet configured for [deposit].
Future<bool?> showCloseOneTimeDepositSheet(
  BuildContext context,
  WidgetRef ref,
  OneTimeDeposit deposit,
) async {
  final today = ref.read(currentDateProvider);

  final result = await showCloseDepositSheet(
    context,
    subtitle: _otdSubtitle(deposit),
    initialReason: DepositLifecyclePolicy.suggestedClosureReason(
      deposit,
      asOf: today,
    ),
    initialDate: today,
    watchClosureValuation: (closedAt, reason, _) =>
        deposit.estimateClosure(closedAt: closedAt, reason: reason),
    onConfirmClose: ({required closedAt, required reason, String? notes}) {
      return ref
          .read(oneTimeDepositsControllerProvider.notifier)
          .toggleDepositStatus(
            deposit.id,
            OneTimeDepositStatus.closed,
            deposit: deposit,
            closedAt: closedAt,
            closureReason: reason,
            closureNotes: notes,
          );
    },
  );
  if (result == true && context.mounted) {
    AppFeedback.showSuccess(context, t.lifecycle.feedback.closedSuccess);
  }
  return result;
}

/// Prompts for confirmation and reopens a closed [OneTimeDeposit] back to `active`.
Future<void> confirmReopenOneTimeDeposit(
  BuildContext context,
  WidgetRef ref,
  OneTimeDeposit deposit,
) async {
  final confirmed = await AppDialogs.confirmAction(
    context,
    title: t.common.reopenDeposit,
    content: t.oneTimeDeposits.reopenDepositConfirmation,
    confirmText: t.common.reopen,
  );
  if (confirmed != true || !context.mounted) return;

  final result = await ref
      .read(oneTimeDepositsControllerProvider.notifier)
      .toggleDepositStatus(
        deposit.id,
        OneTimeDepositStatus.active,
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
