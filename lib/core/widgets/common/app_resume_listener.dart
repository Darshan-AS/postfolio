import 'package:flutter/widgets.dart';

/// Invokes [onResume] only when the app truly went to background (`onHide`)
/// and returned (`onShow`) after at least [minAwayDuration].
///
/// Pulling down the notification shade, opening the app switcher, or showing a
/// system permission dialog only makes the app inactive without triggering
/// `onHide`, so brief focus losses never cause redundant refreshes.
class AppResumeListener extends StatefulWidget {
  const AppResumeListener({
    super.key,
    required this.onResume,
    required this.child,
    this.minAwayDuration = const Duration(minutes: 5),
    this.now = DateTime.now,
  });

  final VoidCallback onResume;
  final Widget child;
  final Duration minAwayDuration;
  final DateTime Function() now;

  @override
  State<AppResumeListener> createState() => _AppResumeListenerState();
}

class _AppResumeListenerState extends State<AppResumeListener> {
  late final AppLifecycleListener _listener;
  DateTime? _hiddenAt;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onHide: () {
        _hiddenAt ??= widget.now();
      },
      onShow: () {
        final hiddenAt = _hiddenAt;
        if (hiddenAt == null) return;
        _hiddenAt = null;
        if (widget.now().difference(hiddenAt) >= widget.minAwayDuration) {
          widget.onResume();
        }
      },
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
