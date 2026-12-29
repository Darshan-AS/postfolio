import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';

/// Material 3 five-tier horizontal window size classes.
enum WindowWidthClass {
  /// `< 600 dp` — portrait phones, closed outer foldables.
  compact,

  /// `600 .. 839 dp` — portrait tablets, unfolded inner screens, narrow web windows.
  medium,

  /// `840 .. 1199 dp` — landscape tablets, small laptops, half-screen desktop windows.
  expanded,

  /// `1200 .. 1599 dp` — laptops and standard desktop monitors.
  large,

  /// `>= 1600 dp` — wide and ultra-wide desktop displays.
  extraLarge;

  /// Resolves the canonical width class for [width] in logical pixels.
  static WindowWidthClass fromWidth(double width) {
    if (width < AppDimensions.breakpointTablet) {
      return WindowWidthClass.compact;
    }
    if (width < AppDimensions.breakpointExpanded) {
      return WindowWidthClass.medium;
    }
    if (width < AppDimensions.breakpointLarge) {
      return WindowWidthClass.expanded;
    }
    if (width < AppDimensions.breakpointExtraLarge) {
      return WindowWidthClass.large;
    }
    return WindowWidthClass.extraLarge;
  }

  /// True when this width class is at least [other].
  bool isAtLeast(WindowWidthClass other) => index >= other.index;

  bool operator >=(WindowWidthClass other) => index >= other.index;
  bool operator >(WindowWidthClass other) => index > other.index;
  bool operator <=(WindowWidthClass other) => index <= other.index;
  bool operator <(WindowWidthClass other) => index < other.index;
}

/// Material 3 three-tier vertical window size classes.
enum WindowHeightClass {
  /// `< 480 dp` — landscape phones and short split-screen strips.
  compact,

  /// `480 .. 899 dp` — standard phones, tablets, and laptops.
  medium,

  /// `>= 900 dp` — tall tablets and desktop monitors.
  expanded;

  /// Resolves the canonical height class for [height] in logical pixels.
  static WindowHeightClass fromHeight(double height) {
    if (height < AppDimensions.breakpointShortHeight) {
      return WindowHeightClass.compact;
    }
    if (height < AppDimensions.breakpointExpandedHeight) {
      return WindowHeightClass.medium;
    }
    return WindowHeightClass.expanded;
  }

  bool isAtLeast(WindowHeightClass other) => index >= other.index;
}

/// Primary navigation chrome selected for the current window size class.
enum ShellNavigationMode {
  /// Compact bottom navigation bar (`< 600 dp`).
  bottomBar,

  /// Always-collapsed navigation rail (`600 .. 839 dp`).
  collapsedRail,

  /// Expandable navigation rail starting collapsed (`840 .. 1199 dp`).
  expandableRail,

  /// Material 3 Expressive expanded navigation rail by default (`>= 1200 dp`).
  expandedRail,
}

/// Subscribable aspects of [WindowLayoutScope] so widgets only rebuild when the
/// semantic aspect they depend on actually crosses a boundary.
enum WindowLayoutAspect { widthClass, heightClass, hinge, tokens }

/// Immutable macro-layout snapshot derived once at the app root.
@immutable
class WindowLayoutData {
  const WindowLayoutData({
    required this.widthClass,
    required this.heightClass,
    this.hingeBounds,
  });

  factory WindowLayoutData.fromSize(
    Size size, {
    List<DisplayFeature> displayFeatures = const [],
  }) {
    return WindowLayoutData(
      widthClass: WindowWidthClass.fromWidth(size.width),
      heightClass: WindowHeightClass.fromHeight(size.height),
      hingeBounds: _extractVerticalHinge(displayFeatures, size),
    );
  }

  final WindowWidthClass widthClass;
  final WindowHeightClass heightClass;

  /// Bounding box of an obstructing vertical hinge or fold splitting the viewport
  /// horizontally, or `null` when none is present.
  final Rect? hingeBounds;

  bool get isCompact => widthClass == WindowWidthClass.compact;
  bool get isMediumOrWider => widthClass >= WindowWidthClass.medium;
  bool get isExpandedOrWider => widthClass >= WindowWidthClass.expanded;
  bool get isLargeOrWider => widthClass >= WindowWidthClass.large;
  bool get isShortHeight => heightClass == WindowHeightClass.compact;

  /// Responsive horizontal page margin (`16 dp` compact, `24 dp` medium+).
  double get pageMargin =>
      isCompact ? AppDimensions.pageMargin : AppDimensions.pageMarginWide;

  /// Gutter between side-by-side panes (`16 dp` compact, `24 dp` medium+).
  double get paneGap =>
      isCompact ? AppDimensions.paneGapCompact : AppDimensions.paneGapWide;

  /// Primary navigation chrome for this width class.
  ShellNavigationMode get navigationMode => switch (widthClass) {
    WindowWidthClass.compact => ShellNavigationMode.bottomBar,
    WindowWidthClass.medium => ShellNavigationMode.collapsedRail,
    WindowWidthClass.expanded => ShellNavigationMode.expandableRail,
    WindowWidthClass.large ||
    WindowWidthClass.extraLarge => ShellNavigationMode.expandedRail,
  };

  /// Width of the master list pane in a two-pane List-Detail layout.
  double get listPaneWidth => switch (widthClass) {
    WindowWidthClass.extraLarge => AppDimensions.listPaneWidthExtraLarge,
    WindowWidthClass.large => AppDimensions.listPaneWidthLarge,
    _ => AppDimensions.listPaneWidthExpanded,
  };

  /// Width of the secondary pane in a two-pane Supporting-Pane layout.
  double get supportingPaneWidth => switch (widthClass) {
    WindowWidthClass.large ||
    WindowWidthClass.extraLarge => AppDimensions.supportingPaneWidthLarge,
    _ => AppDimensions.supportingPaneWidthExpanded,
  };

  static Rect? _extractVerticalHinge(
    List<DisplayFeature> features,
    Size viewportSize,
  ) {
    for (final feature in features) {
      final isFoldOrHinge =
          feature.type == DisplayFeatureType.hinge ||
          (feature.type == DisplayFeatureType.fold &&
              feature.state == DisplayFeatureState.postureHalfOpened);
      if (!isFoldOrHinge) continue;
      final bounds = feature.bounds;
      // Vertical hinge splits the screen left/right: taller than wide and spans
      // most of the viewport height without sitting flush on an outer edge.
      final isVertical = bounds.height > bounds.width;
      final splitsHorizontally =
          bounds.left > 0 &&
          bounds.right < viewportSize.width &&
          bounds.height >= viewportSize.height * 0.5;
      if (isVertical && splitsHorizontally) {
        return bounds;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WindowLayoutData &&
          widthClass == other.widthClass &&
          heightClass == other.heightClass &&
          hingeBounds == other.hingeBounds;

  @override
  int get hashCode => Object.hash(widthClass, heightClass, hingeBounds);
}

/// Aspect-filtered [InheritedModel] exposing [WindowLayoutData] down the widget tree.
class WindowLayoutScope extends InheritedModel<WindowLayoutAspect> {
  const WindowLayoutScope({
    super.key,
    required this.data,
    required super.child,
  });

  final WindowLayoutData data;

  @override
  bool updateShouldNotify(WindowLayoutScope oldWidget) =>
      data != oldWidget.data;

  @override
  bool updateShouldNotifyDependent(
    WindowLayoutScope oldWidget,
    Set<WindowLayoutAspect> dependencies,
  ) {
    final prev = oldWidget.data;
    if (dependencies.contains(WindowLayoutAspect.tokens) && prev != data) {
      return true;
    }
    if (dependencies.contains(WindowLayoutAspect.widthClass) &&
        prev.widthClass != data.widthClass) {
      return true;
    }
    if (dependencies.contains(WindowLayoutAspect.heightClass) &&
        prev.heightClass != data.heightClass) {
      return true;
    }
    if (dependencies.contains(WindowLayoutAspect.hinge) &&
        prev.hingeBounds != data.hingeBounds) {
      return true;
    }
    return false;
  }
}

/// Mounts [WindowLayoutScope] once near the app root using [LayoutBuilder] and
/// [MediaQuery.displayFeaturesOf].
class WindowLayoutHost extends StatelessWidget {
  const WindowLayoutHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final features = MediaQuery.displayFeaturesOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.hasBoundedWidth && constraints.hasBoundedHeight
            ? constraints.biggest
            : MediaQuery.sizeOf(context);
        return WindowLayoutScope(
          data: WindowLayoutData.fromSize(size, displayFeatures: features),
          child: child,
        );
      },
    );
  }
}

/// Ergonomic lookup facade for [WindowLayoutScope] with a safe [MediaQuery]
/// fallback when widgets are pumped standalone in unit/widget tests.
abstract final class WindowLayout {
  static WindowLayoutData _resolve(
    BuildContext context,
    WindowLayoutAspect aspect,
  ) {
    final scope = InheritedModel.inheritFrom<WindowLayoutScope>(
      context,
      aspect: aspect,
    );
    if (scope != null) return scope.data;
    return WindowLayoutData.fromSize(
      MediaQuery.sizeOf(context),
      displayFeatures: MediaQuery.displayFeaturesOf(context),
    );
  }

  /// Subscribes to all layout tokens (rebuilds only when widthClass, heightClass,
  /// or hingeBounds changes).
  static WindowLayoutData of(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.tokens);

  /// Subscribes strictly to horizontal [WindowWidthClass] changes.
  static WindowWidthClass widthClassOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.widthClass).widthClass;

  /// Subscribes strictly to vertical [WindowHeightClass] changes.
  static WindowHeightClass heightClassOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.heightClass).heightClass;

  /// Responsive horizontal page margin (`16 dp` compact, `24 dp` medium+).
  static double pageMarginOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.widthClass).pageMargin;

  /// Responsive pane gutter (`16 dp` compact, `24 dp` medium+).
  static double paneGapOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.widthClass).paneGap;

  /// Primary navigation chrome for the current width class.
  static ShellNavigationMode navigationModeOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.widthClass).navigationMode;

  /// True when the viewport is vertically constrained (`< 480 dp`, e.g. landscape phone).
  static bool isShortHeightOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.heightClass).isShortHeight;

  /// Vertical foldable hinge/fold bounding box, or `null`.
  static Rect? hingeBoundsOf(BuildContext context) =>
      _resolve(context, WindowLayoutAspect.hinge).hingeBounds;

  /// Converts root-viewport [hingeBounds] into local `(startWidth, gapWidth)`
  /// pane dimensions for a container of [localWidth] inside [viewportWidth],
  /// accounting for leading navigation rail offset and RTL directionality.
  ///
  /// Returns `null` when no valid vertical hinge splits the local container into
  /// two panes meeting [minStartWidth] and [minEndWidth].
  static ({double startWidth, double gapWidth})? resolveLocalHingeSplit({
    required Rect? hingeBounds,
    required double viewportWidth,
    required double localWidth,
    required bool isRtl,
    required double minStartWidth,
    required double minEndWidth,
    required double fallbackGap,
  }) {
    if (hingeBounds == null || localWidth <= 0 || viewportWidth <= 0) {
      return null;
    }
    // When a leading rail occupies space beside this container, in LTR the
    // container starts at x = railWidth; in RTL the rail sits on the right so
    // the container starts at x = 0.
    final railInset = (viewportWidth - localWidth).clamp(0.0, viewportWidth);
    final localLeft = isRtl ? hingeBounds.left : hingeBounds.left - railInset;
    final localRight = isRtl
        ? hingeBounds.right
        : hingeBounds.right - railInset;
    if (localLeft <= 0 || localRight >= localWidth) return null;

    final leftRoom = localLeft;
    final rightRoom = localWidth - localRight;
    final startRoom = isRtl ? rightRoom : leftRoom;
    final endRoom = isRtl ? leftRoom : rightRoom;
    if (startRoom < minStartWidth || endRoom < minEndWidth) return null;

    final rawGap = (localRight - localLeft).clamp(0.0, localWidth);
    final gapWidth = rawGap > 0 ? rawGap : fallbackGap;
    final adjustedStart = rawGap > 0 ? startRoom : startRoom - (gapWidth / 2);
    if (adjustedStart < minStartWidth ||
        adjustedStart + gapWidth + minEndWidth > localWidth) {
      return null;
    }
    return (startWidth: adjustedStart, gapWidth: gapWidth);
  }
}
