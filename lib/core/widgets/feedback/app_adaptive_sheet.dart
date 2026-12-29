import 'dart:ui' show SemanticsHitTestBehavior;

import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_sheet.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_side_sheet.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

/// Semantic role of an adaptive overlay presented via [AppAdaptiveSheet.show].
///
/// Keeping overlays grouped into two intent-driven roles ensures consistent UX
/// across Phone, Tablet, and Desktop without per-screen container branching.
enum AppSheetRole {
  /// Focused modal dialog (`460 dp` max width on Medium+, spring bottom sheet
  /// on Compact phone) — used for Sort, Filter, transactional money/lifecycle
  /// flows, searchable pickers, and informational sheets.
  modal,

  /// Contextual inspector (`380 dp` trailing M3E side sheet with a light scrim
  /// on Expanded+, `460 dp` dialog on Medium, spring bottom sheet on Compact
  /// phone) — keeps the underlying list or passbook visible beside the sheet.
  inspector,
}

/// Presents [builder] as a spring-physics modal bottom sheet on compact screens
/// (`< 600 dp`), a centered `460 dp` dialog on medium screens (`600..839 dp`),
/// and either a centered `460 dp` dialog ([AppSheetRole.modal]) or a trailing
/// M3E modal side sheet ([AppSheetRole.inspector]) on expanded+ screens
/// (`>= 840 dp`).
///
/// Compact non-scrollable sheets use [AppExpressiveSheetRoute]; scrollable
/// sheets (`isScrollable: true`) use [StupidSimpleSheetRoute] for seamless
/// scroll-to-drag dismissal handoff. Both wrap their surface in a Material
/// [BottomSheet] (`enableDrag: false`) so [BottomSheetThemeData] and drag
/// handle styling remain consistent.
abstract final class AppAdaptiveSheet {
  /// Standard maximum viewport height fraction (`78%`) for bounded-list sheets
  /// (pickers, changelogs) when presented as a compact bottom sheet or dialog.
  static const double boundedHeightFraction = 0.78;

  static bool isCompact(BuildContext context) =>
      WindowLayout.widthClassOf(context) == WindowWidthClass.compact;

  static Widget _buildConstrainedContent(
    BuildContext context, {
    required WidgetBuilder builder,
    double? maxHeightFraction,
  }) {
    final child = builder(context);
    if (maxHeightFraction == null) return child;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * maxHeightFraction,
      ),
      child: child,
    );
  }

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isDismissible = true,
    bool isScrollable = false,
    double? maxHeightFraction,
    AppSheetRole role = AppSheetRole.modal,
  }) {
    assert(
      maxHeightFraction == null ||
          (maxHeightFraction > 0 && maxHeightFraction <= 1.0),
      'maxHeightFraction must be in (0.0, 1.0]',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    final widthClass = WindowLayout.widthClassOf(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final localizations = MaterialLocalizations.of(context);

    if (widthClass == WindowWidthClass.compact) {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);

      if (isScrollable) {
        return navigator.push<T>(
          StupidSimpleSheetRoute<T>(
            barrierDismissible: isDismissible,
            draggable: isDismissible,
            barrierLabel: localizations.scrimLabel,
            motion: disableAnimations
                ? const Motion.linear(Duration(milliseconds: 1))
                : const MaterialSpringMotion.expressiveSpatialDefault(),
            child: SafeArea(
              bottom: false,
              child: Builder(
                builder: (ctx) => Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                  ),
                  child: BottomSheet(
                    onClosing: () {},
                    enableDrag: false,
                    showDragHandle: true,
                    builder: (sheetCtx) => _buildConstrainedContent(
                      sheetCtx,
                      builder: builder,
                      maxHeightFraction: maxHeightFraction,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return navigator.push<T>(
        AppExpressiveSheetRoute<T>(
          builder: (sheetCtx) => _buildConstrainedContent(
            sheetCtx,
            builder: builder,
            maxHeightFraction: maxHeightFraction,
          ),
          isDismissible: isDismissible,
          showDragHandle: true,
          barrierLabel: localizations.scrimLabel,
          barrierOnTapHint: localizations.scrimOnTapHint(
            localizations.bottomSheetLabel,
          ),
        ),
      );
    }

    if (role == AppSheetRole.inspector &&
        widthClass >= WindowWidthClass.expanded) {
      return navigator.push<T>(
        AppExpressiveSideSheetRoute<T>(
          builder: builder,
          isDismissible: isDismissible,
          barrierLabel: localizations.scrimLabel,
          barrierOnTapHint: localizations.scrimOnTapHint(
            localizations.dialogLabel,
          ),
        ),
      );
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);

    return navigator.push<T>(
      _AppExpressiveDialogRoute<T>(
        themes: themes,
        barrierDismissible: isDismissible,
        barrierLabel: localizations.modalBarrierDismissLabel,
        barrierColor: Colors.black38,
        disableAnimations: disableAnimations,
        builder: (ctx) => Dialog(
          // Same surface as the bottom sheet, so the content looks the same in both
          // containers. On the default dialog surface a text field's tonal fill is the same
          // colour as the dialog and only its outline shows.
          backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerLow,
          insetAnimationDuration:
              disableAnimations || MediaQuery.disableAnimationsOf(ctx)
              ? Duration.zero
              : AppMotion.keyboardInsetDuration,
          shape: AppShapes.rounded(AppShapes.extraLarge),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppDimensions.dialogMaxWidth,
              maxHeight: maxHeightFraction != null
                  ? MediaQuery.sizeOf(ctx).height * maxHeightFraction
                  : double.infinity,
            ),
            child: builder(ctx),
          ),
        ),
      ),
    );
  }
}

/// Centered modal dialog route with asymmetric M3E motion: subtle spring scale
/// (`0.94 → 1.0`) + fast fade on enter (`350 ms`) and a crisp `150 ms` fade-out
/// on exit, preserving `DialogRoute`'s closed-loop focus trap, `SafeArea`,
/// opaque screen-reader barrier isolation, mid-flight reversal continuity, and
/// reduced-motion instant bypass.
class _AppExpressiveDialogRoute<T> extends RawDialogRoute<T> {
  _AppExpressiveDialogRoute({
    required CapturedThemes themes,
    required WidgetBuilder builder,
    required super.barrierDismissible,
    required super.barrierLabel,
    required super.barrierColor,
    required bool disableAnimations,
  }) : _disableAnimations = disableAnimations,
       super(
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         pageBuilder: (context, animation, secondaryAnimation) => Semantics(
           hitTestBehavior: SemanticsHitTestBehavior.opaque,
           child: SafeArea(child: themes.wrap(Builder(builder: builder))),
         ),
         transitionDuration: disableAnimations
             ? Duration.zero
             : AppMotion.spatialFastDuration,
       );

  final bool _disableAnimations;

  static final Animatable<double> _scaleTween = Tween<double>(
    begin: AppMotion.dialogScaleFrom,
    end: 1.0,
  );

  CurvedAnimation? _fadeAnimation;
  CurvedAnimation? _scaleCurveAnimation;
  Animation<double>? _scaleAnimation;

  bool get _isReducedMotion {
    if (_disableAnimations) return true;
    final ctx = navigator?.context;
    return ctx != null && MediaQuery.disableAnimationsOf(ctx);
  }

  @override
  Duration get reverseTransitionDuration =>
      _isReducedMotion ? Duration.zero : AppMotion.effectsFastDuration;

  void _ensureAnimations(Animation<double> animation) {
    if (_fadeAnimation?.parent == animation) return;
    _fadeAnimation?.dispose();
    _scaleCurveAnimation?.dispose();
    _fadeAnimation = CurvedAnimation(
      parent: animation,
      curve: AppMotion.effectsFastCurve,
      reverseCurve: AppMotion.effectsFastCurve.flipped,
    );
    _scaleCurveAnimation = CurvedAnimation(
      parent: animation,
      curve: AppMotion.spatialFastCurve,
      reverseCurve: AppMotion.effectsFastCurve.flipped,
    );
    _scaleAnimation = _scaleCurveAnimation!.drive(_scaleTween);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (_disableAnimations || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    _ensureAnimations(animation);
    return FadeTransition(
      opacity: _fadeAnimation!,
      child: ScaleTransition(scale: _scaleAnimation!, child: child),
    );
  }

  @override
  void dispose() {
    _fadeAnimation?.dispose();
    _scaleCurveAnimation?.dispose();
    super.dispose();
  }
}
