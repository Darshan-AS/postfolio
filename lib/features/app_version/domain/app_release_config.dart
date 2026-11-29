import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_release_config.freezed.dart';
part 'app_release_config.g.dart';

/// Remote release policy row from `public.app_release_config`.
@freezed
abstract class AppReleaseConfig with _$AppReleaseConfig {
  const factory AppReleaseConfig({
    required String platform,
    @JsonKey(name: 'min_version') required String minVersion,
    @JsonKey(name: 'latest_version') required String latestVersion,
    @JsonKey(name: 'store_url') String? storeUrl,
    @JsonKey(name: 'maintenance_mode') @Default(false) bool maintenanceMode,
    @JsonKey(name: 'maintenance_message') String? maintenanceMessage,
  }) = _AppReleaseConfig;

  factory AppReleaseConfig.fromJson(Map<String, dynamic> json) =>
      _$AppReleaseConfigFromJson(json);
}
