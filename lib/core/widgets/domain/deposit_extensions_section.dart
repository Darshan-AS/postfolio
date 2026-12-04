import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/models/deposit_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Displays recorded scheme extensions (`Extension #1`, `#2`, ...) in a grouped
/// timeline section on deposit detail screens, with a destructive `Remove` action
/// on the latest extension only.
class DepositExtensionsSection extends StatelessWidget {
  const DepositExtensionsSection({
    super.key,
    required this.extensions,
    this.onRemoveExtension,
  });

  final List<DepositExtension> extensions;
  final Future<Result<void, String>> Function(DepositExtension extension)?
  onRemoveExtension;

  @override
  Widget build(BuildContext context) {
    if (extensions.isEmpty) return const SizedBox.shrink();

    final sorted = [...extensions]
      ..sort((a, b) => a.extensionNo.compareTo(b.extensionNo));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DetailSectionTitle(t.lifecycle.extensions.title),
        for (final (i, ext) in sorted.indexed) ...[
          if (i > 0) const SizedBox(height: AppShapes.groupGap),
          _ExtensionTile(
            extension: ext,
            isLatest: i == sorted.length - 1,
            position: AppGroupPosition.at(i, sorted.length),
            onRemove: onRemoveExtension != null
                ? () => _confirmAndRemove(context, ext)
                : null,
          ),
        ],
      ],
    );
  }

  Future<void> _confirmAndRemove(
    BuildContext context,
    DepositExtension ext,
  ) async {
    final extStrings = t.lifecycle.extensions;
    final confirmed = await AppDialogs.confirmAction(
      context,
      title: extStrings.deleteConfirmTitle,
      content: extStrings.deleteConfirmContent(number: ext.extensionNo),
      confirmText: extStrings.removeAction,
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    final result = await onRemoveExtension!(ext);
    if (!context.mounted) return;
    switch (result) {
      case Success():
        AppHaptics.success(context);
        AppFeedback.showSuccess(context, extStrings.deleteSuccess);
      case Failure(:final error):
        AppFeedback.showError(context, error);
    }
  }
}

class _ExtensionTile extends StatelessWidget {
  const _ExtensionTile({
    required this.extension,
    required this.isLatest,
    required this.position,
    this.onRemove,
  });

  final DepositExtension extension;
  final bool isLatest;
  final AppGroupPosition position;
  final VoidCallback? onRemove;

  String _tenureBadge() {
    final extStrings = t.lifecycle.extensions;
    if (extension.addedYears > 0 && extension.addedMonths > 0) {
      return extStrings.addedYearsMonthsShort(
        years: extension.addedYears,
        months: extension.addedMonths,
      );
    }
    if (extension.addedYears > 0) {
      return extStrings.addedYearsShort(years: extension.addedYears);
    }
    return extStrings.addedMonthsShort(months: extension.addedMonths);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final extStrings = t.lifecycle.extensions;
    final stacked = AppDimensions.isLargeText(context);
    final canRemove = isLatest && onRemove != null;

    final rateLabel = t.recurringDeposits.fields.ratePercent(
      rate: extension.interestRate.toStringAsFixed(2),
    );
    final metaParts = <String>[
      extension.extendedFromDate.toAppFormat(),
      rateLabel,
      if (extension.rdMode != null) extension.rdMode!.displayName,
    ];
    final notes = extension.notes?.trim();

    Widget removeButton() => AppButton.text(
      label: extStrings.removeAction,
      isDestructive: true,
      flushStart: stacked,
      onPressed: onRemove,
    );

    return AppGroupTile(
      position: position,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: AppDimensions.paddingLg,
          end: canRemove && !stacked
              ? AppDimensions.paddingSm
              : AppDimensions.paddingLg,
          top: AppDimensions.paddingMd,
          bottom: AppDimensions.paddingMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: AppDimensions.paddingXxs),
              child: AppIcon(
                HugeIcons.strokeRoundedCalendarAdd01,
                size: AppDimensions.iconMd,
                color: scheme.onSurfaceVariant,
              ),
            ),
            AppSpacings.gapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: AppDimensions.paddingSm,
                    runSpacing: AppDimensions.paddingXs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        extStrings.extensionNumber(
                          number: extension.extensionNo,
                        ),
                        style: emphasized.titleSmall,
                      ),
                      Material(
                        color: scheme.inset,
                        shape: AppShapes.pill,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppDimensions.paddingSm,
                            vertical: AppDimensions.paddingXxs,
                          ),
                          child: Text(
                            _tenureBadge(),
                            style: emphasized.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppSpacings.gapXxs,
                  Text(
                    metaParts.join(t.format.bulletSeparator),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (notes != null && notes.isNotEmpty) ...[
                    AppSpacings.gapXxs,
                    Text(
                      notes,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (canRemove && stacked) ...[
                    AppSpacings.gapXs,
                    removeButton(),
                  ],
                ],
              ),
            ),
            if (canRemove && !stacked) ...[AppSpacings.gapSm, removeButton()],
          ],
        ),
      ),
    );
  }
}
