import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/bootstrap/launch_failure_app.dart';
import 'package:postfolio/core/env/env.dart';
import 'package:postfolio/core/services/app_error_reporter.dart';
import 'package:postfolio/core/utils/supabase_error_mapper.dart';
import 'package:postfolio/core/widgets/feedback/app_friendly_error_view.dart';
import 'package:postfolio/firebase_options.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

bool get _supportsCrashlytics =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Runs all pre-`runApp` initialization inside a fault boundary so a startup
/// exception never leaves the app frozen on the native splash screen.
abstract final class Bootstrap {
  static Future<void> run(
    Widget Function(SharedPreferences prefs) builder,
  ) async {
    usePathUrlStrategy();
    WidgetsFlutterBinding.ensureInitialized();
    ErrorWidget.builder = (details) => AppFriendlyErrorView(details: details);

    try {
      final prefs = await _init();
      runApp(builder(prefs));
    } catch (error, stackTrace) {
      debugPrint('Postfolio launch failed: $error\n$stackTrace');
      _reportLaunchFailureBestEffort(error, stackTrace);
      runApp(
        LaunchFailureApp(
          error: error,
          stackTrace: stackTrace,
          onRetry: () => run(builder),
        ),
      );
    }
  }

  static Future<SharedPreferences> _init() async {
    Env.assertFlavorSafe(flavor: appFlavor);
    Env.assertConfigured();

    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabasePublishableKey,
      realtimeLifecycleOptions: const RealtimeLifecycleOptions(
        disconnectAfterPause: Duration(seconds: 45),
      ),
    );

    if (_supportsCrashlytics) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance
            .recordError(error, stack, fatal: true)
            .ignore();
        return true;
      };
      // Errors a repository turned into a generic message (unreadable rows,
      // unknown database codes) are handled, not crashes: record as non-fatal.
      SupabaseErrorMapper.onUnexpected = (error, stack) {
        FirebaseCrashlytics.instance
            .recordError(error, stack, fatal: false)
            .ignore();
      };
    } else if (kIsWeb) {
      final webReporter = AppErrorReporter.supabase(Supabase.instance.client);
      SupabaseErrorMapper.onUnexpected = (error, stack) {
        webReporter.reportUnawaited(
          platform: 'web',
          error: error,
          stackTrace: stack,
        );
      };
      final previousOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        previousOnError?.call(details);
        webReporter.reportUnawaited(
          platform: 'web',
          error: details.exception,
          stackTrace: details.stack,
        );
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        webReporter.reportUnawaited(
          platform: 'web',
          error: error,
          stackTrace: stack,
        );
        return true;
      };
    }

    final prefs = await SharedPreferences.getInstance();
    await LocaleSettings.useDeviceLocale();
    return prefs;
  }

  static void _reportLaunchFailureBestEffort(
    Object error,
    StackTrace stackTrace,
  ) {
    try {
      if (_supportsCrashlytics && Firebase.apps.isNotEmpty) {
        FirebaseCrashlytics.instance
            .recordError(error, stackTrace, fatal: true)
            .ignore();
      }
    } catch (_) {
      // Never throw from the failure fallback path.
    }
  }
}
