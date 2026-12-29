import 'dart:ui' show lerpDouble;

import 'package:hugeicons/hugeicons.dart';
import 'package:material_3_expressive/components/navigation_bar/m3e_navigation_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

/// A top-level destination of the app.
class AppDestination {
  const AppDestination({
    required this.icon,
    required this.label,
    this.badgeCount,
    this.badgeSemanticLabel,
  }) : assert(
         (badgeCount == null) == (badgeSemanticLabel == null),
         'A badge is a bare number: say what it counts',
       );

  final AppIconData icon;
  final String label;

  /// A count shown on the icon: things waiting behind this destination. Null for none.
  final int? badgeCount;

  /// What a screen reader says for the destination while the badge shows, in place of
  /// [label]: the name and what the number counts. The community badge has no words of
  /// its own in a destination, so without this the count would be for the eyes only.
  final String? badgeSemanticLabel;
}

/// Icon labels in navigation chrome stop growing at this text scale, as in the official
/// `NavigationBar`: a four-destination bar has no room for 2x labels, and the community
/// widget would otherwise break them mid-word.
const double _maxLabelTextScale = AppDimensions.largeTextScale;

/// The Material 3 Expressive bottom navigation bar for compact windows.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxLabelTextScale,
      child: M3ENavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelected,
        destinations: [
          for (final destination in destinations)
            M3ENavigationBarDestination(
              icon: AppIcon(destination.icon, size: AppDimensions.iconMd),
              selectedIcon: AppIcon(
                destination.icon,
                size: AppDimensions.iconMd,
                emphasized: true,
              ),
              label: destination.label,
              badgeCount: destination.badgeCount,
              semanticLabel: destination.badgeSemanticLabel,
            ),
        ],
      ),
    );
  }
}

/// The Material 3 Expressive navigation rail for medium, expanded, and large windows.
///
/// Built directly on `material_ui` with critically damped (`Curves.easeInOutCubicEmphasized`)
/// width and pill choreography so expanding/collapsing glides without bouncy overshoot,
/// label clipping, or abrupt vertical pops.
class AppNavigationRail extends StatefulWidget {
  const AppNavigationRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.mode,
    this.expandable = false,
    this.trailing,
    this.trailingBuilder,
  });

  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Responsive rail behavior from [WindowLayout.navigationModeOf]. When omitted,
  /// falls back to [expandable].
  final ShellNavigationMode? mode;
  final bool expandable;

  /// Pinned to the bottom of the rail when [trailingBuilder] is null.
  final Widget? trailing;

  /// Builds the rail's bottom trailing slot with the current expanded state so
  /// wide rails can display full labeled rows and collapsed rails compact icons.
  final Widget Function(BuildContext context, bool isExpanded)? trailingBuilder;

  @override
  State<AppNavigationRail> createState() => _AppNavigationRailState();
}

class _AppNavigationRailState extends State<AppNavigationRail>
    with SingleTickerProviderStateMixin {
  static const double _collapsedWidth = AppDimensions.railCollapsedWidth;
  static const double _expandedWidth = AppDimensions.railExpandedWidth;

  late bool _isExpanded;
  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  bool get _canToggle {
    final mode = widget.mode;
    if (mode != null) {
      return mode == ShellNavigationMode.expandableRail ||
          mode == ShellNavigationMode.expandedRail;
    }
    return widget.expandable;
  }

  bool get _defaultExpanded {
    final mode = widget.mode;
    if (mode != null) {
      return mode == ShellNavigationMode.expandedRail;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _isExpanded = _defaultExpanded;
    _controller = AnimationController(
      vsync: this,
      value: _isExpanded ? 1.0 : 0.0,
      duration: AppMotion.effectsSlowDuration,
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubicEmphasized,
      reverseCurve: Curves.easeInOutCubicEmphasized.flipped,
    );
  }

  @override
  void didUpdateWidget(covariant AppNavigationRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.expandable != widget.expandable) {
      _setExpanded(_defaultExpanded, notify: false);
    }
  }

  void _setExpanded(bool next, {bool notify = true}) {
    if (next == _isExpanded) return;
    if (notify) {
      setState(() => _isExpanded = next);
    } else {
      _isExpanded = next;
    }
    final disableAnimations =
        mounted && MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.value = next ? 1.0 : 0.0;
    } else if (next) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final trailingWidget = widget.trailingBuilder != null
        ? widget.trailingBuilder!(context, _isExpanded)
        : widget.trailing;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxLabelTextScale,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, _) {
          final t = _curve.value.clamp(0.0, 1.0);
          final railWidth = lerpDouble(_collapsedWidth, _expandedWidth, t)!;

          return DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.page,
              border: BorderDirectional(
                end: BorderSide(
                  color: scheme.outlineVariant.withValues(
                    alpha: AppDimensions.opacityHairline,
                  ),
                ),
              ),
            ),
            child: SafeArea(
              left: Directionality.of(context) == TextDirection.ltr,
              right: Directionality.of(context) == TextDirection.rtl,
              child: SizedBox(
                width: railWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_canToggle) ...[
                      Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: lerpDouble(24.0, 12.0, t)!,
                          top: AppDimensions.paddingMd,
                          bottom: AppDimensions.paddingSm,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IconButton(
                            key: const ValueKey('rail_toggle_button'),
                            tooltip: _isExpanded
                                ? localizations.closeButtonTooltip
                                : localizations.openAppDrawerTooltip,
                            icon: AppIcon(
                              _isExpanded
                                  ? HugeIcons.strokeRoundedMenu02
                                  : HugeIcons.strokeRoundedMenu01,
                              size: AppDimensions.iconMd,
                              color: scheme.onSurfaceVariant,
                            ),
                            onPressed: () => _setExpanded(!_isExpanded),
                          ),
                        ),
                      ),
                    ] else
                      const SizedBox(height: AppDimensions.paddingLg),
                    Expanded(
                      child: SingleChildScrollView(
                        primary: false,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppDimensions.paddingXs,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < widget.destinations.length; i++)
                              _RailDestinationItem(
                                destination: widget.destinations[i],
                                isSelected: i == widget.selectedIndex,
                                t: t,
                                railWidth: railWidth,
                                onTap: () => widget.onSelected(i),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (trailingWidget != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDimensions.paddingMd,
                        ),
                        child: trailingWidget,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RailDestinationItem extends StatelessWidget {
  const _RailDestinationItem({
    required this.destination,
    required this.isSelected,
    required this.t,
    required this.railWidth,
    required this.onTap,
  });

  final AppDestination destination;
  final bool isSelected;
  final double t;
  final double railWidth;
  final VoidCallback onTap;

  static const double _collapsedHeight = 64.0;
  static const double _expandedHeight = 52.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);

    final height = lerpDouble(_collapsedHeight, _expandedHeight, t)!;
    final pillStart = lerpDouble(20.0, 12.0, t)!;
    final pillTop = lerpDouble(4.0, 2.0, t)!;
    final pillWidth = lerpDouble(56.0, railWidth - 24.0, t)!;
    final pillHeight = lerpDouble(32.0, 48.0, t)!;
    final iconStart = lerpDouble(36.0, 28.0, t)!;
    final iconTop = lerpDouble(8.0, 14.0, t)!;

    final collapsedLabelOpacity = (1.0 - (t * 2.6)).clamp(0.0, 1.0);
    final expandedLabelOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);

    final iconColor = isSelected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;
    final labelColor = isSelected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;

    Widget iconWidget = AppIcon(
      destination.icon,
      size: AppDimensions.iconMd,
      color: iconColor,
      emphasized: isSelected,
    );
    if (destination.badgeCount != null && destination.badgeCount! > 0) {
      iconWidget = Badge.count(
        count: destination.badgeCount!,
        child: iconWidget,
      );
    }

    final itemHorizontalInset = lerpDouble(0.0, 12.0, t)!;
    final localPillStart = (pillStart - itemHorizontalInset).clamp(
      0.0,
      railWidth,
    );
    final localIconStart = (iconStart - itemHorizontalInset).clamp(
      0.0,
      railWidth,
    );
    final localExpandedLabelStart = (64.0 - itemHorizontalInset).clamp(
      0.0,
      railWidth,
    );
    final localExpandedLabelEnd =
        (AppDimensions.paddingXl - itemHorizontalInset).clamp(0.0, railWidth);
    const expandedLabelMaxWidth =
        AppDimensions.railExpandedWidth - 64.0 - AppDimensions.paddingXl;

    return MergeSemantics(
      child: Semantics(
        container: true,
        selected: isSelected,
        label: destination.badgeSemanticLabel ?? destination.label,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: itemHorizontalInset,
            vertical: AppDimensions.paddingXxs,
          ),
          child: Material(
            color: Colors.transparent,
            shape: t >= 0.5
                ? AppShapes.pill
                : AppShapes.rounded(AppShapes.large),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ExcludeSemantics(
                child: SizedBox(
                  height: height,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      PositionedDirectional(
                        start: localPillStart,
                        top: pillTop,
                        width: pillWidth,
                        height: pillHeight,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: isSelected
                                ? scheme.secondaryContainer
                                : Colors.transparent,
                            shape: AppShapes.pill,
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        start: localIconStart,
                        top: iconTop,
                        child: iconWidget,
                      ),
                      if (collapsedLabelOpacity > 0.0)
                        PositionedDirectional(
                          start: (AppDimensions.paddingSm - itemHorizontalInset)
                              .clamp(0.0, railWidth),
                          end: (AppDimensions.paddingSm - itemHorizontalInset)
                              .clamp(0.0, railWidth),
                          top: 38.0,
                          child: Opacity(
                            opacity: collapsedLabelOpacity,
                            child: Text(
                              destination.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  (isSelected
                                          ? emphasized.labelMedium
                                          : theme.textTheme.labelMedium)
                                      ?.copyWith(
                                        color: isSelected
                                            ? scheme.onSurface
                                            : scheme.onSurfaceVariant,
                                      ),
                            ),
                          ),
                        ),
                      if (expandedLabelOpacity > 0.0)
                        PositionedDirectional(
                          start: localExpandedLabelStart,
                          end: localExpandedLabelEnd,
                          top: 0,
                          bottom: 0,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: AlignmentDirectional.centerStart,
                              minWidth: 0,
                              maxWidth: expandedLabelMaxWidth,
                              child: Opacity(
                                opacity: expandedLabelOpacity,
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    destination.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        (isSelected
                                                ? emphasized.labelLarge
                                                : theme.textTheme.labelLarge)
                                            ?.copyWith(color: labelColor),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
