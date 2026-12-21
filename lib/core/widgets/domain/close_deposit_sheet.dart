import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/models/closure_valuation.dart';
import 'package:postfolio/core/models/deposit_closure_warning.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/domain/closure_payout_card.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/feedback/app_sheet_header.dart';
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
  ClosureValuation? Function(
    DateTime closedAt,
    ClosureReason reason,
    WidgetRef ref,
  )?
  watchClosureValuation,
  AsyncValue<DepositClosureFinancialWarning?> Function(WidgetRef ref)?
  watchRdClosureCheck,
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
      subtitle: subtitle,
      initialReason: initialReason,
      initialDate: initialDate,
      watchClosureValuation: watchClosureValuation,
      watchRdClosureCheck: watchRdClosureCheck,
      onSettleReceivable: onSettleReceivable,
      onConfirmClose: onConfirmClose,
    ),
  );
}

class _CloseDepositSheet extends HookConsumerWidget {
  const _CloseDepositSheet({
    required this.initialReason,
    required this.initialDate,
    required this.onConfirmClose,
    this.subtitle,
    this.watchClosureValuation,
    this.watchRdClosureCheck,
    this.onSettleReceivable,
  });

  final String? subtitle;
  final ClosureReason initialReason;
  final DateTime initialDate;
  final ClosureValuation? Function(
    DateTime closedAt,
    ClosureReason reason,
    WidgetRef ref,
  )?
  watchClosureValuation;
  final AsyncValue<DepositClosureFinancialWarning?> Function(WidgetRef ref)?
  watchRdClosureCheck;
  final Future<void> Function(BuildContext context, double receivableAmount)?
  onSettleReceivable;
  final Future<Result<void, String>> Function({
    required DateTime closedAt,
    required ClosureReason reason,
    String? notes,
  })
  onConfirmClose;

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

    final rdCheckAsync = watchRdClosureCheck?.call(ref);
    final isLoadingFinancials =
        rdCheckAsync != null &&
        rdCheckAsync.isLoading &&
        !rdCheckAsync.hasValue;
    final rdCheck = rdCheckAsync?.value;
    final hasWarnings = rdCheck?.hasWarnings ?? false;
    final closureValuation = watchClosureValuation?.call(
      closedDate.value,
      selectedReason.value,
      ref,
    );
    final isBlockedByLockIn = closureValuation is LockedInClosureValuation;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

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
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppDimensions.pageMargin,
              AppDimensions.paddingNone,
              AppDimensions.paddingSm,
              AppDimensions.paddingSm,
            ),
            child: AppSheetHeader(
              title: t.common.closeDeposit,
              subtitle: subtitle,
              closeEnabled: !isSaving.value,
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
                          label: _reasonTitle(reason),
                          subtitle: _reasonSubtitle(reason),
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
                  AppSpacings.gapLg,
                  AppDateField(
                    controller: dateController,
                    labelText: t.lifecycle.closedDateLabel,
                    onTap: pickDate,
                    enabled: !isSaving.value,
                  ),
                  Builder(
                    builder: (context) {
                      final child = closureValuation == null
                          ? const SizedBox.shrink(
                              key: ValueKey('no-closure-valuation'),
                            )
                          : Padding(
                              key: ValueKey(closureValuation.runtimeType),
                              padding: const EdgeInsets.only(
                                top: AppDimensions.paddingLg,
                              ),
                              child: ClosurePayoutCard(
                                valuation: closureValuation,
                              ),
                            );
                      if (disableAnimations) return child;
                      return AnimatedSize(
                        duration: AppMotion.spatialFastDuration,
                        curve: AppMotion.spatialFastCurve,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: AppMotion.effectsDuration,
                          switchInCurve: AppMotion.effectsCurve,
                          switchOutCurve: AppMotion.effectsCurve,
                          child: child,
                        ),
                      );
                    },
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
                  if (isLoadingFinancials) ...[
                    AppSpacings.gapLg,
                    const RDFinancialCheckLoadingBanner(),
                  ] else if (rdCheck != null && rdCheck.hasWarnings) ...[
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
              onPressed:
                  (isSaving.value || isLoadingFinancials || isBlockedByLockIn)
                  ? null
                  : submit,
            ),
          ),
        ],
      ),
    );
  }
}

String _reasonTitle(ClosureReason reason) => switch (reason) {
  ClosureReason.matured => t.lifecycle.closureReasons.matured,
  ClosureReason.premature => t.lifecycle.closureReasons.premature,
  ClosureReason.handedOff => t.lifecycle.closureReasons.handedOff,
};

String _reasonSubtitle(ClosureReason reason) => switch (reason) {
  ClosureReason.matured => t.lifecycle.closureReasonSubtitles.matured,
  ClosureReason.premature => t.lifecycle.closureReasonSubtitles.premature,
  ClosureReason.handedOff => t.lifecycle.closureReasonSubtitles.handedOff,
};

class _ClosureReasonOptionTile extends StatelessWidget {
  const _ClosureReasonOptionTile({
    required this.label,
    required this.subtitle,
    required this.isSelected,
    required this.position,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool isSelected;
  final AppGroupPosition position;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final bg = isSelected ? scheme.secondaryContainer : scheme.inset;
    final fg = isSelected ? scheme.onSecondaryContainer : scheme.onSurface;
    final subFg = isSelected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;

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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppDimensions.paddingXxs),
                  child: AppIcon(
                    isSelected
                        ? HugeIcons.strokeRoundedCheckmarkCircle02
                        : HugeIcons.strokeRoundedCircle,
                    size: AppDimensions.iconMd,
                    color: isSelected ? fg : scheme.onSurfaceVariant,
                  ),
                ),
                AppSpacings.gapMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style:
                            (isSelected
                                    ? emphasized.bodyLarge
                                    : theme.textTheme.bodyLarge)
                                ?.copyWith(color: fg),
                      ),
                      AppSpacings.gapXxs,
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: subFg,
                        ),
                      ),
                    ],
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

/// Calm loading banner shown while unsettled RD balances are still resolving.
class RDFinancialCheckLoadingBanner extends StatelessWidget {
  const RDFinancialCheckLoadingBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingMd),
        child: Row(
          children: [
            const AppLoadingIndicator.inline(),
            AppSpacings.gapMd,
            Expanded(
              child: Text(
                t.lifecycle.rdWarnings.checkingBalances,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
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

  final DepositClosureFinancialWarning check;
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
