import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/features/whats_new/data/changelog_entries.dart';
import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'whats_new_controller.g.dart';

@Riverpod(keepAlive: true)
class WhatsNewController extends _$WhatsNewController {
  @override
  List<ChangelogEntry> build() {
    final storage = ref.watch(storageServiceProvider);
    final lastSeen = storage.getLastSeenVersion();

    // Fresh install: record the current version quietly without showing a popup.
    if (lastSeen == null || lastSeen.isEmpty) {
      storage.setLastSeenVersion(AppInfo.version).ignore();
      return const <ChangelogEntry>[];
    }

    return unseenChangelogEntries(
      currentVersion: AppInfo.version,
      lastSeenVersion: lastSeen,
      entries: appChangelogEntries,
    );
  }

  Future<void> markSeen() async {
    final storage = ref.read(storageServiceProvider);
    await storage.setLastSeenVersion(AppInfo.version);
    if (ref.mounted) {
      state = const <ChangelogEntry>[];
    }
  }
}
