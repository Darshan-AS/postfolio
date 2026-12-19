import 'dart:async';

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_motion.dart';

/// Coordinates tab-reselect scroll-to-top signals across the 4 shell branches
/// while keeping each tab's vertical scrollable wired to [PrimaryScrollController]
/// (preserving iOS status-bar tap-to-scroll).
class TabReselectNotifier extends ChangeNotifier {
  int? _lastReselectedBranch;
  int _generation = 0;

  int? get lastReselectedBranch => _lastReselectedBranch;
  int get generation => _generation;

  void notifyReselect(int branchIndex) {
    _lastReselectedBranch = branchIndex;
    _generation++;
    notifyListeners();
  }
}

class TabScrollScope extends InheritedWidget {
  const TabScrollScope({
    super.key,
    required this.notifier,
    required super.child,
  });

  final TabReselectNotifier notifier;

  static TabReselectNotifier? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabScrollScope>()?.notifier;

  @override
  bool updateShouldNotify(TabScrollScope oldWidget) =>
      notifier != oldWidget.notifier;
}

/// Returns a [ScrollController] that smoothly scrolls to top whenever
/// [branchIndex] is reselected in [MainShellScaffold] and optionally triggers
/// [onScrollToTop] (e.g. to re-expand an `AppExtendedFab`).
///
/// When [resetOn] changes after mount (for example, when search, filter, or sort
/// criteria change), the controller jumps back to `0` so the user lands at the top
/// of the new result set while data mutations that leave [resetOn] unchanged keep
/// the current scroll offset intact.
ScrollController useTabScrollController(
  int branchIndex, {
  VoidCallback? onScrollToTop,
  Object? resetOn,
}) {
  final context = useContext();
  final controller = useScrollController();
  final notifier = TabScrollScope.maybeOf(context);
  final previousResetOn = useRef(resetOn);

  useEffect(() {
    if (previousResetOn.value == resetOn) return null;
    previousResetOn.value = resetOn;
    if (controller.hasClients && controller.offset > 0) {
      controller.jumpTo(0);
    }
    onScrollToTop?.call();
    return null;
  }, [resetOn, controller]);

  useEffect(() {
    if (notifier == null) return null;
    void listener() {
      if (notifier.lastReselectedBranch != branchIndex) return;
      if (controller.hasClients && controller.offset > 0) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        if (disableAnimations) {
          controller.jumpTo(0);
        } else {
          unawaited(
            controller.animateTo(
              0,
              // Critically damped M3E curve so scroll-to-top never overshoots past 0.0.
              duration: AppMotion.effectsSlowDuration,
              curve: AppMotion.effectsSlowCurve,
            ),
          );
        }
      }
      onScrollToTop?.call();
    }

    notifier.addListener(listener);
    return () => notifier.removeListener(listener);
  }, [notifier, branchIndex, controller]);

  return controller;
}
