import 'dart:ui' show SemanticsHitTestBehavior;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:postfolio/core/theme/app_motion.dart';

/// A spring-driven modal bottom sheet route (ported from BunPod's
/// `ExpressiveSheetRoute`), using Material 3 Expressive spatial springs with
/// velocity-preserving drag handoff and overdrag resistance.
///
/// The sheet surface is wrapped in a Material [BottomSheet] (`enableDrag: false`)
/// so [BottomSheetThemeData] (surface color, shape, drag handle) and widget tests
/// querying `BottomSheet` remain consistent across the app.
class AppExpressiveSheetRoute<T> extends PopupRoute<T> {
  AppExpressiveSheetRoute({
    required this.builder,
    this.isDismissible = true,
    this.showDragHandle = true,
    this.barrierLabel,
    this.barrierOnTapHint,
    super.settings,
  });

  final WidgetBuilder builder;
  final bool isDismissible;
  final bool showDragHandle;
  final String? barrierOnTapHint;

  static const Motion _enter = MaterialSpringMotion.expressiveSpatialDefault();
  static const Motion _exit = MaterialSpringMotion.standardSpatialFast();

  static const double _overdragResistance = 100;
  static const double _closeVelocity = 0.9;
  static const double _closePosition = 0.5;

  double? _releaseVelocity;
  bool _popped = false;

  @override
  Color? get barrierColor => Colors.black54;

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
    final a => _ClampedAnimation(a),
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
      return _InstantSimulation(target);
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

    if (value > 1) {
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
    final routeLabel = _routeLabel(MaterialLocalizations.of(context));

    return SafeArea(
      bottom: false,
      child: AnimatedPadding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        duration: AppMotion.keyboardInsetDuration,
        curve: Curves.decelerate,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: controller!,
            builder: (context, child) {
              final raw = controller!.value;
              final dy = !raw.isFinite
                  ? 0.0
                  : ((1 - raw).abs() < 0.002 ? 0.0 : 1 - raw);
              return FractionalTranslation(
                translation: Offset(0, dy),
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
                child: Builder(
                  builder: (ctx) {
                    double height() => ctx.size?.height ?? 1;

                    return GestureDetector(
                      excludeFromSemantics: true,
                      onVerticalDragUpdate: isDismissible
                          ? (details) =>
                                _dragBy(details.primaryDelta! / height())
                          : null,
                      onVerticalDragEnd: isDismissible
                          ? (details) => _endDrag(
                              details.velocity.pixelsPerSecond.dy / height(),
                            )
                          : null,
                      onVerticalDragCancel: isDismissible
                          ? () => _endDrag(0)
                          : null,
                      child: BottomSheet(
                        onClosing: () {},
                        enableDrag: false,
                        showDragHandle: showDragHandle,
                        builder: builder,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClampedAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ClampedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.value.clamp(0.0, 1.0);
}

class _InstantSimulation extends Simulation {
  _InstantSimulation(this.target);

  final double target;

  @override
  double x(double time) => target;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}
