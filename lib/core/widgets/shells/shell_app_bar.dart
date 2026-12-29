import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/layout/app_bar_title.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';

/// Informs [ShellAppBar] whether an enclosing navigation rail already displays the
/// account/settings controls so tablet and desktop layouts do not duplicate the avatar,
/// and provides the shell's default compact-mode trailing widget (the agent avatar).
class ShellLayoutScope extends InheritedWidget {
  const ShellLayoutScope({
    super.key,
    required this.hasRail,
    this.trailingAction,
    required super.child,
  });

  final bool hasRail;
  final Widget? trailingAction;

  static bool hasRailOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellLayoutScope>()?.hasRail ??
      false;

  static Widget? trailingActionOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ShellLayoutScope>()
      ?.trailingAction;

  @override
  bool updateShouldNotify(ShellLayoutScope oldWidget) =>
      hasRail != oldWidget.hasRail ||
      trailingAction != oldWidget.trailingAction;
}

/// App bar of the four top-level destinations: the destination's title, the screen's own
/// actions, then the trailing account action on compact screens (injected via
/// [ShellLayoutScope] or [trailing]).
///
/// Constrains its inner row to [contentWidth] (`AppPageWidth.expanded` `1440 dp` by
/// default) so titles and desktop header CTAs stay aligned with the workspace canvas on
/// ultra-wide monitors instead of drifting to the bezel.
class ShellAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  /// Shown in place of the [title] text, for a destination whose bar holds a control that
  /// names what is on screen (the Recurring tab's view switch). The navigation bar already
  /// names the destination; [title] is still what a screen reader calls the control.
  final Widget? titleControl;
  final List<Widget>? actions;
  final Widget? trailing;
  final AppPageWidth contentWidth;

  const ShellAppBar({
    super.key,
    required this.title,
    this.titleControl,
    this.actions,
    this.trailing,
    this.contentWidth = AppPageWidth.expanded,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasRail = ShellLayoutScope.hasRailOf(context);
    final effectiveTrailing = hasRail
        ? null
        : (trailing ?? ShellLayoutScope.trailingActionOf(context));
    final pageMargin = WindowLayout.pageMarginOf(context);
    // The 32dp avatar sits 8dp inside its 48dp IconButton, so subtracting 8dp from
    // pageMargin aligns its outer visual edge flush with pageMargin on every width
    // class (`8dp` compact, `16dp` medium+).
    final endPadding = effectiveTrailing != null
        ? (pageMargin - AppDimensions.paddingSm).clamp(0.0, pageMargin)
        : pageMargin;
    final namesRoute =
        defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS;

    final titleWidget = Semantics(
      header: true,
      namesRoute: namesRoute,
      child: titleControl == null
          ? AppBarTitle(title)
          : Semantics(
              container: true,
              label: title,
              // Chrome of a fixed height: its labels stop growing where the navigation
              // bar's do, and the control shrinks rather than push the actions out.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: AppDimensions.largeTextScale,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: titleControl,
                ),
              ),
            ),
    );

    final actionsIconTheme =
        theme.appBarTheme.actionsIconTheme ??
        IconThemeData(color: theme.colorScheme.onSurfaceVariant);

    final trailingControls =
        (actions != null && actions!.isNotEmpty) || effectiveTrailing != null
        ? DefaultTextStyle(
            style: theme.textTheme.bodyMedium ?? const TextStyle(),
            child: IconTheme.merge(
              data: actionsIconTheme,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (actions != null && actions!.isNotEmpty) ...[
                    AppSpacings.gapSm,
                    ...actions!,
                  ],
                  ?effectiveTrailing,
                ],
              ),
            ),
          )
        : null;

    final row = Row(
      children: [
        Expanded(child: titleWidget),
        ?trailingControls,
      ],
    );

    final Widget aligned = contentWidth == AppPageWidth.full
        ? row
        : Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: contentWidth.maxWidth),
              child: row,
            ),
          );

    return AppBar(
      automaticallyImplyLeading: false,
      excludeHeaderSemantics: true,
      titleSpacing: AppDimensions.paddingNone,
      title: Padding(
        padding: EdgeInsetsDirectional.only(start: pageMargin, end: endPadding),
        child: aligned,
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(AppDimensions.appBarHeight);
}
