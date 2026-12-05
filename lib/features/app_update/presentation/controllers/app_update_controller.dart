import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/features/app_update/data/app_update_service.dart';
import 'package:postfolio/features/app_update/domain/app_update_policy.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_update_controller.freezed.dart';
part 'app_update_controller.g.dart';

/// UI-facing state of Google Play in-app updates.
@freezed
sealed class AppUpdateState with _$AppUpdateState {
  /// No user-visible restart prompt is needed.
  const factory AppUpdateState.idle() = AppUpdateIdle;

  /// A flexible Play update finished downloading and is waiting for the user
  /// to tap Restart to install it. [nonce] increments on re-detection so a
  /// previously auto-dismissed prompt can resurface on a later app resume.
  const factory AppUpdateState.readyToInstall({@Default(0) int nonce}) =
      AppUpdateReadyToInstall;
}

/// Orchestrates Google Play in-app update checks, cooldown throttling, and
/// flexible download completion.
@Riverpod(keepAlive: true)
class AppUpdateController extends _$AppUpdateController {
  bool _inFlight = false;
  int _readyNonce = 0;

  @override
  AppUpdateState build() => const AppUpdateState.idle();

  /// Queries Google Play for an available update and executes the policy
  /// decision. Safe to call on startup and app resume; concurrent calls and
  /// unsupported/demo environments are no-ops.
  Future<void> checkForUpdate() async {
    if (_inFlight) return;

    final service = ref.read(appUpdateServiceProvider);
    if (!service.isSupported) return;
    if (ref.read(demoModeProvider)) return;

    final storage = ref.read(storageServiceProvider);
    final now = ref.read(clockProvider)();

    _inFlight = true;
    try {
      final snapshot = await service.checkForUpdate();
      if (!ref.mounted || snapshot == null) return;

      final action = decidePlayUpdate(
        snapshot: snapshot,
        now: now,
        lastPromptedAt: storage.getLastUpdatePromptedAt(),
      );

      switch (action) {
        case AppUpdateAction.none:
          return;
        case AppUpdateAction.completeFlexible:
          state = AppUpdateState.readyToInstall(nonce: ++_readyNonce);
        case AppUpdateAction.resumeImmediate:
        case AppUpdateAction.startImmediate:
          await service.performImmediateUpdate();
        case AppUpdateAction.startFlexible:
          final outcome = await service.startFlexibleUpdate();
          if (!ref.mounted) return;
          if (outcome != PlayUpdateOutcome.failed) {
            await storage.setLastUpdatePromptedAt(now);
            if (!ref.mounted) return;
          }
          if (outcome == PlayUpdateOutcome.success) {
            state = AppUpdateState.readyToInstall(nonce: ++_readyNonce);
          }
      }
    } finally {
      _inFlight = false;
    }
  }

  /// Triggers Play to install the already-downloaded flexible update and
  /// restart the app.
  Future<void> completeUpdate() async {
    final service = ref.read(appUpdateServiceProvider);
    await service.completeFlexibleUpdate();
    if (ref.mounted) {
      state = const AppUpdateState.idle();
    }
  }

  /// Hides the ready-to-install banner until the next app resume re-checks.
  void dismissReadyPrompt() {
    state = const AppUpdateState.idle();
  }
}
