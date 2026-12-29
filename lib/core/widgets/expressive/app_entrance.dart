import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:postfolio/core/theme/app_motion.dart';

/// Expressive spring-driven entrance wrapper built on `motor 2.0.0`'s single-ticker
/// [TrackBuilder].
///
/// Replaces ad-hoc fade/slide/scale animations with true Material 3 Expressive spring
/// physics while centralizing [MediaQuery.disableAnimationsOf] short-circuiting so
/// reduced-motion contexts render [child] directly with zero tickers.
///
/// Keep [delay], [slideY], and [scaleFrom] stable across rebuilds for a mounted slot;
/// changing entrance parameters after mount replays the entrance track.
class AppEntrance extends StatelessWidget {
  const AppEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.slideY = AppMotion.slideDistance,
    this.scaleFrom = 1.0,
    this.opacityMotion = const MaterialSpringMotion.expressiveEffectsDefault(),
    this.spatialMotion = const MaterialSpringMotion.expressiveSpatialFast(),
  });

  /// Fade-only entrance with no vertical or scale displacement.
  const AppEntrance.fade({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.opacityMotion = const MaterialSpringMotion.expressiveEffectsDefault(),
  }) : slideY = 0.0,
       scaleFrom = 1.0,
       spatialMotion = const MaterialSpringMotion.expressiveSpatialFast();

  /// Gentle fade + scale entrance for centered state illustrations and empty/error views.
  const AppEntrance.scale({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.scaleFrom = AppMotion.entranceScaleFrom,
    this.opacityMotion = const MaterialSpringMotion.expressiveEffectsSlow(),
    this.spatialMotion = const MaterialSpringMotion.expressiveSpatialDefault(),
  }) : slideY = 0.0;

  final Widget child;
  final Duration delay;
  final double slideY;
  final double scaleFrom;
  final Motion opacityMotion;
  final Motion spatialMotion;

  static final _opacityTrack = Track<double>(
    MotionConverter.single,
    initial: 0.0,
    debugLabel: 'entranceOpacity',
  );
  static final _slideYTrack = Track<double>(
    MotionConverter.single,
    initial: 0.0,
    debugLabel: 'entranceSlideY',
  );
  static final _scaleTrack = Track<double>(
    MotionConverter.single,
    initial: 1.0,
    debugLabel: 'entranceScale',
  );

  @override
  Widget build(BuildContext context) {
    assert(!delay.isNegative, 'AppEntrance delay must be non-negative');
    if (MediaQuery.disableAnimationsOf(context)) return child;

    final hasSlide = slideY != 0.0;
    final hasScale = scaleFrom != 1.0;

    return TrackBuilder(
      animations: [
        _opacityTrack(
          [TrackStep.to(1.0, motion: opacityMotion)],
          from: 0.0,
          delay: delay,
        ),
        if (hasSlide)
          _slideYTrack(
            [TrackStep.to(0.0, motion: spatialMotion)],
            from: slideY,
            delay: delay,
          ),
        if (hasScale)
          _scaleTrack(
            [TrackStep.to(1.0, motion: spatialMotion)],
            from: scaleFrom,
            delay: delay,
          ),
      ],
      builder: (context, values, child) {
        final opacity = values(_opacityTrack).clamp(0.0, 1.0);
        Widget result = Opacity(opacity: opacity, child: child);
        if (hasScale) {
          result = Transform.scale(scale: values(_scaleTrack), child: result);
        }
        if (hasSlide) {
          result = Transform.translate(
            offset: Offset(0, values(_slideYTrack)),
            child: result,
          );
        }
        return result;
      },
      child: child,
    );
  }
}
