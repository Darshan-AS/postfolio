# Project Tasks & Roadmap

*Updated 2026-12-29: Completed sections from before `2026-12-25` archived from `.agents/tasks.md`.*

## 📞 Monthly Hub 1-Tap Footer Call Button (2026-12-19)
*Log: `.agents/session_logs/2026-12-19_session_3.md`. Zero DB migrations.*
- [x] **Wire Customer Phone Into Hub Rows (`rd_monthly_operation_item.dart`, `rd_monthly_operations_controller.dart`)**: Added `customerPhone` / `hasCustomerPhone` to `RDMonthlyOperationItem` and unified customer resolution via `_resolveCustomersById` across live and `Paid to PO` Hub items.
- [x] **Add Consistent Footer Call Button (`rd_monthly_operation_card.dart`, `rd_hub_list.dart`)**: Added `48dp` M3E Call `IconButton` (matching `CustomerCard`) in the card footer for all rows with a usable customer phone number, wired to `IntentService.launchPhone`, without modifying the `⋮` overflow menu.
- [x] **Tests & Verification (`rd_hub_view_test.dart`)**: Verified unpaid/in-hand/settled rows, `Paid to PO`, blank-phone omission, overflow-menu exclusion, `360×800 @ 2.0x` layout, `dart format` (`0` diffs), `dart analyze --fatal-infos` (`0` issues), **778/778** fast tests, and `ship-audit`.

## ✨ Monthly Hub Continuous Morphing Dock & Zero-Lag Feedback (2026-12-19)
*Log: `.agents/session_logs/2026-12-19_session_2.md`. Zero DB migrations.*
- [x] **Continuous Single-Tree KPI Morphing (`rd_hub_layout.dart`, `rd_hub_header.dart`, `app_group.dart`, `en.i18n.yaml`)**: Removed binary `isCondensed` (`t >= 0.65`) swap and `_SafeMorphViewport` clipping; replaced with continuous `TextStyle.lerp`, `AlignmentDirectional.lerp`, curved 2-phase morph (`_alignPhaseEnd = 0.55`), `detailsFactor`/`detailsOpacity` collapse, `CrossAxisAlignment.stretch` on `proportionalBar`, single-line horizontal mode legend strip, `AppGroupTile.selectedBorderRadius`, and exact `constraints.maxHeight` binding.
- [x] **M3E Snap-to-Rest, Filter Stability & Clean Sheet Feedback (`rd_monthly_operations_view.dart`, `rd_hub_list.dart`, `rd_monthly_operations_controller.dart`, `rd_payment_bottom_sheets.dart`, `rd_deposit_sheet.dart`, `app_motion.dart`)**: Added `ScrollEndNotification` snap-to-rest (`AppMotion.effectsSlowCurve`) and trailing `SliverLayoutBuilder` min-extent stabilizer; removed `220ms` delay, `RDHubKpiPulse*`, `_PulseTileShell`, and `_PulseDeltaChip` in favor of immediate `AppFeedback.showSuccess` + `AnimatedFigure` + `AppLinearProgress` + `RDHubStageCapsule`.
- [x] **Tests & Verification (`rd_hub_dock_morph_and_pulse_test.dart`, `rd_hub_view_test.dart`)**: Verified `dart format` (`0` diffs), `dart analyze --fatal-infos` (`0` issues), and **776/776** fast tests pass.

## ✨ Monthly Hub 2-Row Micro-Dock & Post-Dismiss KPI Pulse (2026-12-19)
*Log: `.agents/session_logs/2026-12-19_session_1.md`. Zero DB migrations.*
- [x] **Pure Morphing Dock Geometry (`rd_hub_layout.dart`, `rd_hub_header.dart`, `rd_monthly_operations_view.dart`, `en.i18n.yaml`)**: Implemented `RDHubDockGeometry` + `RDHubHeaderSliver` (`SliverPersistentHeader(pinned: true)`) morphing all 5 live KPIs into a 2-Row Micro-Dock on mobile/tablet and 1-Row 5-Tile Dock on `>= 840dp` desktop (with non-pinned fallback at `> 1.3x` large text), plus scroll-away `RDHubPaidToPoStrip`.
- [x] **Post-Dismiss KPI Pulse & Smooth Micro-Transitions (`rd_monthly_operations_controller.dart`, `rd_hub_list.dart`, `rd_hub_capsule.dart`, `app_loading_indicator.dart`, `app_motion.dart`)**: Implemented `RDHubKpiPulseState`, `computeRDHubKpiDeltas`, `RDHubKpiPulse`, post-dismiss sheet choreography, `_PulseTileShell` + `_PulseDeltaChip`, animated `RDHubStageCapsule` `_StepChip`, and tweened determinate `AppLinearProgress`.
- [x] **Unit, Widget & Architecture Tests (`rd_hub_dock_morph_and_pulse_test.dart`, `rd_hub_view_test.dart`)**: Verified geometry invariants (`360dp`/`412dp`/`1280dp`, `1.0x`/`1.3x`, RTL), delta computation, reduced-motion safety, scroll-condensed 5-KPI pinning, pulse auto-clear, and fast tests.

## 📜 Scroll Preservation & Interactive Scrollbar Polish (`fix/scroll-ux-polish` — 2026-12-18)
*Log: `.agents/session_logs/2026-12-18_session_1.md`. Zero DB migrations.*
- [x] **Interactive Draggable Scrollbar (`app_dimensions.dart`, `app_scroll_behavior.dart`, `app_widget_themes.dart`, `app_theme.dart`)**: Enabled `interactive: true` in `AppScrollBehavior` and added `AppWidgetThemes.scrollbarTheme` with dedicated tokens, `48dp` `minThumbLength`, and `primary` drag highlight.
- [x] **Preserve Scroll Offset on Reloads & View Switches (`rd_hub_list.dart`, `rd_hub_header.dart`, `entity_list_body.dart`, `app_group.dart`, `async_entity_builder.dart`, `customer_selection_field.dart`, `admin_agent_picker_sheet.dart`, `tab_scroll_scope.dart`, `rd_monthly_operations_view.dart`, `recurring_deposits_screen.dart`, `customers_screen.dart`, `one_time_screen.dart`)**: Handled `AsyncLoading(:final value?)` across lists, detail screens, and picker sheets; gated `RDHubHeader` shimmer on `isLoading && !hasValue`; keyed `_RDHubRow` by `deposit.id`; added session-scoped `PageStorageKey`s for Accounts ⇄ Monthly Hub; and added `useTabScrollController(resetOn: ...)` for filter/sort/search resets.
- [x] **Regression Tests (`scrolling_and_navigation_polish_test.dart`, `rd_hub_view_test.dart`)**: Added widget tests for interactive scrollbar/theme, `EntityListBody` reload & `PageStorageKey` restoration, `useTabScrollController(resetOn: ...)`, and real `recordPayment` Monthly Hub scroll preservation + header shimmer + sort reset (**761/761** fast tests pass).

## 📒 RD Physical Passbook Redesign (`feat/rd-passbook-redesign` — 2026-12-14)
*Executed in dedicated worktree `../postfolio-passbook`; log: `.agents/session_logs/2026-12-14_session_2.md`. Zero DB migrations.*
- [x] **Domain Running Balance & Collection Date (`rd_installment_model.dart`, `rd_ledger_projector.dart`, `rd_ledger_projection.dart`, `rd_ledger_summary.dart`)**: Added `customerPaidOn` (with `RDOpenItem` parity) and principal-only `poRunningBalance`, `RDBaselineSummary`, `RDScheduleYearBucket.endingPoBalance` (grouped by true schedule year), `RDPoVisitEntry.runningBalance`, and `poDepositedPrincipal`.
- [x] **Passbook, Header, Inspector & PO Visits UI (`rd_installment_tile.dart`, `rd_yearly_accordion.dart`, `rd_detail_balance_header.dart`, `recurring_deposit_detail_screen.dart`, `rd_month_inspector_card.dart`, `rd_transactions_section.dart`, `en.i18n.yaml`)**: Added PO/collected dates inside left-aligned `RDHubStageCapsule` and `Bal ₹X` on passbook tiles, collapsible `Opening balance · N months` row for pre-onboarding baseline months, year-end running balance on accordion headers, unified 2-tile `RDDetailBalanceHeader`, `Collected on` & `Passbook balance` in `RDMonthInspectorSheet`, and `Bal ₹X` on `_RDPoVisitsList` cards.
- [x] **Tests & Verification (`rd_detail_passbook_test.dart`, `deposit_extension_ui_test.dart`, `accessibility_and_layout_invariants_test.dart`)**: Added domain & widget tests (including `360×800 @ 2.0x` large-text check), updated 10-year extended RD baseline & desktop flush-right tests, and verified formatting, analysis, and fast tests.

## 📝 Deposit Account Notes on RD & OTD (2026-12-06)
*Log: `.agents/session_logs/2026-12-06_session_1.md`.*
- [x] **Migration & SQL Contracts (`20261206000000_deposit_notes.sql`, `rd_ledger_facts_rls.sql`)**: Added nullable `notes TEXT` to `recurring_deposits` and `one_time_deposits`, exposed on both detail views, extended `save_recurring_deposit` / `save_one_time_deposit` (`p_notes`), and verified **27/27** SQL contract assertions.
- [x] **Domain, Search, Forms, Cards & Tests**: Wired `Account Note` across `BaseDeposit`, RD/OTD models & repositories, RD/OTD/Hub search, Create/Edit forms, `DepositListTile`, `RDMonthlyOperationCard`, both Detail screens, and `deposit_notes_test.dart`.

## 📅 Calendar Month-Year Labels Across RD Surfaces (2026-12-06)
*Log: `.agents/session_logs/2026-12-06_session_1.md`.*
- [x] **Shared Month-Year & Range Helpers (`date_time_extension.dart`, `rd_installment_model.dart`, `rd_ledger_projection.dart`, `en.i18n.yaml`)**: Added `toShortMonthYearFormat()`, `toShortMonthYearRangeTo()`, `monthYearLabel`, `fullMonthYearLabel`, `formatInstallment`, and `formatInstallmentRange`.
- [x] **Replace Bare `Inst N` & Ordinal Labels Across RD UI**: Updated RD Detail header (`_LedgerProgress`), Passbook (`RDPassbookNextDueLine`, `RDInstallmentTile`, `RDYearlyAccordion`, `RDPassbookPoStrip`), Month Inspector (`RDMonthInspectorCard`), Collect/Edit Payment sheet (`RDAllocationPreviewCard`, `_PreviewMonthRow`, `_AbsorbFeeTile`, toasts), Deposit at PO sheet (`RDDepositSheet`), Transactions tab (`RDTransactionTile`, `_RDPoVisitsList`), Monthly Hub (`RDMonthlyOperationCard`, `RDHubList`), and RD Form (`initialPaidInstallments` live calendar preview + locked terms display).

## 🔄 Deposit Lifecycle & Scheme Extensions (2026-12-04)
*Phase 1 (`feat/deposit-lifecycle-phase-1`, `2026-12-04_session_1.md`) and Phase 2 (`feat/deposit-extensions-phase-2`, `2026-12-04_session_2.md`) implemented & verified.*
- [x] **Phase 1 — Deposit Lifecycle, Discontinuation & Safe Closure (`f7e8620`, `6db2ee7`, `32ed17f`, `f029508`)**:
  - Added `supabase/migrations/20261204000000_deposit_lifecycle.sql` (`discontinued_at`, `closed_at`, `closure_reason`, `closure_notes`, `recurring_deposits_status_check`, `security_invoker` views, RPC updates + overload drops), updated `supabase/seed.sql`, and verified **24/24** SQL contract assertions (`rd_ledger_facts_rls.sql` `CASE 24a–24e`).
  - Split `DepositStatus` into `RecurringDepositStatus` (`active`/`discontinued`/`closed`), `OneTimeDepositStatus` (`active`/`closed`), and `ClosureReason` (`matured`/`premature`/`handedOff`); added `DepositLifecyclePolicy` & `RDClosureCheck.evaluate`; froze closed/discontinued RD ledgers with revival fallback in `RDLedgerProjector`; preserved/cleared lifecycle metadata across form edits (`useOneTimeDepositForm`, `useRecurringDepositForm`, `RecurringDeposit.update`).
  - Shipped `CloseDepositSheet` with live RD receivable/PO warning (`Settle ₹X now` + `Close anyway`), Discontinue/Revive/Reopen flows, `DepositLifecycleSection`, and closed/discontinued ledger banners & read-only guards; verified `dart format` (`390` files), `dart analyze --fatal-infos` (`0` issues), **669/669** fast tests, and **87.1%** hand-written coverage (`90.1/86.3/79.9/87.0`).
- [x] **Phase 2 — Scheme Extensions: RD +5Y & TD +Tenure (`74fdd7c`, `dcbf9dc`, `c5aa17b`, `eae20e8`, `2c35763`)**:
  - Added `supabase/migrations/20261204010000_deposit_extensions.sql` (`public.deposit_extensions`, `deposit_extensions_rd_mode_check`, `extensions` JSONB view aggregation, `save_deposit_extension` / `delete_deposit_extension` RPCs, admin audit logs, least-privilege grants) and verified **25/25** SQL contract assertions (`rd_ledger_facts_rls.sql` `CASE 25a–25e`).
  - Added `DepositExtension`, `RDExtensionMode` (`withDeposits`/`withoutDeposits`), segmented-rate RD/TD compounding in `ProjectionCalculator`, 120-month vs 60-month RD schedule/ledger projection, `isCollectingMonthly` Hub/Dashboard gating, Supabase & Fake extension repo methods, and hardening for `max(extensionNo) + 1`, empty UUID -> `null` RPC mapping, and Fake OTD extension preservation.
  - Shipped `ExtendDepositSheet` (read-only RD opening rate per Rule 10, editable TD rate, live maturity/payout preview, `Uuid().v7()`), `DepositExtensionsSection` timeline with `deposit.isActive`-gated latest-only `Remove`, calm `withoutDeposits` retention banner, and 10-year `withDeposits` passbook support; verified `dart format` (`398` files), `dart analyze --fatal-infos` (`0` issues), **698/698** fast tests, and **87.3%** hand-written coverage (`90.5/86.5/78.7/87.3`).
- [x] **Hosted DB Migrations Before Production Release**: Captured `full_backup_2026_12_05_pre_v3_2_0.sql` (`1,426,921` bytes) in Google Drive `Postfolio/DB backups/` and applied both `20261204000000_deposit_lifecycle.sql` and `20261204010000_deposit_extensions.sql` to production (`12/12` migrations synced) prior to tagging `v3.2.0+26`.

## 🛡️ Learnings Integration, Post-Merge Audit & Static Guards (2026-11-30)
*Audited latest `main` (`2dfe350`) against M3E, `Roboto Flex`, DDD, and Play Store release learnings; log: `.agents/session_logs/2026-11-30_session_2.md`.*
- [x] **Code Fixes (`dashboard_*`, `app_snack.dart`, `app_expressive_sheet.dart`, `launch_failure_app.dart`, `app_friendly_error_view.dart`, `whats_new_sheet.dart`, `form_screen_body.dart`, `detail_components.dart`, `admin_agent_picker_sheet.dart`, `*_deposit_model.dart`, `choice_controls_test.dart`)**: Fixed `RobotoFlex` variable-font `wght` overrides on Dashboard FY axis label, `AppSnackCard`, and `AppFriendlyErrorView`; raised `AppSnackCard` Undo button to `48dp` and switched shadow to `scheme.shadow`; switched Dashboard chart scope to single-select `AppButtonGroup`; aligned `allSettled` cue to `financial.settled.accent`; tokenized magic numbers, durations (`AppMotion`), opacities (`AppDimensions.opacity*`), and `AppTheme.seedColor`; removed `DateTime.now()` from domain `.dummy()` factories.
- [x] **Static Guard Tests (`test/core/architecture_invariants_test.dart`)**: Enforced 7 static CI invariants: DDD layer import isolation, `AppIcon` wrapper usage, zero `DateTime.now()` in `domain/`, zero bare `fontWeight:` overrides across `lib/`, zero hardcoded `Text('...')`, zero raw numeric spacing/radii, and zero bypassed Material primitives in `lib/features/`.
- [x] **Skills, Rules & Docs Parity**: Updated `release-manager` (`SKILL.md` + `release-checklist.md`), `.agents/rules/{ui,architecture,logic}.md`, `docs/{store_assets/README,play_store_setup,architecture}.md`, and `README.md`; verified `dart format` (`378` files), `dart analyze --fatal-infos` (`0` issues), **642/642** fast tests, **86.5%** coverage, and **17/17** Play Store goldens.

## 📊 Dashboard M3E Redesign — Hybrid Command Center (2026-11-30)
*Visual prototypes reviewed (`dashboard_redesign_preview.html`, `list_and_alert_ux_preview.html`), final Option A layout implemented with zero new packages (alert badges and OTD/RD list changes deferred); log: `.agents/session_logs/2026-11-30_session_1.md`.*
- [x] **Core Formatting & Ephemeral Filter Presets (`double_extension.dart`, OTD/RD/Hub controllers)**: Added Indian `toCompactRupeeFormat()` (`Cr`/`L`), session-scoped `keepAlive` `OneTimeListCriteria`/`RecurringListCriteria`, and in-memory `applyPreset(...)` setters (preserving saved `SharedPreferences` filters across restarts).
- [x] **Dashboard Domain & Controllers (`dashboard_models.dart`, `dashboard_controller.dart`, `en.i18n.yaml`)**: Expanded `DashboardMetrics` with active OTD principal/maturity, RD monthly/committed book, and sorted `DashboardSchemeAllocation`; added `DashboardRdProgress`, `DashboardFySummary`, and separated `DashboardChartScope` (`otd | rd | td | mis | nsc | kvp`, defaulting to `otd`, with `rd` tracking monthly `installmentAmount` in `₹/mo`).
- [x] **Expressive Dashboard UI, Spacing Tightening, Default Start Tab & Play Store Screenshots (`dashboard_screen.dart`, `dashboard_rd_progress_card.dart`, `dashboard_metrics_row.dart`, `dashboard_scheme_breakdown.dart`, `dashboard_chart_section.dart`, `progressive_fade.dart`, `start_tab.dart`, `app_preferences_provider.dart`, `storage_service.dart`, `app_router.dart`, `docs/store_assets/`)**: Kept clean `Dashboard` `ShellAppBar` + compact `FY XX-XX` pill, compact current-month RD Collection progress card (`ensureSummaries()` on mount), Portfolio Value Hero + tappable book counters, tightened Scheme Allocation card (single-line header, `10dp` stretched bar, `32dp` avatars in 2×2 tonal grid), upgraded Indian FY `New Business` bar chart with YoY delta + `HorizontalEdgeFade`, `TabScrollScope` + `AppBottomPadding` + `toIndianCount()` integration from PR #28, uniform `16dp` section spacing, top-aligned 2-column desktop layout (`>= 840dp`), `AppStartTab.dashboard` default start tab, and regenerated + visually verified all `17/17` Play Store screenshots.
- [x] **Tests & Full Verification**: Added `test/features/dashboard/dashboard_calculator_and_presets_test.dart` and updated `dashboard_spacing_test.dart`, `choice_controls_test.dart`, `controllers_and_dashboard_baseline_test.dart`, `scrolling_and_navigation_polish_test.dart`, `profile_and_preferences_test.dart`, `app_router_test.dart`, `signed_in_app.dart`, and `predictive_back_test.dart`; `dart format` (`377` files, `0` changed), `dart analyze --fatal-infos` (`0` issues), **635/635** fast tests pass, **17/17** Play Store goldens pass repeatability, **86.5%** hand-written coverage (`89.3/85.9/78.9/86.7`).

## ✨ FlutterPro.Design & BunPod Craftsmanship Polish (`feat/flutterpro-design-polish` — 2026-11-29)
*Executed in dedicated worktree `/Users/darshanas/Personal/postfolio-flutterpro`; log: `.agents/session_logs/2026-11-29_session_1.md`.*
- [x] **Phase 1 — Startup Resilience, Error Boundaries & Lifecycle Hygiene**: `Bootstrap.run` + `LaunchFailureApp`, `AppFriendlyErrorView` (`ErrorWidget.builder`), `AppResumeListener` quiet refresh, `StorageService.clearUserData()` on logout, `NullableStringDisplayX` (`isUsable`/`orPlaceholder`), `toRelativeOrAppFormat(now)`, `toIndianCount()`, `textSelectionTheme`, and startup logo precache (**599/599** tests, **86.1%** coverage).
- [x] **Phase 2 — Forms, Inputs & Keyboard Craftsmanship**: Live Indian phone/Aadhaar/PAN/name/max-numeric formatters, `keyboardDismissBehavior: onDrag`, `FocusManager.unfocus` before modals/pickers, `autocorrect: false` + `autofillHints`, `RDLogPaymentSheet` keyboard submit, and trimmed `AppSearchBar` debounce (**608/608** tests, **86.0%** coverage).
- [x] **Phase 3 — Scrolling, Edge-to-Edge Safe Areas & Navigation Polish**: App-wide vertical `AppScrollBehavior`, tab-reselect scroll-to-top + `PrimaryScrollController`, `AppBottomPadding`, `ProgressiveFade`, and `DashboardSchemeBreakdown` horizontal edge fade (**613/613** tests, **86.1%** coverage).
- [x] **Phase 4 — BunPod-Grade M3E Motion, Sheets, Snackbars & Tactile Haptics**: `motor` + `stupid_simple_sheet` + `haptic_feedback`, `AppExpressiveSheetRoute` + scrollable sheet handoff, deduplicated `AppSnackOverlay` / `AppSnackCard`, `AppHaptics` semantic matrix, switch thumb icons, and `AppRemovalCollapse` (**619/619** tests, **86.2%** coverage).
- [x] **Phase 5 — Images, Flutter Web Polish & Desktop Experience**: Smooth `ResizeImage` + fade `AgentAvatarPhoto`, Web boot progress bar + OG metadata (`web/og-image.png`), `RouteTitle` dynamic tab titles, and instant Web page transitions (**624/624** tests, **86.2%** coverage, `flutter build web --wasm` green).
- [x] **Phase 6 — In-App Changelog, Resilient Support Email & Rules Codification**: `features/whats_new/` (`pub_semver`), resilient `IntentService.launchSupportEmail`, and `.agents/rules/ui.md` craftsmanship invariants (dropped `app_release_config` Supabase migration & `features/app_version/` — zero DB migrations on this branch).
- [x] **Semantic Haptics Device Verification**: Re-enabled `haptic_feedback` (`^0.9.0+2`) and `AppHaptics` with `usage: HapticsUsage.touch` and `useAndroidHapticConstants: true` (fixes Android 13+ `USAGE_UNKNOWN` suppression and dispatches native `HapticFeedbackConstants` for `CONFIRM`/`REJECT`/`CLOCK_TICK`/`VIRTUAL_KEY`); verified on physical Android hardware and kept (**636/636** fast tests, `0` analyze issues).

## 🚀 Production Release `v3.0.0+24` (Play Store Launch — 2026-11-28)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-11-28_session_10.md`.*
- [x] **Hosted Supabase Backups & Migration**: Backed up linked production schema (`full_backup_2026_11_28_pre_v2_5_0.sql`, `72K`) and data (`full_backup_2026_11_28_pre_v3_0_0_data.sql`, `1.5M`), ran `supabase db push` applying `20261128000000_agent_profile_fields.sql`, and verified all `10/10` migrations in parity across local and remote.
- [x] **Version Bump & Release Notes (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`)**: Bumped `2.4.0+23` -> `3.0.0+24` and documented the full changelog since `v2.4.0+23` (Material 3 Expressive redesign, `Roboto Flex`, Pocket Flipbook branding, Monthly Hub & RD Passbook, Agent Profile & Settings, redesigned Create/Edit forms, and Admin Acting-As).
- [x] **Local Builds, CI Gate, Tag `v3.0.0+24` & Play Store Rollout**: Verified **589/589** fast tests + local `.aab` (`70.9MB`) + Wasm builds, pushed `main` (`70b7258`), cleared CI promotion gate ([`46149850828`](https://github.com/Darshan-AS/postfolio/actions/runs/46149850828)), pushed `v3.0.0+24` tag completing `App Release Pipeline` ([`46150455008`](https://github.com/Darshan-AS/postfolio/actions/runs/46150455008) — Google Play `alpha` + GitHub Release), and synced refreshed `en-US` Play Store screenshots & metadata via `sync-store-listing.yml` ([`46151300786`](https://github.com/Darshan-AS/postfolio/actions/runs/46151300786)).

## 🔤 Material 3 Expressive Reference Typography — `Roboto Flex` (2026-11-28)
*Replaced static `PlusJakartaSans` with Google's official Material 3 Expressive reference variable font; log: `.agents/session_logs/2026-11-28_session_9.md`.*
- [x] **Subsetted Variable Font Asset (`assets/fonts/RobotoFlex-Variable.ttf`, `pubspec.yaml`, `OFL.txt`)**: Fetched official Google Fonts `RobotoFlex` variable TTF and subsetted via `pyftsubset` (`912,728 bytes`, down from `1,745 KB`) covering Latin + Extended-A, punctuation, currency (`₹` `U+20B9` verified), arrows, math, `rvrn`/`kern`/`liga`/`locl`/`pnum`, all 13 variable axes (`opsz`, `wght`, `GRAD`, `slnt`, `wdth`, parametric axes), and verified tabular default figures (`hmtx` uniform width `1156` across `'0'..'9'`); removed old `PlusJakartaSans-*.ttf` assets.
- [x] **Variable Axis Wiring & Tests (`app_typography.dart`, `screenshot_fonts.dart`, `expressive_widgets_test.dart`)**: Wired `AppTypography.fontFamily = 'RobotoFlex'` with per-role `FontVariation('opsz', ...)` (`11..57`) and `FontVariation('wght', ...)` (`400`/`500` baseline, `500`/`600` emphasized) + optical display/headline tracking + `FontFeature.tabularFigures()`; updated `ScreenshotFonts` and `expressive_widgets_test.dart`.
- [x] **Play Store Goldens & Full Verification**: `dart format` clean (`349` files); `dart analyze --fatal-infos` clean (`0` issues); **589/589** fast tests pass; **85.9%** hand-written coverage (`88.9/85.4/78.9/86.0`); regenerated and repeatability-verified all **17/17** Play Store goldens (`docs/store_assets/`); inspected refreshed store screenshots and Light/Dark `360×800` form renders (`typography_roboto_flex_forms.png`).

## 📝 Forms & Edit Screens M3E Redesign (Option A — 2026-11-28)
*Visual options evaluated (`form_redesign_options.md`), Option A approved, and rolled out across all 4 create/edit forms using standard Material 3 + existing Postfolio primitives; log: `.agents/session_logs/2026-11-28_session_8.md`.*
- [x] **Soft Borderless Tonal Inputs & Sticky Action Bar (`app_widget_themes.dart`, `form_screen_body.dart`, `app_form_fields.dart`, `app_duration_input.dart`, `nominees_input_section.dart`)**: Switched `AppWidgetThemes.inputDecorationTheme` to borderless `UnderlineInputBorder` over `inset` fills (`2dp` primary focus / error bar, clean inside-pill floating labels without top-edge straddling); added contextual `submitLabel`, dirty-aware `isEnabled`, hairline top divider, and `showUnsavedHint` indicator to `FormScreenBody`; added `style`/`prefixStyle`/`suffixText` on `AppTextField`, `showPrefixIcon` on `AppDateField`, `AppSegmentedButtonField.multi`, responsive 2-column `AppFormRow` (`AppDimensions.isLargeText` collapse), compact read-only row for `singleFixed` duration, and responsive `Relationship` | `Percentage` pairing in `_NomineeItemForm`.
- [x] **Redesigned All 4 Forms (`customer_form_screen.dart`, `one_time_deposit_form_screen.dart`, `recurring_deposit_form_screen.dart`, `profile_edit_screen.dart`, `en.i18n.yaml`)**: Added `EntityListTile` Edit Context headers across all 4 Edit views (moving read-only Google email + note into Profile Edit header); paired `Aadhaar` | `PAN`, `Serial No.` | `Account No.`, and `Start Date` | `Interest Rate` (`suffixText: '%'`); promoted Principal & Installment inputs to `headlineMedium` Hero currency fields; replaced 6 disabled RD boxes with read-only `DetailItem` `AppGroup` under `Locked Financial Terms`; added collapsible onboarding disclosure on Create RD; unified Profile `Agency Type` onto `AppSegmentedButtonField.multi`; wired contextual create/save CTA labels and dirty-aware gating.
- [x] **Verification & Visual Sanity Check**: `dart run slang` clean; `dart format lib test tool` clean (`349` files); `dart analyze --fatal-infos` clean (`0` issues); **589/589** fast tests pass; `check_coverage.dart` passes (**85.9% total**: `domain & core` 88.9%, `controllers & providers` 85.4%, `data & repositories` 78.9%, `presentation UI & routing` 85.9%); Light & Dark `360×800` visual check clean (`form_redesign_final_verification_light.png` / `_dark.png`).

## 🧹 Full-App Audit & Release-Readiness Remediation (2026-11-28)
*Plan compiled across Core/M3E, Feature UI/UX, and DDD/TDD/Release sweeps; owner selections: delete dormant PO Visit Planner / multi-select (`rd_po_visit_*`, `rd_hub_batch_bar`, `AppSelectionFlip`), adopt an expressive custom typeface, keep `macos/` clean (reverted).*
- [x] **Phase 1 — Correctness, Determinism & Critical UX Bugs (`2026-11-28_session_6.md`)**: Eliminated `DateTime.now()` urgency/date leaks (`base_deposit.dart`, OTD/RD filters/cards/details, form hooks, `FakeRDLedgerRepository`); wired `StatusBadge(urgency, relativeTimeText)` on both deposit detail headers; suppressed duplicate tablet/desktop `AgentAvatarButton` via `ShellLayoutScope`; hoisted `DemoBanner` / `LocalBackendBanner` into root `_AppBannerFrame`; added `DashboardScreen` `ErrorStateView` & empty scheme-strip guard; added `PopScope` / tenure dirty checks (`RDDepositSheet`, `RecurringDepositFormScreen`) and `RDTransactionsSection` Collect prefill + shortcut; standardized `AppDialogs.confirmAction(isDestructive: true)` and locked residual raw `scheme.error`/`tertiary` leaks onto `AppFinancialColors`; verified **558/558** fast tests, `0` analyze issues, **81.8%** hand-written coverage.
- [x] **Phase 2 — Cross-Screen UI/UX Parity & Design-System Wrapper Cleanup (`2026-11-28_session_7.md`)**: Rebuilt `_CustomerSelectionSheet` onto `AppSearchBar`, `Skeletonizer`, `EmptyStateView`, `SafeArea`, and localized CIF; fixed `AdminAgentPickerSheet` `noResults` vs `noOtherAgents` & `cookie9` avatar; applied `hideIfNull` on `CustomerDetailScreen` & RD `Serial No.`; added `Customer Details` header link & flat tonal `KvpMultiplierBanner` on `OneTimeDepositDetailScreen`; extracted shared clearable `AppDateField` for `CustomerFormScreen` & `ProfileEditScreen` + form polish; aligned `_PassbookSkeleton` (`1A`), `_TransactionsSkeleton` (`neutral`), plain `Collect`, expressive `_AbsorbFeeTile`, `ProfileLicenseTile`, and `ProfileScreen` (`EntityAvatar` Hero morphing + loaded skeleton); replaced raw `HugeIcon` with `AppIcon`, wrapped `AsyncEntityBuilder` titles with `AppBarTitle`, bumped `AppDimensions.minTapTarget` to `48.0`, consolidated `AppDimensions.isLargeText`, reused `AnimatedFigure` in `InvestmentProjectionCard`, and pruned dead tokens/variants; verified **560/560** fast tests, `0` analyze issues, **82.2%** hand-written coverage.
- [x] **Phase 3 — Official Material 3 Expressive Motion, Shapes & Desktop Adaptation (`2026-11-28_session_7.md`)**: Bundled and wired `PlusJakartaSans` (`assets/fonts/`, optical display/headline tracking + tabular figures); cached `SpringCurve` simulations (`Expando`) and consolidated `AppAnimations` into `AppMotion` with matched spring durations (`effectsSlow` `300ms` / `Interval` timing); wired root `AppExpressiveTheme` (`M3ETheme`) behind the expressive boundary in `main.dart`; added M3E selected corner morphing (`AppShapes.large`) on `AppGroupTile`, `ShapeBorder.lerp` morphing in `EntityAvatar.between` + `AppShapeAvatar.customShape`, `bottomSheetHandleWidth = 32`, `Switch`/`Checkbox` themes in `AppWidgetThemes` (pruning unused `card`/`segmented`/`expansion`/`radio` themes), and text-scale clamp on `AppFabMenu`; added expandable desktop `AppNavigationRail` (`breakpointExpanded = 840`) + centered `maxContentWidth = 1280.0` desktop bounds and updated `.agents/rules/ui.md`; verified **564/564** fast tests, `0` analyze issues, **82.3%** hand-written coverage.
- [x] **Phase 4 — DDD, Strings, State Hygiene & Dormant Code Removal (`2026-11-28_session_7.md`)**: Deleted dormant `rd_po_visit_*`, `rd_hub_batch_bar`, `app_selection_flip`, `RDHubSelection`, and unused `toggleAccessibleTheme`; moved `effectiveAgentIdProvider` to `session_provider.dart` and centralized `SupabaseTables` / `SupabaseRpcs`; split `features/dashboard/providers/` into `domain/dashboard_models.dart` + `presentation/controllers/dashboard_controller.dart` (`@riverpod`) with `RecurringDeposit.totalScheduledAmount`; extracted `customerDepositsProvider`, `RDLedgerProjection.yearlyBucketsAt`, `AgentProfile.licenseRelativeDaysLabel`, `SettingsController` (`keepAlive`), and `EntityHero.customerDetail`; typed `ensureSummaries` (`Future<Result<void, String>>`), removed redundant `InvestmentProjection` getters, wired `SupabaseErrorMapper.onUnexpected` in `ActingAsController`, localized error strings under `t.errors.*`, normalized `" · "` / `Inst N` copy, and pruned dead Slang keys; verified **556/556** fast tests, `0` analyze issues, **82.5%** hand-written coverage.
- [x] **Phase 5 — TDD Coverage & Accessibility Matrix Expansion (`2026-11-28_session_7.md`)**: Covered `0%–45%` pockets (`otd_search_criteria`, `rd_search_criteria`, `rd_step_track`, `intent_service`, `async_entity_builder`, `supabase_auth_repository`, `supabase_rd_ledger_repository`, `one_time_screen`, `use_customer_form`, `use_one_time_deposit_form`); expanded `accessibility_and_layout_invariants_test.dart` (`360×800 @ 2.0x` populated Profile/Admin/Edit forms, `accessibleLight`/`Dark`, modal sheets, and `1280×800` desktop screens), fixed `CustomerSelectionField` `32px` large-text overflow, ratcheted CI coverage floors (`87/83/75/83/83`), and verified **586/586** fast tests, `0` analyze issues, **85.8%** hand-written coverage.
- [x] **Phase 6 (Local Prep) — Play Store Asset Alignment & WebAssembly Verification (`2026-11-28_session_7.md`)**: Loaded `PlusJakartaSans` in `ScreenshotFonts`, retired `'fronted'` / `'PO Lot Planner'` / `'2 PO cash lots'` copy across `generate_store_screenshots_test.dart`, `marketing_frame.dart`, `docs/store_assets/`, and Fastlane `full_description.txt`, replaced `06_po_visit_planner.png` with `06_rd_transactions_po_deposits.png`, regenerated + verified `17/17` goldens + repeatability, verified `flutter build web --wasm`, **586/586** fast tests, `0` analyze issues, and `85.8%` coverage. *(Pending owner confirmation: hosted `supabase db push` for `20261128000000_agent_profile_fields.sql`, `release-manager` version/`CHANGELOG.md` bump + `.aab`, `git push` & Play Console sync.)*

## 📒 Monthly Hub Flipbook UX Redesign (2026-11-28 — Implemented & Verified)
*Anchored to the agent's handwritten monthly flipbook workflow; log: `.agents/session_logs/2026-11-28_session_3.md`.*
- [x] **Default `groupByCustomer` to `false` (later removed cleanly)**: Initially set `@Default(false) bool groupByCustomer` on `RDHubFiltersState`, then removed the Monthly Hub grouping feature completely per owner request.
- [x] **Owner Alignment & Redesign Spec**: Locked all UX decisions via visual previews:
  - **Sort & Fixed Serial # Order**: Default order = fixed **Serial #** (`RecurringDeposit.defaultCompare`, rows never jump when ticked), plus **Sort** menu (`Serial #`, `Overdue first`, `Name`).
  - **Row Design**: `SL #` in scheme-shaped avatar (`RDSerialAvatar`), `#N · A/c …XXXX · due` subtitle, fixed **top-right money column** (live amount + base `/mo` sub-label when different), **M3E 3-icon capsule** (`RDHubStageCapsule`: `Due | Paid | PO`) + tonal `RDStatusPill`, short **Settled** badge (`CheckmarkBadge01`) when settled, tonal `Deposit N` when ready for PO, and **`M3ESplitButton` `[Collect | ▾]`** (`AppSplitButton` wrapper with dedicated `AppSplitButtonVariant` + `Front from pocket` in both dropdown and `⋮` menu) on unpaid rows.
  - **KPIs & Filtering**: 4 uniform non-overlapping filter KPIs (`To collect` w/ `N overdue` badge, `In hand`, `Paid to PO`, `Receivable`) — tapping `To collect` shows all unpaid and `Sort: Overdue first` ranks accounts by `arrearsMonthsAt(now)` then `oldestOverdueDueDateAt(now)`.
  - **PO Visit / Lotting Deferred**: Unwire `Plan PO Visit` sheet trigger, `₹20k` lot splitting UI, and multi-select (`CheckList` / `RDHubBatchBar` / `Select All`) from Monthly Hub UI for now while keeping `RDPoVisitPlanner` / `RDPoVisitSheet` dormant for a future follow-up.
- [x] **Implement & Verify Monthly Hub Redesign**: Added `AppSplitButton` (`lib/core/widgets/expressive/app_split_button.dart`), updated `RDHubHeader`, `RDHubToolbar`, `RDHubList`, `RDMonthlyOperationCard`, `RDMonthlyOperationsController`, `en.i18n.yaml` / `strings.g.dart`, and widget/unit tests.
- [x] **Critique Cleanup Pass & Group-By Removal**:
  - Removed `groupByCustomer`, `toggleGroupByCustomer`, `RDCustomerGroup`, `groupedMonthlyOperations`, `_CustomerGroup`, `_CustomerGroupHeader`, unused `RDMonthlyFilter.overdue`, and unused Slang grouping keys (`toolbar.groupByCustomer`, `customerGroup`, `card.paidToPoShort`); added `card.nothingToAbsorb`.
  - Pushed money/capsule/arrears logic into pure domain types & methods in `RDMonthlyOperationItem` (`RDHeadlineMoney`, `RDCapsuleStages`, `arrearsMonthsAt`, `oldestOverdueDueDateAt`, `headlineMoneyAt`, `capsuleStagesAt`, etc.).
  - Added WCAG AA (`>= 4.5:1`) `onAccent` colors to `FinancialStatusPalette` across all 4 palettes and `toDayMonthFormat()` to `DateTime`.
  - Unified KPI & list filter predicates (`monthlyOperationsKpi` single-pass primitives + reactive `currentDateProvider`), fixed `overdueFirst` multi-month tiebreaking, hardened `AppSplitButton` (`AppSplitButtonVariant`, clamped text scaling), extracted `RDSerialAvatar` and `RDHubStageCapsule`, removed local card width/scale thresholds (`Wrap` at `<= 1.3x`), and expanded unit/widget/contrast tests (`329` files formatted, `0` analyze issues, **506/506** fast tests, **80.8%** hand-written coverage passing `tool/check_coverage.dart`, Light + Dark `412×915` visual sanity check clean).
- [x] **Copy Sweep ("Front / Fronted" -> "Deposit from pocket" / "From pocket")**: Replaced user-facing `"Front"` / `"Fronted"` copy in `lib/i18n/en.i18n.yaml` (`detailTabs.monthsFronted`, `monthlyOperations.visit.{front,frontMore,frontFewer,empty}`, `monthlyOperations.card.depositFromPocket`, `ledger.statuses.frontedByAgent`, `ledger.passbook.depositFromPocket`), regenerated `lib/i18n/strings.g.dart` (`dart run slang`), and re-verified (`dart format` 329 files, `dart analyze --fatal-infos` 0 issues, **506/506** fast tests pass).
- [x] **UI/UX Unification (`AppSearchBar`, Plain `AppButton` + Collect-Sheet Shortcut)**:
  - Replaced the custom `SearchBar` + `_ToolbarToggle` + `Sorting05` icon in `RDHubToolbar` with shared `AppSearchBar` + `HugeIcons.strokeRoundedSorting01` + `Badge`.
  - Removed `AppSplitButton` (`lib/core/widgets/expressive/app_split_button.dart`, `test/core/app_split_button_test.dart`, `card.moreCollectOptions`) after confirming `material_3_expressive ^1.2.3` / `material_ui ^1.11.1` contain no split-button fixes; standardized every actionable Hub row on plain full-pill `AppButton` (`Collect` filled, `Deposit N` tonal) + row `⋮` `AppMenu`.
  - Added `Not paid yet? Deposit from pocket` (`ledger.depositFromPocketShortcut`) shortcut in the `Collect` sheet footer (`showRDLogPaymentSheet(..., onDepositFromPocket: ...)`) wired from `RDHubList`.
  - Updated `test/features/recurring_deposits/presentation/rd_hub_view_test.dart` and re-verified (`dart run slang`, `dart format` 327 files `0` changed, `dart analyze --fatal-infos` `0` issues, **500/500** fast tests, **80.7%** hand-written coverage, Light + Dark `412×915` visual sanity check clean).
- [x] **Consistent `#<serial>` Avatars, Hub Hero Transitions & Plain `Deposit` CTA**:
  - Removed custom `rd_serial_avatar.dart` and `card.serialShortPrefix`; switched `RDMonthlyOperationCard` and `.skeleton()` onto shared `EntityAvatar` (`deposit.avatarLabel` -> `#1`, `#2`) and changed `card.installmentIdentity` to `"Inst ${installment} · ${account}"`.
  - Wired `EntityHero` (`'hub'` origin via `heroTag` + `$extra`) on Hub rows for smooth `avatar` + `title` flights to `RecurringDepositDetailScreen`, with `Color.lerp` for `backgroundColor` and `foregroundColor` in `EntityAvatar.between` + unit test in `test/core/routing/entity_hero_test.dart`.
  - Simplified `card.deposit` from `"Deposit ${count}"` to `"Deposit"`; re-verified (`dart run slang`, `dart format` 326 files, `dart analyze --fatal-infos` 0 issues, **501/501** fast tests, **80.7%** hand-written coverage, Light + Dark `412×915` visual sanity check clean).
- [x] **System 1 Uniform-Tonal 2-Step Track & Calm `To collect` KPI**:
  - Replaced `RDCapsule*` / `capsuleStagesAt` in `RDMonthlyOperationItem` with `RDCustomerStepStage`, `RDPoStepStage`, and `RDHubStepStages` (`stepStagesAt(now)`), keeping `PO` strictly binary (Grey vs Green) and marking `From pocket` as Purple `Unpaid | ✓ PO`.
  - Replaced `RDStatusPill`, `_SettledBadge`, and the tiny 3-icon capsule in `RDHubStageCapsule` / `RDMonthlyOperationCard` with zero-border tonal `[ Customer | PO ]` chips and a clean empty right edge on Settled rows; updated `en.i18n.yaml` (`lateMonthsShort`, `stepUnpaid`, `stepPaid`, `stepPo`; pruned `arrearsShort`, `settledAction`, `collectedShort`).
  - Changed `To collect` KPI tile in `RDHubHeader` to `scheme.primaryContainer` while preserving the solid Red `N overdue` badge pill; updated `.agents/rules/ui.md`, `rd_ledger_controllers_test.dart`, and `rd_hub_view_test.dart` (`dart run slang`, `dart format` 326 files `0` changed, `dart analyze --fatal-infos` 0 issues, **501/501** fast tests, **80.7%** coverage, Light + Dark `412×915` visual sanity check clean).
- [x] **Code Critique Pass (Batch A + Batch B + Full Internal `fronted` Rename)**:
  - Renamed internal `fronted*`/`front*` identifiers across `lib/`, `test/`, and `en.i18n.yaml` (`AppFinancialColors.receivable`, `RDInstallmentDisplayStatus.paidFromPocket`, `isPaidFromPocket`, `RDMonthlyFilter.receivable`, `canDepositFromPocket`, `fromPocketCount`, etc.).
  - Fixed muted step-chip full-opacity `onSurfaceVariant` + scaled icons (`rd_hub_capsule.dart`), selected `To collect` overdue badge contrast (`rd_hub_header.dart`), `RDLogPaymentOutcome` sheet return + `PopScope` confirmation (`rd_payment_bottom_sheets.dart`, `rd_hub_list.dart`), `collectedPendingPo` TalkBack semantics, and `.skeleton()` 2-step footer + `isLargeText` stacking (`rd_monthly_operation_card.dart`).
  - Refactored `RDMonthlyOperationItem` to `@freezed` with sealed `RDHubStepTrack` / `RDHubRowCaption`, shared `readyForPoAmount`/`receivableAmount`, `RDLedgerRules.arrearsAlertThresholdMonths`, `RDViewMode.queryValue`, `EntityHero.rdHub`, explicit `avatarColors`, and `AppIcon`; removed `prepareLogPayment` and 5 dead Slang keys; added unit, 2.0x capsule, Collect-shortcut, end-to-end Hub->Detail Hero, and 4-theme WCAG AA contrast tests (**504/504** fast tests, `0` analyze issues, **80.7%** hand-written coverage).

- [x] **RD Detail / Passbook / Transactions Alignment (2026-11-28 — Part 1 & Part 2 Completed & Verified)**:
  - **Part 1 (Universal Fixes)**: Shared `rd_step_track.dart` (`RDInstallment.stepTrackAt`), uniform-tonal `Due Today`, `AppFinancialColors` locked across passbook/accordion/PO strip/inspector/PO visits, fixed false `"All installments settled"` banner (`allCollected` Amber) + `totalOwedNote` + `showDepositFromPocketShortcut`, Inspector `RDHubStageCapsule` + nullable `_MetricRow.trailing` + `AppButton.tonal` absorb CTA, filled `RDTransactionsSection` Collect CTA, `AppIcon`, destructive confirm tokens, and `Inst N` copy.
  - **Part 2 (`1A / 2A / 3A / 4A`)**: Unified 2-row Passbook top card (`AppGroupTile` `first`/`last` + plain `Collect` + Amber `In hand` PO row omitting disabled `Deposit` when `!hasReady`); `RDInstallmentTile` 2-step `RDHubStageCapsule` + `4dp` clipped left status stripe + `toDayMonthFormat()` due dates; neutral `#<serial>` Detail header avatar retained (`3A`); `RDTransactionsSection` `AppButtonGroup<RDTransactionsTab>` (`Payments (N)` | `PO Deposits (N)`) + `RDLedgerProjection.poVisitEntries` year-grouped visits (`Inst X`/`Inst X–Y`, Purple `from pocket` pill, `Undo` on latest only); verified with **552/552** fast tests, `0` analyze issues, and **81.8%** hand-written coverage (`.agents/session_logs/2026-11-28_session_5.md`).

## 🎨 App Icon Redesign — Pocket Flipbook (`1C Baseline`) (2026-11-28)
*Replaced placeholder folded-ribbon `P` mark with safe-zone-normalized Pocket Flipbook icon across all platforms and store graphics; log: `.agents/session_logs/2026-11-28_session_2.md`.*
- [x] **Design & Selection (`logo_concepts_gallery.md`)**: Explored 6 initial flipbook concepts, 4 refined Option 1 variations (`1A`–`1D`), and 5 Option `1C` cover/motif variations (`1C-1`–`1C-5`), locking **`1C Baseline`** (crisp white top-bound pocket passbook, Royal Blue title plate + emerald status dot, bottom-right curl revealing 3 emerald-check ledger rows).
- [x] **24-bit RGB Brand, Web & Store Exports**: Exported `assets/branding/app_icon.png`, `assets/branding/app_icon_staging.png`, `docs/store_assets/icon_512.png`, `web/favicon.png`, and `web/icons/Icon-{192,512}.png` + maskables (all opaque 24-bit RGB, `hasAlpha: no`).
- [x] **Android & iOS Flavor Launcher Icons + Native M3E / Material You / iOS 18 / Splash / Desktop**: Authored `<adaptive-icon>` (`mipmap-anydpi-v26/ic_launcher.xml`), linear-gradient `<vector>` `ic_launcher_background.xml`, wallpaper-tinted `<vector>` `ic_launcher_monochrome.xml` (`main` + `staging`), safe-zone `ic_launcher_foreground.png` densities, `android:roundIcon`, Android 12+ Light/Dark Splash (`values-v31`, `values-night-v31`, `splash_logo.png`), iOS 18 `dark` & `tinted` `Contents.json` slots (`AppIcon-prod` + `AppIcon-staging` + `AppIcon`), macOS HIG squircles, multi-size Windows `.ico`, Web PWA `#1A56DB` metadata, and `LoginScreen` `app_logo_mark.png` hero.
- [x] **Play Store Graphics Refresh**: Fixed `_BrandAppIconBadge` frosted rim in `tool/store_screenshots/marketing_frame.dart` and regenerated `docs/store_assets/feature_graphic_1024x500.png` and `docs/store_assets/landscape_screenshots/01_overview_landscape.png` (`17/17` `--update-goldens` + repeatability).

## 🦇 DC Universe Demo Mode, Multi-Agent Seed & Demo Reset UX (2026-11-27)
*Overhauled Demo Mode, local Supabase seed, DemoBanner Reset UX, and regenerated all 8 Play Store screenshots; log: `.agents/session_logs/2026-11-27_session_2.md`.*
- [x] **Demo Mode Reset UX (`DemoSessionEpoch`, `DemoBanner`, `activeSessionKeyProvider`)**: Added `Reset` action on `DemoBanner` (`reset_demo_data_button`) incrementing `demoSessionEpochProvider`, rebuilding `demoDataSourceProvider` and transitioning `activeSessionKeyProvider` (`'demo'` at epoch 0 -> `'demo:<epoch>'`) to cleanly reset fake repositories and `keepAlive` state with `common.demoDataReset` feedback.
- [x] **DC Universe `FakeDataSource` (22 Customers, 21 RDs, 17 OTDs)**: Replaced Indian seed roster & `"Seed N."` developer notes with DC Universe characters, Gotham/Metropolis addresses, and natural notes; rebalanced OTDs across TD (1Y/2Y/3Y/5Y), MIS, NSC, and KVP with staggered maturity dates so all 4 schemes and lifecycle states appear in the top viewport; front-loaded Monthly Hub states alphabetically and added advance-paid (`Barry Allen`), 0-baseline Year-1 passbook (`Clark Kent`), `bankTransfer` (`Edward Nygma`), part-paid + prior arrears (`Jason Todd`), and 4-default near-discontinuation (`Harvey Dent`) scenarios.
- [x] **Multi-Agent Admin Local Seed (`supabase/seed.sql`)**: Mirrored the 22-customer / 21-RD / 17-OTD DC portfolio under primary admin agent `agent@postfolio.com` (`Jim Gordon`, `'admin'` role) and added secondary agents `lucius@postfolio.com` (`Lucius Fox`) and `perry@postfolio.com` (`Perry White`) for local Admin Acting-As testing, with updated `adopt_seed_data_for` / `handle_seed_adoption`.
- [x] **Tests, Docs & Regenerated Store Screenshots**: Updated `fake_data_source_scenarios_test.dart`, `supabase_seed_scenarios_test.dart`, `rd_hub_view_test.dart`, `avatar_shapes_test.dart`, `theme_and_feedback_invariants_test.dart`, `docs/setup_guide.md`, and `tool/store_screenshots/generate_store_screenshots_test.dart`; regenerated & visually inspected all 8 Play Store PNGs.

## 📸 Play Store Marketing Screenshots & Fastlane Sync (2026-11-27 – 2026-11-28)
*Generator under `tool/store_screenshots/` and Fastlane `supply` under `android/fastlane/`; logs: `.agents/session_logs/2026-11-27_session_1.md`, `.agents/session_logs/2026-11-27_session_3.md`, `.agents/session_logs/2026-11-28_session_1.md`.*
- [x] **Flutter Marketing Screenshot Harness (`tool/store_screenshots/`)**: Bundled `Roboto` v3.016 fonts (native `₹` glyph, cross-platform macOS/Linux CI), semantic `Scrollable.ensureVisible` scrolling, Pixel 11 Pro (`412×915`) + extruded 3D brushed-titanium chassis (`ExtrudedPixelProDeviceFrame`), `PanoramicSplitHeroSlide`, `ContinuousCarouselBackdrop`, `PortraitBleedProSlide`, `FloatingMetricCallout`, `TabletMarketingSlide` / `TabletDeviceFrame` (`1280×800` Pixel Tablet), `FeatureGraphicBanner`, `opaque_png.dart` (`encodeOpaqueRgbPng` horizontal slicing), and `generate_store_screenshots_test.dart`.
- [x] **8 Portrait Phone (`1080×2160`) + 8 Tablet (`4×7"` + `4×10"` @ `1920×1080`) + Feature Graphic (`1024×500`) + Landscape Hero (`1920×1080`)**: Generated panoramic 3D split hero (`01_customer_profile.png` Bruce Wayne top profile + `02_one_time_deposits.png` with `ALL 4 SCHEMES` callout) paired with alternating bottom-bleed & callout slides (`03`–`08`), 4 × 7" & 4 × 10" tablet slides (real `AppNavigationRail`), generated `feature_graphic_1024x500.png` and updated `01_overview_landscape.png`, visually verified, and checked for deterministic golden repeatability (`17/17`).
- [x] **Fastlane `supply` & Manual Sync Workflow**: Added `android/Gemfile`, `android/fastlane/{Appfile,Fastfile}`, `android/fastlane/metadata/android/en-US/*.txt`, `.github/workflows/sync-store-listing.yml` (staging 8 `phoneScreenshots`, 4 `sevenInchScreenshots`, 4 `tenInchScreenshots`, `icon.png`, and `featureGraphic.png`), `.vscode/tasks.json`, and updated `docs/store_assets/README.md` & `docs/play_store_setup.md`.
- [x] **Sync to Play Console**: Granted **`Manage store presence`** to `github-play-deployer` in Play Console and synced via **Actions → Sync Google Play Store Listing** ([`46151300786`](https://github.com/Darshan-AS/postfolio/actions/runs/46151300786)).

## 🔐 Admin Acting-As Mode (Full CRUD) — Merged into `main`
*Branch `feat/admin-acting-as` rebased onto `main` (`fe505d0`, post PR #21) and merged (2026-11-20). Log: `.agents/session_logs/2026-11-20_session_1.md`.*
- [x] **SQL Migration (`20261120000000_admin_acting_as.sql`) & Contract Tests**: Added `private.can_access_agent` / `private.resolve_acting_agent`, append-only `public.admin_audit_logs` (`start`, `end`, `rpc:*`, `ON UPDATE CASCADE`), `public.log_admin_acting_as_event`, `public.list_agents_for_admin`, backwards-compatible `p_agent_id UUID DEFAULT NULL` on all 6 write RPCs (with per-RPC admin audit logging and cross-agent PK-collision guard on `rd_transactions`), admin-matched `rd_*` write RLS policies, and CASE 19b/19d + CASE 22a–22f in `supabase/tests/rd_ledger_facts_rls.sql`.
- [x] **Admin Domain, Repository & Session Scoping**: Added `AgentProfile`, `ActingAsState`, `ActingAsAuditAction` (`start`/`end`), `AdminRepository` (`SupabaseAdminRepository` + `FakeAdminRepository`), `isAdminProvider` (with 1.2s transient-failure retry + pull-to-refresh invalidation), `adminAgentsListProvider`, `actingAsControllerProvider` (in-memory only, resets on sign-out/demo), `effectiveAgentIdProvider`, and `activeSessionKeyProvider` (`auth:<uid>:as:<target>`).
- [x] **Repositories**: Injected `effectiveAgentId` and `dispose()` (`ref.onDispose`) across all 4 `Supabase*Repository` classes; passed `p_agent_id` to all 6 write RPCs and `.eq('agent_id', _agentId)` to direct deletes.
- [x] **UI & Localization**: Mounted topology-invariant root-level `ActingAsBanner` (`errorContainer` warning bar + `Exit` to `/dashboard`) in `MaterialApp.router.builder`, `AdminAgentPickerSheet` (`AppAdaptiveSheet`, search, O(N) own-account hoist), admin trigger in `DashboardScreen` (mobile) & `MainShellScaffold` rail (desktop), and Slang `admin.*` strings. **Zero feature UI files modified** — full CRUD stays active by default (owner decision: exact 1:1 agent UX without scattered `isReadOnly` checks).
- [x] **Hosted Rollout & Live Prod Verification**: Backed up hosted DB (`full_backup_2026_11_20_pre_admin_acting_as_data.sql`), pushed `20261120000000_admin_acting_as.sql` to hosted prod (`supabase db push`), granted `'admin'` in prod `public.user_roles`, and verified acting-as on Pixel 11 against live prod (including throwaway `v2.4.0+23` and `v2.3.1+22` diagnostic checks for Shivanand's portfolio).
- [x] **Verification (rebased onto `fe505d0`)**: `dart format --output=none --set-exit-if-changed` clean, `dart analyze --fatal-infos` clean (0 issues), **501/501 fast tests pass**, coverage gate **80.6% total** (domain 83.9%, controllers 86.3%, data 71.3%, UI 79.9%); 22/22 SQL contracts, 15/15 integration tests, and `flutter build web --wasm` verified pre-rebase.

## 🛡️ Stabilization & Redesign Roadmap (Stages 0–5)
### Stage 0: Emergency P0 Security, Data-Loss & Summary Race Hotfixes (Completed)
- [x] **P0-1 (Supabase RPC & Grant Lockdown)**: Move internal `SECURITY DEFINER` helpers (`assert_authenticated`, `assert_customer_owner`, `assert_account_owner`, `upsert_account_identity`, `replace_account_nominees`) into unexposed `private` schema; inline nominee JSON aggregation into `security_invoker = true` views and drop `public.get_account_nominees`; revoke `SELECT` on `public` tables from `anon` and `EXECUTE` on `public` routines from `PUBLIC`/`anon`/`authenticated`, granting `EXECUTE` strictly to valid client RPCs and RLS boolean helpers (`is_admin`, `owns_account`).
- [x] **P0-2 (JIT Linking FK Cascade)**: Add missing `ON UPDATE CASCADE` to `agent_id` foreign keys on `rd_po_deposits`, `rd_fee_absorptions`, and `rd_ledger_summary` so `handle_new_user()` profile ID relinking never fails with FK violations.
- [x] **P0-3 (Deposit Status Toggle Data-Loss Fix)**: Add `opening_receivable` to `SupabaseRecurringDepositRepository._listColumns`; create atomic `public.set_deposit_status(p_id, p_status)` RPC; wire `updateDepositStatus` across OTD/RD repositories and controllers so toggling `active`/`closed` never wipes `nominees`, `opening_receivable`, or `rd_ledger_summary`; preserve `rd_ledger_summary` in `save_recurring_deposit` when financial/schedule terms are unchanged; align `RecurringDeposit.validateUpdate` and `RDLedgerFacts.isFinancialTermsLocked`.
- [x] **P0-4 (RD Ledger Summary Double-Count, Race & 766-RD `undoBatch` Fix)**: Deduplicate optimistic `apply` closures by ID in `RDLedgerController.recordPayment` and `depositNextToPo`; `await _refreshSummary` inside `_mutate` to prevent sequential `recordPayment` + `absorbFee` clobbering; remove stale `autoDispose` `.value` shortcut in `RDLedgerController._readFacts`; add atomic `public.undo_rd_po_deposit_batch(p_batch_id)` RPC enforcing latest-visit ordering and returning affected `UUID[]` so `undoBatch` refreshes only touched RDs instead of all 766 accounts.
- [x] **P0-5 (PII Asset Leak & Dead Web Script Removal)**: Remove `- data/` from `pubspec.yaml` `flutter.assets` and remove unused Corbado Passkeys `<script>` from `web/index.html`.
- [x] **P0-6 (SQL + Dart Verification Suite)**: Extended `supabase/tests/rd_ledger_facts_rls.sql` (14 SQL cases), controller unit tests, and Supabase repository/E2E tests; verified `dart analyze --fatal-infos` (0 issues) and `flutter test` (82/82 passing).

### Stage 1: CI Gates, Encrypted GDrive Backups & Repo Baseline Test Backfill (Completed)
- [x] Convert `supabase/tests/rd_ledger_facts_rls.sql` into self-asserting SQL contract suite (`ON_ERROR_STOP=1` + `SQLSTATE` assertions on all 14 cases) and split `@Tags(['integration'])` in `dart_test.yaml`.
- [x] Backfill compact table-driven domain tests (`Customer`, `Nominee`, `OneTimeDeposit`, `ProjectionCalculator` 5-scheme math) and `ProviderContainer` + `Fake*Repository` baseline tests (`CustomersController`, `OneTimeDepositsController`, `RecurringDepositsController`, list criteria, `dashboardMetricsProvider` Indian FY math), plus `tool/check_coverage.dart` per-layer DDD coverage ratchet (`domain >= 72%`, `controllers >= 68%`, `total >= 44%`).
- [x] Add `.github/workflows/ci.yml` (analyzer, codegen, unit/widget + `lcov` ratchet stripping `*.g.dart`/`*.freezed.dart`, Supabase Docker SQL + integration suites) and `.github/workflows/backup.yml` (nightly `pg_dump -Fc | age` uploaded via `rclone` `drive.file` OAuth2 token to Google Drive + optional in-memory `pg_restore --list` verification).
- [x] Harden `release.yml` (tag-gated deploys, analyzer/test gate, `UPLOAD_KEYSTORE_BASE64` + `KEY_PROPERTIES` support with `KEYSTORE_BASE64` fallback), Android R8 (`isMinifyEnabled`, `isShrinkResources`, `proguard-rules.pro`, `-Xmx4G`), `firebase.json` security/cache headers, and `analysis_options.yaml` (`strict-casts`, `strict-raw-types`, `unawaited_futures`, `cancel_subscriptions`, `only_throw_errors`).

### Stage 2: Legacy Firebase Excision, Error Sanitization & Flavor Isolation (Completed)
- [x] TDD first: `AuthController` + `FakeAuthRepository` spec, table-driven `PostgrestException`/`AuthException` `SupabaseErrorMapper` spec, `app_error_logs` RLS & truncation SQL contract (`CASE 15`), `AppErrorReporter` rate-limiting spec, `Env.assertFlavorSafe` spec, and deterministic `FakeDataSource` domain-invariant spec (fixing the 200%-nominee Demo Mode bug).
- [x] Remove `cloud_firestore`, `firebase_auth`, `firebase_performance`, `firebase_analytics`, `faker`, `csv`, `Firestore*Repository`, `FirebaseAuthRepository`, `UnsupportedRDLedgerRepository`, `Env.useSupabase`, `firestore_keys.dart`, `firestore.rules`, and retired migration runners (retaining `firebase_core` + native `!kIsWeb` `firebase_crashlytics` + Firebase Hosting + Web `AppErrorReporter` -> `public.app_error_logs`).
- [x] Wire `--dart-define-from-file` (`config/local.json`, `config/staging.json.example`) + `Env.assertFlavorSafe(flavor: appFlavor)`, verify `flutter build web --wasm`, update architecture docs, and ratchet DDD layer coverage (`domain >= 73%`, `controllers >= 71%`, `data >= 41%`, `total >= 46%`).

### Stage 3: Domain Math, Pure-Dart Business Rules, Session Scoping & GoRouter Overhaul (Completed)
- [x] **Stage 3 (Domain Math, Pure-Dart Business Rules, Session Scoping & GoRouter Overhaul)**:
  - [x] TDD first: `Paise`/`BasisPoints`/`LocalDate` boundary & float-sum tables (`16.1+48.2+35.7 == 100%` nominees, `₹2.50` / `₹616.67` paise formatting, `23:45 IST` UTC day-shift), `ProjectionCalculator` month-end clamping + RD default maturity extension + Dec 2011–Nov 2014 KVP boundary, `RDPoDeposit.feePaid` counter override & cash-lot quote accuracy, Dart-owned `RecurringDeposit.validateUpdate` lock check + latest-visit batch undo validation, reactive customer rename overlay, auth sign-out cache disposal, and `GoRouter` deep-link/redirect/root-navigator specs.
  - [x] Implement exact money/date primitives, `RDLedgerProjector` counter-fee parity + trimmed `RDLedgerSummary.openItems` + future-month Hub arrears visibility, controller-level RD financial-terms lock & batch-undo rules (eliminating split-brain with SQL), bulk PO visit batch writes (`addPoDeposits(List)` + `upsertSummaries(List)` + self-healing dirty-summary retry), session-scoped `keepAlive` providers, reactive midnight clock, synchronous `AuthController` session hydration, `?redirect=` deep links, root-navigator detail/form routes, and `PopScope` dirty-form guards.

### Stage 4: UI System `material_ui`, Screen Polish, Counter-Fee Override UI, Accessibility & i18n (Completed)
- [x] **Stage 4 (UI System `material_ui`, Screen Polish, Counter-Fee Override UI, Accessibility & i18n)**:
  - [x] TDD first: form/sheet hook interaction specs (`NomineesInputSection` spacebar/share math, `CustomerFormScreen` validators, `RDLogPaymentSheet` prefill focus, `RDDepositSheet` / `RDPoVisitSheet` counter-fee override) and parameterized `360×800` @ `2.0x` text-scale + Light/Dark WCAG AA contrast & `>=44dp` tap-target suite.
  - [x] Implement `AppFinancialColors` + 4-mode theme selector, `Skeletonizer` dark shimmer, `AppFeedback` unification, form/sheet UX fixes (including counter-fee override inputs), desktop width constraints + copy actions, full Slang string extraction, and dead-key pruning.

### Stage 5: Pure-DDD Database Storage Hardening & Supabase `>1k`-Row Scalability (Completed)
- [x] **Stage 5 (Pure-DDD Database Storage Hardening & Supabase `>1k`-Row Scalability — Final Pre-PR Consolidation)**:
  - [x] TDD first: SQL storage-physics contracts (`ON DELETE NO ACTION` `23503` on customers/RDs with child records while cascading full-agent teardown, case-insensitive `UNIQUE (lower(email))` `23505`, partial `UNIQUE` SB per customer, `NUMERIC(12,2)` / `NUMERIC(5,2)` bounds, and plain `TEXT` enum columns accepting evolved Dart enum values without DDL) + `.range()` `>1,000`-row pagination & debounced reload spec + batch Hub `ensureSummaries` spec + Demo Mode delete-protection parity spec.
  - [x] Consolidate into a single post-`v2.3.1` SQL migration (`supabase/migrations/20261111000000_v2_4_storage_hardening.sql`): strip domain rules & enum `CHECK`s out of SQL (drop `undo_rd_po_deposit_batch`, drop `rd_transactions_payment_mode_check`, remove lock check from `save_recurring_deposit` and status enum check from `set_deposit_status`, leaving dumb multi-table ACID persistence envelopes), add `ON DELETE NO ACTION` FKs, `NUMERIC` types, `UNIQUE` indexes, Realtime publication cleanup, `.range()` pagination, batch `ensureSummaries`, and `Uuid().v7()`.

## 🔎 v2.4 Audit Follow-ups (Approved 2026-11-12 — In Progress)
- [x] **A1 (Visit selection)**: Keep the selected rows as the planner's seed set so toggling "include unready" in `RDPoVisitSheet` never widens the plan to every Hub row.
- [x] **A2 (Visit write path)**: Stop `depositBatchToPo` / `undoBatch` returning Failure after the facts are committed; read facts with `fetchRawFactsForRds` instead of per-RD streams; make a retried visit a no-op (unique client batch ID).
  - [x] Follow-up (done as B3): the deposit sheet created a new event id per attempt, so a retry after a lost response recorded twice. Correction to the earlier note: the collect sheet was never affected — `usePaymentDraft` already holds one id per sheet, so a retry used to hit a duplicate-key error and now succeeds as an upsert.
  - Decided (B2): the single busy flag stays and rejects rather than queues. Queueing would turn a double-tapped Undo into two undos; with each write now one read plus one request the window is short.
- [x] **A3 (Lock fails closed)**: `saveRecurringDeposit` must refuse a terms change when ledger facts cannot be read.
- [x] **A4 (Backup workflow)**: Pass `$SUPABASE_DB_SESSION_URL` to `pg_dump` in `backup.yml`.
- [x] **A5 (Default privileges)**: Revoke PUBLIC's default EXECUTE on functions globally and add a SQL contract that fails if any `public` function is executable by `anon`.
- [x] **A6 (Enum guard)**: Decide the SQL boundary (restore enum CHECKs and/or tolerant decoding); decode list rows individually and log the original error instead of discarding it.
  - Decision: enum CHECKs in SQL mirroring the Dart enums, plus per-row decoding that names the failing row and reports the cause. Lists remain all-or-nothing.
- [x] **A7 (Migration rehearsal)**: Apply `20261111000000_v2_4_storage_hardening.sql` to a copy of production data before `supabase db push`; define release ordering.
  - [x] Backed up hosted, ran `supabase db push`, tagged `v2.4.0+23` (2026-11-16; see `.agents/session_logs/2026-11-16_session_2.md`).
- [x] **A8 (Realtime staleness)**: Refetch on resubscribe, retry failed loads, and keep a queued refetch when the in-flight fetch throws.
  - [x] Follow-up (done as B4): every ledger write refetched the whole `rd_ledger_summary` list; Realtime rows are now applied to an in-memory map instead.
- [x] **B1 (Atomic customer delete)**: `public.delete_customer(p_id)` removes the customer and its savings account in one transaction; `SupabaseCustomerRepository.deleteCustomer` is one request.
- [x] **B2 (Atomic ledger change)**: one RPC writes ledger facts and their summaries together; every `RDLedgerController` write goes through it.
- [x] **B3 (Retry-safe single-account deposit)**: the deposit sheet keeps one event id per attempt so a retry after a lost response stores one event.
- [x] **B4 (Incremental summary stream)**: apply Realtime summary rows to an in-memory map instead of refetching every summary after each write.
- [x] Release-readiness audit, PR #18, README and release checklist brought up to date, SQL contract CASE 17 made independent of which agent profile sorts first.
- [x] Pin Flutter 3.47.2 in `ci.yml` and `release.yml`; make the Hub E2E test wait for its summary row.
- [x] Re-rehearse the migration on a current copy of hosted; bump to `2.4.0+23`; changelog.
- [x] Merge PR #18 with a merge commit (not squash) once CI is green.
- [x] Full hosted backup → `supabase db push` → tag `v2.4.0+23` (R8 Play Core rule added in PR #19 after the first tag run failed; tag moved to `99868b9`).

## 🎨 Material 3 Expressive Redesign (Merged into `main`, PR #20)
- [x] **M0 (Package scouting)**: Compare official `material_ui` (1.11.0, 2026-11-09) with community M3 Expressive packages.
- [x] **Owner decision (2026-11-15)**: hybrid. `material_ui` 1.11.0 is the base; `material_3_expressive` 1.2.1 supplies the Expressive components the official package lacks, behind wrappers. The whole app moves to the Expressive look, not a few widgets.
- [x] **M1 (Dependencies)**: upgrade `material_ui` to 1.11.0, add `material_3_expressive` 1.2.1.
- [x] **M2 (Theme)**: Expressive shape, motion and type tokens (`AppShapes`, `AppMotion`, `AppTypography`); surface roles (`page` / `raised` / `inset`); component themes, with the official Expressive variant for `IconButton` / `ElevatedButton`; brand palette on the `vibrant` scheme variant.
- [x] **M3 (Expressive widget layer)**: `lib/core/widgets/expressive/` — `AppButton`, `AppButtonGroup`, `AppExtendedFab` / `AppFabMenu`, `AppLoadingIndicator` / `AppLinearProgress`, `AppRefreshIndicator`, `AppNavigationBar` / `AppNavigationRail` (community package), and `AppGroupTile`, `AppShapeAvatar` (official shapes). `.agents/rules/ui.md` amended; `test/core/expressive_import_boundary_test.dart` keeps `package:material_3_expressive` imports inside that folder. Further wrappers (floating toolbar) are added with the screen that needs them.
- [x] **M4 (Shell and shared layout)**: navigation bar/rail, app bars, grouped `EntityListTile`, `EntityListBody`, detail scaffold/header/sections, sort and filter sheets, dialogs, search, empty and error states.
- [x] **M5 (List screens)**: Customers, One-time deposits, Recurring deposits (Accounts), on the shared `EntityListBody` and `DepositListTile`.
- [x] **M6 (Detail screens)**: Customer, One-time deposit and Recurring deposit, including the passbook and transactions tabs.
- [x] **M7 (Forms)**: the three entity forms on `FormSection` groups, customer picker, nominee section, projection card.
- [x] **M8 (RD Monthly Hub and ledger sheets)**: hub header tiles, month switcher, toolbar, operation rows, floating batch bar; collect / edit, deposit and PO-visit sheets.
- [x] **M9 (Dashboard and login)**: metric tiles, scheme breakdown, chart card, projection grids, login.
- [x] **M10 (Sweep and verification)**: no plain `Card`, `ListTile`, `ExpansionTile`, `Divider`, Material button, `SegmentedButton`, FAB or progress indicator left outside the wrappers; one text-scale threshold (`AppDimensions.largeTextScale`). Analyzer, fast tests, coverage gate and `flutter build web --wasm` pass; see the session log for what was not run.
- [x] **M11 (Sort and filter sheets, follow-up)**: the filter sheet's options are a multi-select `AppButtonGroup` instead of stock chips; both sheets open through `AppAdaptiveSheet` (dialog on wide windows, full-height sheet on a phone); list rows keep the name whole above 1.3x text. `test/core/sort_filter_sheet_test.dart` covers both sheets, which had no test.
- [x] **M12 (Last stock chips, follow-up)**: the dashboard chart's scheme selector is a button group and "Include RDs" a toggle; the collect sheet's quick amounts are toggle buttons; "Split evenly" is a tonal button. `AppButton.toggle` is new. No chip is left in `lib`. The chart's value axis keeps its unit at large text. `test/features/choice_controls_test.dart` covers all of it; none had a test.
- [x] **M13 (Design critique pass, 2026-11-16)**: the layout-only items of the design critique, one commit each. Log: `.agents/session_logs/2026-11-16_session_1.md`.
  - [x] **Monthly Hub density**: two-line header tiles, no group header for a customer with one account, one figure per row with the action on the status line.
  - [x] **Red means overdue**: Collect is always the brand colour and Deposit tonal; "from pocket" on the sheets takes the fronted colour.
  - [x] **Labelled view switch**: Accounts / Monthly Hub are two labelled segments in the app bar's title slot instead of two icons.
  - [x] **Compact detail header**: a 64dp avatar beside the name instead of a centred hero; a recurring deposit's tabs start above the middle of a phone.
  - [x] **List rows**: WhatsApp in the row's menu, a status badge only when not Active, a search hint that is never cut, and account numbers as titles on a customer's deposits.
  - [x] **Forms**: one Confirm button under the fields, above the keyboard; labels above the field above 1.3x text; label and icon on the first row of a multi-row field.
  - [x] **Shapes**: an avatar's shape names a scheme only; people and payments are circles, Hub rows take the recurring scheme's shape.
  - [x] **Status action**: closing or reopening a deposit is a labelled menu entry on its screen, not a bare seal icon in the app bar.
  - [x] **Receipts**: the Transactions tab groups receipts by year instead of giving each one a month header; the allocation pills are neutral.
  - [x] **String hygiene**: the unsaved-changes dialog reads from Slang; the passbook's Post Office line says "1 month".
  - [x] **Deposit wording**: the menu says "Close deposit"; the one-time deposit header says when it matures.
  - [x] **Sheet titles**: the collect and deposit sheets name the customer in the title and the account on a line under it.
  - [x] **Customer shapes**: a customer's avatar takes a shape from their name again, from shapes no scheme uses; shapes are decoration, not a code.
- [x] **M14 (Spacing pass, 2026-11-17)**: paddings, margins and gaps checked on every screen, at 360dp and on a 412dp phone with system bars. Log: `.agents/session_logs/2026-11-17_session_1.md`.
  - [x] **Monthly Hub**: the status stripe follows the row's corners, the status pill sits at one height with or without a button, 12dp between the blocks, tile text on the rows' edge, toggles that do not touch, a search hint that is not cut.
  - [x] **Dashboard**: scheme pills share the width or leave half of the next one showing, the chart's controls are one step apart with less of a hole above the bars, the tall tile is inset the same on every side.
  - [x] **Shared layout**: app bar actions end on the content's edge, the copy button and the chevron of a detail row share an axis, customer form fields are 16dp apart like the deposit forms', one gap after a detail screen's figures.
- [x] **M15 (Motion, page transitions and predictive back, 2026-11-17)**: what the packages already offer, switched on; nothing built by hand. Log: part 2 of `.agents/session_logs/2026-11-17_session_1.md`.
  - [x] **Predictive back**: the manifest opts in, so Android 13 to 15 send the gesture too (Android 16 already did); tests drive the swipe through the router: detail to list, a cancelled swipe, a form with unsaved input, an open sheet, the tab roots.
  - [x] **Page transitions**: every platform has one. iOS gets the Cupertino transition and with it the swipe back from the edge; Windows, Linux and Fuchsia get the shared axis macOS had (they fell back to the Android 10 zoom).
  - [x] **Menus**: the five `MenuAnchor` menus open and close with the official Material 3 animation (`animated: true`); a test keeps new ones on it.
  - [x] **Sheets over the navigation bar** (found while testing back): a sheet opened from a tab's own screen sat above the navigation bar, which stayed bright and tappable. Sheets now open on the root navigator and cover it.
- [x] **M16 (More of the community package, 2026-11-17)**: the Expressive components the owner asked for, each behind an `App*` wrapper and checked at 360dp, 2x text, 48dp targets and with a screen reader's tree. Log: part 3 of `.agents/session_logs/2026-11-17_session_1.md`.
  - [x] **Dependencies**: `go_router` 18.1.4 (navigation bar back in the screen reader's tree, system back after a tab switch) and `material_3_expressive` 1.2.2 (menus inside a nested navigator anchor to their trigger).
  - [x] **Menus**: the five menus are `AppMenu` on the community menu. Back closes an open menu (it used to leave the app from a tab's own screen). The wrapper widens the menu to its longest label; the community one is 224dp from an icon button and cuts the rest.
  - [x] **Refresh on detail screens**: the customer and both deposit detail screens can be pulled down to reload (`EntityDetailScaffold.onRefresh`), like the lists, the dashboard and the Hub.
  - [x] **Dialogs**: the confirm and error dialogs are the community dialog behind `AppDialog` (spring entrance, actions stack at large text). All of them already went through `AppDialogs`.
  - [x] **Status bar under the demo banner** (found on the emulator): after the new dialog closed, the clock stayed white on the light page. The banner now asks for its theme's status bar icons.
- [x] **M17 (Chips and parts that travel, 2026-11-18)**: the collect sheet's quick amounts are chips again, and a customer's avatar, name and phone travel from the row to the customer's screen. Log: `.agents/session_logs/2026-11-18_session_1.md`.
  - [x] **Quick amounts as chips**: the collect sheet's quick amounts are the official `ChoiceChip` (toggle buttons since M12). A chosen chip has the colours of a selected segment and no tick, so choosing one moves nothing; a label shrinks instead of being cut.
  - [x] **Live page transitions**: on Android both screens are drawn live while the transition runs (`allowSnapshotting: false` on the theme's builder). The default animates a picture of each screen taken on its first frame, so a detail screen's content, which fades in, stayed invisible until the transition had ended. The cost on a slow phone has not been measured.
  - [x] **Avatar, name and phone travel to the customer's screen**: from the customer's row to the head of the customer's screen, and back on the back button (`EntityHero`, the framework's `Hero`; the route stays `go_router`'s). The head is drawn from the list's record at once (`AsyncSingleEntityBuilder.seed`) and the rest is a placeholder until the full record arrives. The email line and the actions wait for the parts to land (`EntityHeroFollower`). Customers list only; the other lists wait for the owner's look.
  - [x] **Avatar and account number travel to a deposit's screen**: from the one-time and the recurring list, and from a deposit's row on its customer's screen. A tag names the row as well as the entity (`EntityHero.tagFrom(origin, id)`; the row hands its origin to the route as `$extra`): with the id alone, a tab out of view sent its row of a deposit to the customer's screen. A screen that no row opened has no tag, so nothing travels to it and nothing waits. Not from the Hub (a row's avatar is the month's installment, `#16`; the head's is the account's serial, `#1`) and not from the customer link on a deposit's screen.
  - [x] **Sections wait for the travelling parts**: `EntityDetailScaffold` holds its sections back with the rest of the head (`EntityHeroFollower`) until the parts have landed. From a row low on the screen (a customer's deposit rows) the parts crossed the sections while they faded in. The owner chose this over the crossing after seeing both as films; the cost is about 300 ms of a nearly empty page.
  - [x] **Text changes style on its way, and the amount travels**: a line of text goes from the row's size, weight and colour to the screen's while it travels (the account number used to reach a list's row as the bold title and snap to the row's style). A deposit's amount travels to the first figure of its screen. A deposit's screen has no placeholder any more: its list record lacks only the nominees, and a section rebuilt mid-flight would end the amount's trip.
  - [x] **A deposit's screen is headed like its row**: the customer's name, then the account number, then the scheme (owner, 2026-11-18). Name and number both travel from a list's row and keep their order; before, the number became the title and the name disappeared. A recurring deposit's link to the customer reads "Customer Details". The maturity date and the status badge do not travel, by the owner's decision: a transition reads when few things move.
  - [x] **A travelling avatar changes form**: a written avatar (`EntityAvatar`: an initial, a scheme over its term, a serial) has letters that are larger for its size at the head of a screen than in a row. It travelled as the head's avatar scaled down, so `#4` or `TD` reached a row large and snapped to the row's size (seen by the owner in the film). The avatar in flight is now the same widget part of the way between its two forms.
  - [x] **The parts travel when a back swipe is let go** (owner, 2026-11-18): Android's predictive preview stays (the screen shrinks whole under the finger) and at the release the parts travel to the row from where the shrunken screen had them. `EntityHeroBackSwipe`, an observer on the root navigator, asks the hero controller for the flights at that moment; `EntityHero` lets the framework's switch on only while a swipe is in progress. About 45 lines on public framework classes, leaning on the order in which the framework handles a released swipe; the tests hold it to that. On iOS parts sit the swipe out.
- [x] **M18 (More of Expressive, without the chaos, 2026-11-18)**: after a review against the Material 3 Expressive guidance the owner approved a set of elements and motion, each with a job of its own. Log: part 7 of `.agents/session_logs/2026-11-18_session_1.md`. Every package widget has to pass 2.0x text, 360dp and the screen reader's tree before it is adopted.
  - [x] **Haptics**: a light tap when a saved action is confirmed (`AppFeedback.showSuccess`), and the platform's long-press feedback when a long press starts a selection on the Hub.
  - [x] **Figures that count**: the Hub's four tiles count to their new value after a collect or a deposit (`AnimatedFigure`); another month's figure is shown at once.
  - [x] **Extended FAB that shrinks to its icon on scroll**, on the three lists (`AppExtendedFabScrollArea`, `useAppExtendedFabController`). A changed search or filter brings the label back. The wrapper also gives a screen reader the whole label once; the community widget said its first word, twice.
  - [x] **Selection flip**: in selection mode a Hub row's avatar turns over into an empty mark, and into a tick when the row is selected (`AppSelectionFlip`). A screen reader still gets a named checkbox that can be acted on.
  - [x] **Month's progress** on the Hub: accounts whose installment for the month is settled, of the accounts due, as a bar under the month. The **flat** track: the package's wavy one never stops moving and cannot be told to, which keeps the screen repainting and stops tests that wait for it to settle. When the last account is settled the bar gives way to the **"month settled" statement**, with a motion only if that happens on screen. A settled past month and a month with no account say nothing.
  - [x] **Sign-in shape**: the mark opens from a circle into its burst once, after the content has faded in (`AppShapeAvatar.opensFrom`; the official shape border blends two shapes itself). The screen comes to rest.
  - [x] **Navigation badge**: accounts in arrears on the Recurring destination, bar and rail, from the one-row-per-account summary cache. An account with no summary yet is not counted until the Hub has filled the cache.
  - **Not built, with the reason** (2026-11-19):
    - *Month picker*: the package has none. Its `M3EMonthPicker` is the pager of day grids inside its date picker.
    - *Package date picker*: rendered beside the official one (`shots/m18_date_picker.png` in the agent's artifacts). It looks the same but for a filled OK, overflows by 28px at 2.0x text, and names a day to a screen reader by its number alone, with no weekday, month or selected state. A wrapper cannot reach the day cells. The official picker stays, for the Hub's month too.
    - *Package expandable item*: it is a mode of the package's list (`M3EList`), which was rendered and held on 2026-11-17, not a widget of its own. The passbook's accordion stays.
    - *A Hub row that moves*: **dropped by the owner** (2026-11-19). Grouped by customer (the default) a row keeps its place after a collect; only the ungrouped list reorders. The framework has no list that animates a move, so it would be motion code of our own or a new package, with tiles whose corners depend on their place.
  - Already in the app, proposed by mistake: Undo after Collect (the collect sheet's snackbar), the loading indicator in a button (`AppButton.isLoading`), chart bars that grow when a filter changes.
  - **Button groups stay** (owner, 2026-11-19, after seeing the comparison): no tabs for views (plainer than the pills; the package's tabs overflow at 2.0x text), no switch for the Hub's grouping (a full row for what is an icon), no filter chips for the Hub's date ranges (they save a line at 2.0x, but the dashboard chart would keep its group, since chips wrap there at 360dp, and one kind of choice would have two looks). The connected button group is itself one of Expressive's new components.
  - Not forced, by the owner's word: a slider for amounts, a carousel, swipe actions on rows.
  - **Icon buttons stay the official ones** (owner, 2026-11-19, after seeing them rendered): the package's (`M3EIconButton`) gives two new outlines and a springier toggle, and needs a wrapper because a screen reader gets its name and its tap action on two different nodes. The package's card (`M3ECard`) has not been rendered.
  - **Postponed by the owner** (2026-11-19): a month card at the top of the dashboard (one display-size figure for what the month asks next, the settled bar, a button into the Hub). Rendered and liked by the agent; the sample is described in `.agents/session_logs/2026-11-19_session_1.md`. Open before it can be built: which figure leads, the colour, the wording, where the button goes, and why the dashboard's figure did not match the Hub's in the render.
- [x] **Flaky Hub integration test**: fixed on `main` by `1467dc5` (the test waits for the summary row instead of sleeping 500 ms). The integration suite passes on this branch after the rebase.
- [x] **Strings**: "1 months" on the passbook, the hard-coded unsaved-changes dialog and the field labels cut at 2.0x text are fixed.
- [x] **Rebuild `chore/dev-experience`** on `main` (`d097a9e`, after PR #20 merged): done on 2026-11-19 (`.agents/session_logs/2026-11-19_session_2.md`).
  - Deferred by the owner: responsive UI, desktop included, will be its own branch. (The desktop test in `test/ui/accessibility_and_layout_invariants_test.dart` asserts a full-width search bar and flush-right row menus.)
  - To do, with new strings: labelled fee and fronting controls on the visit sheet; what the "6" in "5 / 6" on the dashboard is; a "Plan visit" button in place of the "In hand" tile's second job; the monthly payout as the headline of a Monthly Income Scheme deposit.
  - To do, with a hook change: grouping the amount typed on the collect sheet (the payment hook parses the field's text).
  - Fields without an outline at rest: needs the filled-field layout with the label inside, which changes every field's height.
  - Hub toolbar: resolved in Monthly Hub Flipbook UX Redesign (2026-11-28) — grouping was removed and selection was unwired.
  - Shell: theme & sign-out moved into Profile/Settings via `AgentAvatarButton` (Phase 1, 2026-11-28); remaining: the "+" on a customer's screen as add buttons on the deposit sections.
  - Palette: less chroma in the neutrals (one line in the theme; look at it on a device first).
  - Product: masking Aadhaar/PAN is done (`maskSensitiveIds`, Phase 1, 2026-11-28); remaining: the Hub as its own destination; a dashboard that says what to do.
  - A transition between the four destinations (fade through). Needs a container for `go_router`'s `navigatorContainerBuilder` that keeps every tab alive, about 30 to 50 lines.
  - Predictive back and a spring on sheets. Means moving every sheet to the community `M3EBottomSheet` and passing each sheet's unsaved-input guard to it.
  - Container transform from a row to its screen. Not built. The package versions push routes outside `go_router`, and a page transition of our own was tried on 2026-11-18 and dropped (it threw on a back swipe, and it was all our own code). The owner chose the framework's `Hero` on the parts a row and its screen share instead (M17). Branch `spike/hero-morph`, the whole-screen morph of 2026-11-17, was superseded and deleted (2026-11-19).
  - To judge there: the flight when a back swipe is let go (built on 2026-11-18, run only in the test binding); on the way back the parts pass over the rows above their own; at 2.0x text a phone number changes between two lines and one; whether live page transitions cost frames on a slow phone.
  - Left out, with the reason in part 2 of `.agents/session_logs/2026-11-18_session_1.md`: the Hub's rows and the customer link on a deposit's screen. Neither shows what the head shows.
  - Asked by the owner, not built: the row's phone icon turning into the Call button. It needs a flight builder of our own that blends the two widgets.
- [x] **Row menu at the screen's edge**: the `AppMenu` keeps at least 8dp from the window; about 12dp on the 448dp emulator.
  - Added on 2026-11-19 (M18): the package's date picker and its expandable item, for the reasons under M18.
  - Where the owner wanted them: chips for the collect sheet's quick amounts (done with the official chip, M17), a split button for Deposit on the passbook strip, the toolbar for the Hub's batch bar.
  - Owner, 2026-11-18: no split button of our own. It comes from the package or not at all.

## 🧰 Development experience (Merged into `main`, PR #21, 2026-11-19)
- [x] Format all 246 tracked hand-written Dart files; CI fails on an unformatted one.
- [x] Pin the Flutter version once (`.fvmrc`); pin Supabase CLI (`v2.117.0` on `supabase/setup-cli@v3`) in `ci.yml`; run fast tests in parallel in both `ci.yml` and `release.yml`; drop removed `--delete-conflicting-outputs`.
- [x] Launch entries that name their backend (including `Local: Android (staging app, profile)` for AOT animation checks); `adb reverse` for Android (USB or Wireless Debugging); `config/prod.json.example`; one-click pre-PR check task in `tasks.json`.
- [x] "Sign in as seeded agent" and compact `LocalBackendBanner` ("Local Supabase (seed data)") for builds on the local stack.
- [x] Seed data & Demo Mode parity: 21 customers, one situation each, dates relative to today in both `supabase/seed.sql` (checked by `test/supabase_seed_scenarios_test.dart`) and `FakeDataSource.forDate` via `demoDataSourceProvider` (checked across 8 boundary dates in `test/core/fake_data_source_scenarios_test.dart`).
- [x] README, setup guide, privacy policy, and PRD: backends, Android forwarding (USB or Wireless Debugging), profile mode, staging app beside production, and retired Firestore references cleaned up.
- [x] Archive `progress.md` and `tasks.md` history from before v2.4 (preserving post-v2.4 items like M15 Predictive Back); delete stale `rebuild/dev-experience` and `spike/hero-morph` branches.
- Decided by the owner: no Makefile, no `doctor` script, no git hooks. The staging app uses the local stack over ADB; no hosted staging project for now.


---


## Phase 1: Foundation (Completed)
- [x] Define architecture conventions (Riverpod, Freezed, Feature-First).
- [x] Scaffold directory structure (`lib/core/`, `lib/features/`).
- [x] Create Domain Models (`User`, `Scheme`, `Deposit`, `RecurringDeposit`, `Nominee`).
- [x] Configure Firebase as BaaS (decided against local DBs like Isar/Drift).
- [x] Set up GoRouter with `StatefulShellRoute` (Main Bottom Nav).

## Phase 2: Customers Feature (Completed)
- [x] Implement `CustomerRepository` interface and `FakeCustomerRepository`.
- [x] Implement `CustomersController` (Riverpod).
- [x] Build `CustomersScreen` (List View).
- [x] Build `CustomerFormScreen` (Create/Update).
- [x] Build `CustomerDetailScreen` (Read/Delete/Contextual Create).
    - [x] Implement Speed Dial for One-Time/Recurring deposit creation.
    - [x] Standardize icons across portfolio views.

## Phase 3: Architectural Cleanup (In Progress)
- [x] Refactor `CustomerCard` native intents (SMS/Phone/Map) into an injected `IntentService`.
- [x] Refactor `CustomersController` to accept raw strings, validate, and construct the Domain model.
- [x] Implement Domain Validation (e.g., Extension methods on Freezed models).
- [x] Centralize hardcoded route paths into a constants file.
- [x] Integrate `go_router_builder` for type-safe routing.
- [x] Centralize hardcoded colors into `lib/core/theme/`.
- [x] Migrate to fully dynamic Material 3 Theming (ColorScheme, TextTheme, Dark Mode support).
- [x] Integrate Material Monet dynamic theming via `dynamic_color`.
- [x] Conduct a comprehensive Material 3 UI/UX audit, replace legacy widgets (like PopupMenuButton), standardizing widget themes, and configure SharedAxisPageTransitions.

- [x] Remove direct static AppTheme usages and hardcoded TextStyles from UI layers, relying strictly on Theme.of(context).
- [x] Standardize AppBar styling by removing hardcoded typography from UI screens and centralizing it in `AppWidgetThemes`.
- [x] Centralize hardcoded dimensions and spacings into `AppSpacings` and `AppDimensions`.
- [x] Replace hardcoded padding with `AppDimensions` in deposit cards.
- [x] Standardize ListView layouts and padding across screens.
- [x] Deduplicate and extract common widgets into `EntityListTile`, `AppTextField`, `AppDropdownField`, `AsyncEntityFormBuilder`, and `FormAppBar`.
- [x] Deduplicate and extract common widgets into `EntityDetailScaffold`, `EntityDetailHeader`, `NomineesDetailSection`, and generalize `AsyncEntityBuilder`.
- [x] Standardize Detail Screen layouts and widget sizes.
- [x] Fix `CustomerFormScreen` initialization (avoid synchronously reading controller state).
- [x] Implement robust loading states in `CustomerFormScreen` (disable buttons during save).
- [x] Create a reusable `ErrorStateView` widget for consistent error handling and retries.
- [x] Refactor Controllers to return strongly-typed `Result` types instead of throwing exceptions.
- [x] Add strict domain validation and factory constructors to `Deposit`, `Scheme`, and `RecurringDeposit` models.
- [x] Remove Hardcoded Strings by setting up Slang localizations (`.i18n.yaml` files).
- [x] Add pull-to-refresh to listing screens.
- [x] Unify `Nominee` model and widgets across Customers and Deposits, removing duplicate logic.
- [x] Add domain validation to ensure Nominee percentages sum exactly to 100%.
- [x] Fix uneven horizontal padding in List Views (right side currently has more empty space than the left).
- [x] Standardize Input Decorations across all form fields using `AppInputDecoration.m3`.
- [x] Standardize Save Buttons across all form screens using `FilledButtonThemeData`.
- [x] Unify border radius to `radiusLg` across input decorations, cards, and buttons.
- [x] Standardize bottom padding in all form screens by ensuring a `gapXxl` after the save button.
- [x] Fix oversized icons in form fields by standardizing prefix icon sizes in the global `InputDecorationTheme`.
- [x] Standardize icon sizes for `AppBar` and `ListTile` actions.
- [x] Use same icons in entity add/edit page and entity view page.
- [x] Refactor domain enums to remove verbose boilerplate and switch statements using `@JsonEnum` and `slang` translation maps.
- [ ] Add `riverpod_lint` and `custom_lint` for static analysis of Riverpod rules.
- [ ] Update Nominee UI to a better input widget/slider that enforces the 100% rule.
- [ ] Organize the Savings Bank (SB) account number and its associated nomination details into a single cohesive UI section.
- [ ] Ensure that the relationship of each nominee to the account holder is clearly displayed in the UI.
- [ ] Remove duplicate display of the interest rate in the Recurring Deposits (RD) UI.

## Phase 4: Deposits & RD Features (Completed)
- [x] Build `OneTimeDepositRepository` and `OneTimeDepositsController`.
- [x] Build `RecurringDepositRepository` and `RecurringDepositsController`.
- [x] Build `OneTimeScreen` (List) and `OneTimeDepositCard`.
- [x] Build `OneTimeDepositFormScreen` (Create/Update).
- [x] Build `OneTimeDepositDetailScreen`.
- [x] Build `RecurringDepositsScreen` (List) and `RecurringDepositCard`.
- [x] Build `RecurringDepositFormScreen` (Create/Update).
- [x] Build `RecurringDepositDetailScreen`.

## Phase 5: Domain Math & Automatic Calculations (In Progress)
- [x] Create `PayoutFrequency` enum and strictly typed `InvestmentProjection` state class.
- [x] Build `ProjectionCalculator` pure utility class for PO scheme rules.
- [x] Refactor Deposit models to strictly compute maturity projections (removing persisted inputs).
- [x] Build `InvestmentProjectionCard` UI for live previews.
- [x] Build `run_migration.dart` utility to bootstrap local emulator data from legacy CSV exports.
- [x] Fixed a critical Firestore document path error in the migration script by sanitizing account numbers containing slashes before using them as document IDs.
- [x] Fixed migration script deduplication logic to correctly handle and migrate rows with empty account numbers instead of incorrectly marking them as duplicates.
- [x] Rework migration script to dynamically parse CSV headers and use strict `Row ID` foreign keys, resolving customer name duplication bugs.
- [ ] Implement Gross/Net Commission logic and TDS rules.

## Phase 6: Structural Refactoring (In Progress)
- [x] Reorganize `lib/core/` structure (Created `services/`, `extensions/`).
- [x] Extract shared services into `lib/core/services/`.
- [x] Extract extension methods into `lib/core/extensions/`.
- [x] Refactor `AppTheme` into a granular file structure inside `lib/core/theme/`.
- [x] Extract generic `AppTextField` widgets into `lib/core/widgets/`, removing all `.w`/`.h`/`.sp` screenutil references.
- [x] Integrate `skeletonizer` for list and detail loading states.
- [x] Integrate `flutter_animate` for UI entry/exit animations.
- [x] Migrate all icons from `font_awesome_flutter` and Material to `hugeicons`.
- [x] Refactor UI layer to use `flutter_hooks` and `hooks_riverpod`, eliminating all `StatefulWidget` and `ConsumerStatefulWidget` boilerplate.
- [x] Clean up the codebase to ensure no function/method is excessively long. Extract complex business logic and UI build methods into pure, composable logical functions wherever possible.
- [ ] Replace standard `FilledButton` usages across the app with `AppButton` to leverage built-in loading states. (To rethink)

## Phase 7: Firebase Integration & Authentication (Completed)
- [x] Run `flutterfire configure`.
- [x] Add necessary packages: `firebase_core`, `firebase_auth`, `google_sign_in`, and `cloud_firestore`.
- [x] Update iOS `Info.plist` with the URL Scheme from `GoogleService-Info.plist` and verify Android SHA keys.
- [x] Expose Firebase instances (`FirebaseAuth`, `GoogleSignIn`) using Riverpod Providers.
- [ ] Configure Firebase App Check (Audit Mode) with Play Integrity/App Attest for release and Debug Tokens for local dev.
- [ ] Integrate Firebase Remote Config for dynamic app configurations (e.g., dynamic interest/commission rates, minimum required version for forced updates, feature kill switches).
- [x] **Authentication Domain:** Create `AppUser` model and sealed `AuthState` union (Freezed).
- [x] **Authentication Data Layer:** Build `AuthRepository` for Google Sign-In and mapping to Firebase.
- [x] **Authentication Presentation:** Build `AuthController` and the `LoginScreen` widget.
- [x] **Secure Routing:** Set up GoRouter `refreshListenable` and `redirect` guard for unauthenticated users.
- [x] Build `FirestoreCustomerRepository` and swap out the Fake repository.
- [ ] Add Firebase Analytics wrapper (`AnalyticsService`), inject `FirebaseAnalyticsObserver` to `GoRouter`, and track key business events in controllers (e.g., `log_collection`, `create_rd_account`, `create_ot_account`, `add_customer`, and screen tracking).
- [x] Setup Client-Side ID generation for Customers using `uuid` to improve Firestore syncing and offline-support.
- [x] Integrate Firebase Performance Monitoring for automated tracing of app startup and offline-sync network behavior.

## Phase 8: Optimization & Quota Management (Planned)
- [ ] Implement Firestore optimization plan to fix quota exhaustion (see [firestore_optimization_plan.md](../docs/firestore_optimization_plan.md)):
  - [ ] Denormalize Customer Data in Deposits
  - [ ] Implement Server-Side Pagination & Infinite Scrolling UI
  - [ ] Move Filtering/Sorting to Server-Side (Firestore `orderBy`)
  - [ ] Implement Server-Side Prefix Search
  - [ ] Enable Web Offline Persistence
- [x] Build Firestore repositories for Deposits, RD, and Schemes.
- [x] **Refactor Data Fetching**: Transition detail screens from list-based filtering (`AsyncValue<List<T>>`) to single-document fetching (`AsyncValue<T>`) using Riverpod family providers to improve efficiency with Firestore. Rewrite `AsyncEntityBuilder` accordingly.
- [x] Configure **Firebase Emulator** support for local development (Firestore on port 8080, Auth on port 9099).

## Phase 9: Enhancements & Refinements (In Progress)
- [x] **System Metadata:** Add `createdAt`, `updatedAt` (using `FieldValue.serverTimestamp()`), and `migrationSource` (e.g., 'legacy_csv_v1_{timestamp}') to all Domain models. Update Firestore repositories and `run_migration.dart` to populate these fields.
- [ ] **Data Integrity - Soft Deletes (Deferred):** Implement an `isDeleted` flag and document `version` on domain models (Customers, Deposits, RDs). 
  - *Why this is critical:* Hard deleting a customer leaves orphaned deposits pointing to a non-existent `customerId`, breaking referential integrity. It also permanently destroys historical financial records which may be needed for commission audits.
  - *Action:* Update queries to filter out `isDeleted == true` and implement a "soft delete" rather than a Firestore `delete()` operation.
- [x] Implement a **"Demo Mode"** feature toggle. When activated via a persistent UI button on the login screen, the app bypasses Firebase Auth constraints and wires all repository providers to their `FakeDataRepository` counterparts instead of `FirestoreRepository`, allowing a complete offline, zero-setup interactive demonstration.
- [x] Extract `shared_preferences` implementation into `lib/core/services/storage_service.dart` for simple UI state.
- [x] Implement comprehensive form field validations across all create/update screens.
- [x] **Routing UX:** Navigate to corresponding customer detail screen when clicking on a customer in the deposit detail view.
- [x] **Customer Detail UX:** List all associated deposits (One-Time and Recurring) directly within the customer's detail view. (Added Collapsible History for closed deposits)
- [x] **UI Cleanup - Formatting:** Display Aadhaar number in format "XXXX XXXX XXXX" across the app.
- [x] Implement a predefined dropdown with a manual entry fallback for Nominee relationship fields across all forms.
- [x] Expand `SchemeType` enum and models to support an exhaustive list of Term Deposit variants.
- [x] **Domain Math - Maturity Calculators & Projections:** Create `InvestmentProjection` model, `ProjectionCalculator` utility class, and refactor Base models to replace maturity fields with getters.
- [x] Run `build_runner` to regenerate Freezed models and JSON serialization.
- [x] Configured Firebase Web Hosting for SPA routing and deployed to default/custom domains.
- [x] **UI Cleanup - Live Preview & "Dumb Widgets":** Use `flutter_hooks` to manage local ephemeral form state and isolate business math.
- [x] Remove manual `maturityDate` and `maturityAmount` input fields from form screens.
- [x] **Dynamic Form Previews:** Create and integrate an `InvestmentProjectionCard` to dynamically calculate and display projections.
- [x] **Explore Projection Animations:** Investigate "stock ticker" or odometer-style rolling number animations for the `InvestmentProjectionCard`.
- [x] **Refine Projection UX:** Split "Total Return" from principal for Income Generation schemes and display KVP's dynamic "Doubles In" duration.
- [x] **UI Cleanup - Date Formatting:** Standardize date displays across the entire app using `slang`'s `intl` integration.
- [x] **UI Cleanup - Non-Editable Fixed Fields:** Make form fields read-only when they only have a single valid value or don't require user input.
- [x] **UI Cleanup - Deposit Status Selection:** Upgrade the "Deposit Status" widget in the form screens from a standard dropdown to a more intuitive UI component.
- [x] **UI Cleanup - Hero Animations:** Add unique `heroTag` properties to the `FloatingActionButton`s and implement physical expanding Hero animations transitioning into the Create Form screens.
- [x] Create and integrate an enum for relationships in the `Nominee` model.
- [ ] Implement image capture and display functionality for customer profiles.
- [x] Support Search feature in Customers, One-Time Deposits, and Recurring Deposits.
- [x] Support Filter features across all entity listing screens.
- [x] Support Sort features across all entity listing screens.
- [x] Add UI controls for search/filter/sort:
  - [x] Add a Filter Bottom Sheet for filtering on deposit screens.
  - [x] Implement a reusable Sort Bottom Sheet triggered by a sort icon in the App Bar.
  - [x] Add friendly "No results found" empty states with a "Clear Filters" action.
- [x] Polish the Search Bar UI/UX (migrated to official M3 SearchBar with custom theme and added a dedicated "Cancel" button).
- [x] Implement a persistent Unified Search Bar with inline sort and filter actions across all listing screens.
- [ ] Persist all sort and filter selections as user preferences so defaults are retained across sessions.
- [ ] Add `maturityWarningDays` (default 7d) as a user preference so agents can customize their notification window.
- [x] Highlight deposits based on maturity status:
  - [x] About to mature (computed via `maturityWarningDays` threshold)
  - [x] Matured but not closed (overdue) -> Renamed to `matured` in `MaturityUrgency`
  - [x] Completely closed
- [ ] Redesign the leading visual element in deposit list tiles to replace the generic circular icons.
- [ ] Apply distinct color coding to differentiate deposit types in list views.
- [ ] Enhance the visual prominence of the scheme type in deposit detail views.
- [ ] **Domain Math - Commission Calculators:** Implement functions to auto-calculate Gross Commission and auto-deduct the 2% TDS to derive the Net Payout.
- [ ] **Domain Math - Penalties & Rebates:** Implement transaction evaluation logic to automatically calculate RD Late Fees and Advance Deposit Rebates.
- [ ] **UI Cleanup - Relative Time Formatting:** Add relative time display using the `timeago` or `jiffy` packages.
- [ ] Explore migrating `termYears` and `termMonths` into a custom Domain-Driven Value Object.
- [ ] Implement and support dark theme across the application.
- [ ] Implement local App Lock (Biometrics/PIN) for additional privacy and security.
- [ ] Explore `flutter_flavorizr` for managing native app flavors (Dev, Staging, Prod).
- [x] Integrate `firebase_crashlytics` for automatic error tracking and reporting.
- [ ] Implement Custom Firebase Performance traces for intensive client-side processing (e.g., list sorting, heavy projections) (Planned for Optimization Phase).
- [ ] Integrate `firebase_analytics` to track user engagement and app usage metrics.
- [ ] Integrate `share_plus` into `IntentService` to allow agents to share deposit details/reports.
- [ ] **Routing UX Re-evaluation:** Refactor routing logic to handle context-aware "back" navigation (e.g., clicking 'Edit' from a List view should return to the List on back/cancel, rather than always returning to the Detail view).
- [ ] Integrate `flutter_native_splash` to generate native splash screens.
- [ ] **Detail View - RD Premature Closure**: Prompt user for applicable penalty interest rate and show the premature withdrawal amount.
- [ ] **Detail View - General Premature Closure**: Implement early withdrawal calculation logic for all applicable schemes.
- [ ] Show maturity date in list view.
- [x] Fix trailing layout constraints and status badge visibility in deposit cards.
- [x] Streamline entity list tile layouts and tighten action button spacing.
- [x] Adjust spacing across the app (reduce padding/margin).
- [x] Fix white space layout bug in Demo Mode by standardizing nested scaffold keyboard resizing behavior.
- [x] Hide intent actions (SMS, Phone, WhatsApp) for customers when contact information is missing.
- [x] Round off amounts to nearest integer.
- [x] Add Wong/Tol accessible color palette concepts (Magenta for error, Yellow/Orange for success) for Red-Green Color Blindness.

## Phase 10: Responsive Architecture (Pending)
- [ ] Add `flutter_adaptive_scaffold` to the project for official Material 3 adaptive layouts.
- [ ] Refactor `go_router` in `app_router.dart` to use `StatefulShellRoute` wrapping the `AdaptiveScaffold`.
- [ ] Implement adaptive navigation (BottomNavigationBar on Mobile vs NavigationRail on Web/Desktop).
- [ ] Create Master-Detail layouts for Customer, RD, and Deposit lists on large screens.
- [ ] Refactor `BottomSheet` invocations to conditionally display as `AlertDialog` or Side Panels on large screens.

## Phase 11: Agent Profile Feature (Pending)
- [ ] Expand `AppUser` domain model to include personal info and agency details.
- [ ] Build `AgentProfileRepository` for managing agent details in Firestore.
- [ ] Build `AgentProfileController` for state management.
- [ ] Build `AgentProfileScreen` to display and edit personal and agency details.

## Phase 11: Internationalization & Localization (Future)
- [ ] **Phone Numbers**: Migrate from custom Dart extensions to a `libphonenumber` backed package (e.g., `phone_numbers_parser`).
- [ ] **Currencies**: Refactor `DoubleFormatExtension` to a dynamic currency formatter that reads the user's preferred locale.

## Phase 12: CI/CD & Distribution (Pending)
- [x] Automate build process and release per-platform APKs using GitHub Actions.
- [x] Distribute beta builds to internal testers using Firebase App Distribution.
- [x] Unified CI/CD: Append Firebase Web deployment to the mobile release workflow for strict Web/Mobile parity on `v*` tags.
- [ ] Write end-to-end UI tests for critical user flows using the `integration_test` package.
- [ ] Configure Firebase Test Lab to run tests on virtual/physical devices.
- [ ] Set up an optional manual trigger (`workflow_dispatch` or Environments) in GitHub Actions for Test Lab to conserve free tier quota.

## Phase 13: Advanced Firebase Integrations (Future)
- [ ] **Authentication**: Implement Passkey or Biometric Login to secure the app without requiring constant Google re-authentication.
- [ ] **Cloud Firestore**: Implement Agency Mode / Shared Ledgers using an `accessList` in security rules to allow agents and assistants to collaborate on the same ledger.
- [ ] **Realtime Database**: Implement Live Presence and Edit Locks to prevent data-overwrite collisions when multiple users edit the same customer profile.
- [ ] **Cloud Storage**: Create a Digital Document Vault for securely uploading and viewing physical deposit slips, Aadhaar, and PAN cards.
- [ ] **Cloud Functions (Requires Blaze Plan)**: Automate PDF Ledger Reports with a cron job that emails weekly maturity summaries to agents.
- [ ] **Firebase Extensions (Requires Blaze Plan)**: Auto-Sync CRM data to Google Sheets using official extensions to provide agents with a live spreadsheet backup.
- [x] **Firebase Hosting**: Deploy a Web Desktop Dashboard to allow agents to perform heavy data entry on a laptop keyboard.
  - [x] Configure `firebase.json` with rewrites to `index.html` to fully support `go_router` deep linking.
  - [x] Set up a custom domain (e.g., `app.postfolio.in`) with auto-provisioned free SSL.
  - [x] Enable and verify Progressive Web App (PWA) capabilities so agents can "Install" the web app on their desktops.
- [ ] **Crashlytics**: Track Non-Fatal Math Errors from the `ProjectionCalculator` to gracefully catch and fix domain logic edge cases.
- [ ] **Performance Monitoring**: Track UI render times (e.g., `InvestmentProjectionCard`) to ensure 60fps performance on large data sets.
- [ ] **Remote Config**: Fetch Dynamic Interest Rates for Post Office schemes remotely so math calculations update instantly without requiring app store releases.
- [ ] **Cloud Messaging (FCM)**: Send proactive Maturity Alerts (Push Notifications) to remind agents of upcoming maturity dates.
- [ ] **Google Analytics**: Track Feature Adoption (e.g., `filter_used`) to understand how agents are utilizing new search and filtering tools.
- [ ] **In-App Messaging**: Display native pop-ups for Feature Discovery to announce new app capabilities to users after an update.

## Known Bugs & Issues

### Resolved
- [x] **Customer Form - Saving Issue**: Entering only a name and saving a customer works, but entering all details and saving fails or does not work.
- [x] **Date Picker UI Bug**: On selecting a new date in the date widget, the form text field does not visually update in the UI.
- [x] **KVP Projection Crash**: The Form UI crashes for KVP selection with unsupported operation infinity when interest rate is cleared or 0.
- [x] **Form View - KVP Crash**: Fixed flutter build phase exception (setState during build) when switching to KVP.
- [x] **Form View - TD Calculation**: The maturity amount should have interest added in.
- [x] **Form View - MIS Projection**: Add a field to show maturity amount + total earned (e.g., "Total Value" or "Total Return").
- [x] **Form View - KVP Projection**: Show a human-readable time period indicating when the deposit doubles.

### Open
- [ ] **Form View - Keyboard Spacer**: Clicking on a text field in a form brings up the keyboard and a lot of empty white space on top of it.

### Pending Architecture Refactors
- [ ] **Cross-Feature Isolation**: Extract shared widgets (like `customer_selection_field`) into `lib/core/widgets/`. Move data-fetching providers into `domain/providers/` to allow features to read each other's data without importing `presentation` or `data` layers.
- [ ] **Domain Purification (DTOs)**: Create Firestore DTOs (e.g., `CustomerDTO`) in the `data` layer. Remove `@TimestampConverter` and JSON serialization from `domain` models to completely decouple the Domain from Firebase.
- [ ] **Auth Realignment**: Move `lib/features/auth` to `lib/core/auth` as it is a global infrastructure dependency rather than an isolated feature.

## Phase 8: Firestore Optimization (Pending)
- [ ] Denormalize Customer Data: Add `customerName` (and any other search-relevant fields) to the `OneTimeDeposit` and `RecurringDeposit` models.
- [ ] Update save logic in controllers/repositories to populate the denormalized name, eliminating the need to fetch the entire customer list for search/sort.
- [ ] Implement Server-Side Pagination: Refactor Repositories to use `limit(20)` and `.get()` (or paginated snapshots) alongside `startAfterDocument()` cursors.

---

# Finished items moved out of `.agents/tasks.md` on 2026-11-19

*Unchanged, under their original headings. Everything here was finished before the v2.4 work began. A parent line is repeated here when some of what is under it is still open in `tasks.md`.*

## 🚀 Next Up (Supabase Migration - Phase 2 & 3)
- [x] **Bulk Migration Optimizer**: Redesigned sequential N+1 writes into batch/bulk insertions, reducing network roundtrips by up to 99.5% and accelerating bulk data migrations (e.g., 600+ records) by 100x+.
- [x] **Environments**: Add `GOOGLE_WEB_CLIENT_ID` and `GOOGLE_IOS_CLIENT_ID` to `.env`.
- [x] **Freezed Snake Case**: Update all Freezed models with `@JsonSerializable(fieldRename: FieldRename.snake)`.
- [x] **Date Conversion**: Update `@TimestampConverter()` to support both Firebase and Supabase.
- [x] **Interfaces**: Define abstract interfaces for all repositories.
- [x] **Parallel Repositories**: Create `Supabase*Repository` implementations alongside `Firebase*Repository`.
- [x] **Riverpod Toggle**: Implement provider overrides based on `Env.useSupabase`.
- [x] **SQL Views & RPC Procedures (Option 2 Architecture)**: Create SQL migrations for views (`customer_details_view`, `one_time_deposit_details_view`, `recurring_deposit_details_view`) and stored procedure RPCs (`save_customer_with_sb_account`, `save_one_time_deposit`, `save_recurring_deposit`). Refactor all `Supabase*Repository` implementations to use views for reads and RPCs for 100% atomic writes.
- [x] **Manual Full Database Backup via Docker**: Documented and verified official PostgreSQL 17 Docker container command to dump complete schema + data to local SQL files for manual cold storage archiving.
- [x] **Automated Off-site Database Backups**: Implemented `.github/workflows/backup.yml` streaming `postgres:17 pg_dump -Fc | age` to Google Drive via `rclone` (`drive.file` OAuth2 token) with 30-day pruning.

## 📅 Epic: RD Monthly Ledger & Transaction Tracking
- [x] **Phase 1: Database Schema & Migration (Muscle Approach)**: Created migration `20260903000000_rd_ledger_feature.sql` defining `rd_installments` schedule, check constraints, indexing, enabling real-time CDC, and designing atomic, lightweight bulk-write RPCs (`save_recurring_deposit`, `record_rd_customer_payment_allocated`, `record_rd_po_payments`). Verified successfully with local database compilation via `supabase db reset`.
- [x] **Phase 2: Dart Domain Models & Data Mapping**: Define Freezed domain models (`RDInstallment`, `RDTransaction`), implement pure late fee calculation, due date resolution, and payment allocation service in Dart, and compile using `build_runner`.
- [x] **Phase 3: Repository & State Architecture (DDD)**: Add ledger signatures to `RecurringDepositRepository` and implement in `SupabaseRecurringDepositRepository` & `FakeRecurringDepositRepository`. Set up Riverpod controllers and streams.
- [x] **Phase 4: UI Screen Integration & Polish**: Built collapsible prototype sections in `RecurringDepositDetailScreen` for Installments schedule and Payment history, added `initialPaidInstallments` onboarding baseline support, and fully resolved all enum/check constraint issues across screens, controllers, and database layers. Added robust multi-tiered validation guardrails (UI form greyouts, alert badge, domain model validation, and PostgreSQL exception raise) protecting financial terms (installment amount, start date, term, onboarding baseline) once active ledger transactions have been recorded. Unified write operations into `saveRecurringDeposit` across all repositories, resolved schedule date-drifting on terms update when uncommitted, and decoupled fake repositories from runtime domain services.
- [x] **Phase 4.1: Transaction Mutations & PO Reversals (DDD Allocation Replay Engine)**: Added `recomputeScheduleFromTransactions` in `RDLedgerService` to recalculate customer installment allocations, statuses, and late fees upon transaction edit or deletion. Added atomic RPCs `delete_rd_transaction` and `update_rd_transaction` in PostgreSQL migration `20260905000000_rd_transaction_mutations.sql`. Implemented repository and controller methods (`deleteCustomerPayment`, `updateCustomerPayment`, `revertPoPayments`). Added Material 3 `MenuAnchor` for editing (with live recalculated preview) and deleting transactions with confirmations, and updated the PO selection mode to allow both depositing and reverting PO settlement status.
- [x] **Phase 4.2: Fee Waivers, Dual Tracking & Split Allocations**: Added granular tracking of principal vs default fees (`paid_late_fee`, `is_late_fee_waived`), transaction split allocation components (`installment_amount`, `late_fee_amount`), 1-click fee forgiveness at any time (`toggle_rd_late_fee_waiver` RPC), and installment-first payment priority leaving default fees pending. Supported in `_LogPaymentBottomSheet` and `_EditPaymentBottomSheet` with live allocation previews. Verified with comprehensive unit test suites.
- [x] **Phase 4.3: Presentation Modularization & Clean Conventions Compliance**: Fully localized RD ledger using Slang (`t.recurringDeposits.ledger`), replaced Material icons with `HugeIcons` exclusively, eliminated magic numbers using `AppDimensions` and `AppSpacings`, decomposed 2,068-line screen into modular presentation widgets (`RDInstallmentsSection`, `RDTransactionsSection`, `RDLogPaymentSheet`, `RDEditPaymentSheet`, `RDAllocationPreviewCard`), and refactored `RDLedgerService` domain methods into pure helper functions and a functional `fold`. Verified with local Supabase DB reset and chrome unit test suites.
- [x] **Phase 4.4: RD Ledger Micro-View Overhaul (Heatmap, Next-Due Hero Card, Inspector Card & Yearly Accordion)**: Replaced uncollapsed 60-row scroll fatigue with an interactive 60-month Tenure Heatmap (`RDInstallmentHeatmap`), prominent "Next Due" Hero Card with 1-tap payment (`RDNextDueHeroCard`), single-month noise-free Inspector Card (`RDMonthInspectorCard`), and expandable yearly accordion (`_RDYearlyScheduleAccordion`).
- [x] **Phase 4.5: RD Macro Monthly Operations Hub**: Primary navigation `SegmentedButton` (`Accounts` | `Monthly Operations`), calendar month switcher (`< Month Year >`) with quick-reset chip, operational filter pills (`All`, `To Collect`, `Ready for PO`, `Settled`, `Overdue`) with dynamic counts, monthly KPI summary metrics, high-density operation cards with contextual 1-tap payment prefill, 1-tap PO deposit, multi-select batch PO deposits, and complete prior-month carryover arrears integration (top notice banner with 1-tap review, card subtitle past-due badge, red urgency indicator, and "Pay All" action). Verified with full test suite passing on Chrome (68/68 tests) and 0 analyzer issues.
- [x] **Phase 4.6: RD Ledger Architecture Redesign & Roadmap (Option 1+: Sparse Rollup + Allocation Lineage + In-Memory Hydration)**:
  - [x] **Stage 1 (Core Schema & Domain Foundation — Replaces RDL-1, RDL-2, RDL-10)**: Implement sparse `rd_installments` + normalized `rd_payment_allocations` (`ON DELETE CASCADE`) + `split_mode` intent on `rd_transactions` in migration `20261025000000_sparse_rd_ledger_and_allocations.sql`. Add `RDLedgerService.hydrateSchedule`, `extractSparseInstallments`, `diffSchedules`, replay pool overflow fix, and fee un-waiver integrity fix. Stop inserting 60 dummy rows on RD creation/update and switch SQL RPCs from `FOR` loops to set-based `jsonb_to_recordset` upserts with auto-pruning of untouched rows.
  - [x] **Stage 2 (Zero-Latency Monthly Hub Hydration & Deterministic Clock — RDL-3 & RDL-4)**: Introduce injectable `clockProvider` replacing scattered `DateTime.now()` calls, and hydrate Monthly Hub items and prior carryover arrears in memory from the sparse `rd_installments` stream + cached `recurringDepositsController` so month switching (`< Prev | Next >`) and filter changes execute in `< 1ms` with zero extra HTTP queries or skeleton flashes.
  - [x] **Stage 3 (Dumb Widgets & Presentation Decomposition — RDL-5)**: Move `isCurrentMonthOverdue` and `hasDivergentPending` into `RDMonthlyOperationItem`, move `prepareLogPayment` into `RDMonthlyOperationsController`, and extract `RDCheckpointsRow`, `RDOperationActionButton`, and a shared confirmation dialog helper from `RDMonthlyOperationCard` and `RDMonthlyOperationsView`.
  - [x] **Stage 4 (Post Office Agent Workflow Enhancements — RDL-6, RDL-7, RDL-8)**: Add India Post statutory deadline segmentation (`Due 15th` vs `Due EOM`), `By Account | By Customer` household grouping in the Monthly Hub, and global cross-month Agent Float summary (`Undeposited Cash in Hand` vs `Pocket Advances Receivable`).
- [x] **Phase 4.7: RD Ledger & Monthly Hub UI/UX Redesign**:
  - [x] **Stage 1 (Macro Hub Sliver Layout & 3-Stage Pipeline)**: Refactor `RDMonthlyOperationsView` to `CustomScrollView` with collapsible header, interactive 3-Stage Pipeline (`RDMonthlyKpiRow`), sticky compact toolbar (removing duplicate status chips), and PO Queue quick-select strip.
  - [x] **Stage 2 (Smart 2-Step Pipeline Card)**: Replace verbose 3-pill fraction checkpoints in `RDMonthlyOperationCard` with a compact `Customer -> PO` 2-step pipeline pill + exception-only fraction/fee/arrear badges.
  - [x] **Stage 3 (Tabbed RD Detail Screen & Grid/List Toggle)**: Upgrade `RecurringDepositDetailScreen` with compact summary header + 3 tabs (`Schedule`, `Transactions`, `Account Info`), and add a `[ Matrix | Yearly List ]` toggle inside `RDInstallmentsSection`.
  - [x] **Stage 4 (Per-Month Allocation Chips on Transaction Receipts)**: Compute and render per-month allocation breakdown pills (`Inst #N: ₹X`, `Fee #N: ₹Y`) on each receipt card in `RDTransactionsSection`.
- [x] **Phase 5: Migration Script Backfill Adjustments**: Updated `lib/run_supabase_migration.dart` and added `RDLedgerService.calculateInitialPaidInstallments` to compute `initial_paid_installments` chronologically for legacy RDs (leveraging Option 1+ sparse schedule hydration so 0 dummy rows are inserted into `rd_installments` during migration).
- [x] **Phase 6: Facts-Only Ledger Redesign (supersedes Option 1+; see `rd_ledger_redesign_proposal.md`)** — persisted derived state (`rd_installments`) replaced by facts + one pure projection:
  - [x] **Step 1 (Domain)**: Add `RDPoDeposit`, `RDFeeWaiver`, `RDLedgerFacts`, `RDLedgerRules` (date-only default rule, paise-exact fee), `RDScheduleFactory`, `RDLedgerProjector` (single allocation path, fee accrual until settlement, overflow → `customerCredit`), `RDLedgerProjection`, `RDLedgerSummary` (hub cache shape with `installmentFor` reconstruction), `RDInstallmentDisplayStatus` mapper, `Money` paise helpers, `DateOnlyConverter`. Table-driven tests in `test/features/recurring_deposits/domain/`.
  - [x] **Step 2 (Schema)**: Migration creating `rd_po_deposits`, `rd_fee_waivers`, `rd_ledger_summary`, CHECK constraints on `rd_transactions`, backfill from `rd_installments`, RLS; drop broken `upsert_and_prune_rd_installments` and the ledger RPCs; simplify `save_recurring_deposit`. Verify against local DB.
  - [x] **Step 3 (Data)**: `RDLedgerRepository` (bounded per-RD fact streams, plain writes, summary upsert) with Supabase + Fake implementations; split out of `RecurringDepositRepository`.
  - [x] **Step 4 (State)**: `rdLedgerFactsProvider`/`rdLedgerProjectionProvider(rdId)`, `RDLedgerController` with busy state + `Result` handling, hub rows from summaries, split hub notifiers (`select`), `prepareLogPayment` from projection.
  - [x] **Step 5 (Presentation)**: Widgets consume projection + `displayStatusAt`; `usePaymentDraft` hook; controller-owned PO actions with undo; batch bar total; selection union semantics.
  - [x] **Step 6 (Cleanup)**: Delete `RDLedgerService` hydrate/diff/sparse APIs, `rd_payment_allocations`, dead month-query repository methods, legacy tests; shrink Fake repo.
  - [x] **Step 7 (Docs)**: Update `progress.md`, `docs/setup_guide.md`, session log.
- [x] **Phase 7: Sequential Ledger (ground-truth rules from `rd_ledger_usecases_agreed.md`)** — both ledgers sequential, one due amount per month, agent-absorbed fees:
  - [x] **Step 1 (Schema)**: `20261028000000_sequential_rd_ledger.sql` (now collapsed into `20261110000000_rd_ledger.sql`) — `rd_po_deposits` as count-on-date events (legacy rows collapsed), `rd_fee_waivers` → `rd_fee_absorptions(amount)`, split columns dropped from `rd_transactions`, `collection_id`/`batch_id` hooks, `opening_receivable`, `save_recurring_deposit` updated; seed + RLS test updated and verified on the local stack.
  - [x] **Step 2 (Dart switchover)**: v2 domain (`RDLedgerProjector` single due amount, customer-vs-PO fee, `RDPoReadiness`, `quoteNextDeposit`), repositories, controllers (`depositNextToPo`, `undoLatestPoDeposit`, `absorbFee`), widgets (passbook view, "Deposit next N", simplified payment sheet, cash/digital float), tests.
  - [x] **Step 3 (Docs)**: progress, setup guide, session log.
- [x] **Phase 8: Ledger UI improvements (interview + review, `docs/rd_ledger_ui_improvement_plan.md`)**:
  - [x] Tier A — money-visible correctness: accurate PO quotes (incl. fee) for batch deposits, from-pocket via the deposit sheet, one `absorbableFee` rule, Collect only on next due, batch `batch_id` + undo, no ellipsised money, ≥44dp primary buttons.
  - [x] PO visit planner (`RDPoVisitPlanner` + `rd_po_visit_sheet.dart`): per-account counts/₹/fee on a chosen date, cash vs UPI, >₹20k cash lot grouping, front-from-pocket per line, one Undo visit.
  - [x] Hub row re-rank (name first, `owes ₹X` primary, footer Collect/Deposit) and 2×2 header (To collect / In hand / Receivable / Arrears) as filters; toggle to app bar; distinct status colours.
  - [x] Vocabulary, accessibility (Semantics, tooltips, tap targets), passbook/inspector layout, purity, i18n prune.

## ⚡ Supabase Query Optimizations (Prioritized)
- [x] **P1: Server-Side Joins for Deposit Customer Names**: Modify `one_time_deposit_details_view` and `recurring_deposit_details_view` views to join with the `customers` table and return `customer_name`. Add `@JsonKey(includeFromJson: true, includeToJson: false) String? customerName` to deposit models to eliminate client-side cross-fetching/map loops.
- [x] **P2: Filter Real-Time CDC Streams by Agent ID**: Update repositories to filter change streams using `.stream(...).eq('agent_id', _userId)` instead of listening to all database-wide table changes.
- [x] **P2.1: Lightweight Base Table Streaming for Customer List**: Stream physical `customers` table directly in `watchCustomers()` without `.asyncMap` view queries, eliminating 749 lateral joins on every CDC mutation. Lazy-load single full view details in `CustomerDetailScreen` and `CustomerFormScreen` via `customerByIdProvider(customerId)`.
- [x] **P2.2: Strip N+1 Customer Stream Watchers from Deposit Cards & Form Screens**: Remove `ref.watch(customerByIdProvider)` from `OneTimeDepositCard` and `RecurringDepositCard`, resolving titles directly from pre-joined `deposit.customerName`. Bypass list controller streams in `OneTimeDepositFormScreen` and `RecurringDepositFormScreen` on deposit creation.
- [x] **P2.3: Single Deposit Detail Providers & Watchers (Phase 2)**: Added `watchOneTimeDepositById` and `watchRecurringDepositById` across Supabase, Firestore, and Fake repositories. Added `oneTimeDepositByIdProvider` and `recurringDepositByIdProvider` family providers. Refactored `OneTimeDepositDetailScreen`, `RecurringDepositDetailScreen`, and deposit form screens (in edit mode) to use `AsyncSingleEntityBuilder`, decoupling single deposit detail and edit screens from entire list controller streams.
- [x] **P2.4: Defer Nominees from Deposit List Queries (Lightweight List Views)**: Specified explicit column projections in `watchOneTimeDeposits()` and `watchRecurringDeposits()` in Supabase repositories to omit `nominees`. By omitting `nominees`, Postgres completely bypasses `public.get_account_nominees(d.id)` lateral function execution across all list rows, cutting list query overhead while single deposit detail queries retain full nominee data.
- [x] **P4a: Multi-Page `.range()` Auto-Pagination (`>1,000`-Row Safe)**: Implemented `SupabasePaginatedQuery.fetchAllPages` (`.range()` 500-row pages) + debounced Realtime/local-mutation collection streams across all Supabase repositories so agent collections scale seamlessly past PostgREST's 1,000-row `max-rows` cap.
- [x] **P6: Upgrade Client UUID Generation to UUIDv7**: Migrated client-side `uuid` generation across Customers, OTDs, RDs, RD transactions, and PO deposits to time-ordered RFC 9562 v7 UUIDs (`const Uuid().v7()`) to prevent B-tree index page splits.

## 📦 Release & Publication (Play Store)
- [x] **Fix Firebase Hosting deploy in CI**: `release.yml` failed on v2.3.0+21 and v2.3.1+22 with `403 PERMISSION_DENIED` (`serviceusage.services.get` on `firebasehosting.googleapis.com`). Cause: `action-hosting-deploy` runs `firebase-tools@latest`, and a newer CLI added a Service Usage pre-check the CI service account lacked. Fixed by granting the SA **Service Usage Consumer** (Cloud Console IAM) and pinning `firebaseToolsVersion: 15.35.0`; rerun of 42806147007 deployed 2.3.1+22 to https://postfolio-app.web.app.
- [x] **Change Application ID**: Update `applicationId` in `android/app/build.gradle.kts` (e.g., to `dev.darshanas.postfolio`).
- [x] **Android Product Flavors (Staging & Prod)**: Configured `staging` (`.staging` package suffix, "Postfolio Staging") and `prod` ("Postfolio") flavors for side-by-side device installation and independent testing.
- [x] **Distinguishing Staging & Prod App Icons**: Configured flavor-specific app icons generated via `flutter_launcher_icons`. Staging icon features a prominent orange banner and "STAGING" badge to clearly distinguish from the production icon.
- [x] **Production Keystore**: Generate release JKS and configure `key.properties`. (Placeholder `key.properties` created and `build.gradle` updated)
- [x] **Store Assets**: Prepare screenshots, feature graphic, and metadata. (Placeholder directory and checklist created)
- [x] **Privacy Policy**: Host and link the privacy policy. (Placeholder created)
- [x] **AAB Build**: Run `flutter build appbundle` for release. (v1.5.1+15 built and successfully deployed to Internal Testing)

## 🧮 Domain Math & Business Logic
- [x] **KVP Term DB Sync & Official Post Office Rate Schedule (`PostalRateService`)**: Implemented `PostalRateService` (`postalRateServiceProvider`) and `@freezed sealed class PostalSchemeTerms` mapping investment `startDate` across all schemes (`KVP`, `NSC`, `MIS`, `TD` 1/2/3/5Y, `RD`) to official Ministry of Finance / Department of Posts historical circulars (2000–Present). Deposit creation and projection calculation now only require `startDate` to auto-resolve official `interestRate`, `termYears`, `termMonths`, `maturityDate`, and `maturityAmount`, while keeping `Interest Rate (%)` and KVP `Term (Years / Months)` editable in the UI as an agent override for newly announced circulars or edge cases. Enforced the Contractual Snapshot pattern so `OneTimeDeposit` and `RecurringDeposit` persist the resolved/overridden `interestRate`, `termYears`, and `termMonths` to the DB on save and strictly trust the stored DB snapshot on read.

## 📊 Dashboard & Analytics
- [x] **Core Dashboard**: Implemented dashboard with aggregated metrics, active/total breakdowns, and interactive `fl_chart` data visualizations.
- [x] **Financial Year Charting**: Switched the "Deposits Over Time" graph to map and display using the Indian Financial Year (e.g. "FY 23-24") starting in April.
- [x] **Chart Drill-Down**: Added month-level drill-down interaction to the Financial Year chart with a 'Back to Years' UI.

## 🎨 UI/UX Polish & Features
- [x] **Preferences**: Persist sort/filter selections and `maturityWarningDays` across sessions.
- [x] **Routing UX**: Re-evaluate context-aware "back" navigation (e.g., Detail -> List vs Detail -> Home).
- [x] **Minor Fixes**: Remove duplicate display of RD interest rate; replace `FilledButton` with `AppButton` (if deemed necessary).

## ⚙️ Architecture, Tooling & Security
- [x] **Agent Customization**: Refactored guidelines into a modular rule system in `.agents/rules/` for improved agent compliance and platform-agnosticism.
- [x] **Modern Android & Gradle Ecosystem Migration**: Upgraded project to use modern Android tooling: Gradle 9.5.1, AGP 9.3.0, Kotlin 2.3.20, and modern Firebase plugins (google-services 4.5.0, firebase-perf 2.0.2, firebase-crashlytics 3.0.8). Fully migrated to **Built-in Kotlin** (`android.builtInKotlin=true`), eliminating KGP-related deprecation warnings, and enabled AGP 9.0+ resource value compatibility.
- [x] **DDD Auth User decoupling & Ubiquitous Language Refactor**: Decoupled technical Auth context (`AuthUser`) from the business domain, renamed `_userId` and `userId` variables inside all customer and deposit repositories to ubiquitous `_agentId` and `agentId` terms to align with database schemas (`agent_id` / `agent_profiles`).
- [x] **Unique Email Guardrails**: Enforced case-insensitive unique email index (`idx_agent_profiles_email_lower` on `lower(email)`) + case-insensitive `handle_new_user()` JIT relinking on `agent_profiles`, intercepting PostgreSQL `23505` violations in `SupabaseErrorMapper`.

## 📱 Future Epics
### Epic: Firebase Elimination
- [x] Complete codebase cleanup of legacy Firebase data/auth/analytics dependencies (`firebase_auth`, `cloud_firestore`, `firebase_performance`, `firebase_analytics`), retaining only `firebase_core` + native `!kIsWeb` `firebase_crashlytics` and Firebase Hosting.
- [x] Remove legacy `Firebase*Repository` / `Firestore*Repository` classes and the `Env.useSupabase` toggle strategy.
- [x] Clean up redundant fallback `customerMap` logic in `one_time_deposits_controller.dart` and `recurring_deposits_controller.dart` once pre-joined database views + reactive customer name overlay are wired in Stage 3.

## ✅ Completed Milestones
### Foundation & Architecture
- [x] Scaffold Feature-First directory structure, Freezed models, and Riverpod DI.
- [x] Configure Firebase as BaaS and setup GoRouter with `StatefulShellRoute`.
- [x] Configure Firebase Emulator support for local development.

### Core Features (CRUD)
- [x] **Customers**: Implemented Repository, Controllers, and full Form/Detail Screens.
- [x] **One-Time Deposits**: Built complete flow including Form/Detail screens and domain math projections.
- [x] **Recurring Deposits**: Built complete flow including Form/Detail screens and domain math projections.
- [x] **Auth**: Integrated Firebase Auth, Google Sign-In, and GoRouter refresh guards.

### Advanced Domain Logic & Data
- [x] Built pure `ProjectionCalculator` utility for Post Office scheme rules.
- [x] Created strictly typed `InvestmentProjection` state class.
- [x] Built Data Migration tool (`run_migration.dart`) to import legacy CSV data to Firestore.
- [x] Transitioned fetching from list-streams to single-document family providers for performance.

### UI/UX Overhaul (Material 3)
- [x] Migrated fully to dynamic Material 3 Theming (`dynamic_color`).
- [x] Replaced `StatefulWidget` with pure `HookConsumerWidget`s across all forms.
- [x] Extracted common UI components (`AppTextField`, `AppDropdownField`, `EntityListTile`).
- [x] Standardized layouts, paddings, icon libraries (`hugeicons`), and animations (`flutter_animate`, `skeletonizer`).
- [x] Centralized Slang localizations (`.i18n.yaml`).
- [x] Added persistent unified Search/Filter/Sort UI across all listing screens.

### Supabase Migration (Phases 1-4)
- [x] **CLI Init**: Initialized Supabase project using `supabase init`.
- [x] **Docker**: Started local Supabase emulators (`supabase start`).
- [x] **Schema**: Defined initial Postgres schema with RLS policies in `supabase/migrations/`.
- [x] **Dependency**: Added `supabase_flutter` and `envied` to `pubspec.yaml`.
- [x] **Env Config**: Set up type-safe environment management with `Env` class and `.env`.
- [x] **Web Fixes**: Added Passkeys Web SDK to `web/index.html`.
- [x] **Seed**: Created `supabase/seed.sql` for local testing.
- [x] **Pre-Joined Views (Reads)**: Implemented server-side Postgres Views to eliminate client-side N+1 queries.
- [x] **PL/pgSQL RPC Stored Procedures (Writes)**: Implemented atomic multi-table write operations in 1 network roundtrip.
- [x] **Realtime CDC Streams**: Streamed base tables with `REPLICA IDENTITY FULL` mapped via `asyncMap` for seamless real-time updates.
- [x] **High-Fidelity Migration Screen**: Built programmatic user provisioning and data migration module in `lib/run_supabase_migration.dart` with Admin API integration and visual progress/error console.
- [x] **VS Code Launch Targets**: Integrated emulator and production execution targets inside `.vscode/launch.json` for 1-click execution.
