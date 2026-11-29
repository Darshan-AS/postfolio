import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Self-contained fallback app mounted when pre-`runApp` startup throws.
///
/// Uses only Flutter SDK + `material_ui` primitives so it renders cleanly even
/// when fonts, localization, `SharedPreferences`, or Supabase failed to load.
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

  static const Color _seedColor = Color(0xFF1A56DB);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Postfolio',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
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
    _copiedTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: _copyDiagnostics,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              32,
              MediaQuery.paddingOf(context).top + 32,
              32,
              MediaQuery.paddingOf(context).bottom + 32,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth - 64,
                minHeight:
                    (constraints.maxHeight -
                            MediaQuery.paddingOf(context).vertical -
                            64)
                        .clamp(0.0, double.infinity),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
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
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            _copied
                                ? Icons.check_rounded
                                : Icons.priority_high_rounded,
                            key: ValueKey<bool>(_copied),
                            color: scheme.onPrimaryContainer,
                            size: 40,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Postfolio could not start',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Close the app and open it again, or retry startup below.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (widget.onRetry != null) ...[
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: widget.onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Try again'),
                        ),
                      ],
                      if (kDebugMode) ...[
                        const SizedBox(height: 28),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            widget.stackTrace != null
                                ? '${widget.error}\n\n${widget.stackTrace}'
                                : '${widget.error}',
                            maxLines: 12,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontFamilyFallback: const ['Menlo', 'Courier'],
                              fontSize: 12,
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
