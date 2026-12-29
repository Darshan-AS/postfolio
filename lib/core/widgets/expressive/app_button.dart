import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';

/// Emphasis of an [AppButton], highest first.
enum AppButtonVariant { filled, tonal, outlined, text }

/// Material 3 Expressive button sizes (container height in dp).
enum AppButtonSize {
  /// 32dp. Dense inline actions.
  extraSmall,

  /// 40dp. The default.
  small,

  /// 56dp. The main action of a screen or sheet.
  medium,

  /// 96dp. A single hero action.
  large,
}

/// A Material 3 Expressive button backed by official `material_ui` buttons
/// (`FilledButton`, `FilledButton.tonal`, `OutlinedButton`, and `TextButton`) using
/// `StyleVariant.material3Expressive`.
///
/// One wrapper keeps every action in the app on the same sizes, destructive color roles,
/// inline loading indicator, non-truncating `FittedBox.scaleDown` rupee labels, and
/// merged Tooltip / toggle semantics.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.filled,
    this.size = AppButtonSize.small,
    this.expand = false,
    this.isLoading = false,
    this.isDestructive = false,
    this.backgroundColor,
    this.foregroundColor,
    this.tooltip,
  }) : selected = null,
       flushStart = false;

  const AppButton.tonal({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.small,
    this.expand = false,
    this.isLoading = false,
    this.isDestructive = false,
    this.backgroundColor,
    this.foregroundColor,
    this.tooltip,
  }) : variant = AppButtonVariant.tonal,
       selected = null,
       flushStart = false;

  const AppButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.small,
    this.expand = false,
    this.isLoading = false,
    this.isDestructive = false,
    this.backgroundColor,
    this.foregroundColor,
    this.tooltip,
  }) : variant = AppButtonVariant.outlined,
       selected = null,
       flushStart = false;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.small,
    this.expand = false,
    this.isLoading = false,
    this.isDestructive = false,
    this.backgroundColor,
    this.foregroundColor,
    this.tooltip,
    this.flushStart = false,
  }) : variant = AppButtonVariant.text,
       selected = null;

  /// A toggle button: tonal while off, filled while [selected]. Every press is reported and
  /// the caller flips the state. Use it for one on/off choice, or several independent ones
  /// that wrap; a few options that belong together are an `AppButtonGroup`.
  const AppButton.toggle({
    super.key,
    required this.label,
    required bool this.selected,
    required this.onPressed,
    this.icon,
    this.size = AppButtonSize.small,
    this.expand = false,
    this.tooltip,
  }) : variant = AppButtonVariant.tonal,
       isLoading = false,
       isDestructive = false,
       backgroundColor = null,
       foregroundColor = null,
       flushStart = false;

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final AppIconData? icon;
  final AppButtonVariant variant;
  final AppButtonSize size;

  /// Fill the available width instead of hugging the label.
  final bool expand;

  /// Shows a loading indicator in the icon slot and ignores presses.
  final bool isLoading;

  /// Uses the error colours for this [variant].
  final bool isDestructive;

  /// Overrides the container colour (e.g. a financial status colour).
  final Color? backgroundColor;

  /// Overrides the label and icon colour.
  final Color? foregroundColor;
  final String? tooltip;

  /// Whether a toggle button is on; null for a button that is not a toggle.
  final bool? selected;

  /// Pulls a text button back by its own inset, so its icon or label starts where the text
  /// above it starts. The button keeps its size and its pressed shape hangs over that edge.
  final bool flushStart;

  ButtonSizeVariant get _sizeVariant => switch (size) {
    AppButtonSize.extraSmall => ButtonSizeVariant.xSmall,
    AppButtonSize.small => ButtonSizeVariant.small,
    AppButtonSize.medium => ButtonSizeVariant.medium,
    AppButtonSize.large => ButtonSizeVariant.large,
  };

  double get _iconSize => switch (size) {
    AppButtonSize.extraSmall || AppButtonSize.small => 20,
    AppButtonSize.medium => 24,
    AppButtonSize.large => 32,
  };

  /// The space Material 3 Expressive leaves before the icon or label at each size.
  double get _leadingSpace => switch (size) {
    AppButtonSize.extraSmall => 12,
    AppButtonSize.small => 16,
    AppButtonSize.medium => 24,
    AppButtonSize.large => 48,
  };

  ({Color? background, Color? foreground}) _colors(ColorScheme scheme) {
    if (!isDestructive) {
      return (background: backgroundColor, foreground: foregroundColor);
    }
    return switch (variant) {
      AppButtonVariant.filled => (
        background: scheme.error,
        foreground: scheme.onError,
      ),
      AppButtonVariant.tonal => (
        background: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
      ),
      AppButtonVariant.outlined ||
      AppButtonVariant.text => (background: null, foreground: scheme.error),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = selected != null
        ? (background: null, foreground: null)
        : _colors(scheme);
    final effectiveOnPressed = isLoading ? null : onPressed;

    final Widget? leading = isLoading
        ? Builder(
            builder: (context) => AppLoadingIndicator(
              size: _iconSize,
              color: IconTheme.of(context).color,
            ),
          )
        : icon != null
        ? AppIcon(icon!, size: _iconSize)
        : null;

    // A label that does not fit shrinks; it is never cut. Labels carry amounts
    // ("Collect ₹1,25,000"), and an ellipsis there hides the money.
    final labelWidget = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
      ),
    );

    final Widget button;
    if (selected != null) {
      final style = FilledButton.styleFrom(
        sizeVariant: _sizeVariant,
        shapeVariant: ButtonShapeVariant.round,
      );
      button = leading != null
          ? FilledButton.tonalIcon(
              onPressed: effectiveOnPressed,
              isSelected: selected,
              style: style,
              icon: leading,
              label: labelWidget,
            )
          : FilledButton.tonal(
              onPressed: effectiveOnPressed,
              isSelected: selected,
              style: style,
              child: labelWidget,
            );
    } else {
      button = switch (variant) {
        AppButtonVariant.filled => () {
          final style = FilledButton.styleFrom(
            sizeVariant: _sizeVariant,
            shapeVariant: ButtonShapeVariant.round,
            backgroundColor: colors.background,
            foregroundColor: colors.foreground,
          );
          return leading != null
              ? FilledButton.icon(
                  onPressed: effectiveOnPressed,
                  style: style,
                  icon: leading,
                  label: labelWidget,
                )
              : FilledButton(
                  onPressed: effectiveOnPressed,
                  style: style,
                  child: labelWidget,
                );
        }(),
        AppButtonVariant.tonal => () {
          final style = FilledButton.styleFrom(
            sizeVariant: _sizeVariant,
            shapeVariant: ButtonShapeVariant.round,
            backgroundColor: colors.background,
            foregroundColor: colors.foreground,
          );
          return leading != null
              ? FilledButton.tonalIcon(
                  onPressed: effectiveOnPressed,
                  style: style,
                  icon: leading,
                  label: labelWidget,
                )
              : FilledButton.tonal(
                  onPressed: effectiveOnPressed,
                  style: style,
                  child: labelWidget,
                );
        }(),
        AppButtonVariant.outlined => () {
          final style = OutlinedButton.styleFrom(
            sizeVariant: _sizeVariant,
            shapeVariant: ButtonShapeVariant.round,
            backgroundColor: colors.background,
            disabledBackgroundColor: colors.background != null
                ? scheme.onSurface.withValues(alpha: 0.1)
                : null,
            foregroundColor: colors.foreground,
          );
          return leading != null
              ? OutlinedButton.icon(
                  onPressed: effectiveOnPressed,
                  style: style,
                  icon: leading,
                  label: labelWidget,
                )
              : OutlinedButton(
                  onPressed: effectiveOnPressed,
                  style: style,
                  child: labelWidget,
                );
        }(),
        AppButtonVariant.text => () {
          final style = TextButton.styleFrom(
            sizeVariant: _sizeVariant,
            shapeVariant: ButtonShapeVariant.round,
            backgroundColor: colors.background,
            disabledBackgroundColor: colors.background != null
                ? scheme.onSurface.withValues(alpha: 0.1)
                : null,
            foregroundColor: colors.foreground,
          );
          return leading != null
              ? TextButton.icon(
                  onPressed: effectiveOnPressed,
                  style: style,
                  icon: leading,
                  label: labelWidget,
                )
              : TextButton(
                  onPressed: effectiveOnPressed,
                  style: style,
                  child: labelWidget,
                );
        }(),
      };
    }

    // Wrap Tooltip and toggle buttons in MergeSemantics so a screen reader gets one node
    // carrying the label, tooltip, selected state, and tap action (and `find.byTooltip`
    // resolves cleanly in widget tests).
    Widget labelled = button;
    if (tooltip != null) {
      labelled = Tooltip(message: tooltip, child: labelled);
    }
    if (tooltip != null || selected != null) {
      labelled = MergeSemantics(child: labelled);
    }

    if (flushStart) {
      final towardsStart = Directionality.of(context) == TextDirection.ltr
          ? -1.0
          : 1.0;
      labelled = Transform.translate(
        offset: Offset(towardsStart * _leadingSpace, 0),
        child: labelled,
      );
    }

    return expand
        ? SizedBox(width: double.infinity, child: labelled)
        : labelled;
  }
}
