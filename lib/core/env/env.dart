/// Application environment configuration supplied at build/run time via
/// `--dart-define-from-file=config/<env>.json` (or individual `--dart-define` flags).
///
/// Local development builds (`config/local.json`, where `APP_ENV=local` or
/// `USE_EMULATOR=true`) fall back to the local Docker Supabase defaults automatically.
abstract final class Env {
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'prod',
  );

  static const bool useEmulator = bool.fromEnvironment(
    'USE_EMULATOR',
    defaultValue: false,
  );

  /// True when this build talks to the Supabase stack on the developer's machine
  /// (`--dart-define-from-file=config/local.json`). Never true in a release that CI builds.
  static const bool isLocalBackend = useEmulator || appEnv == 'local';

  static const String _localSupabaseUrl = 'http://127.0.0.1:54321';
  static const String _localSupabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';

  static const String _definedSupabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
  );
  static const String _definedSupabaseKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _definedGoogleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static const String _definedGoogleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  static String get supabaseUrl {
    final defined = _definedSupabaseUrl.trim();
    if (isLocalBackend) {
      return defined.isNotEmpty ? defined : _localSupabaseUrl;
    }
    return defined;
  }

  static String get supabasePublishableKey {
    final defined = _definedSupabaseKey.trim();
    if (isLocalBackend) {
      return defined.isNotEmpty ? defined : _localSupabaseAnonKey;
    }
    return defined;
  }

  static String get googleWebClientId => _definedGoogleWebClientId.trim();

  static String get googleIosClientId => _definedGoogleIosClientId.trim();

  /// Fails fast on launch when non-local builds are missing required `--dart-define-from-file`
  /// Supabase configuration rather than failing obscurely inside `Supabase.initialize`.
  static void assertConfigured({
    bool? localOverride,
    String? resolvedUrl,
    String? resolvedKey,
  }) {
    final isLocal = localOverride ?? isLocalBackend;
    if (isLocal) return;
    final url = (resolvedUrl ?? supabaseUrl).trim();
    final key = (resolvedKey ?? supabasePublishableKey).trim();
    if (url.isEmpty || key.isEmpty) {
      throw StateError(
        'Missing Supabase configuration. Pass '
        '--dart-define-from-file=config/local.json (local Docker) or '
        '--dart-define-from-file=config/prod.json (production).',
      );
    }
  }

  /// Prevents the `staging` app flavor from accidentally connecting to production Supabase.
  static void assertFlavorSafe({
    required String? flavor,
    String? effectiveEnv,
    bool? emulatorOverride,
    String? resolvedUrl,
  }) {
    final env = effectiveEnv ?? appEnv;
    final isEmulator = emulatorOverride ?? useEmulator;
    final url = resolvedUrl ?? supabaseUrl;

    if (flavor == 'staging' &&
        !isEmulator &&
        env == 'prod' &&
        !url.contains('127.0.0.1') &&
        !url.contains('localhost')) {
      throw StateError(
        'Flavor safety guard: Postfolio Staging cannot connect to production Supabase. '
        'Pass --dart-define-from-file=config/local.json (or config/staging.json).',
      );
    }
  }
}
