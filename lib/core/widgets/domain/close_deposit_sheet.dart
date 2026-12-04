import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Opens the shared Close Account sheet for either a One-Time Deposit or a Recurring Deposit.
///
/// Returns `true` when the deposit was closed, or `null`/`false` when dismissed.
Future<bool?> showCloseDepositSheet(
  BuildContext context, {
  String? subtitle,
  required ClosureReason initialReason,
  required DateTime initialDate,
  PrematureClosureAdvisory? Function(DateTime closedAt)? advisoryForDate,
  RDClosureCheckResult? Function(WidgetRef ref)? watchRdClosureCheck,
  Future<void> Function(BuildContext context, double receivableAmount)?
  onSettleReceivable,
  required Future<Result<void, String>> Function({
    required DateTime closedAt,
    required ClosureReason reason,
    String? notes,
  })
  onConfirmClose,
}) {
  return AppAdaptiveSheet.show<bool>(
    context,
    isScrollable: true,
    builder: (_) => _CloseDepositSheet(
      hostContext: context,
      subtitle: subtitle,
      initialReason: initialReason,
      initialDate: initialDate,
      advisoryForDate: advisoryForDate,
      watchRdClosureCheck: watchRdClosureCheck,
      onSettleReceivable: onSettleReceivable,
      onConfirmClose: onConfirmClose,
    ),
  );
}

class _CloseDepositSheet extends HookConsumerWidget {
  const _CloseDepositSheet({
    required this.hostContext,
    required this.initialReason,
    required this.initialDate,
    required this.onConfirmClose,
    this.subtitle,
    this.advisoryForDate,
    this.watchRdClosureCheck,
    this.onSettleReceivable,
  });

  final BuildContext hostContext;
  final String? subtitle;
  final ClosureReason initialReason;
  final DateTime initialDate;
  final PrematureClosureAdvisory? Function(DateTime closedAt)? advisoryForDate;
  final RDClosureCheckResult? Function(WidgetRef ref)? watchRdClosureCheck;
  final Future<void> Function(BuildContext context, double receivableAmount)?
  onSettleReceivable;
  final Future<Result<void, String>> Function({
    required DateTime closedAt,
    required ClosureReason reason,
    String? notes,
  })
  onConfirmClose;

  String _reasonLabel(ClosureReason reason) => switch (reason) {
    ClosureReason.matured => t.lifecycle.closureReasons.matured,
    ClosureReason.premature => t.lifecycle.closureReasons.premature,
    ClosureReason.handedOff => t.lifecycle.closureReasons.handedOff,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedReason = useState(initialReason);
    final closedDate = useState(initialDate);
    final dateController = useTextEditingController(
      text: initialDate.toAppFormat(),
    );
    final notesController = useTextEditingController();
    final isSaving = useState(false);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);

    final rdCheck = watchRdClosureCheck?.call(ref);
    final hasWarnings = rdCheck?.hasWarnings ?? false;
    final advisory = selectedReason.value == ClosureReason.premature
        ? advisoryForDate?.call(closedDate.value)
        : null;

    Future<void> pickDate() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final picked = await showDatePicker(
        context: context,
        initialDate: closedDate.value,
        firstDate: DateTime(1990),
        lastDate: DateTime(2100),
      );
      if (picked != null && context.mounted) {
        closedDate.value = picked;
        dateController.text = picked.toAppFormat();
      }
    }

    Future<void> submit() async {
      if (isSaving.value) return;
      FocusManager.instance.primaryFocus?.unfocus();
      isSaving.value = true;
      final trimmedNotes = notesController.text.trim();
      final result = await onConfirmClose(
        closedAt: closedDate.value,
        reason: selectedReason.value,
        notes: trimmedNotes.isEmpty ? null : trimmedNotes,
      );
      if (!context.mounted) return;
      switch (result) {
        case Success():
          AppHaptics.success(context);
          Navigator.of(context).pop(true);
          if (hostContext.mounted) {
            AppFeedback.showSuccess(
              hostContext,
              t.lifecycle.feedback.closedSuccess,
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
                          t.common.closeDeposit,
                          style: emphasized.titleLarge,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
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
                  Text(
                    t.lifecycle.closureReasonLabel,
                    style: emphasized.titleSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  AppSpacings.gapSm,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, reason)
                          in ClosureReason.values.indexed) ...[
                        if (i > 0) const SizedBox(height: AppShapes.groupGap),
                        _ClosureReasonOptionTile(
                          label: _reasonLabel(reason),
                          isSelected: selectedReason.value == reason,
                          position: AppGroupPosition.at(
                            i,
                            ClosureReason.values.length,
                          ),
                          onTap: isSaving.value
                              ? null
                              : () {
                                  AppHaptics.selection(context);
                                  selectedReason.value = reason;
                                },
                        ),
                      ],
                    ],
                  ),
                  if (advisory != null) ...[
                    AppSpacings.gapMd,
                    _AdvisoryBanner(message: advisory.message),
                  ],
                  AppSpacings.gapLg,
                  AppDateField(
                    controller: dateController,
                    labelText: t.lifecycle.closedDateLabel,
                    onTap: pickDate,
                    enabled: !isSaving.value,
                  ),
                  AppSpacings.gapLg,
                  AppTextField(
                    controller: notesController,
                    labelText: t.lifecycle.closureNotesLabel,
                    hintText: t.lifecycle.closureNotesHint,
                    minLines: 2,
                    maxLines: 3,
                    enabled: !isSaving.value,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  if (rdCheck != null && rdCheck.hasWarnings) ...[
                    AppSpacings.gapLg,
                    RDFinancialWarningBanner(
                      check: rdCheck,
                      note: t.lifecycle.rdWarnings.closeNote,
                      onSettleReceivable:
                          onSettleReceivable != null &&
                              Money.toPaise(rdCheck.receivableAmount) > 0 &&
                              !isSaving.value
                          ? () => onSettleReceivable!(
                              context,
                              rdCheck.receivableAmount,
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
                  ? t.lifecycle.closeAnyway
                  : t.common.closeDeposit,
              icon: HugeIcons.strokeRoundedCheckmarkBadge01,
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

class _ClosureReasonOptionTile extends StatelessWidget {
  const _ClosureReasonOptionTile({
    required this.label,
    required this.isSelected,
    required this.position,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final AppGroupPosition position;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final bg = isSelected ? scheme.secondaryContainer : scheme.inset;
    final fg = isSelected ? scheme.onSecondaryContainer : scheme.onSurface;

    return Semantics(
      button: true,
      selected: isSelected,
      child: AppGroupTile(
        position: position,
        color: bg,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppDimensions.buttonHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingMd,
            ),
            child: Row(
              children: [
                AppIcon(
                  isSelected
                      ? HugeIcons.strokeRoundedCheckmarkCircle02
                      : HugeIcons.strokeRoundedCircle,
                  size: AppDimensions.iconMd,
                  color: isSelected ? fg : scheme.onSurfaceVariant,
                ),
                AppSpacings.gapMd,
                Expanded(
                  child: Text(
                    label,
                    style:
                        (isSelected
                                ? emphasized.bodyLarge
                                : Theme.of(context).textTheme.bodyLarge)
                            ?.copyWith(color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdvisoryBanner extends StatelessWidget {
  const _AdvisoryBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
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
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calm warning-tonal banner showing unsettled RD receivable / cash-in-hand balances
/// before closing or discontinuing an RD, with an optional inline "Settle ₹X now" action.
class RDFinancialWarningBanner extends StatelessWidget {
  const RDFinancialWarningBanner({
    super.key,
    required this.check,
    required this.note,
    this.onSettleReceivable,
  });

  final RDClosureCheckResult check;
  final String note;
  final VoidCallback? onSettleReceivable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final warnings = t.lifecycle.rdWarnings;
    final hasReceivable = Money.toPaise(check.receivableAmount) > 0;
    final hasInHand = Money.toPaise(check.inHandAmount) > 0;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: financial.warning.container,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(
                  HugeIcons.strokeRoundedAlert02,
                  size: AppDimensions.iconMd,
                  color: financial.warning.onContainer,
                ),
                AppSpacings.gapMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        warnings.title,
                        style: emphasized.titleSmall?.copyWith(
                          color: financial.warning.onContainer,
                        ),
                      ),
                      if (hasReceivable) ...[
                        AppSpacings.gapXs,
                        Text(
                          warnings.receivableLine(
                            amount: check.receivableAmount.toRupeeFormat(),
                          ),
                          style: emphasized.bodyMedium?.copyWith(
                            color: financial.warning.onContainer,
                          ),
                        ),
                      ],
                      if (hasInHand) ...[
                        AppSpacings.gapXs,
                        Text(
                          warnings.inHandLine(
                            amount: check.inHandAmount.toRupeeFormat(),
                          ),
                          style: emphasized.bodyMedium?.copyWith(
                            color: financial.warning.onContainer,
                          ),
                        ),
                      ],
                      AppSpacings.gapXs,
                      Text(
                        note,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: financial.warning.onContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (hasReceivable && onSettleReceivable != null) ...[
              AppSpacings.gapMd,
              AppButton.tonal(
                label: warnings.settleNow(
                  amount: check.receivableAmount.toRupeeFormat(),
                ),
                icon: HugeIcons.strokeRoundedCoins01,
                expand: true,
                onPressed: onSettleReceivable,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
