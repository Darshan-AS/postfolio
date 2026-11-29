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
ScrollController useTabScrollController(
  int branchIndex, {
  VoidCallback? onScrollToTop,
}) {
  final context = useContext();
  final controller = useScrollController();
  final notifier = TabScrollScope.maybeOf(context);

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
              duration: AppMotion.spatialFastDuration,
              curve: AppMotion.spatialFastCurve,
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
