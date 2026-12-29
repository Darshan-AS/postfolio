import 'dart:math' as math;

import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';

/// Computes how many columns fit in [availableWidth] for tiles of at least
/// [minTileWidth] separated by [crossAxisSpacing], clamped to `[1, maxColumns]`.
///
/// Drops to `1` column when [isLargeText] is true so accessibility text never
/// crowds multi-column tiles.
int computeAdaptiveColumnCount({
  required double availableWidth,
  required double minTileWidth,
  required double crossAxisSpacing,
  required int maxColumns,
  required bool isLargeText,
}) {
  if (isLargeText || !availableWidth.isFinite || availableWidth <= 0) {
    return 1;
  }
  final fit =
      ((availableWidth + crossAxisSpacing) / (minTileWidth + crossAxisSpacing))
          .floor();
  return fit.clamp(1, math.max(1, maxColumns));
}

/// Container-driven adaptive sliver list/grid for variable-height financial cards.
///
/// * **1 column** (narrow viewports, narrow split panes, or `> 1.3x` large text):
///   renders a connected Material 3 Expressive `SliverList.separated` with
///   [AppShapes.groupGap] (`2 dp`) seams and positional [AppGroupPosition] corners.
/// * **2+ columns** (wide tablets and desktop/web): renders a lazy
///   [SliverAlignedGrid] so every card in a horizontal row shares the **exact same
///   top and bottom edges** (preserving horizontal scan lines and action-button
///   alignment) while each row expands cleanly to fit its tallest card with zero
///   clipping.
class AppAdaptiveSliverGrid extends StatelessWidget {
  const AppAdaptiveSliverGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.minTileWidth = AppDimensions.minAlignedGridTileWidth,
    this.maxColumns = 3,
    this.crossAxisSpacing = AppDimensions.paddingSm,
    this.mainAxisSpacing = AppDimensions.paddingSm,
  });

  final int itemCount;
  final Widget Function(
    BuildContext context,
    int index,
    AppGroupPosition position,
  )
  itemBuilder;
  final double minTileWidth;
  final int maxColumns;
  final double crossAxisSpacing;
  final double mainAxisSpacing;

  @override
  Widget build(BuildContext context) {
    final largeText = AppDimensions.isLargeText(context);

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = computeAdaptiveColumnCount(
          availableWidth: constraints.crossAxisExtent,
          minTileWidth: minTileWidth,
          crossAxisSpacing: crossAxisSpacing,
          maxColumns: maxColumns,
          isLargeText: largeText,
        );

        if (columns <= 1) {
          return SliverList.separated(
            itemCount: itemCount,
            separatorBuilder: (context, index) =>
                const SizedBox(height: AppShapes.groupGap),
            itemBuilder: (context, index) => itemBuilder(
              context,
              index,
              AppGroupPosition.at(index, itemCount),
            ),
          );
        }

        return SliverAlignedGrid.count(
          crossAxisCount: columns,
          mainAxisSpacing: mainAxisSpacing,
          crossAxisSpacing: crossAxisSpacing,
          itemCount: itemCount,
          itemBuilder: (context, index) =>
              itemBuilder(context, index, AppGroupPosition.single),
        );
      },
    );
  }
}
