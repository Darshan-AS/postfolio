import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Header shared by adaptive sheets: title, optional subtitle, optional "clear" action, and close button.
class AppSheetHeader extends StatelessWidget {
  const AppSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onClear,
    this.onClose,
    this.closeEnabled = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClear;
  final VoidCallback? onClose;
  final bool closeEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;

    return Padding(
      // A bottom sheet's drag handle already sets the title off from the top edge; the
      // dialog these sheets become on wide windows has no handle.
      padding: EdgeInsets.only(
        top: AppAdaptiveSheet.isCompact(context)
            ? AppDimensions.paddingNone
            : AppDimensions.paddingLg,
      ),
      child: Row(
        children: [
          Expanded(
            child: hasSubtitle
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: emphasized.titleLarge),
                      ),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                : Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: emphasized.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
          ),
          if (onClear != null)
            AppButton.text(label: t.common.clear, onPressed: onClear),
          IconButton(
            tooltip: t.common.close,
            onPressed: closeEnabled
                ? (onClose ?? () => Navigator.of(context).maybePop())
                : null,
            icon: const AppIcon(
              HugeIcons.strokeRoundedCancel01,
              size: AppDimensions.iconMd,
            ),
          ),
        ],
      ),
    );
  }
}
