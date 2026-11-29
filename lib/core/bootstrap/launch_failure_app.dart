import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_theme.dart';

/// Self-contained fallback app mounted when pre-`runApp` startup throws.
///
/// Uses only Flutter SDK + `material_ui` + compile-time token constants so it
/// renders cleanly even when fonts, localization, `SharedPreferences`, or
/// Supabase failed to load. Fallback copy is intentionally hardcoded here so it
/// never depends on runtime Slang initialization.
/// A hidden long-press anywhere copies the error details to the clipboard.
class LaunchFailureApp extends StatelessWidget {
  const LaunchFailureApp({
    super.key,
    required this.error,
    this.stackTrace,
    this.onRetry,
  });

  final Object error;
  final StackTrace? stackTrace;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Postfolio',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppTheme.seedColor,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppTheme.seedColor,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.system,
      home: _LaunchFailureScreen(
        error: error,
        stackTrace: stackTrace,
        onRetry: onRetry,
      ),
    );
  }
}

class _LaunchFailureScreen extends StatefulWidget {
  const _LaunchFailureScreen({
    required this.error,
    this.stackTrace,
    this.onRetry,
  });

  final Object error;
  final StackTrace? stackTrace;
  final VoidCallback? onRetry;

  @override
  State<_LaunchFailureScreen> createState() => _LaunchFailureScreenState();
}

class _LaunchFailureScreenState extends State<_LaunchFailureScreen> {
  static const double _badgeSize = 96.0;
  static const double _badgeIconSize = 40.0;
  static const int _debugMaxLines = 12;
  static const double _debugFontSize = 12.0;

  Timer? _copiedTimer;
  bool _copied = false;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyDiagnostics() async {
    unawaited(HapticFeedback.mediumImpact());
    final details = widget.stackTrace != null
        ? '${widget.error}\n\n${widget.stackTrace}'
        : '${widget.error}';
    await Clipboard.setData(ClipboardData(text: details));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(AppMotion.copyConfirmationDuration, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    const outerInset = AppDimensions.paddingXxl;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: _copyDiagnostics,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              outerInset,
              MediaQuery.paddingOf(context).top + outerInset,
              outerInset,
              MediaQuery.paddingOf(context).bottom + outerInset,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth - (outerInset * 2),
                minHeight:
                    (constraints.maxHeight -
                            MediaQuery.paddingOf(context).vertical -
                            (outerInset * 2))
                        .clamp(0.0, double.infinity),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppDimensions.maxLoginWidth,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: _badgeSize,
                        height: _badgeSize,
                        decoration: ShapeDecoration(
                          color: scheme.primaryContainer,
                          shape: const StarBorder(
                            points: 12,
                            innerRadiusRatio: 0.82,
                            pointRounding: 0.7,
                            valleyRounding: 0.3,
                          ),
                        ),
                        child: AnimatedSwitcher(
                          duration: AppMotion.effectsDuration,
                          child: Icon(
                            _copied
                                ? Icons.check_rounded
                                : Icons.priority_high_rounded,
                            key: ValueKey<bool>(_copied),
                            color: scheme.onPrimaryContainer,
                            size: _badgeIconSize,
                          ),
                        ),
                      ),
                      AppSpacings.gapXl,
                      Text(
                        'Postfolio could not start',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      AppSpacings.gapSm,
                      Text(
                        'Close the app and open it again, or retry startup below.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (widget.onRetry != null) ...[
                        AppSpacings.gapXl,
                        FilledButton.icon(
                          onPressed: widget.onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Try again'),
                        ),
                      ],
                      if (kDebugMode) ...[
                        AppSpacings.gapXl,
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(
                            AppDimensions.paddingMd,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(
                              AppShapes.medium,
                            ),
                          ),
                          child: Text(
                            widget.stackTrace != null
                                ? '${widget.error}\n\n${widget.stackTrace}'
                                : '${widget.error}',
                            maxLines: _debugMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontFamilyFallback: const ['Menlo', 'Courier'],
                              fontSize: _debugFontSize,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
