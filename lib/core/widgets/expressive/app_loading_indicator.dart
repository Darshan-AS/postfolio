import 'package:material_3_expressive/components/progress_indicators/m3e_progress_indicators.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// The Material 3 Expressive loading indicator backed by official `material_ui`
/// [LoadingIndicator] / [LoadingIndicator.contained]: a shape that morphs while it turns.
///
/// Use it for waits of unknown length (the role `CircularProgressIndicator` had). For
/// progress with a known fraction use [AppLinearProgress].
class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({
    super.key,
    this.size = defaultSize,
    this.contained = false,
    this.color,
  });

  /// Sized to sit where a 24dp icon would: app bar actions, inside a button.
  const AppLoadingIndicator.inline({super.key, this.color})
    : size = inlineSize,
      contained = false;

  static const double defaultSize = 48;

  /// The smallest size the Expressive spec allows.
  static const double inlineSize = 24;

  /// Outer size in dp; values under [inlineSize] are raised to it.
  final double size;

  /// Draws the indicator on a tonal disc, for use over busy content.
  final bool contained;

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveSize = size < inlineSize ? inlineSize : size;
    final constraints = BoxConstraints.tightFor(
      width: effectiveSize,
      height: effectiveSize,
    );
    if (contained) {
      return LoadingIndicator.contained(
        color: color,
        constraints: constraints,
        semanticsLabel: t.common.loading,
      );
    }
    return LoadingIndicator(
      color: color,
      constraints: constraints,
      semanticsLabel: t.common.loading,
    );
  }
}

/// A linear progress bar for a known fraction ([value] in 0..1), or an indeterminate one
/// when [value] is null.
///
/// Uses official `material_ui` [LinearProgressIndicator] (`year2023: false`, M3E flat track
/// with rounded caps, track gap, and stop indicator) by default. Set [wavy] to `true` only
/// for active in-progress waits (automatically falling back to the flat track when reduced
/// motion is enabled). Keep the flat track for static measures (allocations, completed
/// shares) so screens come to rest.
class AppLinearProgress extends StatelessWidget {
  const AppLinearProgress({
    super.key,
    required this.value,
    this.wavy = false,
    this.color,
    this.trackColor,
    this.semanticsLabel,
  });

  final double? value;
  final bool wavy;
  final Color? color;
  final Color? trackColor;
  final String? semanticsLabel;

  Widget _buildIndicator(double? currentValue, {required bool disableMotion}) {
    if (wavy && !disableMotion) {
      return M3EProgressIndicator.linearWavy(
        value: currentValue,
        color: color,
        trackColor: trackColor,
        semanticsLabel: semanticsLabel,
      );
    }
    return LinearProgressIndicator(
      value: currentValue,
      color: color,
      backgroundColor: trackColor,
      stopIndicatorColor: color,
      semanticsLabel: semanticsLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final clamped = value?.clamp(0.0, 1.0);
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    if (clamped == null || disableMotion) {
      return _buildIndicator(clamped, disableMotion: disableMotion);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: clamped),
      duration: AppMotion.effectsSlowDuration,
      curve: AppMotion.effectsSlowCurve,
      builder: (context, animatedValue, _) =>
          _buildIndicator(animatedValue, disableMotion: false),
    );
  }
}
