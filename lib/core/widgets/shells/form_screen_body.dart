import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/shells/supporting_pane_scaffold.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// The body of a create / edit screen: the fields scroll and the save button stays under
/// them.
///
/// The button is the one way to save. It is part of the body, not of the scaffold's bottom
/// slot, so it stays above the keyboard: a field can be corrected and saved without closing
/// the keyboard first. On compact viewports the button spans the full width for easy thumb
/// reach; on medium and wider viewports it caps at [AppDimensions.buttonMaxWidth] aligned to
/// the trailing edge.
class FormScreenBody extends StatelessWidget {
  /// The scrolling fields.
  final Widget child;
  final bool isSaving;
  final VoidCallback onSave;

  /// Label for the submit button when idle. Defaults to [t.common.confirm].
  final String? submitLabel;

  /// Whether the submit button can be pressed while idle.
  final bool isEnabled;

  /// Shows a compact primary indicator above/beside the submit button when unsaved edits exist.
  final bool showUnsavedHint;

  /// When true (2-column or supporting-pane forms), the footer expands to
  /// [expandedFooterWidth] only while the container is wide enough to split
  /// (`>= minSplitWidth` and not large text), and matches [AppPageWidth.reading]
  /// when stacked.
  final bool hasSupportingPane;

  /// Target footer width preset while split. Defaults to [AppPageWidth.expanded]
  /// for deposit forms with a sticky projection pane; pass [AppPageWidth.workspace]
  /// for 2-column forms capped at `1120 dp`.
  final AppPageWidth expandedFooterWidth;

  /// Minimum width at which the footer switches from [AppPageWidth.reading] to
  /// [expandedFooterWidth].
  final double minSplitWidth;

  const FormScreenBody({
    super.key,
    required this.child,
    required this.isSaving,
    required this.onSave,
    this.submitLabel,
    this.isEnabled = true,
    this.showUnsavedHint = false,
    this.hasSupportingPane = false,
    this.expandedFooterWidth = AppPageWidth.expanded,
    this.minSplitWidth = AppDimensions.breakpointExpanded,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final layout = WindowLayout.of(context);
    final largeText = AppDimensions.isLargeText(context);
    final isWide = layout.isMediumOrWider && !largeText;

    final saveButton = AppButton(
      label: isSaving ? t.common.saving : (submitLabel ?? t.common.confirm),
      icon: HugeIcons.strokeRoundedTick01,
      size: AppButtonSize.medium,
      expand: !isWide,
      isLoading: isSaving,
      onPressed: isEnabled ? onSave : null,
    );

    final unsavedText = (showUnsavedHint && !isSaving)
        ? Text(
            t.common.unsavedChangesIndicator,
            textAlign: isWide ? TextAlign.start : TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.primary),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        // Opaque: the fields scroll up to its top edge.
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.page,
            border: Border(
              top: BorderSide(
                color: scheme.outlineVariant.withValues(
                  alpha: AppDimensions.opacityHairline,
                ),
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isSplit =
                    hasSupportingPane &&
                    SupportingPaneScaffold.canSplit(
                      context,
                      availableWidth: constraints.maxWidth,
                      minTwoPaneWidth: minSplitWidth,
                    );
                final resolvedWidth = isSplit
                    ? expandedFooterWidth
                    : AppPageWidth.reading;

                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: layout.pageMargin,
                    vertical: AppDimensions.paddingSm,
                  ),
                  child: AppPageContainer(
                    width: resolvedWidth,
                    child: isWide
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (unsavedText != null) ...[
                                Expanded(child: unsavedText),
                                AppSpacings.gapMd,
                              ],
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: AppDimensions.buttonMaxWidth,
                                ),
                                child: saveButton,
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (unsavedText != null) ...[
                                unsavedText,
                                AppSpacings.gapXs,
                              ],
                              saveButton,
                            ],
                          ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
