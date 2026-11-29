import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/features/app_version/data/app_version_repository.dart';
import 'package:postfolio/features/app_version/domain/app_version_status.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_version_controller.g.dart';

@Riverpod(keepAlive: true)
Future<AppVersionStatus> appVersionStatus(Ref ref) async {
  final repo = ref.watch(appVersionRepositoryProvider);
  final config = await repo.fetchConfig(currentReleasePlatformKey());
  return evaluateAppVersionStatus(config, AppInfo.version);
}

@Riverpod(keepAlive: true)
class SoftUpdateDismissed extends _$SoftUpdateDismissed {
  @override
  bool build() => false;

  void dismiss() => state = true;
}
