import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';

/// Curated user-facing changelog entries, newest first.
///
/// Single source of truth for both the in-app "What's New" sheet and Google Play
/// Store's `whatsnew/whatsnew-en-US` release notes (exported via
/// `tool/export_play_whatsnew.dart` in `release.yml`). Update this list whenever
/// bumping `pubspec.yaml` / `AppInfo.version`.
const List<ChangelogEntry> appChangelogEntries = [
  ChangelogEntry(
    version: '3.7.0',
    title: 'Adaptive Workspaces, Cash Custody & Closure Valuation',
    date: 'Jan 2027',
    highlights: [
      'Adaptive tablet and desktop workspaces with two-pane list-detail views, a two-pane Monthly Hub workbench, sticky form projections, and expanded rail.',
      'Track physical Cash bag, Bank, and Cheques balances with a Move transfer sheet and Post Office payment mode selector.',
      'Live statutory closure payout estimates and lock-in guards across RD, TD, MIS, KVP, and NSC.',
      'Updated Monthly Hub dock with live custody balances, spring search drawer, and faster M3E components.',
    ],
  ),
  ChangelogEntry(
    version: '3.6.0',
    title: 'Morphing Monthly Hub Dock, 1-Tap Call & Scroll Polish',
    date: 'Dec 2026',
    highlights: [
      'Monthly Hub KPIs now morph smoothly into a pinned 2-row micro-dock as you scroll (or a 1-row bar on wide screens) with snap-to-rest motion.',
      'Added a 1-tap Call button right in the footer of every Monthly Hub row whose customer has a phone number.',
      'Added interactive draggable scrollbars and preserved your scroll position across reloads, filter changes, and Accounts / Monthly Hub switches.',
    ],
  ),
  ChangelogEntry(
    version: '3.5.0',
    title: 'Live Monthly Hub KPIs & Passbook Redesign',
    date: 'Dec 2026',
    highlights: [
      'Redesigned Monthly Hub with a live In hand card (Cash, UPI, Bank, Cheque), Due / Overdue / Receivable / Settled tiles, and an inline Paid to PO strip.',
      'Redesigned RD Passbook with running principal balances, Paid and PO dates inside status chips, and a collapsible Opening balance row.',
      'Unified RD Detail balance header and streamlined Receipts tab with running PO visit balances.',
    ],
  ),
  ChangelogEntry(
    version: '3.4.0',
    title: 'Monthly Hub Accuracy & Extended RD Edit Fixes',
    date: 'Dec 2026',
    highlights: [
      'Partial payments collected on arrears accounts now show immediately under In hand on both Monthly Hub and Dashboard.',
      'Switching to past or future months in Monthly Hub now scopes all KPIs, rows, and filters strictly to that month.',
      'Fixed saving Account Notes and edits on extended 10-year RDs with more than 60 paid installments, with accurate maturity previews.',
      'Backend database performance, security policy, and automated log maintenance improvements.',
    ],
  ),
  ChangelogEntry(
    version: '3.3.0',
    title: 'Account Notes & Clear Month-Year Labels',
    date: 'Dec 2026',
    highlights: [
      'Add a 1-line Account Note to any RD or One-Time Deposit to tell same-name accounts apart, searchable in Monthly Hub and deposit lists.',
      'Month and year labels now appear everywhere across Passbook, Monthly Hub, Collect, Deposit, and Transactions instead of bare installment numbers.',
      'Cleaner Monthly Hub rows with full arrears ranges and a single unified Owes line showing from-pocket amounts on RD details.',
      'Hardened arrears tracking, past-maturity float visibility, and account term locks.',
    ],
  ),
  ChangelogEntry(
    version: '3.2.1',
    title: 'In-App Updates & Smoother Back Transitions',
    date: 'Dec 2026',
    highlights: [
      'Automatic Google Play in-app update prompts on Android with background downloads and a one-tap Restart banner.',
      'Smoother Android predictive-back animations when top mode banners are active.',
    ],
  ),
  ChangelogEntry(
    version: '3.2.0',
    title: 'Safe Closure, Discontinued RDs & Extensions',
    date: 'Dec 2026',
    highlights: [
      'Guided Close Account sheet with reasons, closure date, lock-in advisories, and live RD receivable or cash-in-hand warnings.',
      'Track discontinued RDs for 5-year maturity payout without cluttering the Monthly Hub, with one-tap Revive.',
      'Extend active RDs by 5 years (with or without monthly deposits) and Time Deposits at maturity-date rates with live previews.',
      'Read-only closed passbooks, smoother Hero transitions, and cleaner Create/Edit forms.',
    ],
  ),
  ChangelogEntry(
    version: '3.1.0',
    title: 'Dashboard Command Center & Polish',
    date: 'Nov 2026',
    highlights: [
      'Redesigned Dashboard Command Center with live RD progress, portfolio value hero, scheme mix, and FY chart (now the default start tab).',
      'Spring-physics sheets, deduplicated snacks, semantic haptics, and tap-active-tab scroll-to-top.',
      'Live Indian phone, Aadhaar, and PAN formatting that cleans up pasted numbers automatically.',
      'Startup crash resilience, in-app What\'s New sheet, and faster Web loading with dynamic tab titles.',
    ],
  ),
  ChangelogEntry(
    version: '3.0.0',
    title: 'Material 3 Expressive & Pocket Flipbook Refresh',
    date: 'Nov 2026',
    highlights: [
      'Complete Material 3 Expressive redesign with official Roboto Flex variable typography and Pocket Flipbook app icon.',
      'Redesigned Monthly Hub flipbook and RD Passbook with 2-step status chips and PO deposit receipts.',
      'Full Agent Profile & Settings with license tracking, privacy masking, and redesigned Create/Edit forms.',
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
