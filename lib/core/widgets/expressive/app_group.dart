import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';

export 'package:postfolio/core/theme/app_shapes.dart' show AppGroupPosition;

/// One row of a grouped list: a tonal surface whose corners depend on where it sits in the
/// group, so a run of rows reads as one container with thin seams (the Material 3
/// Expressive list style), instead of flat rows split by divider lines.
///
/// While pressed, the row pulls all four corners in to the same radius; the `Material`
/// animates the shape change.
class AppGroupTile extends StatefulWidget {
  const AppGroupTile({
    super.key,
    required this.child,
    this.position = AppGroupPosition.single,
    this.borderRadius,
    this.selectedBorderRadius,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.color,
    this.selectedColor,
  });

  final Widget child;
  final AppGroupPosition position;

  /// Optional resting corner radii overriding [position] (e.g. hero `extraLarge` or 2×2 grid cells).
  /// Press (`AppShapes.pressed`) and selected (`AppShapes.large`) morphing still apply automatically.
  final BorderRadiusGeometry? borderRadius;

  /// Optional selected corner radii overriding [AppShapes.large] (e.g. tight condensed dock cells).
  final BorderRadiusGeometry? selectedBorderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Tints the row with the selection colour and morphs corners to [AppShapes.large].
  final bool selected;

  /// Overrides the resting surface colour.
  final Color? color;

  /// Overrides the selected surface colour (defaults to `colorScheme.secondaryContainer`).
  final Color? selectedColor;

  @override
  State<AppGroupTile> createState() => _AppGroupTileState();
}

class _AppGroupTileState extends State<AppGroupTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final interactive = widget.onTap != null || widget.onLongPress != null;
    final restingShape = widget.borderRadius != null
        ? RoundedRectangleBorder(borderRadius: widget.borderRadius!)
        : AppShapes.group(widget.position);
    final shape = _pressed
        ? AppShapes.rounded(AppShapes.pressed)
        : widget.selected
        ? (widget.selectedBorderRadius != null
              ? RoundedRectangleBorder(
                  borderRadius: widget.selectedBorderRadius!,
                )
              : AppShapes.rounded(AppShapes.large))
        : restingShape;

    return Material(
      color: widget.selected
          ? widget.selectedColor ?? scheme.secondaryContainer
          : widget.color ?? scheme.raised,
      shape: shape,
      animationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.effectsDuration,
      clipBehavior: Clip.antiAlias,
      child: interactive
          ? InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onHighlightChanged: (pressed) =>
                  setState(() => _pressed = pressed),
              child: widget.child,
            )
          : widget.child,
    );
  }
}

/// A column of [AppGroupTile]s separated by the group gap. For short, fixed lists; long
/// lists build [AppGroupTile]s lazily and add [AppShapes.groupGap] themselves.
class AppGroup extends StatelessWidget {
  const AppGroup({super.key, required this.children});

  /// The content of each row. Null and empty entries are not expected; filter first.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: AppShapes.groupGap),
          AppGroupTile(
            position: AppGroupPosition.at(i, children.length),
            child: children[i],
          ),
        ],
      ],
    );
  }
}

/// A lazily built list of grouped rows with the page margin on both sides.
///
/// [itemBuilder] receives the row's [AppGroupPosition] and returns the row, normally an
/// [AppGroupTile] or a widget that wraps one.
class AppGroupListView extends StatelessWidget {
  const AppGroupListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
    this.listKey,
    this.horizontalPadding,
    this.endPadding,
    this.bottomPadding = AppDimensions.listBottomPaddingFAB,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.onDrag,
  });

  final int itemCount;
  final Widget Function(
    BuildContext context,
    int index,
    AppGroupPosition position,
  )
  itemBuilder;
  final ScrollController? controller;
  final Key? listKey;

  /// Horizontal inset on both sides (or leading side when [endPadding] is set).
  /// Defaults to [WindowLayout.pageMarginOf].
  final double? horizontalPadding;

  /// Optional trailing inset overriding [horizontalPadding] (used inside
  /// two-pane list panes to reserve a scrollbar gutter without indenting the
  /// leading edge away from [ShellAppBar]).
  final double? endPadding;
  final double bottomPadding;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  Widget build(BuildContext context) {
    final startInset = horizontalPadding ?? WindowLayout.pageMarginOf(context);
    final endInset = endPadding ?? startInset;
    return ListView.builder(
      key: listKey,
      controller: controller,
      keyboardDismissBehavior: keyboardDismissBehavior,
      padding: EdgeInsetsDirectional.fromSTEB(
        startInset,
        0,
        endInset,
        bottomPadding + MediaQuery.viewPaddingOf(context).bottom,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) => Padding(
        padding: EdgeInsets.only(
          bottom: index == itemCount - 1 ? 0 : AppShapes.groupGap,
        ),
        child: itemBuilder(
          context,
          index,
          AppGroupPosition.at(index, itemCount),
        ),
      ),
    );
  }
}
