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

/// Pure, deterministic geometry for the Monthly Hub's scroll-morphing dock.
///
/// * Narrow / tablet (`< AppDimensions.breakpointExpanded`):
///   Expanded (`progress = 0`) = Hero `In hand` card + connected `Custody` strip (`Cash bag`
///   & `In bank` + `Move ›`) over the 2×2 M3E cluster.
///   Condensed (`progress = 1`) = **2-Row Micro-Dock**:
///   Row 1 (`In hand` | `Cash bag & In bank ›` | `🔍` Search & filters) over
///   Row 2 (`Due` | `Overdue` | `Receivable` | `Settled`).
/// * Wide desktop (`>= AppDimensions.breakpointExpanded`):
///   Expanded (`progress = 0`) = Bento (`In hand` over `Custody` flex 5 beside 2×2 cluster flex 7).
///   Condensed (`progress = 1`) = single 1-Row 7-Tile horizontal M3E dock.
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

  /// Smooth collapse factor (`1.0 → 0.0` over `t ∈ [0.0, 0.40]`) for secondary details
  /// (cluster captions, settled progress bar, count badges, `Move` pill label). Reaches `0.0`
  /// well before tiles reach condensed height so nothing ever clips or overflows.
  final double detailsFactor;

  /// Smooth opacity (`1.0 → 0.0` over `t ∈ [0.0, 0.28]`) so secondary details fade out
  /// slightly ahead of their height/width collapse.
  final double detailsOpacity;

  /// Tile-internal morph progress (`0.0 → 1.0` over Phase 1 `t ∈ [0.0, 0.50]`), synchronized
  /// with each tile's height/width compaction so internal typography and padding finish
  /// settling at the exact frame the tile reaches its condensed `52dp` height.
  final double tileMorph;

  /// Smooth reveal factor (`0.0 → 1.0` over Phase 2 `t ∈ [0.50, 1.0]`) for the trailing
  /// condensed `🔍` Search & filters toggle tile once Row 1 opens space for it.
  final double searchActionReveal;

  final bool isExpandedWide;
  final RDHubDockTileSlot inHand;
  final RDHubDockTileSlot custody;
  final RDHubDockTileSlot searchAction;
  final RDHubDockTileSlot due;
  final RDHubDockTileSlot overdue;
  final RDHubDockTileSlot receivable;
  final RDHubDockTileSlot settled;

  const RDHubDockGeometry({
    required this.progress,
    required this.maxExtent,
    required this.minExtent,
    required this.currentHeight,
    required this.detailsFactor,
    required this.detailsOpacity,
    required this.tileMorph,
    required this.searchActionReveal,
    required this.isExpandedWide,
    required this.inHand,
    required this.custody,
    required this.searchAction,
    required this.due,
    required this.overdue,
    required this.receivable,
    required this.settled,
  });

  static const double _baseInHandHeight = 82.0;
  static const double _baseCustodyHeight = 58.0;
  static const double _baseClusterCellHeight = 104.0;
  static const double _baseCondensedRow1Height = 52.0;
  static const double _baseCondensedRow2Height = 52.0;
  static const double _baseWideCondensedHeight = 52.0;
  static const double _expandedHeroFlexFraction = 5 / 12;
  static const double _condensedInHandFraction = 0.35;
  static const double _wideCondensedInHandFraction = 0.14;
  static const double _wideCondensedCustodyFraction = 0.25;
  static const double _detailsCollapseEnd = 0.40;
  static const double _detailsFadeEnd = 0.28;
  static const double _alignPhaseEnd = 0.50;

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

    final inHandH = (_baseInHandHeight * scale).ceilToDouble();
    final custodyH = (_baseCustodyHeight * scale).ceilToDouble();
    final row1H = (_baseCondensedRow1Height * scale).ceilToDouble();
    final row2H = (_baseCondensedRow2Height * scale).ceilToDouble();
    return (
      maxExtent:
          topPad +
          inHandH +
          gap +
          custodyH +
          AppDimensions.paddingSm +
          cellH * 2 +
          gap +
          bottomPad,
      minExtent: AppDimensions.paddingXs + row1H + gap + row2H + bottomPad,
    );
  }

  /// Computes all interpolated tile slots for [width], [textScale], and scroll [progress].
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
    late final Rect expCustody;
    late final Rect expDue;
    late final Rect expOverdue;
    late final Rect expReceivable;
    late final Rect expSettled;

    late final Rect colInHand;
    late final Rect colCustody;
    late final Rect colSearch;
    late final Rect colDue;
    late final Rect colOverdue;
    late final Rect colReceivable;
    late final Rect colSettled;

    late final Rect alignedCustody;
    late final Rect alignedDue;
    late final Rect alignedOverdue;
    late final Rect alignedReceivable;
    late final Rect alignedSettled;

    late final BorderRadiusGeometry colInHandRadius;
    late final BorderRadiusGeometry colCustodyRadius;
    late final BorderRadiusGeometry colSearchRadius;
    late final BorderRadiusGeometry colDueRadius;
    late final BorderRadiusGeometry colOverdueRadius;
    late final BorderRadiusGeometry colReceivableRadius;
    late final BorderRadiusGeometry colSettledRadius;

    const heroOuterR = Radius.circular(AppShapes.extraLarge);
    const outerR = Radius.circular(AppShapes.large);
    const innerR = Radius.circular(AppShapes.groupInner);

    const expInHandRadius = BorderRadiusDirectional.vertical(
      top: heroOuterR,
      bottom: innerR,
    );
    const expCustodyRadius = BorderRadiusDirectional.vertical(
      top: innerR,
      bottom: heroOuterR,
    );

    if (isExpandedWide) {
      final sectionGap = AppDimensions.paddingSm;
      final heroW = ((innerW - sectionGap) * _expandedHeroFlexFraction)
          .floorToDouble()
          .clamp(0.0, double.infinity);
      final clusterLeft = margin + heroW + sectionGap;
      final clusterW = (innerW - heroW - sectionGap).clamp(
        0.0,
        double.infinity,
      );
      final halfClusterW = ((clusterW - gap) / 2).floorToDouble().clamp(
        0.0,
        double.infinity,
      );
      final rightClusterW = (clusterW - halfClusterW - gap).clamp(
        0.0,
        double.infinity,
      );

      expInHand = Rect.fromLTWH(margin, topPad, heroW, cellH);
      expCustody = Rect.fromLTWH(margin, topPad + cellH + gap, heroW, cellH);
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
      final colSearchW = AppDimensions.actionButtonSize.clamp(0.0, innerW);
      final availW = (innerW - colSearchW - gap * 6).clamp(
        0.0,
        double.infinity,
      );
      final colInHandW = (availW * _wideCondensedInHandFraction)
          .floorToDouble()
          .clamp(0.0, double.infinity);
      final colCustodyW = (availW * _wideCondensedCustodyFraction)
          .floorToDouble()
          .clamp(0.0, double.infinity);
      final clusterAvailW = (availW - colInHandW - colCustodyW).clamp(
        0.0,
        double.infinity,
      );
      final colCellW = (clusterAvailW / 4).floorToDouble().clamp(
        0.0,
        double.infinity,
      );
      final colLastW = (clusterAvailW - colCellW * 3).clamp(
        0.0,
        double.infinity,
      );

      final custodyX = margin + colInHandW + gap;
      final dueX = custodyX + colCustodyW + gap;
      final overdueX = dueX + colCellW + gap;
      final recvX = overdueX + colCellW + gap;
      final settledX = recvX + colCellW + gap;
      final searchX = settledX + colLastW + gap;

      colInHand = Rect.fromLTWH(margin, colY, colInHandW, colH);
      colCustody = Rect.fromLTWH(custodyX, colY, colCustodyW, colH);
      colDue = Rect.fromLTWH(dueX, colY, colCellW, colH);
      colOverdue = Rect.fromLTWH(overdueX, colY, colCellW, colH);
      colReceivable = Rect.fromLTWH(recvX, colY, colCellW, colH);
      colSettled = Rect.fromLTWH(settledX, colY, colLastW, colH);
      colSearch = Rect.fromLTWH(searchX, colY, colSearchW, colH);

      final row2Offset = Offset(0, colH + gap);
      alignedCustody = colCustody.shift(row2Offset);
      alignedDue = colDue;
      alignedOverdue = colOverdue;
      alignedReceivable = colReceivable.shift(row2Offset);
      alignedSettled = colSettled.shift(row2Offset);

      colInHandRadius = const BorderRadiusDirectional.horizontal(
        start: outerR,
        end: innerR,
      );
      colCustodyRadius = const BorderRadiusDirectional.all(innerR);
      colDueRadius = const BorderRadiusDirectional.all(innerR);
      colOverdueRadius = const BorderRadiusDirectional.all(innerR);
      colReceivableRadius = const BorderRadiusDirectional.all(innerR);
      colSettledRadius = const BorderRadiusDirectional.all(innerR);
      colSearchRadius = const BorderRadiusDirectional.horizontal(
        start: innerR,
        end: outerR,
      );
    } else {
      final inHandH = (_baseInHandHeight * scale).ceilToDouble();
      final custodyH = (_baseCustodyHeight * scale).ceilToDouble();
      final custodyTop = topPad + inHandH + gap;
      final clusterTop = custodyTop + custodyH + AppDimensions.paddingSm;
      final halfW = ((innerW - gap) / 2).floorToDouble().clamp(
        0.0,
        double.infinity,
      );
      final rightW = (innerW - halfW - gap).clamp(0.0, double.infinity);

      expInHand = Rect.fromLTWH(margin, topPad, innerW, inHandH);
      expCustody = Rect.fromLTWH(margin, custodyTop, innerW, custodyH);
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

      // 2-Row Micro-Dock:
      // Row 1 = In hand | Custody (Cash bag & In bank ›) | Search toggle (48dp)
      // Row 2 = 1x4 connected cluster (Due | Overdue | Receivable | Settled)
      final row1Y = AppDimensions.paddingXs;
      final row1H = (_baseCondensedRow1Height * scale).ceilToDouble();
      final row2Y = row1Y + row1H + gap;
      final row2H = (_baseCondensedRow2Height * scale).ceilToDouble();

      final colSearchW = AppDimensions.actionButtonSize.clamp(0.0, innerW);
      final row1MoneyW = (innerW - colSearchW - gap * 2).clamp(
        0.0,
        double.infinity,
      );
      final colInHandW = (row1MoneyW * _condensedInHandFraction)
          .floorToDouble()
          .clamp(0.0, double.infinity);
      final colCustodyW = (row1MoneyW - colInHandW).clamp(0.0, double.infinity);

      final custodyX = margin + colInHandW + gap;
      final searchX = custodyX + colCustodyW + gap;

      final quarterW = ((innerW - gap * 3) / 4).floorToDouble().clamp(
        0.0,
        double.infinity,
      );
      final lastW = (innerW - quarterW * 3 - gap * 3).clamp(
        0.0,
        double.infinity,
      );

      colInHand = Rect.fromLTWH(margin, row1Y, colInHandW, row1H);
      colCustody = Rect.fromLTWH(custodyX, row1Y, colCustodyW, row1H);
      colSearch = Rect.fromLTWH(searchX, row1Y, colSearchW, row1H);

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

      // Phase 1 midpoint keeps vertical stacking intact (inHand -> custody ->
      // due/overdue -> receivable/settled) while aligning every tile to its final
      // condensed horizontal column so Phase 2 glides straight up with zero overlap.
      final row1Step = Offset(0, row1H + gap);
      final row3Shift = Offset(0, row1H + gap + row2H + gap);
      alignedCustody = colCustody.shift(row1Step);
      alignedDue = colDue.shift(row1Step);
      alignedOverdue = colOverdue.shift(row1Step);
      alignedReceivable = colReceivable.shift(row3Shift);
      alignedSettled = colSettled.shift(row3Shift);

      colInHandRadius = const BorderRadiusDirectional.only(
        topStart: outerR,
        topEnd: innerR,
        bottomStart: innerR,
        bottomEnd: innerR,
      );
      colCustodyRadius = const BorderRadiusDirectional.all(innerR);
      colSearchRadius = const BorderRadiusDirectional.only(
        topStart: innerR,
        topEnd: outerR,
        bottomStart: innerR,
        bottomEnd: innerR,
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

    final rawAlign = (t / _alignPhaseEnd).clamp(0.0, 1.0);
    // Smooth ease-out horizontal & height compaction; blended with linear so vertical
    // velocity flows into Phase 2 without a sharp stop-and-go corner.
    final tAlign =
        0.35 * rawAlign + 0.65 * Curves.easeOutCubic.transform(rawAlign);
    final rawRise = ((t - _alignPhaseEnd) / (1.0 - _alignPhaseEnd)).clamp(
      0.0,
      1.0,
    );
    final tRise = Curves.easeOutCubic.transform(rawRise);

    Rect mirrorIfRtl(Rect raw) => isRtl
        ? Rect.fromLTRB(
            width - raw.right,
            raw.top,
            width - raw.left,
            raw.bottom,
          )
        : raw;

    RDHubDockTileSlot slot(
      Rect expandedRect,
      Rect alignedRect,
      Rect condensedRect,
      BorderRadiusGeometry expandedRadius,
      BorderRadiusGeometry condensedRadius,
    ) {
      final raw = t <= _alignPhaseEnd
          ? Rect.lerp(expandedRect, alignedRect, tAlign)!
          : Rect.lerp(alignedRect, condensedRect, tRise)!;
      return RDHubDockTileSlot(
        rect: mirrorIfRtl(raw),
        borderRadius: BorderRadiusGeometry.lerp(
          expandedRadius,
          condensedRadius,
          t,
        )!,
      );
    }

    final detailsFactor = (1.0 - t / _detailsCollapseEnd).clamp(0.0, 1.0);
    final detailsOpacity = (1.0 - t / _detailsFadeEnd).clamp(0.0, 1.0);

    return RDHubDockGeometry(
      progress: t,
      maxExtent: maxExtent,
      minExtent: minExtent,
      currentHeight: currentHeight,
      detailsFactor: detailsFactor,
      detailsOpacity: detailsOpacity,
      tileMorph: tAlign,
      searchActionReveal: tRise,
      isExpandedWide: isExpandedWide,
      inHand: slot(
        expInHand,
        colInHand,
        colInHand,
        expInHandRadius,
        colInHandRadius,
      ),
      custody: slot(
        expCustody,
        alignedCustody,
        colCustody,
        expCustodyRadius,
        colCustodyRadius,
      ),
      searchAction: RDHubDockTileSlot(
        rect: mirrorIfRtl(colSearch),
        borderRadius: colSearchRadius,
      ),
      due: slot(
        expDue,
        alignedDue,
        colDue,
        AppShapes.gridCell(topStart: true),
        colDueRadius,
      ),
      overdue: slot(
        expOverdue,
        alignedOverdue,
        colOverdue,
        AppShapes.gridCell(topEnd: true),
        colOverdueRadius,
      ),
      receivable: slot(
        expReceivable,
        alignedReceivable,
        colReceivable,
        AppShapes.gridCell(bottomStart: true),
        colReceivableRadius,
      ),
      settled: slot(
        expSettled,
        alignedSettled,
        colSettled,
        AppShapes.gridCell(bottomEnd: true),
        colSettledRadius,
      ),
    );
  }
}
