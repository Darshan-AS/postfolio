import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';

/// Curated user-facing changelog entries, newest first.
///
/// Single source of truth for both the in-app "What's New" sheet and Google Play
/// Store's `whatsnew/whatsnew-en-US` release notes (exported via
/// `tool/export_play_whatsnew.dart` in `release.yml`). Update this list whenever
/// bumping `pubspec.yaml` / `AppInfo.version`.
const List<ChangelogEntry> appChangelogEntries = [
  ChangelogEntry(
    version: '3.0.0',
    title: 'Material 3 Expressive & Craftsmanship Refresh',
    date: 'Nov 2026',
    highlights: [
      'Refreshed Material 3 Expressive look with Roboto Flex typography and spring-physics sheets.',
      'Live Indian phone, Aadhaar, and PAN formatting that cleans up pasted numbers automatically.',
      'Semantic tactile haptics and tap-active-tab to smoothly scroll back to the top.',
      'Redesigned Monthly Hub flipbook, full Agent Profile & Settings, and improved forms.',
    ],
  ),
  ChangelogEntry(
    version: '2.4.0',
    title: 'Counter-Fee Overrides, Themes & Safer Deletes',
    date: 'Nov 2026',
    highlights: [
      'Override Post Office counter default fees per visit (including ₹0 holiday waivers).',
      'System, Light, Dark, and high-contrast Accessible themes plus one-tap copy for IDs.',
      'Unsaved-changes prompts on forms and delete protection for customers or RDs with history.',
    ],
  ),
  ChangelogEntry(
    version: '2.3.0',
    title: 'Monthly Hub & Recurring Deposit Ledger',
    date: 'Nov 2026',
    highlights: [
      'Monthly Hub with serial-number ordering, tap-to-filter totals, and quick Collect / Deposit sheets.',
      'Post Office visit planner with cash vs UPI totals and ₹20k cash-lot grouping.',
      'Full installment passbook, transaction audit trail, and latest-visit Undo on every RD.',
    ],
  ),
  ChangelogEntry(
    version: '2.2.0',
    title: 'Official Post Office Rates & Auto-Tenure',
    date: 'Oct 2026',
    highlights: [
      'Automatic interest rate and tenure lookup from official Department of Posts circulars.',
      'Quick-scan scheme badges (TD, MIS, NSC, KVP) and RD serial numbers on list and detail cards.',
    ],
  ),
];
