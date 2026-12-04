import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/domain/deposit_lifecycle_policy.dart';
import 'package:postfolio/core/enums/rd_extension_mode.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:uuid/uuid.dart';

/// Opens the shared Extend Deposit sheet for an active RD or TD.
///
/// Returns `true` when the extension was recorded, or `null`/`false` when dismissed.
Future<bool?> showExtendDepositSheet(
  BuildContext context, {
  required BaseDeposit deposit,
  required DepositExtensionDefaults defaults,
  String? subtitle,
  InvestmentProjection Function(DepositExtension draft)? previewProjection,
  required Future<Result<void, String>> Function(DepositExtension extension)
  onConfirmExtend,
}) {
  return AppAdaptiveSheet.show<bool>(
    context,
    isScrollable: true,
    builder: (_) => _ExtendDepositSheet(
      hostContext: context,
      deposit: deposit,
      defaults: defaults,
      subtitle: subtitle,
      previewProjection: previewProjection,
      onConfirmExtend: onConfirmExtend,
    ),
  );
}

class _ExtendDepositSheet extends HookConsumerWidget {
  const _ExtendDepositSheet({
    required this.hostContext,
    required this.deposit,
    required this.defaults,
    required this.onConfirmExtend,
    this.subtitle,
    this.previewProjection,
  });

  final BuildContext hostContext;
  final BaseDeposit deposit;
  final DepositExtensionDefaults defaults;
  final String? subtitle;
  final InvestmentProjection Function(DepositExtension draft)?
  previewProjection;
  final Future<Result<void, String>> Function(DepositExtension extension)
  onConfirmExtend;

  bool get _isRd => defaults.defaultRdMode != null;

  String _tenureSummary() {
    final extStrings = t.lifecycle.extensions;
    if (defaults.addedYears > 0 && defaults.addedMonths == 0) {
      return defaults.addedYears == 1
          ? extStrings.addedYearSingularSummary
          : extStrings.addedYearsSummary(years: defaults.addedYears);
    }
    if (defaults.addedYears == 0 && defaults.addedMonths > 0) {
      return extStrings.addedMonthsSummary(months: defaults.addedMonths);
    }
    return extStrings.addedYearsMonthsShort(
      years: defaults.addedYears,
      months: defaults.addedMonths,
    );
  }

  InvestmentProjection _computePreview(DepositExtension draft) {
    if (previewProjection != null) {
      return previewProjection!(draft);
    }
    final combinedExtensions = [...deposit.extensions, draft];
    if (_isRd) {
      final baseMonths = (deposit.termYears * 12) + deposit.termMonths;
      final existingWithDepositMonths =
          baseMonths +
          deposit.extensions
              .where((e) => e.rdMode == RDExtensionMode.withDeposits)
              .fold<int>(0, (sum, e) => sum + e.totalMonths);
      final monthlyInstallment = existingWithDepositMonths > 0
          ? deposit.projection.totalInvested / existingWithDepositMonths
          : 0.0;
      return ProjectionCalculator.calculateRD(
        monthlyInstallment: monthlyInstallment,
        startDate: deposit.startDate,
        interestRate: deposit.interestRate,
        termYears: deposit.termYears,
        termMonths: deposit.termMonths,
        extensions: combinedExtensions,
      );
    }
    return ProjectionCalculator.calculateTD(
      principal: deposit.projection.totalInvested,
      startDate: deposit.startDate,
      termYears: deposit.termYears,
      interestRate: deposit.interestRate,
      extensions: combinedExtensions,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final extendedFromDate = useState(defaults.extendedFromDate.toDateOnly());
    final dateController = useTextEditingController(
      text: defaults.extendedFromDate.toAppFormat(),
    );
    final rateController = useTextEditingController(
      text: defaults.interestRate.toString(),
    );
    final rateText = useValueListenable(rateController).text;
    final selectedRdMode = useState<RDExtensionMode?>(defaults.defaultRdMode);
    final notesController = useTextEditingController();
    final isSaving = useState(false);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final extStrings = t.lifecycle.extensions;

    final parsedRate = _isRd
        ? defaults.interestRate
        : double.tryParse(rateText.trim());
    final effectiveRate = (parsedRate != null && parsedRate > 0)
        ? parsedRate
        : defaults.interestRate;

    final draftExtension = DepositExtension(
      id: '',
      extensionNo: defaults.extensionNo,
      extendedFromDate: extendedFromDate.value,
      addedYears: defaults.addedYears,
      addedMonths: defaults.addedMonths,
      interestRate: effectiveRate,
      rdMode: selectedRdMode.value,
    );
    final preview = _computePreview(draftExtension);

    Future<void> pickDate() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final picked = await showDatePicker(
        context: context,
        initialDate: extendedFromDate.value,
        firstDate: DateTime(1990),
        lastDate: DateTime(2100),
      );
      if (picked != null && context.mounted) {
        final dateOnly = picked.toDateOnly();
        extendedFromDate.value = dateOnly;
        dateController.text = dateOnly.toAppFormat();
      }
    }

    Future<void> submit() async {
      if (isSaving.value) return;
      FocusManager.instance.primaryFocus?.unfocus();
      if (!_isRd && !(formKey.currentState?.validate() ?? false)) return;

      final rate = _isRd
          ? defaults.interestRate
          : double.parse(rateController.text.trim());
      final trimmedNotes = notesController.text.trim();
      final extension = DepositExtension(
        id: const Uuid().v7(),
        extensionNo: defaults.extensionNo,
        extendedFromDate: extendedFromDate.value,
        addedYears: defaults.addedYears,
        addedMonths: defaults.addedMonths,
        interestRate: rate,
        rdMode: selectedRdMode.value,
        notes: trimmedNotes.isEmpty ? null : trimmedNotes,
      );

      isSaving.value = true;
      final result = await onConfirmExtend(extension);
      if (!context.mounted) return;
      switch (result) {
        case Success():
          AppHaptics.success(context);
          Navigator.of(context).pop(true);
          if (hostContext.mounted) {
            AppFeedback.showSuccess(hostContext, extStrings.saveSuccess);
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
                          extStrings.extendTitle,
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
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TenureSummaryPill(
                      extensionNo: defaults.extensionNo,
                      tenureLabel: _tenureSummary(),
                    ),
                    AppSpacings.gapLg,
                    AppDateField(
                      controller: dateController,
                      labelText: extStrings.extendedFromLabel,
                      onTap: pickDate,
                      enabled: !isSaving.value,
                    ),
                    AppSpacings.gapLg,
                    if (_isRd)
                      AppGroup(
                        children: [
                          DetailItem(
                            icon: const AppIcon(
                              HugeIcons.strokeRoundedPercent,
                              size: AppDimensions.iconMd,
                            ),
                            label: extStrings.interestRateLabel,
                            value: extStrings.rdOriginalRateValue(
                              rate: defaults.interestRate.toStringAsFixed(2),
                            ),
                          ),
                        ],
                      )
                    else
                      AppTextField(
                        controller: rateController,
                        labelText: extStrings.interestRateLabel,
                        suffixText: '%',
                        isRequired: true,
                        enabled: !isSaving.value,
                        autocorrect: false,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        validator: (val) => BaseDeposit.validateInterestRate(
                          double.tryParse(val?.trim() ?? ''),
                          extStrings.interestRateLabel,
                        ),
                      ),
                    if (_isRd) ...[
                      AppSpacings.gapLg,
                      Text(
                        extStrings.rdModeLabel,
                        style: emphasized.titleSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      AppSpacings.gapSm,
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final (i, mode)
                              in RDExtensionMode.values.indexed) ...[
                            if (i > 0)
                              const SizedBox(height: AppShapes.groupGap),
                            _RDModeOptionTile(
                              mode: mode,
                              isSelected: selectedRdMode.value == mode,
                              position: AppGroupPosition.at(
                                i,
                                RDExtensionMode.values.length,
                              ),
                              onTap: isSaving.value
                                  ? null
                                  : () {
                                      AppHaptics.selection(context);
                                      selectedRdMode.value = mode;
                                    },
                            ),
                          ],
                        ],
                      ),
                    ],
                    AppSpacings.gapLg,
                    _ExtensionPreviewCard(preview: preview),
                    AppSpacings.gapLg,
                    AppTextField(
                      controller: notesController,
                      labelText: extStrings.notesLabel,
                      hintText: extStrings.notesHint,
                      minLines: 2,
                      maxLines: 3,
                      enabled: !isSaving.value,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    AppSpacings.gapSm,
                  ],
                ),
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
              label: t.lifecycle.extendDeposit,
              icon: HugeIcons.strokeRoundedCalendarAdd01,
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

class _TenureSummaryPill extends StatelessWidget {
  const _TenureSummaryPill({
    required this.extensionNo,
    required this.tenureLabel,
  });

  final int extensionNo;
  final String tenureLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final extStrings = t.lifecycle.extensions;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.secondaryContainer,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingLg,
          vertical: AppDimensions.paddingMd,
        ),
        child: Row(
          children: [
            AppIcon(
              HugeIcons.strokeRoundedCalendarAdd01,
              size: AppDimensions.iconMd,
              color: scheme.onSecondaryContainer,
            ),
            AppSpacings.gapMd,
            Expanded(
              child: Wrap(
                spacing: AppDimensions.paddingSm,
                runSpacing: AppDimensions.paddingXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    extStrings.extensionNumber(number: extensionNo),
                    style: emphasized.titleSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  Text(
                    tenureLabel,
                    style: emphasized.labelLarge?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RDModeOptionTile extends StatelessWidget {
  const _RDModeOptionTile({
    required this.mode,
    required this.isSelected,
    required this.position,
    required this.onTap,
  });

  final RDExtensionMode mode;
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
    final descColor = isSelected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;
    final description = switch (mode) {
      RDExtensionMode.withDeposits =>
        t.lifecycle.extensions.withDepositsDescription,
      RDExtensionMode.withoutDeposits =>
        t.lifecycle.extensions.withoutDepositsDescription,
    };

    return Semantics(
      button: true,
      selected: isSelected,
      child: AppGroupTile(
        position: position,
        color: bg,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppDimensions.rowMinHeight,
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
                        mode.displayName,
                        style:
                            (isSelected
                                    ? emphasized.bodyLarge
                                    : theme.textTheme.bodyLarge)
                                ?.copyWith(color: fg),
                      ),
                      AppSpacings.gapXxs,
                      Text(
                        description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: descColor,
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

class _ExtensionPreviewCard extends StatelessWidget {
  const _ExtensionPreviewCard({required this.preview});

  final InvestmentProjection preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final extStrings = t.lifecycle.extensions;
    final isLargeText = AppDimensions.isLargeText(context);

    final (metricLabel, metricValue) = switch (preview) {
      WealthAccumulation(:final maturityAmount) => (
        extStrings.projectedMaturityLabel,
        maturityAmount.toRupeeFormat(),
      ),
      IncomeGeneration(:final periodicPayoutAmount) => (
        extStrings.annualPayoutLabel,
        periodicPayoutAmount.toRupeeFormat(),
      ),
    };

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: AppShapes.rounded(AppShapes.groupOuter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              extStrings.previewTitle,
              style: emphasized.titleSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            AppSpacings.gapMd,
            _PreviewRow(
              label: extStrings.newMaturityDateLabel,
              value: preview.maturityDate.toAppFormat(),
              stacked: isLargeText,
            ),
            AppSpacings.gapSm,
            _PreviewRow(
              label: metricLabel,
              value: metricValue,
              stacked: isLargeText,
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.label,
    required this.value,
    required this.stacked,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool stacked;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final valueStyle =
        (highlight ? emphasized.titleMedium : emphasized.bodyLarge)?.copyWith(
          color: highlight ? scheme.primary : scheme.onSurface,
        );

    final valueWidget = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: stacked
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Text(value, maxLines: 1, style: valueStyle),
    );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: labelStyle),
          AppSpacings.gapXxs,
          valueWidget,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        AppSpacings.gapMd,
        Flexible(child: valueWidget),
      ],
    );
  }
}
