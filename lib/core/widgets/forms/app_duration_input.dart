import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/i18n/strings.g.dart';

class AppDurationInput extends HookWidget {
  final TenureInputType tenureInputType;
  final List<int> allowedTenuresInYears;
  final int selectedYears;
  final int selectedMonths;
  final String? derivedString;
  final void Function(int years, int months) onChanged;
  final bool enabled;

  const AppDurationInput({
    super.key,
    required this.tenureInputType,
    required this.allowedTenuresInYears,
    required this.selectedYears,
    required this.selectedMonths,
    this.derivedString,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final yearsController = useTextEditingController(
      text: selectedYears.toString(),
    );
    final monthsController = useTextEditingController(
      text: selectedMonths.toString(),
    );

    // Sync controllers with external state if it changes programmatically
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final parsedYears = int.tryParse(yearsController.text) ?? 0;
        if (parsedYears != selectedYears || yearsController.text.isEmpty) {
          yearsController.text = selectedYears.toString();
        }
        final parsedMonths = int.tryParse(monthsController.text) ?? 0;
        if (parsedMonths != selectedMonths || monthsController.text.isEmpty) {
          monthsController.text = selectedMonths.toString();
        }
      });
      return null;
    }, [selectedYears, selectedMonths]);

    switch (tenureInputType) {
      case TenureInputType.singleFixed:
      case TenureInputType.fixedOptions:
        return _buildFixedTenure(context);
      case TenureInputType.derived:
        return _buildDerivedTenure(
          context,
          yearsController: yearsController,
          monthsController: monthsController,
        );
    }
  }

  Widget _buildFixedTenure(BuildContext context) {
    final allowedYears = allowedTenuresInYears;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // For schemes like MIS/NSC/RD which only have a single valid tenure (e.g., 5 years)
    if (allowedYears.length == 1) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingXs,
          vertical: AppDimensions.paddingXs,
        ),
        child: Row(
          children: [
            AppIcon(
              HugeIcons.strokeRoundedCalendar01,
              size: AppDimensions.iconSm,
              color: scheme.onSurfaceVariant,
            ),
            AppSpacings.gapSm,
            Flexible(
              child: Text(
                '${t.common.duration.termYears}: '
                '${t.common.duration.yearAbbreviation(n: allowedYears.first)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // For TD with multiple options (1, 2, 3, 5 years)
    return AppSegmentedButtonField<int>(
      value: selectedYears,
      labelText: t.common.duration.termYears,
      isRequired: true,
      prefixIcon: const AppIcon(
        HugeIcons.strokeRoundedCalendar01,
        size: AppDimensions.iconMd,
      ),
      segments: allowedYears.map((year) {
        return AppSegment<int>(
          value: year,
          label: t.common.duration.yearAbbreviation(n: year),
        );
      }).toList(),
      onChanged: (int newSelection) {
        onChanged(newSelection, 0);
      },
      enabled: enabled,
    );
  }

  Widget _buildDerivedTenure(
    BuildContext context, {
    required TextEditingController yearsController,
    required TextEditingController monthsController,
  }) {
    // Side by side, each field is too narrow for its label next to a leading icon, so the
    // icons are shown only when the fields are stacked (large text).
    final stacked = AppDimensions.isLargeText(context);
    const calendarIcon = AppIcon(
      HugeIcons.strokeRoundedCalendar01,
      size: AppDimensions.iconMd,
    );

    final yearsField = AppTextField(
      controller: yearsController,
      labelText: t.common.duration.termYears,
      prefixIcon: stacked ? calendarIcon : null,
      isRequired: true,
      enabled: enabled,
      autocorrect: false,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (val) {
        final years = int.tryParse(val) ?? 0;
        final months = int.tryParse(monthsController.text) ?? 0;
        onChanged(years, months);
      },
    );
    final monthsField = AppTextField(
      controller: monthsController,
      labelText: t.common.duration.termMonths,
      prefixIcon: stacked ? calendarIcon : null,
      isRequired: true,
      enabled: enabled,
      autocorrect: false,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: const [
        MaxNumericInputFormatter(max: 11, maxDecimals: 0),
      ],
      onChanged: (val) {
        final years = int.tryParse(yearsController.text) ?? 0;
        final months = int.tryParse(val) ?? 0;
        onChanged(years, months);
      },
    );

    return AppFormRow(left: yearsField, right: monthsField);
  }
}
