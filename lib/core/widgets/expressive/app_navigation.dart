import 'package:material_3_expressive/components/navigation_bar/m3e_navigation_bar.dart';
import 'package:material_3_expressive/components/navigation_rail/m3e_navigation_rail.dart';
import 'package:material_3_expressive/foundations/theme/m3e_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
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

class _AppNavigationRailState extends State<AppNavigationRail> {
  /// The community rail pads its 96dp width by 20dp a side, which leaves 56dp for a label
  /// and clips "Dashboard" and "Customers" without an ellipsis. 8dp a side leaves 80dp.
  static const double _horizontalPadding = 8;

  late bool _isExpanded;

  M3ENavigationRailType get _resolvedType {
    final mode = widget.mode;
    if (mode != null) {
      return switch (mode) {
        ShellNavigationMode.expandedRail => M3ENavigationRailType.expanded,
        ShellNavigationMode.expandableRail => M3ENavigationRailType.collapsed,
        ShellNavigationMode.collapsedRail ||
        ShellNavigationMode.bottomBar => M3ENavigationRailType.alwaysCollapse,
      };
    }
    return widget.expandable
        ? M3ENavigationRailType.collapsed
        : M3ENavigationRailType.alwaysCollapse;
  }

  @override
  void initState() {
    super.initState();
    _isExpanded = _resolvedType == M3ENavigationRailType.expanded;
  }

  @override
  void didUpdateWidget(covariant AppNavigationRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.expandable != widget.expandable) {
      _isExpanded = _resolvedType == M3ENavigationRailType.expanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final expressive = M3ETheme.of(context);
    final trailingWidget = widget.trailingBuilder != null
        ? widget.trailingBuilder!(context, _isExpanded)
        : widget.trailing;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxLabelTextScale,
      child: M3ETheme(
        data: expressive.copyWith(
          navigationRailTheme: expressive.navigationRailTheme.copyWith(
            collapsedHorizontalPadding: _horizontalPadding,
          ),
        ),
        child: M3ENavigationRail(
          type: _resolvedType,
          expandedWidth: AppDimensions.railExpandedWidth,
          selectedIndex: widget.selectedIndex,
          onDestinationSelected: widget.onSelected,
          onTypeChanged: (nextType) {
            final nextExpanded = nextType == M3ENavigationRailType.expanded;
            if (nextExpanded != _isExpanded) {
              setState(() => _isExpanded = nextExpanded);
            }
          },
          trailing: trailingWidget,
          sections: [
            M3ENavigationRailSection(
              destinations: [
                for (final destination in widget.destinations)
                  M3ENavigationRailDestination(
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
          ],
        ),
      ),
    );
  }
}
