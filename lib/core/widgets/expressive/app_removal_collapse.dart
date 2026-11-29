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
  bool _collapsing = false;
  bool _notified = false;

  void _notifyOnce() {
    if (_notified) return;
    _notified = true;
    widget.onRemoved?.call();
  }

  @override
  void didUpdateWidget(covariant AppRemovalCollapse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.removing && widget.removing) {
      if (MediaQuery.disableAnimationsOf(context)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _notifyOnce();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.removing ? const SizedBox.shrink() : widget.child;
    }

    return SingleMotionBuilder(
      value: _collapsing ? 0 : 1,
      motion: const MaterialSpringMotion.expressiveSpatialDefault(),
      onAnimationStatusChanged: (status) {
        if (status == AnimationStatus.completed && _collapsing) {
          _notifyOnce();
        }
      },
      builder: (context, slot, child) {
        return ClipRect(
          child: Align(
            alignment: Alignment.center,
            heightFactor: slot < 0 ? 0.0 : slot,
            child: child,
          ),
        );
      },
      child: SingleMotionBuilder(
        value: widget.removing ? 0 : 1,
        motion: const MaterialSpringMotion.standardSpatialFast(),
        onAnimationStatusChanged: (status) {
          if (status == AnimationStatus.completed &&
              widget.removing &&
              !_collapsing) {
            setState(() => _collapsing = true);
          }
        },
        builder: (context, pop, child) {
          final t = pop.clamp(0.0, 1.0);
          return Opacity(
            opacity: t,
            child: Transform.scale(scale: t, child: child),
          );
        },
        child: widget.child,
      ),
    );
  }
}
