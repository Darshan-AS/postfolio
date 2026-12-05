import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:postfolio/features/app_update/domain/app_update_policy.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_update_service.g.dart';

/// Outcome of an interactive Google Play in-app update request.
enum PlayUpdateOutcome { success, userDenied, failed }

/// Abstraction over Google Play In-App Updates so controllers and widgets stay
/// deterministic and testable without a physical Play Store installation.
abstract interface class AppUpdateService {
  /// Whether this runtime should query Google Play for in-app updates.
  bool get isSupported;

  /// Queries Play for update metadata, returning `null` on any failure
  /// (offline, sideloaded APK, unsupported device, missing Play Services).
  Future<PlayUpdateSnapshot?> checkForUpdate();

  /// Starts Play's full-screen blocking immediate update flow.
  Future<PlayUpdateOutcome> performImmediateUpdate();

  /// Starts Play's background flexible download flow. Resolves with
  /// [PlayUpdateOutcome.success] once the download completes and is ready to
  /// install via [completeFlexibleUpdate].
  Future<PlayUpdateOutcome> startFlexibleUpdate();

  /// Completes a downloaded flexible update (restarts the app via Play).
  Future<bool> completeFlexibleUpdate();
}

@Riverpod(keepAlive: true)
AppUpdateService appUpdateService(Ref ref) {
  return GooglePlayAppUpdateService();
}

/// Default [AppUpdateService] backed by `package:in_app_update`.
///
/// Only active on release/profile Android production builds (skipped on Web,
/// desktop, iOS, debug builds, and the Android `staging` flavor).
class GooglePlayAppUpdateService implements AppUpdateService {
  GooglePlayAppUpdateService({
    bool? isSupportedOverride,
    Future<AppUpdateInfo> Function()? checkForUpdateFn,
    Future<AppUpdateResult> Function()? performImmediateUpdateFn,
    Future<AppUpdateResult> Function()? startFlexibleUpdateFn,
    Future<void> Function()? completeFlexibleUpdateFn,
  }) : _isSupportedOverride = isSupportedOverride,
       _checkForUpdateFn = checkForUpdateFn ?? InAppUpdate.checkForUpdate,
       _performImmediateUpdateFn =
           performImmediateUpdateFn ?? InAppUpdate.performImmediateUpdate,
       _startFlexibleUpdateFn =
           startFlexibleUpdateFn ?? InAppUpdate.startFlexibleUpdate,
       _completeFlexibleUpdateFn =
           completeFlexibleUpdateFn ?? InAppUpdate.completeFlexibleUpdate;

  final bool? _isSupportedOverride;
  final Future<AppUpdateInfo> Function() _checkForUpdateFn;
  final Future<AppUpdateResult> Function() _performImmediateUpdateFn;
  final Future<AppUpdateResult> Function() _startFlexibleUpdateFn;
  final Future<void> Function() _completeFlexibleUpdateFn;

  @override
  bool get isSupported =>
      _isSupportedOverride ??
      (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          !kDebugMode &&
          appFlavor != 'staging');

  @override
  Future<PlayUpdateSnapshot?> checkForUpdate() async {
    if (!isSupported) return null;
    try {
      final info = await _checkForUpdateFn();
      return PlayUpdateSnapshot(
        updateAvailable:
            info.updateAvailability == UpdateAvailability.updateAvailable,
        immediateAllowed: info.immediateUpdateAllowed,
        flexibleAllowed: info.flexibleUpdateAllowed,
        priority: info.updatePriority,
        availableVersionCode: info.availableVersionCode,
        downloadedReadyToInstall:
            info.installStatus == InstallStatus.downloaded,
        developerTriggeredInProgress:
            info.updateAvailability ==
            UpdateAvailability.developerTriggeredUpdateInProgress,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PlayUpdateOutcome> performImmediateUpdate() async {
    if (!isSupported) return PlayUpdateOutcome.failed;
    try {
      return _mapResult(await _performImmediateUpdateFn());
    } catch (_) {
      return PlayUpdateOutcome.failed;
    }
  }

  @override
  Future<PlayUpdateOutcome> startFlexibleUpdate() async {
    if (!isSupported) return PlayUpdateOutcome.failed;
    try {
      return _mapResult(await _startFlexibleUpdateFn());
    } catch (_) {
      return PlayUpdateOutcome.failed;
    }
  }

  @override
  Future<bool> completeFlexibleUpdate() async {
    if (!isSupported) return false;
    try {
      await _completeFlexibleUpdateFn();
      return true;
    } catch (_) {
      return false;
    }
  }

  PlayUpdateOutcome _mapResult(AppUpdateResult result) => switch (result) {
    AppUpdateResult.success => PlayUpdateOutcome.success,
    AppUpdateResult.userDeniedUpdate => PlayUpdateOutcome.userDenied,
    AppUpdateResult.inAppUpdateFailed => PlayUpdateOutcome.failed,
  };
}
