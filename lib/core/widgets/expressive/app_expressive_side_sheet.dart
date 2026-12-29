import 'dart:math' as math;
import 'dart:ui' show SemanticsHitTestBehavior;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';

/// A spring-driven Material 3 Expressive modal side sheet route anchored to the
/// trailing viewport edge (right in LTR, left in RTL), using the exact same
/// [motor] spatial spring physics, velocity-preserving drag handoff, and
/// reduced-motion short-circuit as [AppExpressiveSheetRoute].
class AppExpressiveSideSheetRoute<T> extends PopupRoute<T> {
  AppExpressiveSideSheetRoute({
    required this.builder,
    this.isDismissible = true,
    this.width = AppDimensions.sideSheetWidth,
    this.barrierLabel,
    this.barrierOnTapHint,
    super.settings,
  });

  final WidgetBuilder builder;
  final bool isDismissible;
  final double width;
  final String? barrierOnTapHint;

  static const Motion _enter = MaterialSpringMotion.expressiveSpatialDefault();
  static const Motion _exit = MaterialSpringMotion.standardSpatialFast();

  static const double _overdragResistance = 100;
  static const double _closeVelocity = 0.9;
  static const double _closePosition = 0.5;

  double? _releaseVelocity;
  bool _popped = false;

  @override
  Color? get barrierColor => Colors.black26;

  @override
  bool get barrierDismissible => isDismissible;

  @override
  final String? barrierLabel;

  @override
  Duration get transitionDuration => AppMotion.spatialDuration;

  @override
  Duration get reverseTransitionDuration => AppMotion.spatialFastDuration;

  @override
  Animation<double>? get animation => switch (super.animation) {
    null => null,
    final a => _ClampedSideAnimation(a),
  };

  @override
  AnimationController createAnimationController() {
    return AnimationController.unbounded(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      vsync: navigator!,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) {
    final context = navigator?.context;
    final target = forward ? 1.0 : 0.0;
    if (context != null && MediaQuery.disableAnimationsOf(context)) {
      return _InstantSideSimulation(target);
    }
    final velocity = _releaseVelocity ?? 0;
    _releaseVelocity = null;

    return (forward ? _enter : _exit).createSimulation(
      start: controller?.value ?? 0,
      end: target,
      velocity: -velocity,
    );
  }

  @override
  Widget buildModalBarrier() {
    final scrimColor = barrierColor;
    if (scrimColor != null && scrimColor.a != 0 && !offstage) {
      final color = animation!.drive(
        ColorTween(
          begin: scrimColor.withValues(alpha: 0.0),
          end: scrimColor,
        ).chain(CurveTween(curve: barrierCurve)),
      );

      return AnimatedModalBarrier(
        color: color,
        dismissible: barrierDismissible,
        semanticsLabel: barrierLabel,
        barrierSemanticsDismissible: semanticsDismissible,
        semanticsOnTapHint: barrierOnTapHint,
      );
    }

    return ModalBarrier(
      dismissible: barrierDismissible,
      semanticsLabel: barrierLabel,
      barrierSemanticsDismissible: semanticsDismissible,
      semanticsOnTapHint: barrierOnTapHint,
    );
  }

  @override
  bool didPop(T? result) {
    _popped = true;
    return super.didPop(result);
  }

  void _dragBy(double relativeDelta) {
    if (_popped || !isDismissible) return;
    final ctrl = controller!;

    var delta = relativeDelta;
    if (ctrl.value > 1) {
      final overshoot = ctrl.value - 1;
      delta *= 1 / (1 + overshoot * _overdragResistance);
    }
    ctrl.value -= delta;
  }

  void _endDrag(double relativeVelocity) {
    if (_popped || !isDismissible) return;
    final ctrl = controller!;
    final value = ctrl.value;
    final context = navigator?.context;
    final disableAnimations =
        context != null && MediaQuery.disableAnimationsOf(context);

    if (value > 1) {
      if (disableAnimations) {
        ctrl.value = 1;
        return;
      }
      final overshoot = value - 1;
      final damped = relativeVelocity / (1 + overshoot * _overdragResistance);
      ctrl.animateWith(
        _enter.createSimulation(start: value, end: 1, velocity: -damped),
      );
      return;
    }

    final shouldClose = switch (relativeVelocity) {
      > _closeVelocity => true,
      < -_closeVelocity => false,
      _ => value < _closePosition,
    };

    if (shouldClose) {
      _releaseVelocity = relativeVelocity;
      navigator?.maybePop();
    } else if (disableAnimations) {
      ctrl.value = 1;
    } else {
      ctrl.animateWith(
        _enter.createSimulation(
          start: value,
          end: 1,
          velocity: -relativeVelocity,
        ),
      );
    }
  }

  String _routeLabel(MaterialLocalizations localizations) {
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => '',
      _ => localizations.dialogLabel,
    };
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final localizations = MaterialLocalizations.of(context);
    final routeLabel = _routeLabel(localizations);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final directionSign = isRtl ? -1.0 : 1.0;
    final scheme = Theme.of(context).colorScheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final maxAllowedWidth = (MediaQuery.sizeOf(context).width * 0.85).clamp(
      0.0,
      double.infinity,
    );
    final effectiveWidth = math.min(width, maxAllowedWidth);

    return AnimatedPadding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      duration: disableAnimations
          ? Duration.zero
          : AppMotion.keyboardInsetDuration,
      curve: Curves.decelerate,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AnimatedBuilder(
          animation: controller!,
          builder: (context, child) {
            final raw = controller!.value;
            final dx = !raw.isFinite
                ? 0.0
                : ((1 - raw).abs() < 0.002 ? 0.0 : (1 - raw) * directionSign);
            return FractionalTranslation(
              translation: Offset(dx, 0),
              child: child,
            );
          },
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            label: routeLabel,
            explicitChildNodes: true,
            child: Semantics(
              hitTestBehavior: SemanticsHitTestBehavior.opaque,
              child: GestureDetector(
                excludeFromSemantics: true,
                onHorizontalDragUpdate: isDismissible && effectiveWidth > 0
                    ? (details) => _dragBy(
                        (details.primaryDelta! * directionSign) /
                            effectiveWidth,
                      )
                    : null,
                onHorizontalDragEnd: isDismissible && effectiveWidth > 0
                    ? (details) => _endDrag(
                        (details.velocity.pixelsPerSecond.dx * directionSign) /
                            effectiveWidth,
                      )
                    : null,
                onHorizontalDragCancel: isDismissible && effectiveWidth > 0
                    ? () => _endDrag(0)
                    : null,
                child: SizedBox(
                  width: effectiveWidth,
                  height: double.infinity,
                  child: Material(
                    color: scheme.surfaceContainerLow,
                    surfaceTintColor: Colors.transparent,
                    elevation: 1,
                    clipBehavior: Clip.antiAlias,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadiusDirectional.horizontal(
                        start: Radius.circular(AppShapes.large),
                      ),
                    ),
                    child: SafeArea(
                      left: isRtl,
                      right: !isRtl,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: builder(context),
                      ),
                    ),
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

class _ClampedSideAnimation(@override final Animation<double> parent)
    extends Animation<double>
    with AnimationWithParentMixin<double> {
  @override
  double get value => parent.value.clamp(0.0, 1.0);
}

class _InstantSideSimulation(final double target) extends Simulation {
  @override
  double x(double time) => target;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}
