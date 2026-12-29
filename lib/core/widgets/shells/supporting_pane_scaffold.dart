import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/expressive/app_refresh_indicator.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';

/// Which horizontal side hosts the secondary pane in [SupportingPaneScaffold].
enum SupportingPanePosition {
  /// Secondary pane sits at the leading edge (e.g. account summary beside passbook).
  start,

  /// Secondary pane sits at the trailing edge (e.g. live projection beside form).
  end,
}

/// Canonical Material 3 **Supporting Pane** layout.
///
/// * Below [minTwoPaneWidth] (or above [AppDimensions.largeTextScale]): renders
///   [primary] and [supporting] in one single-column scrollable view capped to
///   [stackedWidth] (`720 dp` by default) so pull-to-refresh works anywhere.
/// * At or above [minTwoPaneWidth]: splits into two side-by-side panes capped to
///   [expandedWidth] (`1440 dp` by default), respecting vertical foldable hinges
///   when present. [primary] owns pull-to-refresh and primary scrolling while
///   [supporting] stays pinned at the top (with its own independent scroll fallback
///   for short viewports).
class SupportingPaneScaffold extends StatelessWidget {
  const SupportingPaneScaffold({
    super.key,
    required this.primary,
    required this.supporting,
    this.supportingPosition = SupportingPanePosition.end,
    this.supportingWidth,
    this.minTwoPaneWidth = AppDimensions.breakpointExpanded,
    this.supportingFirstWhenStacked = false,
    this.stackedWidth = AppPageWidth.reading,
    this.expandedWidth = AppPageWidth.expanded,
    this.onRefresh,
    this.scrollController,
    this.topPadding = AppDimensions.paddingSm,
    this.bottomPadding,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.onDrag,
  });

  final Widget primary;
  final Widget supporting;
  final SupportingPanePosition supportingPosition;
  final double? supportingWidth;
  final double minTwoPaneWidth;
  final bool supportingFirstWhenStacked;
  final AppPageWidth stackedWidth;
  final AppPageWidth expandedWidth;
  final Future<void> Function()? onRefresh;
  final ScrollController? scrollController;
  final double topPadding;
  final double? bottomPadding;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  /// Single source of truth for whether a container of [availableWidth] splits
  /// into two panes.
  static bool canSplit(
    BuildContext context, {
    required double availableWidth,
    double minTwoPaneWidth = AppDimensions.breakpointExpanded,
  }) =>
      !AppDimensions.isLargeText(context) && availableWidth >= minTwoPaneWidth;

  @override
  Widget build(BuildContext context) {
    final layout = WindowLayout.of(context);
    final effectiveBottom =
        bottomPadding ??
        (AppDimensions.paddingLg + MediaQuery.viewPaddingOf(context).bottom);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isSplit = SupportingPaneScaffold.canSplit(
          context,
          availableWidth: constraints.maxWidth,
          minTwoPaneWidth: minTwoPaneWidth,
        );
        if (!isSplit) {
          return _buildStacked(
            pageMargin: layout.pageMargin,
            effectiveBottom: effectiveBottom,
          );
        }
        return _buildTwoPane(
          context: context,
          availableWidth: constraints.maxWidth,
          layout: layout,
          effectiveBottom: effectiveBottom,
        );
      },
    );
  }

  Widget _buildStacked({
    required double pageMargin,
    required double effectiveBottom,
  }) {
    final scroll = SingleChildScrollView(
      controller: scrollController,
      keyboardDismissBehavior: keyboardDismissBehavior,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        pageMargin,
        topPadding,
        pageMargin,
        effectiveBottom,
      ),
      child: AppPageContainer(
        width: stackedWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: supportingFirstWhenStacked
              ? [supporting, AppSpacings.gapLg, primary]
              : [primary, AppSpacings.gapLg, supporting],
        ),
      ),
    );

    return onRefresh == null
        ? scroll
        : AppRefreshIndicator(onRefresh: onRefresh!, child: scroll);
  }

  /// Dedicated trailing gutter inside each scrollable pane so desktop/web
  /// scrollbars glide beside cards without overlapping borders or action icons.
  static const double _scrollbarGutter = AppDimensions.paddingMd;

  Widget _buildTwoPane({
    required BuildContext context,
    required double availableWidth,
    required WindowLayoutData layout,
    required double effectiveBottom,
  }) {
    final margin = layout.pageMargin;
    const gutter = _scrollbarGutter;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final hingeSplit = WindowLayout.resolveLocalHingeSplit(
      hingeBounds: layout.hingeBounds,
      viewportWidth: viewportWidth,
      localWidth: availableWidth,
      isRtl: isRtl,
      minStartWidth: 280 + margin,
      minEndWidth: 280 + margin,
      fallbackGap: layout.paneGap,
    );

    final primaryScroll = SingleChildScrollView(
      controller: scrollController,
      primary: scrollController == null,
      keyboardDismissBehavior: keyboardDismissBehavior,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsetsDirectional.only(
        top: topPadding,
        end: gutter,
        bottom: effectiveBottom,
      ),
      child: primary,
    );

    final wrappedPrimary = onRefresh == null
        ? primaryScroll
        : AppRefreshIndicator(onRefresh: onRefresh!, child: primaryScroll);

    final supportingScroll = SingleChildScrollView(
      primary: false,
      keyboardDismissBehavior: keyboardDismissBehavior,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsetsDirectional.only(
        top: topPadding,
        end: gutter,
        bottom: effectiveBottom,
      ),
      child: supporting,
    );

    final wrappedSupporting = onRefresh == null
        ? supportingScroll
        : AppRefreshIndicator(onRefresh: onRefresh!, child: supportingScroll);

    if (hingeSplit != null) {
      // Align panes directly to both sides of the physical foldable hinge,
      // bypassing max-width centering so content never straddles the fold.
      final startPaneWidth = (hingeSplit.startWidth - margin).clamp(
        280.0,
        availableWidth,
      );
      final endPaneWidth =
          (availableWidth -
                  hingeSplit.startWidth -
                  hingeSplit.gapWidth -
                  margin)
              .clamp(280.0, availableWidth);
      final isSupportingStart =
          supportingPosition == SupportingPanePosition.start;

      final absorbedStartGutter = math.min(gutter, hingeSplit.gapWidth);
      final remainingGap = hingeSplit.gapWidth - absorbedStartGutter;
      final endMargin = (margin - gutter).clamp(0.0, margin);
      final absorbedEndGutter = margin - endMargin;

      return Padding(
        padding: EdgeInsetsDirectional.only(start: margin, end: endMargin),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: startPaneWidth + absorbedStartGutter,
              child: isSupportingStart ? wrappedSupporting : wrappedPrimary,
            ),
            SizedBox(width: remainingGap),
            SizedBox(
              width: endPaneWidth + absorbedEndGutter,
              child: isSupportingStart ? wrappedPrimary : wrappedSupporting,
            ),
          ],
        ),
      );
    }

    final maxCanvas = expandedWidth == AppPageWidth.full
        ? availableWidth
        : expandedWidth.maxWidth;
    final innerWidth = (availableWidth - 2 * margin).clamp(0.0, maxCanvas);
    var resolvedSupportingWidth = supportingWidth ?? layout.supportingPaneWidth;
    final gap = layout.paneGap;
    final maxSupporting = (innerWidth - gap) * 0.44;
    if (resolvedSupportingWidth > maxSupporting && maxSupporting >= 280) {
      resolvedSupportingWidth = maxSupporting;
    }

    final innerGap = (gap - gutter).clamp(0.0, gap);
    final outerHorizontal = (margin - gutter).clamp(0.0, margin);
    final supportingPane = SizedBox(
      width: resolvedSupportingWidth + gutter,
      child: wrappedSupporting,
    );

    final rowChildren = supportingPosition == SupportingPanePosition.start
        ? [
            supportingPane,
            SizedBox(width: innerGap),
            Expanded(child: wrappedPrimary),
          ]
        : [
            Expanded(child: wrappedPrimary),
            SizedBox(width: innerGap),
            supportingPane,
          ];

    // Symmetric outer box (`maxCanvas + 2 * gutter`) with `start: gutter`
    // keeps both pane content edges pixel-aligned with `AppPageContainer`
    // (`FormScreenBody` footers) while reserving `gutter` for scrollbars.
    final Widget row = Padding(
      padding: const EdgeInsetsDirectional.only(start: gutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rowChildren,
      ),
    );

    final Widget constrained = expandedWidth == AppPageWidth.full
        ? row
        : Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: expandedWidth.maxWidth + (2 * gutter),
              ),
              child: row,
            ),
          );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: outerHorizontal),
      child: constrained,
    );
  }
}
