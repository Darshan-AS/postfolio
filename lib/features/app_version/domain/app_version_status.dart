import 'package:postfolio/features/app_version/domain/app_release_config.dart';
import 'package:pub_semver/pub_semver.dart';

/// Evaluated client release status from [AppReleaseConfig].
sealed class AppVersionStatus {
  const AppVersionStatus();
}

final class UpToDate extends AppVersionStatus {
  const UpToDate();
}

final class SoftUpdateAvailable extends AppVersionStatus {
  const SoftUpdateAvailable({required this.latestVersion, this.storeUrl});

  final String latestVersion;
  final String? storeUrl;
}

final class ForceUpdateRequired extends AppVersionStatus {
  const ForceUpdateRequired({required this.minVersion, this.storeUrl});

  final String minVersion;
  final String? storeUrl;
}

final class UnderMaintenance extends AppVersionStatus {
  const UnderMaintenance({this.message});

  final String? message;
}

/// Evaluates [config] against [currentVersion] using semantic versioning.
///
/// Always fails open to [UpToDate] when [config] is null or any version string
/// is malformed, so a bad backend row or offline startup can never lock users
/// out of their portfolio.
AppVersionStatus evaluateAppVersionStatus(
  AppReleaseConfig? config,
  String currentVersion,
) {
  if (config == null) return const UpToDate();

  if (config.maintenanceMode) {
    final msg = config.maintenanceMessage?.trim();
    return UnderMaintenance(
      message: (msg != null && msg.isNotEmpty) ? msg : null,
    );
  }

  final Version current;
  final Version min;
  final Version latest;
  try {
    current = Version.parse(currentVersion.trim());
    min = Version.parse(config.minVersion.trim());
    latest = Version.parse(config.latestVersion.trim());
  } on FormatException {
    return const UpToDate();
  }

  if (current < min) {
    return ForceUpdateRequired(
      minVersion: config.minVersion.trim(),
      storeUrl: config.storeUrl,
    );
  }

  if (current < latest) {
    return SoftUpdateAvailable(
      latestVersion: config.latestVersion.trim(),
      storeUrl: config.storeUrl,
    );
  }

  return const UpToDate();
}
