# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [3.7.0+33] - 2027-01-01

Holistic Material 3 Expressive adaptive & responsive workspaces across phone, foldable, tablet, desktop, and web, physical Agent Cash Custody with bidirectional transfers, live statutory Closure Payout Valuation, a 7-slot scroll-morphing Monthly Hub dock with spring search drawer, Flutter 3.50.4 / Dart 3.14.4 + official M3E component graduation, and Supabase index/RLS hardening.

### Added
- **Adaptive & Responsive Multi-Screen Workspaces (`lib/core/layout/window_layout.dart`, `lib/core/widgets/{layout,entity,shells}/`, `app_navigation.dart`, `app_adaptive_sheet.dart`)**:
  - Built aspect-filtered `WindowLayoutScope` (M3 5-tier width & 3-tier height classes, foldable hinge splitting via `resolveLocalHingeSplit`), `AppPageContainer`, `AppScrollPage`, container-query `AdaptivePair` / `TwoColumnFormBody`, `SupportingPaneScaffold`, and URL-synced `?selected=<id>` two-pane `ListDetailScaffold` (with `150ms` detail crossfades and isolated `PrimaryScrollController`) across Customers, One-Time Deposits, and RD Accounts.
  - Redesigned the desktop Monthly Hub into a 2-pane Operations Workbench with sticky KPI sidebar, inline toolbar, and sequential horizontal ledger rows; upgraded RD/OTD/Customer/Profile Detail screens and Deposit Forms to 2-pane supporting workspaces (sticky live `InvestmentProjectionCard`, flattened `Passbook | Payments | PO Deposits` RD Detail tabs, unified `Skeletonizer` first-load balance shimmer, and 2-column Customer/Profile forms).
  - Rebuilt `AppNavigationRail` directly on `material_ui` (`96 ↔ 224dp` smooth toggle), promoted Create CTAs into `ShellAppBar` and `CustomerDetailScreen` header actions on `Expanded+` (zero floating FABs on tablet/desktop), added dedicated trailing scrollbar gutters, and unified overlays onto two semantic roles (`AppSheetRole.modal` 460dp centered dialog with M3E spring entrance and `AppSheetRole.inspector` 380dp trailing side sheet for `RDMonthInspectorSheet`).
- **Agent Cash Custody & Bidirectional Transfers (`20261225000000_agent_cash_custody.sql`, `lib/features/recurring_deposits/`)**:
  - Decoupled physical custody (`Cash bag` / `In bank` / `Cheques`) from customer payment modes with `public.agent_cash_transfers`, nullable `rd_po_deposits.payment_mode`, symmetric `rd_ledger_summary.custody_delta_{cash,bank,cheque}`, `apply_rd_ledger_change` projection, and SQL contract `CASE 30`.
  - Added the `Move ›` Custody strip & bidirectional `RDCashTransferSheet` (live two-basket preview, ₹500 ATM round-down helper, idempotent UUIDv7 retries, bounded recent history, confirmed delete) and a Post Office counter payment mode selector in `RDDepositSheet`.
- **Live Statutory Closure Payout Valuation (`closure_valuation.dart`, `closure_valuation_calculator.dart`, `closure_payout_card.dart`, `close_deposit_sheet.dart`)**:
  - Added pure statutory payout estimation across RD, TD, MIS, KVP, and NSC (`ClosureValuation`: `matured`, `premature`, `lockedIn`; POSA 4% / penalty / surrender rules) with shared `Valuation*` primitives and `BaseDeposit.estimateClosure(...)`.
  - Surfaced live `ClosurePayoutCard` inside `CloseDepositSheet`, strictly enforced statutory lock-in guards on `Premature` closures (keeping `No Longer Servicing` enabled and adding RD 3Y lock-in Discontinue nudges), and added a deposited-corpus summary to `_DiscontinueRDSheet`.
- **7-Slot Monthly Hub Scroll-Morphing Dock & Spring Search Drawer (`rd_hub_layout.dart`, `rd_hub_header.dart`, `rd_monthly_operations_view.dart`)**:
  - Promoted live `Cash bag` / `In bank` custody and the `🔍` toggle into first-class morphing dock slots (`In hand | Cash bag & In bank › | 🔍` over `1×4` cluster on mobile/tablet), unpinned the inline toolbar (`+114dp` reclaimed while scrolled), and wired a pinned M3E spring Search Drawer with active-filter badge and Back-to-close.

### Changed
- **Flutter `3.50.4` / Dart `3.14.4`, Package Upgrades & Official `material_ui 1.14` M3E Graduation (`pubspec.yaml`, `app_typography.dart`, `app_theme.dart`, `app_button.dart`, `app_loading_indicator.dart`, `app_linear_progress.dart`, `app_entrance.dart`)**:
  - Upgraded Flutter `3.47.2 → 3.50.4`, Dart `3.13.2 → 3.14.4`, AGP `9.3.1`, all 21 direct + 7 dev packages (`material_ui 1.14.0`, `motor 2.0.0`, `skeletonizer 3.0.0`, `firebase_core 5.3.0`, `firebase_crashlytics 6.2.0`, `supabase_flutter 2.18.6`, `hooks_riverpod 3.5.0`, `go_router 18.2.1`, etc.), and iOS `15.0` / macOS `11.0` deployment targets.
  - Graduated `AppButton`, `AppLoadingIndicator`, `AppLinearProgress`, and `Typography.material2025` onto official `material_ui 1.14` M3E APIs; dropped 5 redundant direct packages (`envied`, `envied_generator`, `animations`, `flutter_animate`, `flutter_staggered_grid_view`) in favor of `--dart-define-from-file=config/<env>.json`, native `FadeForwardsPageTransitionsBuilder`, and single-ticker `motor 2.0.0` `TrackBuilder` (`AppEntrance`, `AppRemovalCollapse`, `_AppSnackPill`).
  - Enabled Web Wasm `--web-content-hash --no-deprecated-js-interop` with strict immutable asset caching and entrypoint revalidation in `firebase.json`, and configured Supabase `RealtimeLifecycleOptions(disconnectAfterPause: 45s)`.

### Security & Infrastructure
- **Database Index & RLS Hardening (`20261221040517_drop_redundant_indexes_and_inline_owns_account.sql`)**:
  - Dropped 4 redundant left-prefix B-tree indexes covered by existing composite indexes, inlined account ownership checks across all 10 `INSERT`/`UPDATE` RLS policies, and dropped `public.owns_account(UUID)` from the exposed Data API.
- **Runtime Safety, Telemetry & CI Architecture Guards (`acting_as_controller.dart`, `supabase_repository_support.dart`, `app_provider_observer.dart`, `env.dart`, `architecture_invariants_test.dart`)**:
  - Closed the fail-open auth guard in `ActingAsController`, unified Supabase error/stream telemetry via `guardSupabaseCall` and `SupabaseResultStreamX`, wired Riverpod 3 root `postfolioProviderRetry` + `AppProviderObserver`, added fail-closed `Env.assertConfigured()` and blank Google OAuth client ID guards, and expanded CI static architecture invariants to 15 guards (including presentation DAG, prerelease pin, and `firebase.json` cache safety).

### Notes
- Includes 2 additive Supabase migrations (`20261221040517_drop_redundant_indexes_and_inline_owns_account.sql`, `20261225000000_agent_cash_custody.sql`), applied via `release.yml`'s pre-migration backup, dry-run, and approval-gated `migrate-production-db` job before publishing.

## [3.6.0+32] - 2026-12-19

Smooth scroll-morphing Monthly Hub KPI micro-dock, 1-tap Call buttons on Monthly Hub rows, interactive M3E scrollbars with scroll preservation, and soft-launched Android Contacts Sync foundation.

### Added
- **Monthly Hub Scroll-Morphing 2-Row KPI Micro-Dock (`rd_hub_layout.dart`, `rd_hub_header.dart`, `rd_monthly_operations_view.dart`)**:
  - Continuously morphs all 5 live KPI tiles (**In hand**, **Due**, **Overdue**, **Receivable**, **Settled**) into a pinned 2-row micro-dock on mobile/tablet (and 1-row 5-tile dock on `>= 840dp` desktop, with non-pinned fallback above `1.3x` text scale), including a smooth `In hand` proportional-bar glide with zero overlap, snap-to-rest scroll settling, and zero-lag Collect/Deposit feedback.
- **1-Tap Call Button on Monthly Hub Rows (`rd_monthly_operation_item.dart`, `rd_monthly_operations_controller.dart`, `rd_monthly_operation_card.dart`, `rd_hub_list.dart`)**:
  - Surfaced a `48dp` M3E Call button directly in the footer of every Monthly Hub row (unpaid, in-hand, settled, and Paid to PO) whose customer has a usable phone number.
- **Interactive Scrollbars & Scroll Position Preservation (`app_scroll_behavior.dart`, `app_widget_themes.dart`, `entity_list_body.dart`, `tab_scroll_scope.dart`)**:
  - Enabled interactive draggable M3E scrollbars (`48dp` minimum thumb, primary drag highlight), preserved scroll offsets across async reloads and Accounts ⇄ Monthly Hub switches, kept the Monthly Hub toolbar pinned on filter/search changes, and smoothed tab scroll-to-top motion.
- **Soft-Launched Android Device Contacts Sync Foundation (`lib/features/contacts_sync/`, `android/app/src/`)**:
  - Added flavor-isolated Android `AccountAuthenticator`, `SyncAdapter`, `ContactsSyncManager`, and pure Dart sync layers (kept gated off via `MethodChannelContactsSyncBridge.featureEnabled = false` until the planned Household / Account Maintainer feature ships).

### Notes
- Zero Supabase database migrations since `v3.5.0+31`.

## [3.5.0+31] - 2026-12-14

Redesigned live Monthly Hub KPIs with 4-mode In-hand breakdown (Cash, UPI, Bank, Cheque) and inline Paid to PO, plus a physical India Post–style RD Passbook and unified RD Detail balance header.

### Added
- **Live Monthly Hub KPIs & 4-Mode In-Hand Breakdown (`20261214000000_rd_summary_cash_in_hand_modes.sql`, `rd_hub_header.dart`, `rd_hub_toolbar.dart`, `rd_monthly_operations_controller.dart`)**:
  - Replaced the month-scoped header switcher and progress bar with a 100% live operational layout: a Hero **In hand** card with a 4-mode proportional bar and filter toolbar (`All | Cash | UPI | Bank | Chq`), a 2×2 M3E cluster (**Due**, **Overdue**, **Receivable**, **Settled**) with zero rupee overlap, and a connected inline **Paid to PO** monthly strip (`‹ MMM yyyy ›`).
  - Added `cash_in_hand_bank` and `cash_in_hand_cheque` columns to `public.rd_ledger_summary` and updated `public.apply_rd_ledger_change` + SQL contract `CASE 29`.
  - Unified `DashboardCalculator.computeCurrentMonthRdProgress` onto the exact same live `In hand`, `Overdue`, and `Settled` predicates.
- **RD Passbook & Detail Balance Header Redesign (`rd_detail_balance_header.dart`, `rd_yearly_accordion.dart`, `rd_installment_tile.dart`, `rd_month_inspector_card.dart`, `rd_transactions_section.dart`)**:
  - Redesigned the RD Passbook to mirror a physical India Post passbook with Paid and PO dates inside the 2-step `RDHubStageCapsule`, principal-only running balances (`Bal ₹X`), year-end balances, and a collapsible `Opening balance · N months` row for pre-onboarding installments.
  - Unified the RD Detail header into a single M3E tonal `RDDetailBalanceHeader` combining paid-to-date principal progress (`₹X of ₹Y`), status pills, contextual `Collect` / `Post Office options`, and conditional PO deposit strip.
  - Renamed the `Transactions` tab to **Receipts** with running balances on PO deposit visits, added `Collected on` and `Passbook balance` to `RDMonthInspectorSheet`, and deduplicated undo-PO-deposit handling into `confirmAndUndoLatestPoDeposit`.

### Notes
- Includes 1 additive Supabase migration (`20261214000000_rd_summary_cash_in_hand_modes.sql`), applied via `release.yml`'s approval-gated `migrate-production-db` job before publishing.

## [3.4.0+30] - 2026-12-07

Accurate Monthly Hub partial in-hand KPIs and month-scoped switching, extended 10-year RD edit validation and previews, and Supabase Free-tier advisor & `pg_cron` hardening.

### Fixed
- **Monthly Hub Partial In-Hand Cash & Month-Scoped KPIs (`rd_monthly_operation_item.dart`, `rd_monthly_operations_controller.dart`, `dashboard_models.dart`)**:
  - Included partial undeposited cash-in-hand (where `readyForPoCount == 0`) in the current-month **In hand** KPI, filter, card caption (`"₹X in hand"`), and Dashboard `inHandAmount`.
  - Scoped past and future Monthly Hub views (`RDHubMonthScope { past, current, future }`) strictly to the viewed month's installment with zero cross-month float leakage across all 4 KPI tiles, row headlines, filters, and TalkBack semantics.
- **Extended 10-Year RD & TD Edit Forms (`recurring_deposit_model.dart`, `recurring_deposits_controller.dart`, `use_recurring_deposit_form.dart`, `recurring_deposit_form_screen.dart`, `use_one_time_deposit_form.dart`)**:
  - Loaded `existing.extensions` before validating RD edits and expanded `initialPaidInstallments` validation, input formatting, and onboarding calendar preview to account for `withDeposits` extension months (up to 120 months), fixing save failures on extended 10-year RDs.
  - Passed deposit `extensions` into live Edit projections for both RD and OTD and displayed effective total tenure in locked RD terms.

### Security & Infrastructure
- **Supabase Advisor Hardening & Automated Log Pruning (`20261207000000_pg_cron_and_advisor_hardening.sql`)**:
  - Enabled `pg_cron` with weekly pruning (`> 60 days`) on `app_error_logs`, upgraded all 30 `public` RLS policies to `(SELECT auth.uid())` / `(SELECT public.is_admin())` `InitPlan` scoped `TO authenticated`, added missing FK indexes, dropped duplicate `idx_user_roles_user_id`, and added `supabase db lint` + `supabase config validate` to CI.

### Notes
- Includes 1 additive Supabase migration (`20261207000000_pg_cron_and_advisor_hardening.sql`), applied via `release.yml`'s approval-gated `migrate-production-db` job before publishing.

## [3.3.0+29] - 2026-12-06

Account Notes for disambiguating same-name RD & OTD accounts, calendar month-year labels across every RD screen and sheet, unified RD Detail owes/from-pocket display, and hardened Monthly Hub arrears stacking & deposit structural integrity guards.

### Added
- **Account Notes on RD & OTD (`20261206000000_deposit_notes.sql`)**:
  - Added optional 1-line `Account Note` (`notes TEXT`, 80-char normalized limit via `BaseDeposit.maxNoteLength`) to both `recurring_deposits` and `one_time_deposits`, always editable even on ledger-locked or extended accounts.
  - Surfaced `Account Note` directly under the customer name on Monthly Hub cards, RD/OTD list tiles, Collect/Deposit sheet headers (`rdAccountIdentity`), and Account Info on both detail screens, and indexed it in Monthly Hub, RD, and OTD search.
- **Calendar Month-Year Labels Across All RD Surfaces**:
  - Replaced bare `Inst N`, `Inst 0`, `Inst X–X`, year-less dates, and ordinal-only `Year N` accordion headers with unified calendar labels (`Nov 2026 (#14)`, `Oct–Nov 2026 (#13–14)`, `Year 3 · Apr 2025 – Mar 2026`) across RD Detail, Passbook, Month Inspector, Collect/Deposit sheets, Transactions, and Monthly Hub.
  - Added live calendar preview (`Through Dec 2026 · Next due: Jan 2027`) for onboarding baseline installments on Create/Edit RD forms, and showed the full unpaid month range (`Sep–Dec 2026 (#11–14)`) on Monthly Hub rows with carried arrears.
- **Deposit Structural Integrity & Atomic Cache Invalidation (`20261205000000_deposit_integrity_and_cache_invalidation.sql`)**:
  - Added `rd_ledger_summary.is_stale` + hybrid invalidation triggers (`DELETE` on fact-free RDs, `is_stale = true` on fact-bearing RDs) and table-level `BEFORE UPDATE` locks protecting RD ledger-activity terms and RD/OTD extension-coupled base terms.

### Changed
- **RD Detail Header & Monthly Hub Clarity**:
  - Unified RD Detail `Owes` and `Receivable` into a single debt line (`Owes ₹10,000 (from pocket)` in purple when all debt is from pocket, or `Owes ₹2,000 (₹1,000 from pocket)` when mixed) via pure domain `RDOwedBreakdown`.
  - Removed the redundant `A/c …XXXX` tail from Monthly Hub row subtitles so rows stay focused on month/range, due date, and optional Account Note.

### Fixed
- **Monthly Hub Arrears Self-Healing & Agent Float Visibility**:
  - Fixed a stale `rd_ledger_summary` rebuild race when editing RD terms (`saveRecurringDeposit` now projects from the saved deposit directly) and added `effectivePaidThroughNo` self-healing.
  - Kept past-maturity active RDs and discontinued/`withoutDeposits` RDs visible in Monthly Hub & `globalAgentFloat` while unresolved obligations or agent float remain, and surfaced prior in-hand `Deposit` actions on unpaid Hub rows.

### Notes
- Includes 2 additive Supabase migrations (`20261205000000_deposit_integrity_and_cache_invalidation.sql`, `20261206000000_deposit_notes.sql`), applied via `release.yml`'s approval-gated `migrate-production-db` job before publishing.

## [3.2.1+28] - 2026-12-05

Google Play In-App Updates on Android, smoother predictive-back transitions under root banners, and hardened CI/CD release & nightly backup workflows.

### Added
- **Android Google Play In-App Updates (`features/app_update/`)**:
  - Added `in_app_update: ^5.0.0` behind a pure DDD policy (`PlayUpdateSnapshot` + `decidePlayUpdate`), `GooglePlayAppUpdateService` (restricted to non-debug, non-staging Android builds with silent error fallback), and `keepAlive` `AppUpdateController` with 24-hour flexible prompt cooldown, priority `>= 4` immediate updates, and immediate `onHide → onShow` foreground resume checks.
  - Added compact, dismissible M3E `AppUpdateBanner` floating cleanly above `AppNavigationBar` with **Restart** and **Close** actions and `2.0x` large-text layout adaptation.
- **CI/CD & Backup Hardening**:
  - Redesigned `.github/workflows/backup.yml` (compressed `pg_dump -Fc`, TOC verification, GFS Google Drive retention) and `.github/workflows/release.yml` (parallel Android/Web builds, approval-gated `production-db` migrations, SLSA build provenance attestations, auto store-listing sync, and Firebase Web smoke checks).
  - Pinned all GitHub Actions to 40-char commit SHAs and added grouped monthly Dependabot updates.

### Fixed
- **Root Banner Predictive-Back Corners (`lib/main.dart`)**: Refactored `_AppBannerFrame` from a shrinking `Column` into a full-screen `Stack` with dynamic `MediaQuery.padding.top` injection so Android predictive-back transitions align with the physical display bezel instead of curving below `ActingAsBanner`, `DemoBanner`, or `LocalBackendBanner`.

### Notes
- Zero Supabase migrations required since `v3.2.0+26`.

## [3.2.0+26] - 2026-12-05

Guided deposit lifecycle & safe closure (Discontinued RDs, closure reasons/dates/notes, live receivable & cash-in-hand warnings), India Post scheme extensions (RD +5Y with/without deposits & TD +tenure with segmented-rate projections), stricter DDD & form invariants, and detail motion consistency.

### Added
- **Deposit Lifecycle, Discontinuation & Safe Closure**:
  - Split `DepositStatus` into compile-time-safe `RecurringDepositStatus` (`active | discontinued | closed`), `OneTimeDepositStatus` (`active | closed`), and `ClosureReason` (`matured | premature | handedOff`) with `discontinued_at`, `closed_at`, `closure_reason`, and `closure_notes` columns (`20261204000000_deposit_lifecycle.sql`).
  - Added shared `CloseDepositSheet` with smart default reasons, editable closure dates, optional notes, statutory lock-in advisories (RD < 3Y, TD < 6m, MIS < 1Y, KVP < 2.5Y, NSC voluntary), and live RD receivable / cash-in-hand warnings with inline **`Settle ₹X now`** and **`Close anyway`** flows.
  - Added **Discontinue RD** & **Revive RD** flows: discontinued RDs leave the Monthly Hub and Active RD Monthly Book, freeze ledger default-fee accrual at `discontinuedAt`, and stay visible in the RD list (default `[active, discontinued]` via `rd_status_filters_v2`) and Customer Detail open section with live 5-year maturity tracking.
  - Added read-only Passbook & Transactions banners/guards on closed and discontinued RDs (while allowing receivable settlement on discontinued RDs) and a **Lifecycle** metadata section on Detail Info tabs.
- **Scheme Extensions (RD +5Y & TD +Tenure)**:
  - Added `public.deposit_extensions` table, RLS, `LATERAL` `extensions` JSONB view aggregation, and `save_deposit_extension` / `delete_deposit_extension` RPCs (`20261204010000_deposit_extensions.sql`).
  - Added `DepositExtension` (with validated `DepositExtension.create`) & `RDExtensionMode` (`withDeposits | withoutDeposits`), order-invariant multi-segment compounding in `ProjectionCalculator` (RD original opening rate + `withoutDeposits` lump-sum continuation; TD maturity-date rate per segment), 120-month RD passbook support, `isCollectingMonthly` Monthly Hub & Dashboard gating, and India Post statutory caps (RD 1×, TD 2×).
  - Added `ExtendDepositSheet` with live polymorphic maturity/payout preview, `DepositExtensionsSection` timeline with latest-only `Remove` (gated on `deposit.isActive` + fail-closed ledger guard against deleting `withDeposits` extensions with installments #61+ paid/deposited), and automatic single-RD `rd_ledger_summary` refresh.
- **Architecture & Developer Experience**:
  - Added `core → features` static import guard (`test/core/architecture_invariants_test.dart`), live local Supabase E2E tests for lifecycle & extensions (`test/supabase_rd_ledger_e2e_test.dart`), and cross-platform `tool/ensure_local_stack.sh` local Supabase + ADB bootstrap script.

### Changed
- **Create & Edit Deposit Forms**: Removed raw status segmented controls from RD and OTD Create/Edit forms so every new deposit starts `Active` and all lifecycle transitions go exclusively through the guided `Close / Discontinue / Revive / Reopen` sheets.
- **Shared Sheet Chrome**: Extracted `AppSheetHeader`, removed `hostContext` retention across modal boundaries, and added cold-cache `AsyncLoading` guards on both Close & Discontinue sheets.

### Fixed
- **Detail Motion Consistency**: Unified Hero-first detail entrances across RD, OTD, Customer, and Profile screens (`AppMotion.slideDistance = 16.0`), eliminated competing Hero stagger jumps, and animated Customer Detail's `Closed (N)` disclosure with `AnimatedSize`.
- **Ledger Accuracy on Closed/Discontinued RDs**: Frozen `RDLedgerProjector` evaluation at `discontinuedAt` / `closedAt` (with `maturityDate` fallback for legacy closed rows) so stopped accounts no longer accrue overdue fees indefinitely.

### Notes
- **Hosted Supabase Migrations Required Before Tagging**: Apply `20261204000000_deposit_lifecycle.sql` and `20261204010000_deposit_extensions.sql` via `supabase db push` (after backing up production) **before** pushing tag `v3.2.0+26`. Both migrations are purely additive (zero data modifications) and backward-compatible with `v3.1.0+25` clients until an RD is marked `discontinued`.

## [3.1.0+25] - 2026-11-30

Redesigned Material 3 Expressive Dashboard Command Center, startup & lifecycle resilience, live KYC/phone input formatters, spring-physics sheets & deduplicated snacks, Flutter Web boot/SEO/transition polish, in-app What's New & unified Play Store release notes, and static architecture guardrails.

### Added
- **Dashboard M3E Command Center**: Compact current-month RD collection progress (`DashboardRdProgressCard`), tonal Portfolio Value Hero (`Active OTD Book` + `RD Monthly Book`) and interactive book counters (`DashboardMetricsRow`), proportional 4-color `Scheme Allocation` bar + 2×2 tonal grid (`DashboardSchemeBreakdown`), upgraded Indian FY `New Business` bar chart with YoY delta pill and single-select `OTD | RD | TD | MIS | NSC | KVP` scopes (`DashboardChartSection`), Indian `toCompactRupeeFormat()` (`Cr`/`L`), and ephemeral in-memory `applyPreset(...)` filter presets.
- **Startup & Lifecycle Resilience**: Pre-`runApp` `Bootstrap.run` with zero-dependency `LaunchFailureApp` retry/diagnostics screen, `AppFriendlyErrorView` (`ErrorWidget.builder`), quiet `AppResumeListener` refresh after 5 minutes away, selective `StorageService.clearUserData()` on logout, and `NullableStringDisplayX` / `toRelativeOrAppFormat(now)` / `toIndianCount()` display guards.
- **Forms, Scrolling & Tactile Polish**: Live Indian phone (`XXXXX XXXXX`), Aadhaar (`XXXX XXXX XXXX`), PAN, name, and max-numeric input formatters; drag-to-dismiss keyboards and modal unfocus guards; app-wide vertical `AppScrollBehavior`, `TabScrollScope` tap-active-tab scroll-to-top, edge-to-edge `AppBottomPadding`, and `ProgressiveFade` / `HorizontalEdgeFade`; spring-physics sheets (`AppExpressiveSheetRoute` + `StupidSimpleSheetRoute`), deduplicated `AppSnackOverlay`, semantic `AppHaptics` (Android touch constants), M3E `Switch` thumb icons, and `AppRemovalCollapse`.
- **Flutter Web Polish**: Dark-mode-aware boot progress splash (`web/index.html`), Open Graph & Twitter Card metadata (`web/og-image.png`), dynamic browser tab titles (`RouteTitle` + per-entity detail `Title`), instant Web page transitions (`Duration.zero`), and DPR-scaled `ResizeImage` avatar fades.
- **In-App What's New & Unified Play Store Notes**: `features/whats_new/` (`WhatsNewSheet` + `WhatsNewController` skipping fresh installs) backed by `appChangelogEntries` and exported to `whatsnew/whatsnew-en-US` via `tool/export_play_whatsnew.dart` in `release.yml`.
- **Static CI Architecture Guardrails**: Added 8 static invariant tests (`test/core/architecture_invariants_test.dart`) enforcing DDD import boundaries, `AppIcon` wrapper usage, zero `DateTime.now()` in `domain/`, zero bare `fontWeight:` overrides on `RobotoFlex`, zero hardcoded `Text('...')`, zero raw numeric spacing/radii, zero bypassed Material primitives in `lib/features/`, and Riverpod 3 pre-`await` `ref.watch` / `ref.mounted` safety.

### Changed
- **Default Start Tab**: Switched default `AppStartTab` from `customers` to `dashboard` (preserving existing saved preferences in `SharedPreferences`).
- **Store Assets, Tokens & Docs**: Regenerated Play Store screenshots for the redesigned Dashboard, tokenized crash-boundary spacing/durations/opacities/`AppTheme.seedColor`, and updated the `release-manager` skill, `.agents/rules/`, and `docs/`.

### Fixed
- **Predictive Back & Typography**: Fixed duplicate Hero flight assertion (`EntityHeroBackSwipe`) on rapid cancel-and-reswipe back gestures; fixed `RobotoFlex` variable-font `wght` overrides on Dashboard FY axis labels, `AppSnackCard`, and `AppFriendlyErrorView`; raised `AppSnackCard` Undo button to `48dp` (`AppDimensions.minTapTarget`).
- **Riverpod 3 Async Lifecycle & `UnmountedRefException`**: Decoupled `RDMonthlyOperationsActions.ensureSummaries` from the `autoDispose` `monthlyOperationItemsProvider` UI projection (reading `recurringDepositsControllerProvider` under a scoped listener and accepting an explicit `month` so `DashboardScreen` always backfills the current month cleanly), moved all unconditional `ref.watch(...)` calls before the first `await` across `rdLedgerFacts`, `rdLedgerProjection`, `monthlyOperationItems`, `filteredOneTimeDeposits`, `filteredRecurringDeposits`, and `isAdmin`, and added `ref.mounted` guards after async gaps in `DemoMode`, `ProfileController`, and `AuthController`.
- **Dashboard & Support Fallbacks**: Fixed `DashboardSchemeBreakdown` stretched bar height and first-launch `ensureSummaries()` RD progress hydration; added copy-email snack fallback in `SettingsScreen` when no mail client handles `mailto:`.

### Notes
- **Hosted Supabase Migrations**: Zero database migrations required since `v3.0.0+24`.

## [3.0.0+24] - 2026-11-28

Complete Material 3 Expressive redesign, official Roboto Flex typography, Pocket Flipbook icon, Monthly Hub & RD Passbook overhaul, Agent Profile & Settings, and redesigned Create/Edit forms.

### Added
- **Material 3 Expressive Design System**: Tonal container hierarchy (`page` → `raised` → `inset`), grouped row seams (`AppGroup`), official expressive buttons and split/segmented controls (`M3ETheme`), custom Material shape avatars (`EntityAvatar`), cross-screen Hero morphing, predictive back gestures, spring-driven physics, and expandable navigation rail on desktop/tablet (`>= 840dp`).
- **Official Roboto Flex Reference Typography**: Variable font (`wght` + per-role `opsz`) with optical tracking and tabular numerals across all 15 baseline and emphasized type scales.
- **Pocket Flipbook App Icon & Splash**: Unified top-bound flipbook brand mark with Android adaptive & Material You monochrome icons, Android 12+ Light/Dark splash screens, iOS 18 dark/tinted icons, desktop/web PWA icons, and refreshed Play Store graphics.
- **Monthly Hub Flipbook Redesign**: Serial-first `Accounts ⇄ Monthly Hub` workflow with 4 non-overlapping tap-to-filter KPIs (`To collect` + overdue badge, `In hand`, `Paid to PO`, `Receivable`), compact 2-step `Customer | PO` chips, `1–15` / `16–EOM` due-window chips, `Overdue first` / `Serial #` / `Name` sorting, and `Not paid yet? Deposit from pocket` inside the Collect sheet.
- **Agent Profile, Preferences & Privacy**: Dedicated Agent Profile (display name, DOP Agent ID, linked branch, multi-select `MPKBY` / `SAS` schemes with separate license expiry badges, KYC, and commission SB account) plus Settings for theme, wallpaper dynamic colors, default start tab, optional Aadhaar/PAN masking with tap-to-reveal, haptic feedback toggle, and privacy/licensing info.
- **Admin Acting-As & Demo Reset**: Admin switch-account mode with audit logging and DC Universe Demo Mode with a 1-tap `Reset` banner action.

### Changed
- **RD Passbook & Transactions Parity**: Unified top Passbook Next Due + In-Hand PO rows, added `4dp` clipped left status stripes and 2-step chips on every installment row, split Transactions into `Payments` and `PO Deposits` (`Inst X–Y` visit receipts with latest-visit `Undo`), and switched detail opening tabs to `Account Info` + pull-to-refresh.
- **Redesigned Forms & Edit Screens**: Borderless rounded tonal `inset` inputs with clean inside-pill labels, `EntityListTile` Edit Context headers, Hero currency fields, responsive 2-column field pairs, compact read-only `Locked Financial Terms` cards for active RDs, collapsible onboarding balance fields on Create RD, and contextual dirty-aware `Create` / `Save Changes` footer buttons.
- **Distribution & Quality**: Added `.aab` upload for Google Play Store alongside automated CI coverage gates (`87/83/75/83/83`), Wasm build verification, and `360×800 @ 2.0x` accessibility invariants.

### Fixed
- **Clock Determinism & Financial Colors**: Eliminated `DateTime.now()` calls from widgets in favor of injected clock providers, locked all financial/urgency badges onto WCAG 2.1 AA `AppFinancialColors`, and unified destructive confirmation dialogs.
- **Form & Sheet Edge Cases**: Added dirty `PopScope` guards on `RDDepositSheet` and `RecurringDepositFormScreen` tenure changes, fixed `CustomerSelectionField` sheet search/overflow at `2.0x` text scale, and preserved header Hero continuity across detail/profile routes.

### Notes
- **Hosted Supabase Migrations**: Requires `20261120000000_admin_acting_as.sql` and `20261128000000_agent_profile_fields.sql` (applied to hosted production before tagging `v3.0.0+24`).

## [2.4.0+23] - 2026-11-16

### Added
- **Counter-fee override**: the deposit sheet and each PO visit line accept the default fee the counter actually charged (for example ₹0 on a holiday waiver); the passbook and Hub totals follow it.
- **Theme menu**: System, Light, Dark and Accessible modes, with status colours checked for contrast in each.
- **Copy buttons** for account numbers and identifiers on customer and deposit detail screens.
- **Deep links and reloads**: opening a link or reloading the web app while signed in no longer flashes the login screen; a link opened while signed out returns to the same page after sign-in.
- **Unsaved-changes prompt** when leaving a customer or deposit form with edits.
- **Web error reporting**: uncaught errors on web are recorded in a capped `app_error_logs` table (native builds keep Crashlytics).
- **CI gate** on pull requests (analysis, tests with coverage floors, Wasm build, migrations and SQL contracts on a clean database) and a nightly encrypted database backup workflow.

### Changed
- **Deleting is refused when history exists**: a customer who has deposits, or an RD with payments or PO deposits, can no longer be deleted. Previously the linked records were deleted with it.
- **RD ledger writes are single requests**: a payment, PO deposit, PO visit or undo is stored together with its Hub summary, and tapping Deposit or re-sending a visit after a lost response records it once.
- **Lists load past 1,000 rows** and recover on their own after a failed load or a dropped connection.
- **Financial terms of an RD** cannot be changed when the ledger cannot be read to confirm it has no activity.
- **Forms**: phone numbers accept spaces and hyphens, PAN is upper-cased, Aadhaar/PAN/CIF formats are validated, and forms are width-limited on desktop with a Save button at the bottom.
- **Nominees**: a new nominee defaults to the remaining share, with an allocated-total badge and a Split Evenly action.
- **Destructive actions** on detail screens moved into an overflow menu.
- **Demo Mode** uses fixed, valid sample data.
- Legacy Firestore, Firebase Auth, Analytics and Performance code and SDKs were removed; Firebase remains for Hosting and Crashlytics only.

### Fixed
- **Status toggle data loss**: marking an RD or one-time deposit active/closed from a list no longer clears its nominees or the RD's opening receivable.
- **Hub totals**: a payment recorded right after opening the app was counted twice in the summary; back-to-back payment and fee absorption could overwrite each other.
- **PO visit planner**: turning on "include unready" added every account on the Hub instead of staying within the selected ones.
- **Nominee shares** such as 33.33 + 33.33 + 33.34 were rejected as not adding up to 100%.
- **Dates**: dates entered late in the evening could be stored as the previous day; maturity dates for month-end and 29 February start dates are now correct.
- **KVP** deposits opened between 1 Dec 2011 and 17 Nov 2014 resolve to 8.4% / 8 years 7 months.
- **Amounts** show paise when present (₹2.50, ₹616.67) instead of rounding.
- **Nominee name field** dropped spaces while typing; deleting a middle nominee scrambled the remaining rows.
- **Layout**: no overflow at 360×800 with 2× text size; list rows no longer leave an empty gap on the right on wide screens.

### Security
- Internal database helper functions are no longer callable through the API, signed-out callers have no table or function access, and functions added later are not callable until explicitly granted.

### Notes
- **Apply `20261111000000_v2_4_storage_hardening.sql` to the hosted project before releasing this build** (`docs/setup_guide.md` §2.D). This build calls functions that do not exist before it.
- After the migration, an installed 2.3.1 client still works with two differences until it is updated: deleting a customer who has a savings account fails, and the database no longer blocks a change to a locked RD's financial terms (2.4 enforces that in the app).

## [2.3.1+22] - 2026-11-10

### Fixed
- **Onboarding terms editable on existing RDs**: "Installments deposited at PO so far" and "Opening receivable" were disabled on every edit, so a migrated baseline could not be corrected per account. They now lock only once the RD has a recorded payment or PO deposit, like the other financial terms.

### Changed
- **RD detail tab order**: opens on **Account Info**, then **Passbook**, then **Transactions**. `?tab=` deep links are unchanged.

## [2.3.0+21] - 2026-11-10

### Added
- **RD Ledger (facts-only, sequential)**: Recurring deposits now carry a full collection ledger. Truth is three fact tables — customer payments (`rd_transactions`), Post Office deposit events (`rd_po_deposits`: "next N installments on <date>", as the DOP agent portal records them) and default fees the agent absorbed (`rd_fee_absorptions`). Installment status, default fees, arrears, customer credit and cash in hand are projected on the client by `RDLedgerProjector`; `rd_ledger_summary` is a rebuildable per-RD cache. Single migration `20261110000000_rd_ledger.sql` (ownership-checked RLS, CHECK constraints, terms lock in `save_recurring_deposit`) with an RLS smoke test and a seeded local portfolio.
- **Monthly Hub**: Accounts ⇄ Hub toggle on the RD tab. Header shows To collect, In hand (cash / UPI), Receivable and Arrears as tap-to-filter tiles; month switcher; group-by-customer rows with one primary action (`Collect ₹X` / `Deposit N`) and overflow for fronting from pocket, absorbing a fee and undoing the last PO deposit; serial-first search.
- **PO visit planner**: From the In-hand tile — per account installments and counter amount incl. fee on a chosen date, cash vs UPI totals, >₹20k cash-lot grouping, per-line fronting with a pocket subtotal, one batch per visit with "Undo visit".
- **Passbook detail**: Next-due line, PO strip ("Collected through #N / At PO #M"), yearly accordion of months, month inspector (customer fee, PO fee, fee you bore), PO visit history.
- **Onboarding terms**: "Installments deposited at PO so far" (months up to it are treated as settled on both sides) and "Opening receivable" (money the customer already owes). Both lock once the first payment or PO deposit is recorded.
- **Collection & deposit sheets**: Amount + payment mode (cash / UPI / Chq / bank transfer) + date; deposit sheet quotes the counter amount for the next N months; toasts with Undo and Retry on errors.

### Changed
- **Demo mode** ships seeded payments, PO visits and absorptions so the Hub and passbook are populated offline.
- **Presentation purity**: widgets read the clock from `clockProvider`; no `DateTime.now()` in UI code.
- **Local-stack test suites** run serially (`dart_test.yaml`) to avoid races on the shared GoTrue/realtime containers.

### Notes
- The ledger requires the Supabase backend; the migration must be applied to the hosted project before this build is released. Existing RDs start with `initial_paid_installments = 0` and should be reconciled against the DOP portal before their first payment is recorded.

## [2.2.1+20] - 2026-10-10

### Changed
- **Deposit List & Detail Avatars**: Replaced generic icons in `OneTimeDepositCard`, `OneTimeDepositDetailScreen`, `RecurringDepositCard`, and `RecurringDepositDetailScreen` with scheme/tenure labels (`TD` + `1Y`–`5Y`, `MIS`, `NSC`, `KVP`) and RD serial numbers (`#<serialNo>` with `RD` fallback).
- **Avatar Subtext & Optical Spacing**: Added `leadingSubtext` to `EntityListTile` and `avatarText`/`avatarSubtext` to `EntityDetailHeader` with `TextHeightBehavior` and tokenized spacing (`AppSpacings.gapXxs` / `AppSpacings.gapXs`).
- **Scheme Display Names**: Polished scheme display names in Slang localizations (`en.i18n.yaml`) to remove redundant parenthetical acronym suffixes (`(TD)`, `(MIS)`, `(NSC)`, `(KVP)`, `(RD)`).

## [2.2.0+19] - 2026-10-10

### Added
- **Official Post Office Rate Schedule (`PostalRateService`)**: Implemented historical Ministry of Finance / Department of Posts circular lookup service (`2000-03-01` to Present) across `KVP`, `NSC`, `MIS`, `TD` (`1Y/2Y/3Y/5Y`), and `RD`.
- **Start-Date Auto-Resolution**: Picking an investment `startDate` (or switching scheme/TD tenure) in One-Time Deposit and Recurring Deposit forms now automatically populates the official `Interest Rate (%)` and `Term (Years / Months)` while keeping fields editable for custom passbook overrides.
- **Documentation**: Documented Docker-based Supabase database backup and restore workflows in `docs/setup_guide.md`.

### Changed
- **Contractual Snapshot Pattern**: Enforced write-time rate/tenure resolution via `PostalRateService` and 100% read-time fidelity to the persisted database snapshot across `OneTimeDeposit` and `RecurringDeposit`.
- **Editable KVP Tenure**: Updated `AppDurationInput` (`TenureInputType.derived`) to render side-by-side editable `Term (Years)` and `Term (Months)` fields for KVP.

### Fixed
- **KVP Maturity Accuracy**: Fixed the +1 month rounding overshoot on 1-decimal-place truncated KVP rates (e.g., `7.6%` now resolves to the official `113` months / `9Y 5M` passbook tenure instead of `114` months / `9Y 6M`).
- **KVP Detail Screen Consistency**: Fixed mismatch between the top `KvpMultiplierBanner` and the tenure `DetailItem` on `OneTimeDepositDetailScreen`.

## [2.1.0+18] - 2026-10-08

### Added
- **Performance**: Implemented server-side customer name joins in `one_time_deposit_details_view` and `recurring_deposit_details_view`.
- **Tenant Isolation**: Filtered real-time CDC streams by `agent_id` across Customers, One-Time Deposits, and Recurring Deposits.
- **Single Deposit Providers**: Added `oneTimeDepositById` and `recurringDepositById` family stream providers to lazily load full view details for detail and edit screens.

### Changed
- **Lightweight Streaming**: Streamed raw `customers` table directly in `watchCustomers()`, eliminating 749-row lateral join subqueries on every CDC event.
- **Streamlined Deposit Lists**: Omitted `nominees` in list queries (`watchOneTimeDeposits`, `watchRecurringDeposits`) to bypass `get_account_nominees` lateral joins across all rows.
- **Dumb Widgets**: Eliminated client-side `customerByIdProvider` stream watchers from `OneTimeDepositCard` and `RecurringDepositCard`, resolving customer titles directly from pre-joined data.
- **Architecture**: Decoupled `AuthUser` from business `Agent` domain for bounded-context DDD compliance.
- **Dependencies**: Migrated to standalone `material_ui` and `cupertino_ui` packages. Upgraded Flutter SDK baseline to 3.47.2, Android Gradle Plugin to 9.3.0, and major package dependencies.

### Fixed
- **Web**: Guarded Firebase Crashlytics initialization on Web to prevent unsupported platform crashes.
- **Network Stability**: Eliminated 300+ spawned concurrent WebSocket subscriptions and CDC query loops, resolving Cloudflare/Supabase TLS handshake connection drops (`HandshakeException`) on Wi-Fi networks.

## [2.0.0+17] - 2026-09-02

### Added
- **Android Flavors**: Added `staging` and `prod` build flavors with distinct package suffixes (`dev.darshanas.postfolio.staging` vs `dev.darshanas.postfolio`) and distinguishable app launcher icons.
- **Supabase Architecture**: Implemented parallel Supabase repository layer with Riverpod provider toggling, CQRS views, and atomic RPC stored procedures.
- **Migration Tool**: Built a visual Supabase migrator utility screen with bulk insertion optimization (100x+ speedup) and JIT user account provisioning.
- **Realtime**: Enabled Supabase realtime publication and full replica identity for CDC stream updates.

### Changed
- **Environment**: Standardized local OAuth redirects and site URL to `localhost` to fix connection issues.
- **Schema**: Organized SQL migrations with DRY helper functions, Class Table Inheritance, and automated trigger generation.

### Fixed
- **Supabase**: Resolved duplicate primary key violations on savings accounts and fixed customer, nominee, and deposit update persistence.
- **Security**: Hardened RLS policies and normalized deposit table schemas.

## [1.6.0+16] - 2026-06-26

### Added
- **Migration**: Implemented automatic migration of invalid legacy nominees to customer notes to ensure data integrity.
- **Documentation**: Added comprehensive Supabase migration plan.

### Changed
- **Release**: Migrated Application ID to `dev.darshanas.postfolio` across all platforms.
- **Infrastructure**: Configured production signing and branding assets.
- **Firebase**: Updated Firebase configuration to match the new Application ID.

## [1.5.1+15] - 2026-06-07

### Added
- **Customer**: Added multiline notes field to customer profiles for unstructured metadata.
- **Forms**: Added numeric word translation and robust currency formatting.

### Changed
- **Dashboard**: Show full amount in dashboard chart tooltips.

## [1.5.0+14] - 2026-06-07

### Added
- **Dashboard**: Built analytics dashboard screen with aggregated metrics and interactive charts.
- **Dashboard**: Mapped "Deposits Over Time" chart to use the Indian Financial Year.
- **Dashboard**: Added month-level drill-down functionality to the Financial Year chart.
- **Firestore**: Enabled offline persistence for the Web platform to support cache reading.

### Changed
- **UI/Deposits**: Migrated SchemeType selection from dropdowns to standard M3 Segmented Buttons.
- **UI/Dashboard**: Improved chart formatting by slanting x-axis labels and enhancing button styling.
- **UI/Nominees**: Standardized `NomineesInputSection` layout and spacing.
- **Routing**: Migrated form routing to use temporal push/pop navigation, restoring predictive back gestures.

### Refactored
- **Domain/Deposits**: Extracted and decoupled default sorting logic into domain models.
- **Storage**: Aligned `StorageService` default values with domain models to fix initial UI inconsistencies.

## [1.4.0+13] - 2026-06-03

### Added
- **Architecture**: Implemented type-safe composite sorting architecture.
- **UI/UX**: Added "Reset" button to Sort BottomSheet.
- **Preferences**: Persisted user preferences for sorting and themes.
- **Agent Workflow**: Added release management framework and modular agent rule system.

### Changed
- **UI/UX**: Comprehensive Material 3 UI/UX improvements.
- **Docs**: Consolidated markdown documentation and architecture guidelines.

## [1.3.2+12] - 2026-06-02

### Added
- **RD**: Update default RD list sort to serial number descending.

### Changed
- **UI**: Unify entity list cards and fix deposit sorting.
- **UI/Customers**: Group closed deposits under collapsible history.

### Fixed
- **UI**: Add FAB padding to entity detail scaffold.

## [1.3.1+11] - 2026-06-01

### Added
- **Theming**: Integrated Material Monet dynamic theming.

### Fixed
- **UI Rendering**: Fixed interest rate being incorrectly rounded and displayed as currency.
- **Theming**: Enforced strict accessible theme isolation from dynamic colors.

## [1.3.0+10] - 2026-06-01

### Added
- **Theme Accessibility**: Added accessible color-blind mode with Wong/Tol palette.
- **Deposit Management**: Added quick toggle for Close/Reopen deposit status directly in UI.

### Changed
- **Theming**: Migrated to Material 3 dynamic theming and decoupled static colors.
- **UI Architecture**: Categorized core widgets into sub-folders, extracted `AccessibleThemeToggle`, `ShellAppBar`, and hooks for form components.
- **Conventions**: Updated architecture documentation and enforced Dart 3 pattern matching.

### Fixed
- **UI Rendering**: Refactored `DemoBanner` to use official `MaterialBanner` to prevent theme transition lag.

## [1.2.0+9] - 2026-05-31

### Added
- **Contextual Creation**: Added Speed Dial to Customer Detail page for quick adding of Recurring and One-Time Deposits.
- **Advanced Sorting**: Added ability to sort customers by "Newest First" and "Oldest First" using audit timestamps.
- **Audit Tracking**: Integrated `createdAt`, `updatedAt`, and `migrationSource` into all domain models for better data lineage.
- **Security**: Updated Firestore rules to grant administrative access based on verified email.

### Changed
- **UI Consistency**: Unified FAB and SpeedDial colors and behaviors across all screens for a more cohesive experience.
- **Firestore Layer**: Refactored data layer to use `withConverter` for type-safe document interaction.
- **Migration Tool**: Enhanced CSV parsing logic and added automatic emulator detection.

### Fixed
- **UI/UX**: Resolved a "double inset" keyboard layout bug in Demo Mode.
- **Code Quality**: Resolved several linting and static analysis warnings.

## [1.1.2+8] - 2026-05-31

### Added
- **Firebase Infrastructure**: Integrated Firebase App Distribution / Release Monitoring.
- **Firebase Performance Monitoring**: Added tracing capabilities to monitor app performance.
- **Global Error Reporting**: Integrated Firebase Crashlytics to catch and report errors globally.
- **License**: Added MIT License to the project.
- **Dependabot**: Added Dependabot configuration for automated dependency updates.

### Changed
- **Web App**: Configured Web PWA, limited Firebase hosting releases, and capitalized app name.

## [1.1.1+7] - 2026-05-31

### Added
- **Web App Hosting**: Officially deployed the Flutter web application to Firebase Hosting with full Single Page Application (SPA) routing support for `go_router`.
- **Unified CI/CD**: Upgraded GitHub Actions (`release.yml`) to automatically build and deploy both Mobile (Android APK) and Web applications concurrently whenever a release tag is pushed, ensuring strict feature parity across platforms.

## [1.1.0+6] - 2026-05-31

### Changed
- **UI/UX Polish**: Standardized `AppBar` styling and removed hardcoded typography across the app.
- **Entity Lists**: Streamlined customer card actions and entity list tile layouts, tightening action button spacing.
- **Deposit Cards**: Improved maturity date layout, trailing layout constraints, and status badge visibility.
- **Domain Refactor**: Removed redundant `matured` state from `DepositStatus` and renamed `MaturityUrgency`'s `overdue` to `matured` for cleaner domain logic.

### Fixed
- **Customer Intents**: Hid intent actions (SMS, Phone, WhatsApp) for customers when contact information is missing and fixed native intent launching.
- **Android Builds**: Resolved CI build issues and KGP deprecation warnings for Android.
- **Demo Mode**: Corrected random deposit status generation based on chronological maturity when testing with fake data.

## [1.0.4+5] - 2026-05-25

### Added
- **The "Who Owes Me Money" CRM:** Complete customer management capabilities. The brand-new Customer Profile automatically gathers all One-Time and Recurring Deposits into a single view.
- **Smart Domain Math Engine:** Pure, functional `ProjectionCalculator` now automatically computes maturity amounts, compounding interest, and dynamic "Doubles In" metrics (for KVP).
- **Mini Wall Street Projections:** Added a dynamic `InvestmentProjectionCard` to deposit forms featuring live, stock-ticker-style animations.
- **Rural Internet Survival Kit:** Integrated Firebase Cloud Firestore fully optimized for offline-first usage. The app syncs automatically when a connection is restored.
- **Strict Data Privacy:** All Firestore queries are strictly scoped to the user's `userId`, ensuring zero cross-agent data leakage.
- **Commitment-Free Demo Mode:** Toggle "Demo Mode" on the login screen to bypass authentication and use the app with fake repositories and dummy data.
- **The "Math Police" Validation:** Strictly enforce that Nominee percentage allocations sum exactly to 100%. Added auto-formatting for Rupees, Phones, Aadhaar, and PAN cards.
- **Search, Filter & Sort:** Added a premium Material 3 `SearchBar` across all listing screens, complete with slide-up bottom sheets for quick filtering and sorting.
- **Time-Travel Data Migration:** Robust Flutter-based migration utility (`run_migration.dart`) that parses old CSV ledgers and bootstraps them to Firestore.

### Changed
- **Evicted StatefulWidget:** Replaced all usages of `StatefulWidget` with `flutter_hooks` and `hooks_riverpod` for ephemeral UI state.
- **Form Build Method Diet:** Removed string parsing and mathematical logic out of the UI and moved it into Notifiers and Domain classes.
- **Design System Glow-Up:** Centralized colors, typography, and spacing into a robust `AppTheme`. Deduplicated shared widgets (`AppTextField`, `SegmentedButton`).
- **Fairy Dust & Polish:** Added `flutter_animate` for screen transitions, `skeletonizer` for loading states, and swapped out icons for premium `hugeicons`.
- **Polyglot Formatting:** Integrated `slang` for strict, typed internationalization, centralizing text strings and standardizing date formatting.
- **Developer Experience:** Hooked up local Firebase Emulators (Auth & Firestore) for local development, and documented conventions in `AGENTS.md`.

### Fixed
- **Declarative Routing Therapy:** Replaced `.push()` with strictly declarative `.go()` routing to resolve GoRouter exceptions (`ImperativeRouteMatch.complete`) when using the system back button.
- **Migration Identity Crisis:** Fixed the CSV migration tool so an empty account number doesn't incorrectly flag a row as a duplicate clone.
- **Unauthenticated Existential Dread:** Fixed an issue where the app would crash or pause the debugger if launched without being logged in.
- **Appeasing the Google Sign-In Gods:** Resolved "Account reauth failed" errors on Android by establishing proper SHA-1 debug key registration protocols for multi-machine setups.
- **UI Botox:** Reduced oversized form icons, fixed text truncation on list tiles, and realigned paddings.
- **Domain vs. UI Couples Counseling:** Stripped out rogue invalid properties (e.g., `linkedSavingsAccount`) from domain models and visually enforced `isRequired` fields on UI forms.
- **Sign in issues:** Added a keystore step in the release `yml` to resolve app signing issues causing sign-in failures on distributed builds.

## [1.0.3+4] - 2026-05-15

### Added
- Initial test release.

[1.1.2+8]: https://github.com/Darshan-AS/postfolio/compare/v1.1.1+7...v1.1.2+8
[1.1.1+7]: https://github.com/Darshan-AS/postfolio/compare/v1.1.0+6...v1.1.1+7
[1.1.0+6]: https://github.com/Darshan-AS/postfolio/compare/v1.0.4+5...v1.1.0+6
[1.0.4+5]: https://github.com/Darshan-AS/postfolio/compare/v1.0.3+4...v1.0.4+5
[1.0.3+4]: https://github.com/Darshan-AS/postfolio/releases/tag/v1.0.3+4
