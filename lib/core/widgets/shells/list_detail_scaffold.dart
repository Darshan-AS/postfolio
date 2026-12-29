import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';

/// Canonical Material 3 **List-Detail** adaptive template.
///
/// * Below [minTwoPaneWidth] (or above [AppDimensions.largeTextScale]): renders
///   only [listPaneBuilder] (`isTwoPane: false`), leaving route pushes,
///   `EntityHero` flights, and Android predictive back untouched.
/// * At or above [minTwoPaneWidth] (typically `Large+` viewports beside the
///   navigation rail): splits into a proportional master list pane (`42%`,
///   clamped `440–540 dp`) on the left and a live detail workspace on the right
///   inside a `1440 dp` max canvas, respecting vertical foldable hinges when
///   present and isolating scroll ownership via [PrimaryScrollController.none].
///
/// Selection resolution automatically falls back to [fallbackSelectedId] (the
/// first visible item in the list) whenever [selectedId] is null or not present
/// in the current list, avoiding a blank right pane. While [isLoading] is true
/// and no [selectedId] is provided, displays a calm loading indicator instead
/// of flashing an empty state.
class ListDetailScaffold extends StatelessWidget {
  const ListDetailScaffold({
    super.key,
    required this.listPaneBuilder,
    required this.detailPaneBuilder,
    required this.selectedId,
    required this.emptyDetailPlaceholder,
    this.fallbackSelectedId,
    this.isSelectedIdValid = true,
    this.isLoading = false,
    this.minTwoPaneWidth = AppDimensions.minTwoPaneBodyWidth,
  });

  final Widget Function(BuildContext context, bool isTwoPane) listPaneBuilder;
  final Widget Function(BuildContext context, String selectedId)
  detailPaneBuilder;
  final String? selectedId;
  final String? fallbackSelectedId;
  final bool isSelectedIdValid;
  final bool isLoading;
  final Widget emptyDetailPlaceholder;
  final double minTwoPaneWidth;

  static Widget _wrapPane(Widget pane, {required bool outgoing}) {
    return IgnorePointer(
      key: pane.key ?? ObjectKey(pane),
      ignoring: outgoing,
      child: ExcludeFocus(
        excluding: outgoing,
        child: ExcludeSemantics(excluding: outgoing, child: pane),
      ),
    );
  }

  static Widget _expandLayoutBuilder(
    Widget? currentChild,
    List<Widget> previousChildren,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final previous in previousChildren)
          _wrapPane(previous, outgoing: true),
        if (currentChild != null) _wrapPane(currentChild, outgoing: false),
      ],
    );
  }

  /// Resolves a balanced desktop list-pane width (~42% of available body width,
  /// clamped between the width class floor and [AppDimensions.listPaneWidthMax])
  /// so master rows breathe without starving or over-stretching the detail pane.
  static double resolveListPaneWidth({
    required double availableWidth,
    required WindowLayoutData layout,
  }) {
    final effectiveCanvas =
        availableWidth > AppDimensions.maxExpandedCanvasWidth
        ? AppDimensions.maxExpandedCanvasWidth
        : availableWidth;
    return (effectiveCanvas * 0.42).clamp(
      layout.listPaneWidth,
      AppDimensions.listPaneWidthMax,
    );
  }

  @override
  Widget build(BuildContext context) {
    final layout = WindowLayout.of(context);
    final largeText = AppDimensions.isLargeText(context);

    final normalizedSelectedId = (selectedId?.trim().isNotEmpty ?? false)
        ? selectedId!.trim()
        : null;

    // During initial load, honor a deep-linked ?selected=<id> immediately so the
    // detail pane can render its own skeleton instead of flashing empty state.
    final String? effectiveSelectedId;
    if (isLoading) {
      effectiveSelectedId = normalizedSelectedId;
    } else if (normalizedSelectedId != null && isSelectedIdValid) {
      effectiveSelectedId = normalizedSelectedId;
    } else {
      effectiveSelectedId = fallbackSelectedId;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTwoPane = !largeText && constraints.maxWidth >= minTwoPaneWidth;
        if (!isTwoPane) {
          return listPaneBuilder(context, false);
        }

        final isRtl = Directionality.of(context) == TextDirection.rtl;
        final hingeSplit = WindowLayout.resolveLocalHingeSplit(
          hingeBounds: layout.hingeBounds,
          viewportWidth: MediaQuery.sizeOf(context).width,
          localWidth: constraints.maxWidth,
          isRtl: isRtl,
          minStartWidth: 300,
          minEndWidth: 360,
          fallbackGap: layout.paneGap,
        );
        final listWidth =
            hingeSplit?.startWidth ??
            resolveListPaneWidth(
              availableWidth: constraints.maxWidth,
              layout: layout,
            );
        final gap = hingeSplit?.gapWidth ?? layout.paneGap;
        const scrollbarGutter = AppDimensions.paddingMd;
        final innerGap = (gap - scrollbarGutter).clamp(0.0, gap);
        final absorbedGutter = gap - innerGap;
        final margin = layout.pageMargin;

        final scheme = Theme.of(context).colorScheme;
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        final Widget detailChild;
        if (effectiveSelectedId != null) {
          detailChild = KeyedSubtree(
            key: ValueKey<String>('detail:$effectiveSelectedId'),
            child: detailPaneBuilder(context, effectiveSelectedId),
          );
        } else if (isLoading) {
          detailChild = const KeyedSubtree(
            key: ValueKey<String>('loading'),
            child: Center(child: AppLoadingIndicator()),
          );
        } else {
          detailChild = KeyedSubtree(
            key: const ValueKey<String>('empty'),
            child: emptyDetailPlaceholder,
          );
        }

        final Widget detailContent = disableAnimations
            ? detailChild
            : AnimatedSwitcher(
                duration: AppMotion.effectsFastDuration,
                reverseDuration: AppMotion.effectsFastDuration,
                switchInCurve: AppMotion.effectsFastCurve,
                switchOutCurve: AppMotion.effectsFastCurve.flipped,
                layoutBuilder: _expandLayoutBuilder,
                child: detailChild,
              );

        final detailPane = Expanded(
          child: PrimaryScrollController.none(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                top: AppDimensions.paddingSm,
                end: hingeSplit != null ? margin : AppDimensions.paddingNone,
                bottom: AppDimensions.paddingLg,
              ),
              child: Material(
                color: scheme.page,
                shape: AppShapes.rounded(
                  AppShapes.extraLarge,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(
                      alpha: AppDimensions.opacityHairline,
                    ),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: detailContent,
              ),
            ),
          ),
        );

        if (hingeSplit != null) {
          return Padding(
            padding: EdgeInsetsDirectional.only(start: margin),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: (listWidth - margin + absorbedGutter).clamp(
                    280.0,
                    constraints.maxWidth,
                  ),
                  child: listPaneBuilder(context, true),
                ),
                SizedBox(width: innerGap),
                detailPane,
              ],
            ),
          );
        }

        final row = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: listWidth + absorbedGutter,
              child: listPaneBuilder(context, true),
            ),
            SizedBox(width: innerGap),
            detailPane,
          ],
        );

        return AppPageContainer(
          width: AppPageWidth.expanded,
          applyHorizontalPadding: true,
          child: row,
        );
      },
    );
  }
}
