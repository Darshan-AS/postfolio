import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

/// Severity tone for an expressive floating snack pill.
enum AppSnackTone { info, success, error }

/// Public handle for the floating M3E snack stack.
abstract final class AppSnackOverlay {
  static const int maxStack = 3;

  static final List<_SnackItem> _items = <_SnackItem>[];
  static OverlayEntry? _entry;

  /// Active snacks currently visible in the overlay (oldest first, newest last).
  static List<String> get activeMessages =>
      List.unmodifiableOf(_items.map((e) => e.message));

  /// Dismisses all snacks and removes the overlay entry cleanly.
  static void clearAll() {
    _items.clear();
    _removeEntry();
  }

  static void show({
    required BuildContext context,
    required String message,
    required Color backgroundColor,
    required Color foregroundColor,
    Color? actionColor,
    AppIconData? icon,
    String? actionLabel,
    VoidCallback? onAction,
    AppSnackTone tone = AppSnackTone.info,
    Duration duration = AppMotion.snackDuration,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    // Duplicate message promotes the existing pill to the front, shakes it,
    // and restarts its auto-dismiss countdown instead of stacking duplicates.
    final existingIndex = _items.indexWhere(
      (item) => item.message == message && item.tone == tone,
    );
    if (existingIndex != -1) {
      final existing = _items.removeAt(existingIndex);
      _items.add(existing);
      existing.key.currentState?.shakeAndRestartTimer();
      _entry?.markNeedsBuild();
      return;
    }

    // Enforce max stack depth by evicting the oldest snack immediately.
    while (_items.length >= maxStack) {
      _items.removeAt(0);
    }

    final item = _SnackItem(
      id: Object(),
      message: message,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      actionColor: actionColor ?? foregroundColor,
      icon: icon,
      actionLabel: actionLabel,
      onAction: onAction,
      tone: tone,
      duration: duration,
    );
    _items.add(item);

    if (_entry == null || !_entry!.mounted) {
      _entry = OverlayEntry(
        builder: (_) => _AppSnackStack(items: List<_SnackItem>.of(_items)),
      );
      overlay.insert(_entry!);
    } else {
      _entry!.markNeedsBuild();
    }
  }

  static void _dismiss(_SnackItem item) {
    final removed = _items.remove(item);
    if (!removed) return;
    if (_items.isEmpty) {
      _removeEntry();
    } else {
      _entry?.markNeedsBuild();
    }
  }

  static void _removeEntry() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }
}

/// Visual widget representing one expressive snack pill, exposed so widget
/// tests can inspect its colors, text, icon, and action directly.
class AppSnackCard extends StatelessWidget {
  const AppSnackCard({
    super.key,
    required this.message,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.actionColor,
    this.icon,
    this.actionLabel,
    this.onAction,
    required this.onDismiss,
  });

  final String message;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color actionColor;
  final AppIconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: backgroundColor,
        elevation: 6,
        shadowColor: theme.colorScheme.shadow,
        shape: AppShapes.rounded(AppShapes.large),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onDismiss,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingLg,
              vertical: AppDimensions.paddingMd,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  AppIcon(
                    icon!,
                    size: AppDimensions.iconMd,
                    color: foregroundColor,
                  ),
                  AppSpacings.gapSm,
                ],
                Flexible(
                  child: Text(
                    message,
                    style: AppTypography.emphasizedOf(context).bodyMedium
                        ?.copyWith(color: foregroundColor),
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  AppSpacings.gapSm,
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: actionColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.paddingSm,
                      ),
                      minimumSize: const Size(0, AppDimensions.minTapTarget),
                    ),
                    onPressed: () {
                      onAction!();
                      onDismiss();
                    },
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SnackItem {
  _SnackItem({
    required this.id,
    required this.message,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.actionColor,
    required this.tone,
    required this.duration,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final Object id;
  final String message;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color actionColor;
  final AppIconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AppSnackTone tone;
  final Duration duration;
  final GlobalKey<_AppSnackPillState> key = GlobalKey<_AppSnackPillState>();
}

class _AppSnackStack extends StatefulWidget {
  const _AppSnackStack({required this.items});

  final List<_SnackItem> items;

  @override
  State<_AppSnackStack> createState() => _AppSnackStackState();
}

class _AppSnackStackState extends State<_AppSnackStack> {
  @override
  void dispose() {
    // If the host Overlay is torn down (e.g. end of a widget test), clear
    // global snack state so the next mount starts clean with no stale items.
    AppSnackOverlay._items.clear();
    AppSnackOverlay._entry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final viewPadding = MediaQuery.viewPaddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final bottomOffset =
        (viewInsets.bottom > 0 ? viewInsets.bottom : viewPadding.bottom) +
        AppDimensions.paddingLg;

    return Positioned(
      left: AppDimensions.pageMargin,
      right: AppDimensions.pageMargin,
      bottom: bottomOffset,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDimensions.maxFormWidth,
            ),
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < items.length; i++)
                  _AppSnackPill(
                    key: items[i].key,
                    item: items[i],
                    depthFromFront: items.length - 1 - i,
                    onDismiss: () => AppSnackOverlay._dismiss(items[i]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppSnackPill extends StatefulWidget {
  const _AppSnackPill({
    super.key,
    required this.item,
    required this.depthFromFront,
    required this.onDismiss,
  });

  final _SnackItem item;
  final int depthFromFront;
  final VoidCallback onDismiss;

  @override
  State<_AppSnackPill> createState() => _AppSnackPillState();
}

class _AppSnackPillState extends State<_AppSnackPill> {
  static const double _stackStepY = 10.0;
  static const double _stackScaleStep = 0.04;
  static const double _minStackScale = 0.85;
  static const double _enterOffsetY = 48.0;
  static const double _enterScale = 0.92;
  static const double _shakeAmplitude = 18.0;

  static final _yTrack = Track<double>(
    MotionConverter.single,
    initial: _enterOffsetY,
    motion: const MaterialSpringMotion.expressiveSpatialDefault(),
    debugLabel: 'snackY',
  );
  static final _scaleTrack = Track<double>(
    MotionConverter.single,
    initial: _enterScale,
    motion: const MaterialSpringMotion.standardSpatialFast(),
    debugLabel: 'snackScale',
  );
  static final _shakeTrack = Track<double>(
    MotionConverter.single,
    initial: 0.0,
    motion: const MaterialSpringMotion.expressiveSpatialFast(),
    debugLabel: 'snackShake',
  );

  double _shakeTarget = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.item.duration, () {
      if (mounted) widget.onDismiss();
    });
  }

  void shakeAndRestartTimer() {
    _startTimer();
    if (!mounted) return;
    setState(() => _shakeTarget = _shakeTarget == 0 ? 1 : 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final depth = widget.depthFromFront;
    final yOffset = -depth * _stackStepY;
    final scale = (1.0 - depth * _stackScaleStep).clamp(_minStackScale, 1.0);

    final card = Dismissible(
      key: ValueKey(widget.item.id),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => widget.onDismiss(),
      child: AppSnackCard(
        message: widget.item.message,
        backgroundColor: widget.item.backgroundColor,
        foregroundColor: widget.item.foregroundColor,
        actionColor: widget.item.actionColor,
        icon: widget.item.icon,
        actionLabel: widget.item.actionLabel,
        onAction: widget.item.onAction,
        onDismiss: widget.onDismiss,
      ),
    );

    if (disableAnimations) {
      return Transform.translate(
        offset: Offset(0, yOffset),
        child: Transform.scale(scale: scale, child: card),
      );
    }

    return TrackBuilder(
      animations: [
        _yTrack([TrackStep.to(yOffset)]),
        _scaleTrack([TrackStep.to(scale)]),
        _shakeTrack([TrackStep.to(_shakeTarget)]),
      ],
      builder: (context, values, child) {
        final dy = values(_yTrack);
        final s = values(_scaleTrack);
        final dx = (values(_shakeTrack) - _shakeTarget) * _shakeAmplitude;
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(scale: s, child: child),
        );
      },
      child: card,
    );
  }
}
