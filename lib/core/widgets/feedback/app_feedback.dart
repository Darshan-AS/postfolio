import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/providers/app_preferences_provider.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/expressive/app_snack.dart';

/// One place that turns a `Result` into user feedback, so no call site can forget the
/// failure arm. Safe to call after an `await` — the overlay is resolved from [context]
/// only if it is still mounted.
abstract final class AppFeedback {
  static bool _hapticsEnabledFor(BuildContext context) {
    try {
      return ProviderScope.containerOf(
        context,
        listen: false,
      ).read(appPreferencesProvider).hapticsEnabled;
    } catch (_) {
      // Standalone widget tests may omit ProviderScope.
      return true;
    }
  }

  /// Clears all active expressive snacks and cancels pending timers.
  static void clearAll() => AppSnackOverlay.clearAll();

  static void showResult(
    BuildContext context,
    Result<void, String> result, {
    required String successMessage,
    String? undoLabel,
    VoidCallback? onUndo,
  }) {
    if (!context.mounted) return;
    switch (result) {
      case Success():
        showSuccess(
          context,
          successMessage,
          undoLabel: undoLabel,
          onUndo: onUndo,
        );
      case Failure(:final error):
        showError(context, error);
    }
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    String? undoLabel,
    VoidCallback? onUndo,
  }) {
    if (!context.mounted) return;
    // Felt as well as read: the agent is often looking at the customer, not the phone.
    if (_hapticsEnabledFor(context)) {
      HapticFeedback.lightImpact();
    }
    final scheme = Theme.of(context).colorScheme;
    AppSnackOverlay.show(
      context: context,
      message: message,
      backgroundColor: scheme.inverseSurface,
      foregroundColor: scheme.onInverseSurface,
      actionColor: scheme.inversePrimary,
      icon: HugeIcons.strokeRoundedCheckmarkCircle02,
      actionLabel: undoLabel,
      onAction: onUndo,
      tone: AppSnackTone.success,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!context.mounted) return;
    final scheme = Theme.of(context).colorScheme;
    AppSnackOverlay.show(
      context: context,
      message: message,
      backgroundColor: scheme.inverseSurface,
      foregroundColor: scheme.onInverseSurface,
      actionColor: scheme.inversePrimary,
      icon: HugeIcons.strokeRoundedInformationCircle,
      actionLabel: actionLabel,
      onAction: onAction,
      tone: AppSnackTone.info,
    );
  }

  static void showError(BuildContext context, String message) {
    if (!context.mounted) return;
    final overdue = AppFinancialColors.of(context).overdue;
    AppSnackOverlay.show(
      context: context,
      message: message,
      backgroundColor: overdue.container,
      foregroundColor: overdue.onContainer,
      actionColor: overdue.onContainer,
      icon: HugeIcons.strokeRoundedAlertCircle,
      tone: AppSnackTone.error,
    );
  }
}
