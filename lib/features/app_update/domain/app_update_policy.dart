import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_update_policy.freezed.dart';

/// Minimum Google Play `inAppUpdatePriority` (0–5) that triggers an immediate
/// blocking update instead of a background flexible download.
const int kImmediateUpdatePriorityThreshold = 4;

/// Minimum wait before re-prompting a user for a flexible update after the
/// Play Store sheet was shown (e.g., if the user tapped "No thanks").
const Duration kDefaultUpdatePromptCooldown = Duration(hours: 24);

/// Pure, platform-neutral snapshot of the state reported by Google Play's
/// AppUpdateManager.
@freezed
sealed class PlayUpdateSnapshot with _$PlayUpdateSnapshot {
  const factory PlayUpdateSnapshot({
    required bool updateAvailable,
    required bool immediateAllowed,
    required bool flexibleAllowed,
    @Default(0) int priority,
    int? availableVersionCode,
    @Default(false) bool downloadedReadyToInstall,
    @Default(false) bool developerTriggeredInProgress,
  }) = _PlayUpdateSnapshot;
}

/// Decision produced by [decidePlayUpdate] for the controller to execute.
enum AppUpdateAction {
  none,
  resumeImmediate,
  completeFlexible,
  startImmediate,
  startFlexible,
}

/// Pure policy deciding how Postfolio should respond to a [PlayUpdateSnapshot].
///
/// Precedence:
/// 1. If a flexible download already finished, surface the restart prompt
///    regardless of cooldown.
/// 2. If an immediate update was interrupted mid-flow, resume it immediately.
/// 3. If a high-priority update (`priority >= 4`) is available and immediate
///    updates are allowed, start an immediate update regardless of cooldown.
/// 4. If a standard update is available and flexible updates are allowed, start
///    a flexible update when outside [promptCooldown].
AppUpdateAction decidePlayUpdate({
  required PlayUpdateSnapshot snapshot,
  required DateTime now,
  DateTime? lastPromptedAt,
  Duration promptCooldown = kDefaultUpdatePromptCooldown,
}) {
  if (snapshot.downloadedReadyToInstall) {
    return AppUpdateAction.completeFlexible;
  }

  if (snapshot.developerTriggeredInProgress && snapshot.immediateAllowed) {
    return AppUpdateAction.resumeImmediate;
  }

  if (!snapshot.updateAvailable) {
    return AppUpdateAction.none;
  }

  if (snapshot.immediateAllowed &&
      snapshot.priority >= kImmediateUpdatePriorityThreshold) {
    return AppUpdateAction.startImmediate;
  }

  if (snapshot.flexibleAllowed) {
    final withinCooldown =
        lastPromptedAt != null &&
        now.difference(lastPromptedAt) < promptCooldown;
    if (!withinCooldown) {
      return AppUpdateAction.startFlexible;
    }
  }

  return AppUpdateAction.none;
}
