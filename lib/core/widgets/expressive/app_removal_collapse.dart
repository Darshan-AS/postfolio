import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

/// Two-beat expressive removal for a row in a list (adapted from BunPod's
/// `RemovalCollapse`): shrinks/fades in place, then closes its slot on an
/// expressive spatial spring before invoking [onRemoved].
///
/// Respects [MediaQuery.disableAnimationsOf] by firing [onRemoved] immediately
/// without playing motion.
class AppRemovalCollapse extends StatefulWidget {
  const AppRemovalCollapse({
    super.key,
    required this.removing,
    required this.onRemoved,
    required this.child,
  });

  final bool removing;
  final VoidCallback? onRemoved;
  final Widget child;

  @override
  State<AppRemovalCollapse> createState() => _AppRemovalCollapseState();
}

class _AppRemovalCollapseState extends State<AppRemovalCollapse> {
  static const Object _afterPop = Object();

  static final _popTrack = Track<double>(
    MotionConverter.single,
    initial: 0.0,
    motion: const MaterialSpringMotion.standardSpatialFast(),
    debugLabel: 'removalPop',
  );

  static final _collapseTrack = Track<double>(
    MotionConverter.single,
    initial: 0.0,
    motion: const MaterialSpringMotion.expressiveSpatialDefault(),
    debugLabel: 'removalCollapse',
  );

  static final List<TrackAnimation> _removingAnimations = [
    _popTrack(const [TrackStep.to(1.0), TrackStep.sync(token: _afterPop)]),
    _collapseTrack(const [TrackStep.sync(token: _afterPop), TrackStep.to(1.0)]),
  ];

  static final List<TrackAnimation> _idleAnimations = [
    _popTrack(const [TrackStep.to(0.0)]),
    _collapseTrack(const [TrackStep.to(0.0)]),
  ];

  bool _notified = false;
  bool _postFrameScheduled = false;

  void _notifyOnce() {
    if (_notified) return;
    _notified = true;
    widget.onRemoved?.call();
  }

  void _scheduleImmediateRemovalIfNeeded() {
    if (!widget.removing || _notified || _postFrameScheduled) return;
    if (!MediaQuery.disableAnimationsOf(context)) return;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (mounted && widget.removing) _notifyOnce();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleImmediateRemovalIfNeeded();
  }

  @override
  void didUpdateWidget(covariant AppRemovalCollapse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.removing) {
      _notified = false;
      return;
    }
    _scheduleImmediateRemovalIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.removing ? const SizedBox.shrink() : widget.child;
    }

    return TrackBuilder(
      animations: widget.removing ? _removingAnimations : _idleAnimations,
      onAnimationStatusChanged: (status) {
        if (status == AnimationStatus.completed && widget.removing) {
          _notifyOnce();
        }
      },
      builder: (context, values, child) {
        final pop = (1.0 - values(_popTrack)).clamp(0.0, 1.0);
        final slot = (1.0 - values(_collapseTrack)).clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: Alignment.center,
            heightFactor: slot,
            child: Opacity(
              opacity: pop,
              child: Transform.scale(scale: pop, child: child),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
