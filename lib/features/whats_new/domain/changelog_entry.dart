import 'package:pub_semver/pub_semver.dart';

/// A curated, user-facing release entry displayed in the in-app "What's New" sheet
/// and exported to Google Play Store's "What's new" notes.
class ChangelogEntry {
  const ChangelogEntry({
    required this.version,
    required this.title,
    required this.highlights,
    required this.date,
  });

  /// Google Play Store's hard per-locale character limit for release notes.
  static const int playStoreWhatsNewMaxLength = 500;

  final String version;
  final String title;
  final List<String> highlights;
  final String date;

  /// Plain-text bullet list formatted for Google Play Store's 500-character
  /// "What's new" field (no Markdown syntax).
  String toPlayStoreNotes() => highlights.map((item) => '• $item').join('\n');
}

/// Returns changelog entries strictly newer than [lastSeenVersion] and at most
/// [currentVersion], ordered newest-first.
///
/// Fresh installs ([lastSeenVersion] is null or empty) return an empty list so
/// first-time users are never interrupted by a changelog popup. Malformed semver
/// strings fail safe to an empty list.
List<ChangelogEntry> unseenChangelogEntries({
  required String currentVersion,
  required String? lastSeenVersion,
  required List<ChangelogEntry> entries,
}) {
  final lastSeenRaw = lastSeenVersion?.trim();
  if (lastSeenRaw == null || lastSeenRaw.isEmpty) {
    return const <ChangelogEntry>[];
  }

  final Version current;
  final Version lastSeen;
  try {
    current = Version.parse(currentVersion.trim());
    lastSeen = Version.parse(lastSeenRaw);
  } on FormatException {
    return const <ChangelogEntry>[];
  }

  if (current <= lastSeen) {
    return const <ChangelogEntry>[];
  }

  final matched = <(Version, ChangelogEntry)>[];
  for (final entry in entries) {
    try {
      final parsed = Version.parse(entry.version.trim());
      if (parsed > lastSeen && parsed <= current) {
        matched.add((parsed, entry));
      }
    } on FormatException {
      continue;
    }
  }

  matched.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final pair in matched) pair.$2];
}
