import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_shapes.dart';

/// Layout rules shared by the Monthly Hub widgets.
abstract final class RDHubLayout {
  /// At large text, things that sit side by side at normal sizes take a line each: the
  /// header tiles, a row's status and figure, a customer header and its button, the batch
  /// bar and its action. The threshold is the app-wide one, at which `AppButtonGroup` also
  /// stacks its segments, so the whole Hub changes shape together.
  static bool isLargeText(BuildContext context) =>
      AppDimensions.isLargeText(context);
}

/// Interpolated bounding box and corner radii for one live KPI tile inside the
/// scroll-morphing Monthly Hub dock.
@immutable
class RDHubDockTileSlot {
  final Rect rect;
  final BorderRadiusGeometry borderRadius;

  const RDHubDockTileSlot({required this.rect, required this.borderRadius});
}

/// Pure, deterministic geometry for the Monthly Hub's 5-KPI scroll-morphing dock.
///
/// * Narrow / tablet (`< AppDimensions.breakpointExpanded`):
///   Expanded (`progress = 0`) = Hero `In hand` card over 2×2 M3E cluster.
///   Condensed (`progress = 1`) = **2-Row Micro-Dock**: slim full-width `In hand`
///   bar on Row 1 + 1×4 connected cluster (`Due | Overdue | Recv | Settled`) on Row 2.
/// * Wide desktop (`>= AppDimensions.breakpointExpanded`):
///   Expanded (`progress = 0`) = Bento (`In hand` flex 5 beside 2×2 cluster flex 7).
///   Condensed (`progress = 1`) = single 5-tile horizontal M3E bar.
///
/// All heights scale proportionally for ambient text scale in `[1.0, 1.3]` so `1.3x`
/// never clips; above `1.3x` (`RDHubLayout.isLargeText`) the Hub falls back to a
/// non-pinned vertical scroll header.
@immutable
class RDHubDockGeometry {
  final double progress;
  final double maxExtent;
  final double minExtent;
  final double currentHeight;
  final double detailsOpacity;
  final double countOpacity;
  final bool isCondensed;
  final bool isExpandedWide;
  final RDHubDockTileSlot inHand;
  final RDHubDockTileSlot due;
  final RDHubDockTileSlot overdue;
  final RDHubDockTileSlot receivable;
  final RDHubDockTileSlot settled;

  const RDHubDockGeometry({
    required this.progress,
    required this.maxExtent,
    required this.minExtent,
    required this.currentHeight,
    required this.detailsOpacity,
    required this.countOpacity,
    required this.isCondensed,
    required this.isExpandedWide,
    required this.inHand,
    required this.due,
    required this.overdue,
    required this.receivable,
    required this.settled,
  });

  static const double _baseHeroHeight = 172.0;
  static const double _baseClusterCellHeight = 100.0;
  static const double _baseCondensedRow1Height = 44.0;
  static const double _baseCondensedRow2Height = 48.0;
  static const double _baseWideCondensedHeight = 52.0;
  static const double _expandedHeroFlexFraction = 5 / 12;
  static const double _wideCondensedHeroFraction = 0.28;
  static const double _detailsFadeRate = 2.5;
  static const double _countFadeRate = 2.2;
  static const double _condensedThreshold = 0.65;

  /// Computes exact [maxExtent] and [minExtent] for the `SliverPersistentHeaderDelegate`
  /// without needing the full slot interpolation.
  static ({double maxExtent, double minExtent}) extents({
    required double textScale,
    required bool isExpandedWide,
  }) {
    final scale = textScale.clamp(1.0, AppDimensions.largeTextScale);
    final cellH = (_baseClusterCellHeight * scale).ceilToDouble();
    final topPad = AppDimensions.paddingSm;
    final bottomPad = AppDimensions.paddingXs;
    const gap = AppShapes.groupGap;

    if (isExpandedWide) {
      final bentoH = cellH * 2 + gap;
      final condensedH = (_baseWideCondensedHeight * scale).ceilToDouble();
      return (
        maxExtent: topPad + bentoH + bottomPad,
        minExtent: AppDimensions.paddingXs + condensedH + bottomPad,
      );
    }

    final heroH = (_baseHeroHeight * scale).ceilToDouble();
    final row1H = (_baseCondensedRow1Height * scale).ceilToDouble();
    final row2H = (_baseCondensedRow2Height * scale).ceilToDouble();
    return (
      maxExtent:
          topPad +
          heroH +
          AppDimensions.paddingSm +
          cellH * 2 +
          gap +
          bottomPad,
      minExtent: AppDimensions.paddingXs + row1H + gap + row2H + bottomPad,
    );
  }

  /// Computes all 5 interpolated tile slots for [width], [textScale], and scroll [progress].
  factory RDHubDockGeometry.compute({
    required double width,
    required double textScale,
    required double progress,
    required bool isRtl,
    required bool isExpandedWide,
  }) {
    final t = progress.clamp(0.0, 1.0);
    final scale = textScale.clamp(1.0, AppDimensions.largeTextScale);
    final (:maxExtent, :minExtent) = extents(
      textScale: scale,
      isExpandedWide: isExpandedWide,
    );
    final currentHeight = lerpDouble(maxExtent, minExtent, t)!;

    const margin = AppDimensions.pageMargin;
    const gap = AppShapes.groupGap;
    final innerW = (width - margin * 2).clamp(0.0, double.infinity);

    final cellH = (_baseClusterCellHeight * scale).ceilToDouble();
    final topPad = AppDimensions.paddingSm;

    late final Rect expInHand;
    late final Rect expDue;
    late final Rect expOverdue;
    late final Rect expReceivable;
    late final Rect expSettled;

    late final Rect colInHand;
    late final Rect colDue;
    late final Rect colOverdue;
    late final Rect colReceivable;
    late final Rect colSettled;

    late final BorderRadiusGeometry colInHandRadius;
    late final BorderRadiusGeometry colDueRadius;
    late final BorderRadiusGeometry colOverdueRadius;
    late final BorderRadiusGeometry colReceivableRadius;
    late final BorderRadiusGeometry colSettledRadius;

    const outerR = Radius.circular(AppShapes.large);
    const innerR = Radius.circular(AppShapes.groupInner);

    if (isExpandedWide) {
      final bentoH = cellH * 2 + gap;
      final sectionGap = AppDimensions.paddingSm;
      final heroW = ((innerW - sectionGap) * _expandedHeroFlexFraction)
          .floorToDouble();
      final clusterLeft = margin + heroW + sectionGap;
      final clusterW = (innerW - heroW - sectionGap).clamp(
        0.0,
        double.infinity,
      );
      final halfClusterW = ((clusterW - gap) / 2).floorToDouble();
      final rightClusterW = (clusterW - halfClusterW - gap).clamp(
        0.0,
        double.infinity,
      );

      expInHand = Rect.fromLTWH(margin, topPad, heroW, bentoH);
      expDue = Rect.fromLTWH(clusterLeft, topPad, halfClusterW, cellH);
      expOverdue = Rect.fromLTWH(
        clusterLeft + halfClusterW + gap,
        topPad,
        rightClusterW,
        cellH,
      );
      expReceivable = Rect.fromLTWH(
        clusterLeft,
        topPad + cellH + gap,
        halfClusterW,
        cellH,
      );
      expSettled = Rect.fromLTWH(
        clusterLeft + halfClusterW + gap,
        topPad + cellH + gap,
        rightClusterW,
        cellH,
      );

      final colY = AppDimensions.paddingXs;
      final colH = (_baseWideCondensedHeight * scale).ceilToDouble();
      final colHeroW = ((innerW - gap * 4) * _wideCondensedHeroFraction)
          .floorToDouble();
      final remW = (innerW - colHeroW - gap * 4).clamp(0.0, double.infinity);
      final colCellW = (remW / 4).floorToDouble();
      final colLastW = (remW - colCellW * 3).clamp(0.0, double.infinity);

      colInHand = Rect.fromLTWH(margin, colY, colHeroW, colH);
      colDue = Rect.fromLTWH(margin + colHeroW + gap, colY, colCellW, colH);
      colOverdue = Rect.fromLTWH(
        margin + colHeroW + colCellW + gap * 2,
        colY,
        colCellW,
        colH,
      );
      colReceivable = Rect.fromLTWH(
        margin + colHeroW + colCellW * 2 + gap * 3,
        colY,
        colCellW,
        colH,
      );
      colSettled = Rect.fromLTWH(
        margin + colHeroW + colCellW * 3 + gap * 4,
        colY,
        colLastW,
        colH,
      );

      colInHandRadius = const BorderRadiusDirectional.horizontal(
        start: outerR,
        end: innerR,
      );
      colDueRadius = const BorderRadiusDirectional.all(innerR);
      colOverdueRadius = const BorderRadiusDirectional.all(innerR);
      colReceivableRadius = const BorderRadiusDirectional.all(innerR);
      colSettledRadius = const BorderRadiusDirectional.horizontal(
        start: innerR,
        end: outerR,
      );
    } else {
      final heroH = (_baseHeroHeight * scale).ceilToDouble();
      final clusterTop = topPad + heroH + AppDimensions.paddingSm;
      final halfW = ((innerW - gap) / 2).floorToDouble();
      final rightW = (innerW - halfW - gap).clamp(0.0, double.infinity);

      expInHand = Rect.fromLTWH(margin, topPad, innerW, heroH);
      expDue = Rect.fromLTWH(margin, clusterTop, halfW, cellH);
      expOverdue = Rect.fromLTWH(
        margin + halfW + gap,
        clusterTop,
        rightW,
        cellH,
      );
      expReceivable = Rect.fromLTWH(
        margin,
        clusterTop + cellH + gap,
        halfW,
        cellH,
      );
      expSettled = Rect.fromLTWH(
        margin + halfW + gap,
        clusterTop + cellH + gap,
        rightW,
        cellH,
      );

      // 2-Row Micro-Dock: slim full-width In hand over 1x4 connected cluster.
      final row1Y = AppDimensions.paddingXs;
      final row1H = (_baseCondensedRow1Height * scale).ceilToDouble();
      final row2Y = row1Y + row1H + gap;
      final row2H = (_baseCondensedRow2Height * scale).ceilToDouble();
      final quarterW = ((innerW - gap * 3) / 4).floorToDouble();
      final lastW = (innerW - quarterW * 3 - gap * 3).clamp(
        0.0,
        double.infinity,
      );

      colInHand = Rect.fromLTWH(margin, row1Y, innerW, row1H);
      colDue = Rect.fromLTWH(margin, row2Y, quarterW, row2H);
      colOverdue = Rect.fromLTWH(
        margin + quarterW + gap,
        row2Y,
        quarterW,
        row2H,
      );
      colReceivable = Rect.fromLTWH(
        margin + (quarterW + gap) * 2,
        row2Y,
        quarterW,
        row2H,
      );
      colSettled = Rect.fromLTWH(
        margin + (quarterW + gap) * 3,
        row2Y,
        lastW,
        row2H,
      );

      colInHandRadius = const BorderRadiusDirectional.vertical(
        top: outerR,
        bottom: innerR,
      );
      colDueRadius = const BorderRadiusDirectional.only(
        topStart: innerR,
        topEnd: innerR,
        bottomStart: outerR,
        bottomEnd: innerR,
      );
      colOverdueRadius = const BorderRadiusDirectional.all(innerR);
      colReceivableRadius = const BorderRadiusDirectional.all(innerR);
      colSettledRadius = const BorderRadiusDirectional.only(
        topStart: innerR,
        topEnd: innerR,
        bottomStart: innerR,
        bottomEnd: outerR,
      );
    }

    RDHubDockTileSlot slot(
      Rect expandedRect,
      Rect condensedRect,
      BorderRadiusGeometry expandedRadius,
      BorderRadiusGeometry condensedRadius,
    ) {
      final raw = Rect.lerp(expandedRect, condensedRect, t)!;
      final positioned = isRtl
          ? Rect.fromLTRB(
              width - raw.right,
              raw.top,
              width - raw.left,
              raw.bottom,
            )
          : raw;
      return RDHubDockTileSlot(
        rect: positioned,
        borderRadius: BorderRadiusGeometry.lerp(
          expandedRadius,
          condensedRadius,
          t,
        )!,
      );
    }

    return RDHubDockGeometry(
      progress: t,
      maxExtent: maxExtent,
      minExtent: minExtent,
      currentHeight: currentHeight,
      detailsOpacity: (1.0 - t * _detailsFadeRate).clamp(0.0, 1.0),
      countOpacity: (1.0 - t * _countFadeRate).clamp(0.0, 1.0),
      isCondensed: t >= _condensedThreshold,
      isExpandedWide: isExpandedWide,
      inHand: slot(
        expInHand,
        colInHand,
        BorderRadius.circular(AppShapes.extraLarge),
        colInHandRadius,
      ),
      due: slot(
        expDue,
        colDue,
        AppShapes.gridCell(topStart: true),
        colDueRadius,
      ),
      overdue: slot(
        expOverdue,
        colOverdue,
        AppShapes.gridCell(topEnd: true),
        colOverdueRadius,
      ),
      receivable: slot(
        expReceivable,
        colReceivable,
        AppShapes.gridCell(bottomStart: true),
        colReceivableRadius,
      ),
      settled: slot(
        expSettled,
        colSettled,
        AppShapes.gridCell(bottomEnd: true),
        colSettledRadius,
      ),
    );
  }
}
