import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';

/// Curated user-facing changelog entries, newest first.
/// Update this list whenever bumping `pubspec.yaml` / `AppInfo.version`.
const List<ChangelogEntry> appChangelogEntries = [
  ChangelogEntry(
    version: '3.0.0',
    title: 'Material 3 Expressive & Craftsmanship Refresh',
    date: 'Nov 2026',
    highlights: [
      'Spring-physics bottom sheets, deduplicated floating feedback pills, and semantic tactile haptics.',
      'Live Indian phone, Aadhaar, and PAN formatting with smart clipboard paste suggestions.',
      'Tap the active navigation tab to smoothly scroll back to the top.',
      'Refreshed Monthly Hub flipbook, full Agent Profile & Settings, and Roboto Flex typography.',
    ],
  ),
  ChangelogEntry(
    version: '2.4.0',
    title: 'Monthly Hub & Recurring Deposit Ledger',
    date: 'Oct 2026',
    highlights: [
      'Monthly Hub flipbook with serial-number ordering and quick Collect / Post Office Deposit sheets.',
      'Installment passbook and transaction audit trail for every Recurring Deposit.',
    ],
  ),
];
