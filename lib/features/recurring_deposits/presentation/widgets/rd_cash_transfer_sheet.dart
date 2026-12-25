import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_input_decoration.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/animated_figure.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/features/recurring_deposits/presentation/hooks/use_cash_transfer_draft.dart';
import 'package:postfolio/features/recurring_deposits/presentation/widgets/rd_sheet_parts.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Opens the bidirectional agent custody transfer sheet featuring a live two-basket
/// `From ⇄ To` stage (`Bank ↔ Cash bag`, plus conditional cheque routing when cheques
/// are held), shifting proportional bar, ATM round-down chips, and recent transfers.
Future<bool?> showRDCashTransferSheet(
  BuildContext context, {
  AgentCashTransfer? editing,
}) => AppAdaptiveSheet.show<bool>(
  context,
  isScrollable: true,
  builder: (_) => _CashTransferSheet(editing: editing, hostContext: context),
);

String _formatRupees(double value) => value.toRupeeFormat();

String _directionLabel(RDCustodyBucket from, RDCustodyBucket to) => t
    .recurringDeposits
    .custody
    .direction(from: from.displayName, to: to.displayName);

class _CashTransferSheet extends HookConsumerWidget {
  const _CashTransferSheet({required this.hostContext, this.editing});

  final AgentCashTransfer? editing;
  final BuildContext hostContext;

  static const int _notesMaxLength = 80;
  static final RegExp _currencyInputPattern = RegExp(r'^\d*\.?\d{0,2}');

  static const List<({RDCustodyBucket from, RDCustodyBucket to})>
  _chequeRouteOptions = [
    (from: RDCustodyBucket.bank, to: RDCustodyBucket.cash),
    (from: RDCustodyBucket.cash, to: RDCustodyBucket.bank),
    (from: RDCustodyBucket.cheque, to: RDCustodyBucket.bank),
    (from: RDCustodyBucket.cheque, to: RDCustodyBucket.cash),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = useCashTransferDraft(ref, initialEditing: editing);
    final scrollController = useScrollController();
    final strings = t.recurringDeposits.custody;
    final ledgerStrings = t.recurringDeposits.ledger;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    Future<void> pickDate() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final picked = await showDatePicker(
        context: context,
        initialDate: draft.transferredOn,
        firstDate: DateTime(2020),
        lastDate: draft.today,
      );
      if (picked != null) {
        draft.setTransferredOn(picked);
      }
    }

    void handleStartEditing(AgentCashTransfer tr) {
      AppHaptics.selection(context);
      draft.startEditing(tr);
      if (scrollController.hasClients && scrollController.offset > 0) {
        if (disableAnimations) {
          scrollController.jumpTo(0);
        } else {
          scrollController.animateTo(
            0,
            duration: AppMotion.effectsFastDuration,
            curve: AppMotion.effectsFastCurve,
          );
        }
      }
    }

    Future<void> handleSubmit() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final wasEditing = draft.isEditing;
      final result = await draft.submit();
      if (!context.mounted) return;
      switch (result) {
        case Failure(:final error):
          if (error.isNotEmpty) AppFeedback.showError(context, error);
        case Success(value: final saved):
          final message = wasEditing
              ? strings.updatedSuccess
              : strings.savedSuccess(
                  amount: saved.amount.toRupeeFormat(),
                  from: saved.fromBucket.displayName,
                  to: saved.toBucket.displayName,
                );
          Navigator.of(context).pop(true);
          if (!hostContext.mounted) return;
          AppFeedback.showSuccess(hostContext, message);
      }
    }

    Future<void> handleDelete(AgentCashTransfer tr) async {
      final confirmed = await AppDialogs.confirmAction(
        context,
        title: strings.deleteTitle,
        content: strings.deleteContent(
          amount: tr.amount.toRupeeFormat(),
          from: tr.fromBucket.displayName,
          to: tr.toBucket.displayName,
          date: tr.transferredOn.toAppFormat(),
        ),
        confirmText: t.common.delete,
        isDestructive: true,
      );
      if (confirmed != true || !context.mounted) return;
      final result = await draft.delete(tr);
      if (!context.mounted) return;
      AppFeedback.showResult(
        context,
        result,
        successMessage: strings.deletedSuccess,
      );
    }

    Future<void> handlePopAttempt(bool didPop, bool? _) async {
      if (didPop) return;
      final discard = await AppDialogs.confirmAction(
        context,
        title: ledgerStrings.discardChangesTitle,
        content: ledgerStrings.discardChangesContent,
        confirmText: ledgerStrings.discard,
        isDestructive: true,
      );
      if (discard == true && context.mounted) {
        Navigator.of(context).pop(false);
      }
    }

    final primaryLabel = draft.isEditing
        ? strings.saveChanges
        : (draft.hasAmount
              ? strings.moveAmountTo(
                  amount: draft.parsedAmount.toRupeeFormat(),
                  bucket: draft.toBucket.displayName,
                )
              : strings.submit);

    Color dotColorFor(RDCustodyBucket bucket) => switch (bucket) {
      RDCustodyBucket.cash => financial.inHand.accent,
      RDCustodyBucket.bank => scheme.primary,
      RDCustodyBucket.cheque => scheme.tertiary,
    };

    return PopScope<bool>(
      canPop: !draft.isDirty || draft.isSaving,
      onPopInvokedWithResult: handlePopAttempt,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RDSheetHeader(
            title: draft.isEditing ? strings.editTitle : strings.title,
            onClose: () => Navigator.of(context).maybePop(false),
          ),
          Flexible(
            child: SingleChildScrollView(
              controller: scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pageMargin,
                AppDimensions.paddingSm,
                AppDimensions.pageMargin,
                AppDimensions.paddingMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TwoBasketStage(
                    fromBucket: draft.fromBucket,
                    toBucket: draft.toBucket,
                    fromBefore: draft.fromBefore,
                    toBefore: draft.toBefore,
                    fromAfter: draft.fromAfter,
                    toAfter: draft.toAfter,
                    amount: draft.parsedAmount,
                    fromDotColor: dotColorFor(draft.fromBucket),
                    toDotColor: dotColorFor(draft.toBucket),
                    spinCount: draft.spinCount,
                    onSwap: () {
                      AppHaptics.selection(context);
                      draft.swapDirection();
                    },
                  ),
                  AppSpacings.gapSm,
                  _LiveCustodyBar(
                    cashBag: draft.afterCustody.cashBag,
                    inBank: draft.afterCustody.inBank,
                    cheques: draft.afterCustody.cheques,
                  ),
                  if (draft.showChequeOptions) ...[
                    AppSpacings.gapSm,
                    Wrap(
                      spacing: AppDimensions.paddingSm,
                      runSpacing: AppDimensions.paddingXs,
                      children: [
                        for (final option in _chequeRouteOptions)
                          ChoiceChip(
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _directionLabel(option.from, option.to),
                              ),
                            ),
                            selected:
                                draft.fromBucket == option.from &&
                                draft.toBucket == option.to,
                            onSelected: (_) {
                              AppHaptics.selection(context);
                              draft.selectBuckets(option.from, option.to);
                            },
                          ),
                      ],
                    ),
                  ],
                  AppSpacings.gapLg,
                  TextFormField(
                    key: const ValueKey('cash_transfer_amount_field'),
                    controller: draft.amountController,
                    onChanged: (_) => draft.markUserTouched(),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(_currencyInputPattern),
                    ],
                    style: rdSheetLargeType(context, emphasized.headlineMedium),
                    decoration: AppInputDecoration.m3(
                      context,
                      labelText: t.common.amount,
                      prefixText: t.format.currencySymbol,
                    ),
                  ),
                  if (Money.toPaise(draft.sourceBalance) > 0) ...[
                    AppSpacings.gapSm,
                    Wrap(
                      spacing: AppDimensions.paddingSm,
                      runSpacing: AppDimensions.paddingXs,
                      children: [
                        ChoiceChip(
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              strings.fullBalanceChip(
                                amount: draft.sourceBalance.toRupeeFormat(),
                              ),
                            ),
                          ),
                          selected: Money.equals(
                            draft.parsedAmount,
                            draft.sourceBalance,
                          ),
                          onSelected: (_) {
                            AppHaptics.selection(context);
                            draft.applyQuickAmount(draft.sourceBalance);
                          },
                        ),
                        if (draft.atmSuggestion != null)
                          ChoiceChip(
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                strings.atmRoundChip(
                                  amount: draft.atmSuggestion!.toRupeeFormat(),
                                ),
                              ),
                            ),
                            selected: Money.equals(
                              draft.parsedAmount,
                              draft.atmSuggestion!,
                            ),
                            onSelected: (_) {
                              AppHaptics.selection(context);
                              draft.applyQuickAmount(draft.atmSuggestion!);
                            },
                          ),
                      ],
                    ),
                  ],
                  AppSpacings.gapLg,
                  AppGroupTile(
                    position: AppGroupPosition.single,
                    onTap: pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.paddingLg,
                        vertical: AppDimensions.paddingMd,
                      ),
                      child: Row(
                        children: [
                          AppIcon(
                            HugeIcons.strokeRoundedCalendar03,
                            size: AppDimensions.iconMd,
                            color: scheme.onSurfaceVariant,
                          ),
                          AppSpacings.gapMd,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.dateLabel,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  draft.transferredOn.toRelativeOrAppFormat(
                                    draft.today,
                                  ),
                                  style: emphasized.bodyLarge,
                                ),
                              ],
                            ),
                          ),
                          AppIcon(
                            HugeIcons.strokeRoundedArrowRight01,
                            size: AppDimensions.iconSm,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AppSpacings.gapMd,
                  TextFormField(
                    key: const ValueKey('cash_transfer_notes_field'),
                    controller: draft.notesController,
                    maxLength: _notesMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: AppInputDecoration.m3(
                      context,
                      labelText: strings.notesLabel,
                      hintText: strings.notesHint,
                    ),
                  ),
                  if (draft.recentTransfers.isNotEmpty) ...[
                    AppSpacings.gapLg,
                    RDSheetSectionLabel(strings.recentTransfers),
                    AppSpacings.gapSm,
                    AppGroup(
                      children: [
                        for (final tr in draft.recentTransfers)
                          _RecentTransferRow(
                            transfer: tr,
                            today: draft.today,
                            isSelected: draft.editingTransfer?.id == tr.id,
                            onEdit: () => handleStartEditing(tr),
                            onDelete: () => handleDelete(tr),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          RDSheetFooter(
            children: [
              RDSheetPrimaryAction(
                label: primaryLabel,
                icon: HugeIcons.strokeRoundedArrowDataTransferHorizontal,
                isLoading: draft.isSaving,
                onPressed: draft.canSubmit ? handleSubmit : null,
              ),
              if (draft.isEditing) ...[
                AppSpacings.gapXs,
                AppButton.text(
                  key: const ValueKey('cash_transfer_cancel_edit_button'),
                  label: strings.cancelEdit,
                  onPressed: draft.isSaving
                      ? null
                      : () {
                          AppHaptics.selection(context);
                          draft.cancelEdit();
                        },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Live connected two-basket stage (`From ⇄ To`) with a spring-rotating centered swap button
/// on the seam. Stacks vertically (`FROM ⇅ TO`) above `AppDimensions.largeTextScale` (2.0x).
class _TwoBasketStage extends StatelessWidget {
  const _TwoBasketStage({
    required this.fromBucket,
    required this.toBucket,
    required this.fromBefore,
    required this.toBefore,
    required this.fromAfter,
    required this.toAfter,
    required this.amount,
    required this.fromDotColor,
    required this.toDotColor,
    required this.spinCount,
    required this.onSwap,
  });

  final RDCustodyBucket fromBucket;
  final RDCustodyBucket toBucket;
  final double fromBefore;
  final double toBefore;
  final double fromAfter;
  final double toAfter;
  final double amount;
  final Color fromDotColor;
  final Color toDotColor;
  final int spinCount;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final strings = t.recurringDeposits.custody;
    final largeText = AppDimensions.isLargeText(context);
    final hasAmount = Money.toPaise(amount) > 0;
    final isOverdraft = Money.toPaise(fromAfter) < 0;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final fromDeltaText = hasAmount
        ? '${fromBefore.toRupeeFormat()} − ${amount.toRupeeFormat()}'
        : strings.currentBalance;
    final toDeltaText = hasAmount
        ? '${toBefore.toRupeeFormat()} + ${amount.toRupeeFormat()}'
        : strings.currentBalance;

    final fromDeltaColor = isOverdraft ? scheme.error : scheme.onSurfaceVariant;
    final toDeltaColor = hasAmount
        ? financial.settled.accent
        : scheme.onSurfaceVariant;

    final swapButton = DecoratedBox(
      decoration: ShapeDecoration(color: scheme.page, shape: AppShapes.pill),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingXxs),
        child: IconButton.filledTonal(
          key: const ValueKey('cash_transfer_swap_button'),
          tooltip: strings.swapDirection,
          onPressed: onSwap,
          icon: AnimatedRotation(
            turns: spinCount * 0.5,
            duration: disableAnimations
                ? Duration.zero
                : AppMotion.spatialFastDuration,
            curve: AppMotion.spatialFastCurve,
            child: AppIcon(
              largeText
                  ? HugeIcons.strokeRoundedArrowDataTransferVertical
                  : HugeIcons.strokeRoundedArrowDataTransferHorizontal,
              size: AppDimensions.iconSm,
            ),
          ),
        ),
      ),
    );

    if (largeText) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BasketTile(
                position: AppGroupPosition.first,
                padding: const EdgeInsets.all(AppDimensions.paddingLg),
                alignEnd: false,
                label: strings.fromBucket(bucket: fromBucket.displayName),
                dotColor: fromDotColor,
                after: fromAfter,
                amountColor: isOverdraft ? scheme.error : null,
                delta: fromDeltaText,
                deltaColor: fromDeltaColor,
                compactDelta: false,
              ),
              const SizedBox(height: AppShapes.groupGap),
              _BasketTile(
                position: AppGroupPosition.last,
                padding: const EdgeInsets.all(AppDimensions.paddingLg),
                alignEnd: false,
                label: strings.toBucket(bucket: toBucket.displayName),
                dotColor: toDotColor,
                after: toAfter,
                delta: toDeltaText,
                deltaColor: toDeltaColor,
                compactDelta: false,
              ),
            ],
          ),
          swapButton,
        ],
      );
    }

    const outerR = Radius.circular(AppShapes.groupOuter);
    const innerR = Radius.circular(AppShapes.groupInner);

    return Stack(
      alignment: Alignment.center,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _BasketTile(
                  borderRadius: const BorderRadiusDirectional.horizontal(
                    start: outerR,
                    end: innerR,
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppDimensions.paddingLg,
                    AppDimensions.paddingMd,
                    AppDimensions.paddingXl,
                    AppDimensions.paddingMd,
                  ),
                  alignEnd: false,
                  label: strings.fromBucket(bucket: fromBucket.displayName),
                  dotColor: fromDotColor,
                  after: fromAfter,
                  amountColor: isOverdraft ? scheme.error : null,
                  delta: fromDeltaText,
                  deltaColor: fromDeltaColor,
                  compactDelta: true,
                ),
              ),
              const SizedBox(width: AppShapes.groupGap),
              Expanded(
                child: _BasketTile(
                  borderRadius: const BorderRadiusDirectional.horizontal(
                    start: innerR,
                    end: outerR,
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppDimensions.paddingXl,
                    AppDimensions.paddingMd,
                    AppDimensions.paddingLg,
                    AppDimensions.paddingMd,
                  ),
                  alignEnd: true,
                  label: strings.toBucket(bucket: toBucket.displayName),
                  dotColor: toDotColor,
                  after: toAfter,
                  delta: toDeltaText,
                  deltaColor: toDeltaColor,
                  compactDelta: true,
                ),
              ),
            ],
          ),
        ),
        swapButton,
      ],
    );
  }
}

class _BasketTile extends StatelessWidget {
  const _BasketTile({
    this.position,
    this.borderRadius,
    required this.padding,
    required this.alignEnd,
    required this.label,
    required this.dotColor,
    required this.after,
    this.amountColor,
    required this.delta,
    required this.deltaColor,
    required this.compactDelta,
  });

  final AppGroupPosition? position;
  final BorderRadiusGeometry? borderRadius;
  final EdgeInsetsGeometry padding;
  final bool alignEnd;
  final String label;
  final Color dotColor;
  final double after;
  final Color? amountColor;
  final String delta;
  final Color deltaColor;
  final bool compactDelta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);

    final dot = SizedBox(
      width: AppDimensions.badgeSizeSm,
      height: AppDimensions.badgeSizeSm,
      child: Material(color: dotColor, shape: AppShapes.pill),
    );
    final labelText = Text(
      label,
      style: theme.textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      maxLines: compactDelta ? 1 : null,
      overflow: compactDelta ? TextOverflow.ellipsis : null,
      textAlign: alignEnd ? TextAlign.end : TextAlign.start,
    );

    return AppGroupTile(
      position: position ?? AppGroupPosition.single,
      borderRadius: borderRadius,
      color: scheme.raised,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: alignEnd
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: alignEnd
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.start,
              children: alignEnd
                  ? [Flexible(child: labelText), AppSpacings.gapXs, dot]
                  : [dot, AppSpacings.gapXs, Expanded(child: labelText)],
            ),
            AppSpacings.gapXs,
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignEnd
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: AnimatedFigure(
                value: after,
                format: _formatRupees,
                style: amountColor == null
                    ? emphasized.titleLarge
                    : emphasized.titleLarge?.copyWith(color: amountColor),
              ),
            ),
            if (compactDelta) AppSpacings.gapXxs,
            Text(
              delta,
              style:
                  (compactDelta
                          ? theme.textTheme.labelSmall
                          : theme.textTheme.labelMedium)
                      ?.copyWith(color: deltaColor),
              maxLines: compactDelta ? 1 : null,
              overflow: compactDelta ? TextOverflow.ellipsis : null,
              textAlign: alignEnd ? TextAlign.end : TextAlign.start,
            ),
          ],
        ),
      ),
    );
  }
}

/// Live post-transfer proportional bar showing how funds split across Cash bag, In bank,
/// and Cheques after the drafted transfer.
class _LiveCustodyBar extends StatelessWidget {
  const _LiveCustodyBar({
    required this.cashBag,
    required this.inBank,
    required this.cheques,
  });

  final double cashBag;
  final double inBank;
  final double cheques;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final financial = AppFinancialColors.of(context);
    final segments = <({int paise, Color color})>[
      if (Money.toPaise(cashBag) > 0)
        (paise: Money.toPaise(cashBag), color: financial.inHand.accent),
      if (Money.toPaise(inBank) > 0)
        (paise: Money.toPaise(inBank), color: scheme.primary),
      if (Money.toPaise(cheques) > 0)
        (paise: Money.toPaise(cheques), color: scheme.tertiary),
    ];
    if (segments.isEmpty) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppShapes.extraSmall),
      child: SizedBox(
        height: AppDimensions.progressBarThin,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              if (i > 0) const SizedBox(width: AppShapes.groupGap),
              Expanded(
                flex: segments[i].paise,
                child: ColoredBox(color: segments[i].color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecentTransferRow extends StatelessWidget {
  const _RecentTransferRow({
    required this.transfer,
    required this.today,
    required this.isSelected,
    required this.onEdit,
    required this.onDelete,
  });

  final AgentCashTransfer transfer;
  final DateTime today;
  final bool isSelected;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final direction = _directionLabel(transfer.fromBucket, transfer.toBucket);
    final subtitleParts = <String>[
      transfer.transferredOn.toRelativeOrAppFormat(today),
      if (transfer.notes != null && transfer.notes!.isNotEmpty) transfer.notes!,
    ];

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              transfer.amount.toRupeeFormat(),
              style: emphasized.titleSmall,
            ),
          ),
        ),
        IconButton(
          tooltip: t.common.edit,
          icon: const AppIcon(
            HugeIcons.strokeRoundedEdit02,
            size: AppDimensions.iconSm,
          ),
          onPressed: onEdit,
        ),
        IconButton(
          tooltip: t.common.delete,
          icon: AppIcon(
            HugeIcons.strokeRoundedDelete02,
            size: AppDimensions.iconSm,
            color: scheme.error,
          ),
          onPressed: onDelete,
        ),
      ],
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          direction,
          style: isSelected
              ? emphasized.bodyMedium?.copyWith(color: scheme.primary)
              : emphasized.bodyMedium,
        ),
        Text(
          subtitleParts.join(t.format.bulletSeparator),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.paddingLg,
        AppDimensions.paddingSm,
        AppDimensions.paddingXs,
        AppDimensions.paddingSm,
      ),
      child: AppDimensions.isLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, AppSpacings.gapXs, actions],
            )
          : Row(
              children: [
                Expanded(child: info),
                AppSpacings.gapSm,
                actions,
              ],
            ),
    );
  }
}
