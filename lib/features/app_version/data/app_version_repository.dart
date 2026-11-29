import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:postfolio/core/constants/supabase_constants.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/features/app_version/domain/app_release_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'app_version_repository.g.dart';

abstract interface class AppVersionRepository {
  Future<AppReleaseConfig?> fetchConfig(String platform);
}

class SupabaseAppVersionRepository implements AppVersionRepository {
  const SupabaseAppVersionRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AppReleaseConfig?> fetchConfig(String platform) async {
    try {
      final row = await _client
          .from(SupabaseTables.appReleaseConfig)
          .select()
          .eq('platform', platform)
          .maybeSingle();
      if (row == null) return null;
      return AppReleaseConfig.fromJson(row);
    } catch (_) {
      // Fail open: network errors, offline mode, or missing table must never
      // block the agent from using the app.
      return null;
    }
  }
}

class FakeAppVersionRepository implements AppVersionRepository {
  const FakeAppVersionRepository({this.config});

  final AppReleaseConfig? config;

  @override
  Future<AppReleaseConfig?> fetchConfig(String platform) async => config;
}

String currentReleasePlatformKey() {
  if (kIsWeb) return 'web';
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.macOS => 'macos',
    TargetPlatform.windows => 'windows',
    TargetPlatform.linux => 'linux',
    TargetPlatform.fuchsia => 'android',
  };
}

@riverpod
AppVersionRepository appVersionRepository(Ref ref) {
  if (ref.watch(demoModeProvider)) {
    return const FakeAppVersionRepository();
  }
  try {
    return SupabaseAppVersionRepository(Supabase.instance.client);
  } catch (_) {
    // Widget tests without Supabase initialization fail open cleanly.
    return const FakeAppVersionRepository();
  }
}
