import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/feedback/app_sheet_header.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Presents curated release notes in an adaptive scrollable M3E sheet.
class WhatsNewSheet extends StatelessWidget {
  const WhatsNewSheet({super.key, required this.entries});

  static const double _maxHeightFraction = 0.78;

  final List<ChangelogEntry> entries;

  static Future<void> show(
    BuildContext context, {
    required List<ChangelogEntry> entries,
  }) {
    return AppAdaptiveSheet.show<void>(
      context,
      isScrollable: true,
      builder: (_) => WhatsNewSheet(entries: entries),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final maxHeight = MediaQuery.sizeOf(context).height * _maxHeightFraction;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.pageMargin,
              0,
              AppDimensions.pageMargin,
              AppDimensions.paddingSm,
            ),
            child: AppSheetHeader(title: t.whatsNew.title),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.pageMargin,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppShapes.groupGap),
                    AppGroupTile(
                      position: AppGroupPosition.at(i, entries.length),
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimensions.paddingLg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppDimensions.paddingSm,
                                    vertical: AppDimensions.paddingXxs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppShapes.small,
                                    ),
                                  ),
                                  child: Text(
                                    'v${entries[i].version}',
                                    style: emphasized.labelMedium?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                                AppSpacings.gapSm,
                                Text(
                                  entries[i].date,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            AppSpacings.gapSm,
                            Text(
                              entries[i].title,
                              style: emphasized.titleMedium,
                            ),
                            AppSpacings.gapSm,
                            for (final item in entries[i].highlights) ...[
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDimensions.paddingXs,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppDimensions.paddingXxs,
                                      ),
                                      child: AppIcon(
                                        HugeIcons.strokeRoundedSparkles,
                                        size: AppDimensions.iconSm,
                                        color: scheme.primary,
                                      ),
                                    ),
                                    AppSpacings.gapSm,
                                    Expanded(
                                      child: Text(
                                        item,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(color: scheme.onSurface),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppDimensions.pageMargin,
              AppDimensions.paddingMd,
              AppDimensions.pageMargin,
              AppBottomPadding.of(context, minimum: AppDimensions.paddingLg),
            ),
            child: AppButton(
              label: t.whatsNew.gotIt,
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}
