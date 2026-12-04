import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/domain/close_deposit_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/one_time_deposits/domain/one_time_deposit_model.dart';
import 'package:postfolio/features/one_time_deposits/presentation/controllers/one_time_deposits_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Opens the shared Close Account sheet configured for [deposit].
Future<bool?> showCloseOneTimeDepositSheet(
  BuildContext context,
  WidgetRef ref,
  OneTimeDeposit deposit,
) {
  final today = ref.read(currentDateProvider);
  final customerName = deposit.customerName?.trim() ?? '';
  final accountNo = deposit.accountNo?.trim() ?? '';
  final subtitleParts = <String>[
    if (customerName.isNotEmpty) customerName,
    if (accountNo.isNotEmpty) accountNo,
  ];
  final subtitle = subtitleParts.isEmpty
      ? null
      : subtitleParts.join(t.format.bulletSeparator);

  return showCloseDepositSheet(
    context,
    subtitle: subtitle,
    initialReason: DepositLifecyclePolicy.suggestedClosureReason(
      deposit,
      asOf: today,
    ),
    initialDate: today,
    advisoryForDate: (closedAt) =>
        DepositLifecyclePolicy.prematureAdvisory(deposit, asOf: closedAt),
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
