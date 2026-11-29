import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:haptic_feedback/haptic_feedback.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';

/// Semantic tactile haptics backed by `haptic_feedback`, gated by the user's
/// `hapticsEnabled` preference and silently skipped on Web, desktop, and
/// headless test bindings.
abstract final class AppHaptics {
  /// Current global preference flag, synced from [appPreferencesProvider].
  static bool enabled = true;
  static bool? _canVibrate;

  @visibleForTesting
  static Future<void> Function(HapticsType type)? debugVibrateOverride;

  @visibleForTesting
  static void resetForTest() {
    enabled = true;
    _canVibrate = null;
    debugVibrateOverride = null;
  }

  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool _isEnabledFor(BuildContext? context) {
    if (!enabled) return false;
    if (context == null) return true;
    try {
      return ProviderScope.containerOf(
        context,
        listen: false,
      ).read(appPreferencesProvider).hapticsEnabled;
    } catch (_) {
      // Standalone widget tests may omit ProviderScope.
      return enabled;
    }
  }

  static Future<void> _vibrate(
    HapticsType type, {
    BuildContext? context,
  }) async {
    if (!_isEnabledFor(context)) return;

    final override = debugVibrateOverride;
    if (override != null) {
      await override(type);
      return;
    }

    if (!_isMobilePlatform) return;
    try {
      _canVibrate ??= await Haptics.canVibrate();
      if (_canVibrate ?? false) {
        await Haptics.vibrate(
          type,
          usage: HapticsUsage.touch,
          useAndroidHapticConstants: true,
        );
      }
    } catch (_) {
      // Ignore platform-channel failures on unsupported devices or tests.
    }
  }

  static void success([BuildContext? context]) =>
      unawaited(_vibrate(HapticsType.success, context: context));

  static void error([BuildContext? context]) =>
      unawaited(_vibrate(HapticsType.error, context: context));

  static void warning([BuildContext? context]) =>
      unawaited(_vibrate(HapticsType.warning, context: context));

  static void selection([BuildContext? context]) =>
      unawaited(_vibrate(HapticsType.selection, context: context));

  static void light([BuildContext? context]) =>
      unawaited(_vibrate(HapticsType.light, context: context));
}
