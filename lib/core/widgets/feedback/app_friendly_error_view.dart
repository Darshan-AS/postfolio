import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/utils/app_haptics.dart';

/// Friendly replacement for Flutter's red/grey error box, installed via
/// [ErrorWidget.builder].
///
/// Release builds hide technical exception details; debug builds append the
/// exception and stack trace. A hidden long-press anywhere copies the details
/// to the clipboard with a brief checkmark confirmation.
///
/// Adapts via [LayoutBuilder] between a full-screen layout and a compact badge
/// inside small widget slots.
class AppFriendlyErrorView extends StatefulWidget {
  const AppFriendlyErrorView({super.key, required this.details});

  final FlutterErrorDetails details;

  @override
  State<AppFriendlyErrorView> createState() => _AppFriendlyErrorViewState();
}

class _AppFriendlyErrorViewState extends State<AppFriendlyErrorView> {
  static const double _fullViewMinHeight = 320.0;
  static const double _fullViewMinWidth = 300.0;

  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    AppHaptics.light(context);
    await Clipboard.setData(
      ClipboardData(
        text:
            '${widget.details.exceptionAsString()}\n\n${widget.details.stack}',
      ),
    );
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(AppMotion.copyConfirmationDuration, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Can land anywhere in the tree, including outside Material/Directionality,
    // so provide both. Transparent Material prevents yellow text underlines.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          container: true,
          label: 'Something went wrong. Restarting the app should fix it.',
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: _copy,
              child: LayoutBuilder(
                builder: (context, c) {
                  final full =
                      c.maxHeight.isFinite &&
                      c.maxHeight >= _fullViewMinHeight &&
                      c.maxWidth.isFinite &&
                      c.maxWidth >= _fullViewMinWidth;

                  return Container(
                    width: c.hasBoundedWidth ? c.maxWidth : null,
                    height: c.hasBoundedHeight ? c.maxHeight : null,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: full
                          ? BorderRadius.zero
                          : BorderRadius.circular(AppShapes.extraLarge),
                    ),
                    child: full
                        ? _FullErrorView(
                            details: widget.details,
                            copied: _copied,
                          )
                        : _CompactErrorView(
                            details: widget.details,
                            copied: _copied,
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FullErrorView extends StatelessWidget {
  const _FullErrorView({required this.details, required this.copied});

  static const double _fullBadgeSize = 104.0;

  final FlutterErrorDetails details;
  final bool copied;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    const outerInset = AppDimensions.paddingXxl;

    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              outerInset,
              (MediaQuery.maybePaddingOf(context)?.top ?? 0) + outerInset,
              outerInset,
              (MediaQuery.maybePaddingOf(context)?.bottom ?? 0) + outerInset,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ErrorBadge(size: _fullBadgeSize, copied: copied),
                AppSpacings.gapXl,
                Text(
                  'Something went wrong',
                  textAlign: TextAlign.center,
                  style: tt.titleLarge?.copyWith(
                    color: cs.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    fontVariations: const [
                      FontVariation('wght', 700),
                      FontVariation('opsz', 22),
                    ],
                  ),
                ),
                AppSpacings.gapSm,
                Text(
                  'Restarting the app should fix it.',
                  textAlign: TextAlign.center,
                  style: tt.bodyMedium?.copyWith(
                    color: cs.onPrimaryContainer.withValues(
                      alpha: AppDimensions.opacityMuted,
                    ),
                  ),
                ),
                if (kDebugMode) ...[
                  AppSpacings.gapXxl,
                  _DebugErrorText(
                    '${details.exceptionAsString()}\n\n${details.stack}',
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactErrorView extends StatelessWidget {
  const _CompactErrorView({required this.details, required this.copied});

  static const double _compactErrorWidth = 240.0;

  final FlutterErrorDetails details;
  final bool copied;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingMd),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ErrorBadge(size: AppDimensions.avatarMd, copied: copied),
              if (kDebugMode) ...[
                AppSpacings.gapSm,
                SizedBox(
                  width: _compactErrorWidth,
                  child: _DebugErrorText(
                    details.exceptionAsString(),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBadge extends StatelessWidget {
  const _ErrorBadge({required this.size, required this.copied});

  final double size;
  final bool copied;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: cs.primary,
        shape: const StarBorder(
          points: 12,
          innerRadiusRatio: 0.8,
          pointRounding: 0.7,
          valleyRounding: 0.3,
        ),
      ),
      child: AnimatedSwitcher(
        duration: AppMotion.effectsDuration,
        child: Icon(
          copied ? Icons.check_rounded : Icons.priority_high_rounded,
          key: ValueKey<bool>(copied),
          color: cs.onPrimary,
          size: size * 0.4,
        ),
      ),
    );
  }
}

class _DebugErrorText extends StatelessWidget {
  const _DebugErrorText(this.text, {this.maxLines, this.textAlign});

  static const double _debugFontSize = 12.0;

  final String text;
  final int? maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Text(
      text,
      maxLines: maxLines,
      textAlign: textAlign,
      overflow: maxLines == null ? TextOverflow.fade : TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Menlo', 'Courier'],
        fontSize: _debugFontSize,
        color: cs.onPrimaryContainer.withValues(
          alpha: AppDimensions.opacitySubtle,
        ),
      ),
    );
  }
}
