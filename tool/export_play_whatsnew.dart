import 'dart:io';

import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/features/whats_new/data/changelog_entries.dart';
import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';

/// Exports the latest user-facing release notes from [appChangelogEntries] to a
/// plain-text file formatted for Google Play Store's 500-character "What's new"
/// limit.
///
/// Usage:
///   dart run tool/export_play_whatsnew.dart [output_path]
///
/// Defaults to `whatsnew/whatsnew-en-US`.
void main(List<String> args) {
  final outputPath = args.isNotEmpty ? args.first : 'whatsnew/whatsnew-en-US';

  if (appChangelogEntries.isEmpty) {
    stderr.writeln('appChangelogEntries is empty.');
    exit(1);
  }

  final latest = appChangelogEntries.first;
  if (latest.version.trim() != AppInfo.version) {
    stderr.writeln(
      'Latest changelog entry is v${latest.version}, but AppInfo.version is '
      'v${AppInfo.version}. Update lib/features/whats_new/data/changelog_entries.dart '
      'before releasing.',
    );
    exit(1);
  }

  final notes = latest.toPlayStoreNotes().trim();
  if (notes.isEmpty) {
    stderr.writeln(
      'Latest changelog entry v${latest.version} has no highlights.',
    );
    exit(1);
  }
  if (notes.length > ChangelogEntry.playStoreWhatsNewMaxLength) {
    stderr.writeln(
      'Play Store notes for v${latest.version} are ${notes.length} chars '
      '(max ${ChangelogEntry.playStoreWhatsNewMaxLength}). Shorten the highlights '
      'in lib/features/whats_new/data/changelog_entries.dart.',
    );
    exit(1);
  }

  final outFile = File(outputPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync('$notes\n');
  stdout.writeln(
    'Wrote v${latest.version} Play Store notes '
    '(${notes.length}/${ChangelogEntry.playStoreWhatsNewMaxLength} chars) '
    'to $outputPath',
  );
}
