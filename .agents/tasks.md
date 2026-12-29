# Project Tasks & Roadmap

*Note: Completed sections from before `2026-12-25` are archived in `.agents/historical_tasks_archive.md`. All open `- [ ]` roadmap items remain below.*

## 🛡️ Consolidated Learnings, Calibrated Guards & Agent Setup Refinement (Phase 3 — 2026-12-29)
*Log: `.agents/session_logs/2026-12-29_session_3.md`. Zero DB migrations.*
- [x] **Calibrated CI Static Guards (`test/core/architecture_invariants_test.dart`, `12` guards total)**: Enforced controller `Failure` `Exception` taxonomy, exact-pinned prerelease dependencies in `pubspec.yaml`, and structured-JSON `firebase.json` content-hash cache safety (intentionally removing hardcoded package banlists and brittle bash-substring CI tests).
- [x] **De-Rigidified Rules, `upgrade-dependencies` Skill, Slimmed Handshake & Global `ship-audit` (`AGENTS.md`, `.agents/rules/`, `.agents/skills/`, `.gitignore`, `.agents/historical_*_archive.md`, `lib/core/widgets/previews.dart`, `soulware@7ad2fe1`)**: Reframed `"Prohibited:"` lists into **Current Stack Defaults**, fixed `logic.md` controller error guidance, added `.agents/skills/upgrade-dependencies/SKILL.md`, archived `v3.5.0+31` and earlier history (`progress.md` `200 KB → 39.7 KB`) and completed pre-`2026-12-25` sections (`tasks.md` `136 KB → 51.3 KB`, `93/93` open items preserved), added `'firebase.json'` to `ci.yml` `paths-filter`, promoted generic fail-closed CI / stale-ref / vacuous-test checks to `soulware` `ship-audit`, and expanded `previews.dart` + smoke tests.

## 🎨 Official `material_ui 1.14` M3E Graduation (Phase 2 — 2026-12-29)
*Log: `.agents/session_logs/2026-12-29_session_2.md`. Zero DB migrations.*
- [x] **Official M3E Themes & `Typography.material2025` (`app_typography.dart`, `app_theme.dart`, `app_widget_themes.dart`)**: Wired `Typography.material2025` with `RobotoFlex` `wght`/`opsz`/`tnum` across all 15 baseline + 15 `*Emphasized` roles, enabled `StyleVariant.material3Expressive` across all 6 button/FAB themes (deleting `_pillStyle`), and enabled theme-level `ProgressIndicatorThemeData(year2023: false)`.
- [x] **Graduate `AppButton`, `AppLoadingIndicator` & `AppLinearProgress` (`app_button.dart`, `app_loading_indicator.dart`, `rd_detail_balance_header.dart`, `expressive_widgets_test.dart`, `ui.md`)**: Migrated `AppButton` (including `AppButton.toggle`) to official `FilledButton`/`OutlinedButton`/`TextButton`, migrated `AppLoadingIndicator` to official `LoadingIndicator`/`LoadingIndicator.contained`, migrated flat `AppLinearProgress` to official `LinearProgressIndicator` (`stopIndicatorColor: color`), and wired `wavy: isFirstLoad` for active initial passbook loading in `RDDetailBalanceHeader` (falling back to flat under reduced motion).

## 🧹 Dependency Diet, Riverpod 3 Reliability & Hygiene (2026-12-29)
*Log: `.agents/session_logs/2026-12-29_session_1.md`. Zero DB migrations.*
- [x] **Drop `envied` & Unify `--dart-define-from-file` (`pubspec.yaml`, `lib/core/env/env.dart`, `bootstrap.dart`, `.github/workflows/{ci,release}.yml`, `.gitignore`, `docs/setup_guide.md`, `README.md`, `release-manager`)**: Removed `envied` + `envied_generator`, deleted `lib/core/env/env.g.dart` and `.env.example`, added fail-closed `Env.assertConfigured()`, and unified CI/Release/local commands on `--dart-define-from-file=config/<env>.json`.
- [x] **Drop `animations` & `flutter_animate` (`app_theme.dart`, `app_entrance.dart`, `app_motion.dart`, 5 call sites, `page_transitions_test.dart`, `expressive_motion_and_feedback_test.dart`)**: Switched desktop page transitions to native `FadeForwardsPageTransitionsBuilder(allowSnapshotting: false)` and replaced all 5 `flutter_animate` sites with `AppEntrance` (`motor 2.0.0` `TrackBuilder` + reduced-motion short-circuit).
- [x] **Riverpod 3 Retry Guard, Observer & Hygiene (`app_provider_observer.dart`, `main.dart`, `profile_controller.dart`, `build.yaml`, `AndroidManifest.xml`, `supabase_error_mapper_and_auth_test.dart`)**: Added root `ProviderScope(retry: postfolioProviderRetry)` + `AppProviderObserver`, aligned `ProfileController` to throw `Exception`, removed obsolete Freezed 3 `map`/`when` flags from `build.yaml`, and dropped dead `maxSdkVersion="22"` Android account permissions.

## 🚀 Flutter `3.50.4` & Dart `3.14.4` SDK Upgrade (Phase 1 — 2026-12-27)
*Log: `.agents/session_logs/2026-12-27_session_1.md`. Zero DB migrations.*
- [x] **SDK, CI, Android & Web Content-Hash Alignment (`.fvmrc`, `pubspec.yaml`, `.github/`, `firebase.json`, `android/settings.gradle.kts`, `gradle-wrapper.properties`, `release-manager`)**: Upgraded Flutter `3.47.2 → 3.50.4` & Dart `^3.11.4 → ^3.14.0` (`3.14.4`), bumped AGP `9.3.0 → 9.3.1`, enabled `--web-content-hash --no-deprecated-js-interop` on Web Wasm builds, and hardened `firebase.json` with strict content-hash immutable regexes, `/` + `precache_manifest.json` revalidation, non-immutable `/canvaskit/**`, and symbol/sourcemap upload ignores.
- [x] **Flutter 3.50 Deprecations & Dart 3.12–3.14 Idioms (`lib/`, `test/`, `tool/`, `analysis_options.yaml`, `.agents/rules/logic.md`)**: Migrated `GlobalCupertinoLocalizations` to direct `cupertino_ui: ^1.0.1`; enabled `empty_container_bodies` + `initialize_in_field_declaration`; adopted private named parameters (6 classes), selective primary constructors (`Result`, `RowDecodeException`, `RDHubDockTileSlot`, `_ClampedAnimation`, `_InstantSimulation`), `Future.pause` (56 sites across `lib/` + `test/`), and `List/Map.unmodifiableOf` (37 sites in `lib/`).
- [x] **Verification & Ship Audit**: Verified `dart format` (`0` diffs), `dart analyze --fatal-infos` (`0` issues), **845/845** fast tests (**88.1%** coverage), `flutter build web --wasm --web-content-hash --no-deprecated-js-interop`, Android `staging` release APK (`75.6MB` on AGP `9.3.1`), and 2-subagent `ship-audit` (`0` Blocker/High/Medium remaining).
- [x] **Phase 2 — Package Updates & Changelog Adoptions (`2026-12-28_session_1.md`)**: Upgraded all 21 direct + 7 dev packages (`material_ui 1.14.0`, `cupertino_ui 1.1.8`, `material_3_expressive 1.2.5`, `motor 2.0.0`, exact-pinned `stupid_simple_sheet 1.0.0-dev.13`, `skeletonizer 3.0.0`, `hugeicons 4.5.0`, `firebase_core 5.3.0`, `firebase_crashlytics 6.2.0`, `supabase_flutter 2.18.6`, `hooks_riverpod 3.5.0`, `go_router 18.2.1` / `go_router_builder 4.5.5`, `fl_chart 1.3.2`, `haptic_feedback 1.0.0`, `build_runner 2.17.2`, etc.), aligned iOS (`15.0`) & macOS (`11.0`) deployment targets, and wired `RealtimeLifecycleOptions(disconnectAfterPause: Duration(seconds: 45))`, `duplicate_route_paths: error`, memoized Skeletonizer 3.0 `effectResolver`, Riverpod 3.5 `provider.exists`, and `motor 2.0.0` single-ticker `TrackBuilder` in `AppRemovalCollapse` & `_AppSnackPill`.
- [ ] **Follow-Up — Graduate `stupid_simple_sheet` Off Prerelease**: Switch exact-pinned `stupid_simple_sheet: 1.0.0-dev.13` (and transitive `scroll_drag_detector 1.0.0-dev.6`) to stable `^1.0.0` once released.

## 📐 Monthly Hub Scroll-Morphing Dock & Search Drawer Redesign (Option 2 — 2026-12-25)
*Log: `.agents/session_logs/2026-12-25_session_2.md`. Zero DB migrations.*
- [x] **Continuous Hero-Morph Geometry (`rd_hub_layout.dart`)**: Promoted `custody` and `searchAction` (`🔍`) into first-class `RDHubDockTileSlot`s alongside `inHand` and the 4 cluster tiles so Row 1 (`In hand | Cash bag & In bank › | 🔍`) + Row 2 (`1×4`) morph continuously with zero overlap across mobile, wide desktop, `1.0x`/`1.3x`, and RTL.
- [x] **Native M3E Header & Custody Morph (`rd_hub_header.dart`, `hub_header/rd_hero_in_hand_card.dart`, `en.i18n.yaml`)**: Kept `Cash bag` & `In bank` live in Row 1 (morphing `Move ›` smoothly to `›`), unified `In hand` onto a single continuous tree (`_MorphingHeaderRow`), and added the M3E tonal `🔍` toggle tile with active-filter `Badge` and `AnimatedSwitcher` icon transition.
- [x] **Scroll-Away Toolbar & Inline Spring Search Drawer (`rd_monthly_operations_view.dart`, `rd_hub_toolbar.dart`, `app_search_bar.dart`)**: Unpinned inline `RDHubToolbar` (`+114dp` reclaimed while scrolled), wired a `PinnedHeaderSliver` M3E spring drawer (`TweenAnimationBuilder` on `AppMotion.effectsSlowCurve`, resize-safe) toggled by `🔍` when scrolled past the inline toolbar (focusing inline search when visible, auto-closing on scroll-up, preserving filter jump stability).
- [x] **Tests & Visual Verification (`rd_hub_dock_morph_and_pulse_test.dart`, `rd_hub_view_test.dart`)**: Verified 7-slot disjointness matrix across all intermediate steps, condensed custody tap, `🔍` badge/drawer open-close/auto-close, `412×915` visual renders, `dart format` (`0` diffs), `dart analyze` (`0` issues on modified files), and **840/840** fast tests.

## 💼 Agent Cash Custody & Bidirectional Transfers (`feat/agent-cash-custody` — 2026-12-25)
*Logs: `.agents/session_logs/2026-12-20_session_2.md`, `.agents/session_logs/2026-12-25_session_1.md`. Includes 1 additive Supabase migration (`20261225000000_agent_cash_custody.sql`).*
- [x] **Supabase Migration & SQL Contracts (`20261225000000_agent_cash_custody.sql`, `rd_ledger_facts_rls.sql`, `sql_enum_contract_test.dart`)**: Added `public.agent_cash_transfers` (`trigger_agent_cash_transfers_updated_at`, RLS, Realtime, CHECKs), nullable `rd_po_deposits.payment_mode`, symmetric `rd_ledger_summary.custody_delta_{cash,bank,cheque}`, `apply_rd_ledger_change` update, `CASE 30` (`30a–30f`), and 3 enum contract checks.
- [x] **Custody Domain, Projector & Pool Math (`rd_custody_bucket.dart`, `agent_cash_transfer_model.dart`, `rd_custody_summary.dart`, `rd_po_deposit_model.dart`, `rd_ledger_summary.dart`, `rd_ledger_projector.dart`)**: Implemented symmetric cross-funding delta projection (zero legacy drift, excludes fronted-repayment post-deposit transactions) and pure `RDCustodySummary.compute` + ₹500 ATM round-down helper.
- [x] **Repository, Controllers, Hooks & M3E UI (`agent_cash_transfer_repository*.dart`, `rd_custody_controller.dart`, `use_cash_transfer_draft.dart`, `rd_cash_transfer_sheet.dart`, `rd_deposit_sheet.dart`, `rd_hub_header.dart`, `hub_header/rd_hero_in_hand_card.dart`, `en.i18n.yaml`)**: Built Supabase (`SupabaseRepositorySupport` + `guardSupabaseCall` + `watchPaginatedCollection` + `_localMutations`) + Fake Demo Mode repositories, extracted `useCashTransferDraft` (idempotent UUIDv7 retry, `PopScope`, Realtime guard, 6-pair symmetric swap, bounded 10-row recent list), pure **`In hand`** account filter tile connected to non-filtering **`Cash bag` | `In bank` | `Move ›`** Custody strip (single clean transfer trigger), live two-basket Add + Recent History + confirmed Delete Transfer sheet, and PO counter payment mode selector.
- [x] **Tests & Verification (`rd_custody_test.dart`, `rd_hub_view_test.dart`, `rd_hub_dock_morph_and_pulse_test.dart`, `sql_enum_contract_test.dart`, `architecture_invariants_test.dart`)**: Verified `dart format` (`0` diffs), `dart analyze --fatal-infos` (`0` issues on modified/new files), and **839/839** fast tests pass (`15/15` custody tests including idempotent retry, 10-row history cap, confirmed delete, Realtime guard, cheque swap, deposit PO mode, and `360dp` Hub Custody strip).
- [ ] **Local Docker Supabase SQL Contract Run (`CASE 30`)**: Run `supabase db reset` + `supabase/tests/rd_ledger_facts_rls.sql` on local Docker Supabase to verify **30/30** assertions before merging.
- [ ] **P1/P2 Follow-Up — End-of-Day Bag Activity / Mismatch Debugging Log**: Chronological view of daily cash inflows, transfers, and PO deposits to diagnose zip-bag discrepancies.
- [ ] **P2 Follow-Up — Dashboard Payment-Mode Collection Mix Card**: Show monthly/FY customer payment mode breakdown (Cash / UPI / Bank / Cheque) across all collections on the Dashboard.

## 🚀 Production Release `v3.6.0+32` (Play Store + Firebase Web Hosting — 2026-12-19)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-12-19_session_4.md`. Zero Supabase migrations required since `v3.5.0+31`.*
- [x] **Version Bump, Changelogs & Local Builds (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`)**: Bumped `3.5.0+31` -> `3.6.0+32` covering the scroll-morphing Monthly Hub KPI micro-dock, 1-tap Monthly Hub Call button, interactive M3E scrollbars & scroll preservation, and soft-launched Android Contacts Sync foundation.
- [ ] **Push `main`, Clear CI Gate & Tag `v3.6.0+32`**: Push release commit to `main`, clear `CI Quality & Database Contract Gate`, and push tag `v3.6.0+32` (`App Release Pipeline`: Google Play, GitHub Release, Firebase Web Hosting).
- [ ] **Device Smoke Test**: Install and smoke-test the `v3.6.0+32` production build on device.

## 📇 Android Device Contacts Sync — Isolated Account & Deep-Link Action (2026-12-19)
*Log: `.agents/session_logs/2026-12-19_session_4.md`. Zero DB migrations; Play Store compliant (`READ_CONTACTS`/`WRITE_CONTACTS`/`WRITE_SYNC_SETTINGS` only, zero `READ_CALL_LOG`).*
- [x] **Android Native Account & Contacts Sync (`android/app/src/`)**: Added flavor-isolated `PostfolioAccountAuthenticator`, `PostfolioSyncAdapter`, `prod`/`staging` `authenticator.xml` / `sync_adapter.xml` / `contacts.xml` (single action-first `<ContactsDataKind>` row `View portfolio · <status>` / `View customer profile`), `ContactsSyncManager` (background executor, read-only `RawContacts` with `RAW_CONTACT_IS_READ_ONLY = 1`, `SYNC1` hash diffing, chunked `ContentProviderOperation` batches, duplicate cleanup, clean purge on disable/logout), and `MainActivity` MethodChannel + pre-`super` `ACTION_VIEW` custom-MIME deep-link interception.
- [x] **Dart Contacts Sync Feature (`lib/features/contacts_sync/`)**: Added pure domain (`SyncedContactEntry`, `ContactAction`, `ContactSyncState`, `buildContactSyncEntries` with E.164 normalization, strict KYC/financial-PII exclusion, and non-sensitive action-first subtitles), `ContactsSyncBridge` (`MethodChannel` + Android-only platform guard), and `ContactsSyncController` (dynamic reactive listeners, debounced incremental sync, monotonic `_syncGeneration` race protection, Demo Mode & Admin Acting-As guards, logout/session-expiry purge, and `/customers/:id` deep-link routing).
- [x] **Settings UI, Docs & Tests (`settings_screen.dart`, `settings_tiles.dart`, `storage_service.dart`, `auth_controller.dart`, `main_shell_scaffold.dart`, `en.i18n.yaml`, `docs/legal/privacy_policy.md`, `docs/play_store_setup.md`, `test/features/contacts_sync/contacts_sync_test.dart`)**: Added opt-in Android-only Contacts Sync toggle & "Sync contacts now" action in Settings (gated off via `MethodChannelContactsSyncBridge.featureEnabled = false` for soft launch), wired deep-link listener + logout cleanup, updated Privacy Policy & Play Store Data Safety docs, and verified `dart format` (`0` diffs), `dart analyze --fatal-infos` (`0` issues), **18/18** `contacts_sync_test.dart` + **9/9** `architecture_invariants_test.dart` + **18/18** `settings_and_profile_ui_test.dart` + Pixel 11 `staging` APK install.
- [ ] **Enable Contacts Sync After Household / Account Maintainer Feature**: Track which head-of-family/maintainer manages a group of customer accounts (enabling group collections and deterministic primary caller name for shared family mobile numbers), then flip `MethodChannelContactsSyncBridge.featureEnabled = true`.

## 🚀 Production Release `v3.5.0+31` (Play Store + Firebase Web Hosting — 2026-12-14)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-12-14_session_3.md`. Includes 1 additive Supabase migration (`20261214000000_rd_summary_cash_in_hand_modes.sql`) and refreshed Play Store screenshots (`docs/store_assets/`).*
- [x] **Version Bump, Changelogs, Store Assets & Local Builds (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`, `docs/store_assets/`)**: Bumped `3.4.0+30` -> `3.5.0+31`, verified `tool/export_play_whatsnew.dart` (`384/500` chars), regenerated **17/17** Play Store screenshots, verified `dart format` (`408` files), `dart analyze --fatal-infos` (`0` issues), **757/757** fast tests, local signed `prod` `.aab`, and `flutter build web --wasm`.
- [ ] **Push `main`, Clear CI Gate, Approval-Gated Prod DB Migration & Tag `v3.5.0+31`**: Push release commit to `main`, clear `CI Quality & Database Contract Gate`, push tag `v3.5.0+31`, and approve `production-db` migration in `App Release Pipeline` (which also auto-syncs refreshed Play Store screenshots).
- [ ] **Device Smoke Test**: Install and smoke-test the `v3.5.0+31` production build on device.

## 📊 Monthly Hub Live KPI & M3E Redesign (2026-12-14)
*Log: `.agents/session_logs/2026-12-14_session_1.md`. Includes 1 additive Supabase migration (`20261214000000_rd_summary_cash_in_hand_modes.sql`).*
- [x] **Supabase Migration & SQL Contract (`20261214000000_rd_summary_cash_in_hand_modes.sql`, `rd_ledger_facts_rls.sql`)**: Added `cash_in_hand_bank` and `cash_in_hand_cheque` to `public.rd_ledger_summary` + `apply_rd_ledger_change`, invalidated existing `cheque`/`bankTransfer` summaries, and added `CASE 29`.
- [x] **Domain, Projector & Dashboard Unification (`rd_ledger_enums.dart`, `rd_ledger_summary.dart`, `rd_ledger_projector.dart`, `rd_monthly_operation_item.dart`, `dashboard_models.dart`)**: Unified on `RDPaymentMode` (`cash`, `upi`, `bankTransfer`, `cheque`), live non-overlapping KPI predicates (`In hand`, `Due`, `Overdue`, `Receivable`, `Settled`), visit-month `Paid to PO`, and unified `DashboardCalculator.computeCurrentMonthRdProgress`.
- [x] **M3E Hub UI, Toolbar Mode Swap & Tests (`rd_hub_header.dart`, `rd_hub_toolbar.dart`, `rd_hub_list.dart`, `rd_monthly_operation_card.dart`, `rd_monthly_operations_controller.dart`, `app_shapes.dart`, `app_group.dart`, `en.i18n.yaml`)**: Rebuilt header with Hero `In hand` (4-mode proportional bar) + 2×2 M3E cluster + inline `‹ MMM yyyy › | Paid to PO` strip, added `All | Cash | UPI | Bank | Chq` toolbar mode, verified `840dp` Bento & `360×800 @ 2.0x` large-text stacking, and removed obsolete `rd_hub_month_progress.dart` and `rd_month_switcher.dart`.
- [ ] **Local Docker Supabase SQL Contract Run (`CASE 29`)**: Run `supabase db reset` + `supabase/tests/rd_ledger_facts_rls.sql` on local Docker Supabase to verify **29/29** assertions before production release.

## 🚀 Production Release `v3.4.0+30` (Play Store + Firebase Web Hosting — 2026-12-07)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-12-07_session_3.md`. Includes 1 additive Supabase migration (`20261207000000_pg_cron_and_advisor_hardening.sql`).*
- [x] **Version Bump & Changelogs (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`)**: Bumped `3.3.0+29` -> `3.4.0+30` covering Monthly Hub partial in-hand & month-scoped KPIs, extended 10-year RD/TD edit fixes, and Supabase advisor & `pg_cron` hardening.
- [ ] **Local Builds, CI Gate, Approval-Gated Prod DB Migration & Tag `v3.4.0+30`**: Verify local prod `.aab` + Web Wasm builds, push `main`, clear `CI Quality & Database Contract Gate`, push tag `v3.4.0+30`, and approve `production-db` migration in `App Release Pipeline`.
- [ ] **Device Smoke Test**: Install and smoke-test the `v3.4.0+30` production build on device.

## 🗄️ Supabase Free-Tier Hardening & Future Scaling Roadmap (2026-12-07)
*Full 16-item Supabase Free-tier audit completed; log: `.agents/session_logs/2026-12-07_session_1.md`.*
- [x] **`pg_cron` Automated Log Pruning (`20261207000000_pg_cron_and_advisor_hardening.sql`)**: Enabled `pg_cron`, added `private.prune_app_error_logs(INTERVAL DEFAULT '60 days')`, and scheduled weekly `prune-app-error-logs-weekly` (`0 3 * * 0` UTC) keeping `admin_audit_logs` indefinitely.
- [x] **Supabase Advisors Audit & `supabase db lint` CI Gate (`20261207000000_pg_cron_and_advisor_hardening.sql`, `seed.sql`, `rd_ledger_facts_rls.sql`, `ci.yml`)**: Marked `public.is_admin()` `STABLE`, validated `p_mode` in `private.can_access_agent`, fixed implicit UUID cast in `seed.sql` (`adopt_seed_data_for`), added missing FK indexes (`app_error_logs(agent_id)`, `admin_audit_logs(admin_id)`), dropped duplicate `idx_user_roles_user_id`, wrapped all 30 `public` RLS policies in `(SELECT auth.uid())` / `(SELECT public.is_admin())` `InitPlan` scoped `TO authenticated`, added `CASE 28a–28d`, bumped CI/Release Supabase CLI to `v3.5.0`, and added `supabase config validate` + `supabase db lint --level warning --fail-on warning` to `.github/workflows/ci.yml`.
- [ ] **Remove `http://localhost:3000/**` From Production OAuth Redirect Allowlist (`supabase/config.toml`)**: Drop `"http://localhost:3000/**"` from `[remotes.production.auth].additional_redirect_urls` and apply via `supabase config push --remote=qvgzxakgcifgcnujvvyn` once local-web-against-prod testing is no longer needed.
- [ ] **PO Deposit Receipt Photos via Supabase Storage (1 GB Free)**: Private RLS-protected bucket (`po-receipts`) with short-lived signed URLs; compress/resize on-device in Flutter (≤ 150 KB) with immutable UUID filenames (Image Transformations & Smart CDN are Pro-only) and plan Storage backup coverage alongside `pg_dump`.
- [ ] **TOTP MFA (`aal2`) Gate for Admin Acting-As**: Pair with Phase 2 Security / Biometric App Lock — enroll TOTP authenticator for admin accounts and enforce `auth.jwt() ->> 'aal' = 'aal2'` inside `list_agents_for_admin()` / `private.resolve_acting_agent()`.
- [ ] **Custom Access Token Auth Hook (Multi-Role RBAC)**: Revisit if Postfolio adds multi-role RBAC beyond single `admin` flag; embed role claims in JWT via `custom_access_token_hook`.
- [ ] **Server-Driven Push & Monthly Digests (`pg_cron` + `pg_net` + `pgmq` + Vault + Edge Functions)**: Keep Local Reminders for Phase 2; use this pipeline later only if multi-device FCM push or automated monthly email digests are desired.
- [ ] **India Post Rulebook AI Assistant (`pgvector`)**: Distant idea — revisit `pgvector` only if an in-app official circular/rulebook Q&A assistant is ever built.
- [ ] **Scaling Watch — Server-Side Fuzzy Search (`pg_trgm`)**: Triggered only if individual agent books exceed ~5,000 accounts and client-side search becomes heavy.
- [ ] **Scaling Watch — Realtime Broadcast (`realtime.broadcast_changes`)**: Monitor Dashboard → Reports → Realtime; migrate hot tables (`rd_ledger_summary`) from CDC to Broadcast if monthly messages cross ~50% of the 2M Free-tier cap or DB CPU spikes.
- [ ] **Scaling Watch — 5 GB/mo Egress Delta Sync (`updated_at`)**: Monitor Dashboard → Usage → Egress; switch resume reloads to `updated_at > :lastSyncedAt` delta sync (or local Drift cache) if monthly egress approaches ~2 GB.

## 🚀 Production Release `v3.3.0+29` (Play Store + Firebase Web Hosting — 2026-12-06)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-12-06_session_1.md`. Includes 2 additive Supabase migrations (`20261205000000_deposit_integrity_and_cache_invalidation.sql`, `20261206000000_deposit_notes.sql`).*
- [x] **Version Bump & Changelogs (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`)**: Bumped `3.2.1+28` -> `3.3.0+29` covering Account Notes on RD & OTD, calendar month-year labels, Monthly Hub arrears range & unified RD Detail owes line, and summary-cache/term-lock hardening.
- [ ] **Local Builds, CI Gate, Approval-Gated Prod DB Migrations & Tag `v3.3.0+29`**: Verify local prod `.aab` + Web Wasm builds, push `main`, clear `CI Quality & Database Contract Gate`, push tag `v3.3.0+29`, and approve `production-db` migration in `App Release Pipeline`.
- [ ] **Device Smoke Test**: Install and smoke-test the `v3.3.0+29` production build on device.

## 🚀 Production Release `v3.2.1+28` (Play Store + Firebase Web Hosting — 2026-12-05)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-12-05_session_3.md`. Zero Supabase migrations required since `v3.2.0+26`. (Tag `v3.2.1+27` skipped publish jobs due to GitHub Actions implicit `success()` over skipped `migrate-production-db`; fixed in `release.yml` and re-tagged as `v3.2.1+28`.)*
- [x] **Version Bump & Changelogs (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`)**: Bumped `3.2.0+26` -> `3.2.1+28` covering Android Google Play In-App Updates, root banner predictive-back `Stack` fix, and CI/backup hardening.
- [ ] **Local Builds, CI Gate & Tag `v3.2.1+28`**: Push to `main`, clear `CI Quality & Database Contract Gate`, and push tag `v3.2.1+28` (`App Release Pipeline`: Google Play, GitHub Release, Firebase Web Hosting).
- [ ] **Device Smoke Test**: Install and smoke-test the `v3.2.1+28` production build on device.

## 🚀 Production Release `v3.2.0+26` (Play Store + Firebase Web Hosting — 2026-12-05)
*Published via `release-manager` skill; log: `.agents/session_logs/2026-12-05_session_1.md`. Applied 2 additive Supabase migrations (`20261204000000_deposit_lifecycle.sql`, `20261204010000_deposit_extensions.sql`).*
- [x] **Version Bump, Changelogs & Local Builds (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`)**: Bumped `3.1.0+25` -> `3.2.0+26`, verified `tool/export_play_whatsnew.dart` (`449/500` chars), `dart format` (`400` files), `dart analyze --fatal-infos` (`0` issues), **710/710** fast tests, local signed prod `.aab`, and `flutter build web --wasm`.
- [x] **Merge Release PR & Clear CI Promotion Gate**: Merged PR #30 (`33c701a`, `--merge`) and cleared `main` CI Promotion Gate ([`47487983650`](https://github.com/Darshan-AS/postfolio/actions/runs/47487983650)).
- [x] **Backup + Hosted `supabase db push`**: Uploaded & verified `full_backup_2026_12_05_pre_v3_2_0.sql` (`1,426,921` bytes) in Google Drive `Postfolio/DB backups/` (`1PLpyip7okviXF_QD32UdYDqrEnPML7hN`), applied both migrations via `supabase db push --remote`, and confirmed **12/12** migrations in parity.
- [x] **Tag `v3.2.0+26` & Release Pipeline**: Pushed tag `v3.2.0+26`, completing `App Release Pipeline` ([`47489096266`](https://github.com/Darshan-AS/postfolio/actions/runs/47489096266), `9m59s` — Google Play, GitHub Release, Firebase Web Hosting).
- [ ] **Device Smoke Test**: Install and smoke-test the production release build on device.

## 🚀 Production Release `v3.1.0+25` (Play Store + Firebase Web Hosting — 2026-11-30)
*Prepared via `release-manager` skill; log: `.agents/session_logs/2026-11-30_session_2.md`. Zero Supabase migrations required since `v3.0.0+24`.*
- [x] **Version Bump, Changelogs & Local Builds (`pubspec.yaml`, `app_info.dart`, `CHANGELOG.md`, `changelog_entries.dart`)**: Bumped `3.0.0+24` -> `3.1.0+25`, verified `tool/export_play_whatsnew.dart` (`429/500` chars), **645/645** fast tests (including holistic Riverpod 3 `UnmountedRefException` fix + 8th static CI guard), **86.5%** coverage, local prod `.aab`, and `flutter build web --wasm`.
- [ ] **Push `main`, Enable Web Deploy (`SKIP_WEB_DEPLOY=false`), CI Gate, Tag `v3.1.0+25` & Store Listing Sync**: Commit & push to `main`, flip `SKIP_WEB_DEPLOY` to `false`, clear CI promotion gate, push `v3.1.0+25` tag (Google Play `alpha` + GitHub Release + Firebase Hosting live), and run `sync-store-listing.yml` sequentially for the 9 refreshed screenshots.

## ⚙️ CI & Release Pipeline Improvements (Planned)
*Follow-up hardening items for `.github/workflows/{ci,release,sync-store-listing,backup}.yml`.*
- [x] **Opt-In `workflow_call` Store Listing Sync, `ci.yml` Path Filtering & SLSA Build Attestations**: Added `workflow_call` to `.github/workflows/sync-store-listing.yml` + automatic `sync-store-listing` job in `release.yml` when `docs/store_assets/**` or `android/fastlane/metadata/**` changed since the previous `v*` tag; added job-level `dorny/paths-filter` to `ci.yml` (preserving green `main` CI promotion gate on docs/workflow commits); added `actions/attest-build-provenance` SLSA attestations on `.aab` + split APKs in `release.yml`.
- [x] **Approval-Gated Production DB Migrations (`production-db` & `production` Environments, Tag Ruleset & Immutable Releases)**: Created `production` and `production-db` (required reviewer: `Darshan-AS`) GitHub Environments restricted to `v*` tags + `main`, enabled Tag Ruleset `Protect v* release tags` and Immutable Releases, and wired `pre-migration-backup` (`workflow_call` -> `backup.yml`), `migration-dry-run` (`supabase db push --db-url ... --dry-run`), and approval-gated `migrate-production-db` into `release.yml`.
- [x] **Tag-to-`pubspec.yaml` Parity Gate & Staged Parallel Release Pipeline (`release.yml`)**: Split `release.yml` into `preflight` (CI promotion gate + `pubspec.yaml`/`AppInfo`/tag parity), parallel `build-android` (with `gradle/actions/setup-gradle@v4`) + `build-web`, independent retryable `publish-play` / `publish-github-release` (sole `contents: write` job) / `publish-web`, and `release-summary`.
- [ ] **Migrate Play Store & Firebase CI Auth to Google Cloud OIDC (Workload Identity Federation)**: Create a GCP Workload Identity Pool & GitHub OIDC provider on `postfolio-app` scoped to `Darshan-AS/postfolio` (`environment: production`), switch `release.yml` and `sync-store-listing.yml` to `google-github-actions/auth` (`permissions: id-token: write`), and revoke/delete the static `FIREBASE_CREDENTIAL_FILE_CONTENT` and `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` secrets.
- [ ] **Path-Filtered Android `.aab` PR Gate**: Add an Android release-build check (`flutter build appbundle --flavor prod --release` with debug signing fallback) on PRs touching `android/` or `pubspec.yaml` so R8/Gradle regressions are caught before tagging.
- [ ] **Rehearse Nightly Backup Restore (`backup.yml`)**: Workflow redesigned (`d1fdbaa`), secrets (`SUPABASE_DB_SESSION_URL`, `RCLONE_CONFIG`) wired, unused `DATABASE_URL` removed, and live `workflow_dispatch` succeeded ([`47493739822`](https://github.com/Darshan-AS/postfolio/actions/runs/47493739822), `1,003,091` bytes, `910` TOC entries, `15` `public` tables verified at `gdrive:postfolio-backups/manual/postfolio_2026_12_05T072309Z_initial_test.dump`). Remaining: download and rehearse `pg_restore` into a throwaway database.
- [ ] **Add Client-Side `age` Encryption to Nightly Backups (`backup.yml`)**: Generate an `age` keypair (storing `AGE-SECRET-KEY-1...` in password manager), set `AGE_PUBLIC_KEY` in GitHub Secrets, stream `pg_dump -Fc` via kernel FIFO into `age -r "$AGE_PUBLIC_KEY"` + `pg_restore --list`, and purge prior unencrypted `.dump` snapshots from Google Drive.
- [ ] **Migrate Nightly Backups From Google Drive (`rclone`) to Cloudflare R2**: Switch `backup.yml` to an S3-compatible Cloudflare R2 bucket (10 GB free tier, $0 egress) with a non-expiring write-only (`PutObject`) CI token and native bucket lifecycle rules for retention (eliminating OAuth refresh tokens and CI delete permissions).
- [x] **Upgrade Deprecated Node 20 GitHub Actions & SHA-Pin + Dependabot**: Upgraded all 12 workflow/composite actions to latest Node 24–ready releases (`actions/checkout@v7.0.1`, `actions/setup-java@v6.3.0`, `actions/upload-artifact@v7.0.2`, `actions/download-artifact@v8.0.2`, `gradle/actions/setup-gradle@v6.4.1`, `subosito/flutter-action@v2.23.0`, `supabase/setup-cli@v3.2.0`, `ruby/setup-ruby@v1.348.0`, `r0adkll/upload-google-play@v1.1.5`, `ffurrer2/extract-release-notes@v3.1.0`, `softprops/action-gh-release@v3.0.5`, `FirebaseExtended/action-hosting-deploy@v0.11.0`), pinned every remote `uses:` to its 40-char commit SHA, and added grouped monthly `.github/dependabot.yml`.
- [x] **Post-Deploy Firebase Web Hosting Smoke Check**: Added `curl -fsS --retry 3` check in `release.yml` (`publish-web`) verifying `https://postfolio.darshanas.dev/`, `/privacy-policy.html`, and `/og-image.png` return `200`.

## ⚙️ Settings, Full Agent Profile & About/Legal — Phase 1 (2026-11-28)
*Implemented & verified; log: `.agents/session_logs/2026-11-28_session_4.md`.*
- [x] **Split Profile & Settings Navigation (`AgentAvatarButton`, `ShellAppBar`, `MainShellScaffold`, `DashboardScreen`)**: Replaced repeated `AccessibleThemeToggle` and mobile `DashboardScreen` / desktop rail `Switch Account` & `Sign Out` buttons with trailing `AgentAvatarButton` pushing `/profile` (with child `/profile/edit` on root navigator); desktop rail footer exposes Settings gear (`/settings`) + avatar (`/profile`), and `ProfileScreen` AppBar provides `Edit` and `Settings` actions.
- [x] **Expanded Agent Profile (`features/profile/`), DDD Cleanup & Split Licenses (`20261128000000_agent_profile_fields.sql`)**: Extracted `lib/features/profile/` bounded context (`AgentProfile`, `ProfileRepository`, `ProfileController`, `useProfileForm`, `AgentAvatar`/`AgentAvatarButton`, `profile_cards.dart`, `ProfileScreen`, `ProfileEditScreen`), shared `IdentityValidators` with `Customer`, moved domain normalization/`toUpdatePayload()` (`toJson()`) onto `AgentProfile`, relative-dated `FakeProfileRepository.demo(today: ...)`, and added `ErrorStateView` handling + non-racing Hero reveal on `ProfileScreen`. Extended `20261128000000_agent_profile_fields.sql` with 13 columns + `supabase/seed.sql` + `CASE 23`.
- [x] **App Preferences, PII Masking & Haptics (`AppPreferencesNotifier`, `StorageService`, `DetailItem`, `AppFeedback`)**: Added persisted `useDynamicColor`, `startTab` (`AppStartTab` picker sheet + `AppRoutes.rdHubLocation` routing), `hapticsEnabled` (read cleanly via `ProviderScope.containerOf` without global static state), `maskSensitiveIds` (tap-to-reveal eye toggle on Aadhaar/PAN across `CustomerDetailScreen` and `ProfileScreen` while keeping copy unmasked), and `clearListCriteria()` reset.
- [x] **Focused Settings & About/Legal (`SettingsScreen`, `settings_tiles.dart`, `LoginScreen`, `AppInfo`, `release-manager`)**: Extracted compile-time safe `SettingsGroup`/`SettingsRow`/`SettingsSwitchRow` (with `MergeSemantics`)/`StartTabOptionTile`, focused `SettingsScreen` on Appearance, Preferences & Privacy, Support email, Privacy Policy, Licenses, copyable `AppInfo.displayVersion` synced with `pubspec.yaml`, and non-government disclaimer; updated `.agents/skills/release-manager/SKILL.md`.
- [x] **Verification**: `dart format --output=none --set-exit-if-changed lib test tool` (`346` files, `0` changed), `dart analyze --fatal-infos` (`0` issues), **544/544** fast tests pass, coverage **81.6% total** (domain & core 84.3%, controllers & providers 86.2%, data & repositories 71.4%, presentation UI & routing 81.4%), `supabase db reset`, and **23/23** SQL contract assertions pass.
- [x] **Hosted Migration Before Client Release**: Applied `20261128000000_agent_profile_fields.sql` to hosted Supabase prior to `v3.0.0+24` release (verified all `10/10` migrations synced).

### Phase 2 — Security, Compliance, Data Ownership & Polish (Planned)
- [ ] **In-App Account & Data Deletion (Play Store Production Requirement)**: Danger-zone flow in Profile/Settings with confirmation/re-auth and server-side deletion (Supabase Edge Function / RPC deleting `auth.users` + cascading agent data) or verified deletion request.
- [ ] **Biometric App Lock & Privacy Shield**: Fingerprint / Face ID / device PIN lock on resume + optional Android `FLAG_SECURE` / app-switcher blur, hidden cleanly on Web (`kIsWeb`).
- [ ] **Offline / Connectivity Banner**: Non-intrusive connectivity banner matching `DemoBanner` / `LocalBackendBanner` when network drops.
- [ ] **Portfolio Data Export (CSV / JSON)**: Export customers, deposits, and RD ledger for agent backup / portability.
- [x] **Android In-App Updates**: Play Core flexible/immediate update prompt on Android (`features/app_update/`, `in_app_update: ^5.0.0`, 24h flexible prompt cooldown, priority >= 4 immediate updates, immediate `onHide -> onShow` resume check, docked `AppUpdateBanner` above `AppNavigationBar`, full-screen `Stack` `_AppBannerFrame` predictive-back corner fix, **21** unit/widget tests; log: `.agents/session_logs/2026-12-05_session_3.md`).
- [ ] **Local Reminders / Notifications**: Local maturity and monthly RD collection reminders.
- [ ] **Regional Language Selector**: Expand Slang (`lib/i18n/`) to regional languages (e.g., Kannada, Hindi) with an in-app locale picker in Settings.
- [ ] **New-Agent Onboarding**: Lightweight first-run walkthrough / profile setup for brand-new accounts.

## 🔎 v2.4 Audit Follow-ups (Approved 2026-11-12 — In Progress)
*From the independent audit in `.agents/session_logs/2026-11-11_session_2.md`; fix log in `.agents/session_logs/2026-11-12_session_1.md`.*
  - [ ] Owner action: configure the backup secrets, trigger the workflow once by hand, and restore that archive into a throwaway project. Neither has been done.
### Ledger-write group (approved 2026-11-12)
### v2.4.0+23 release (2026-11-16)
- [ ] Owner: smoke-test the released web build and the release APK on a device; testers update from 2.3.1.
- [ ] After release: move to Flutter 3.50 (import `GlobalCupertinoLocalizations` from `cupertino_ui`) and raise the pin; configure the backup workflow secrets, run it once and rehearse a restore. *(Supabase CLI pin in `ci.yml` done on `chore/dev-experience`.)*

## 🎨 Material 3 Expressive Redesign (Merged into `main`, PR #20)
*Branch `feat/m3-expressive-ui`. Started on `refactor/v2.4-stabilization`; rebased onto `main` on 2026-11-16, after PR #18 (v2.4.0+23) was merged. Research and log in `.agents/session_logs/2026-11-15_session_1.md`.*
### Left for the owner after the redesign
- [ ] **Look at it on a device**: nothing was run on a phone or in a browser. Everything was checked in widget tests and rendered screenshots (light, dark, 2.0x text, desktop width). On 2026-11-17 the motion work alone was run on an Android 17 emulator in demo mode (customers list, a customer's screen, the customer form, the sort sheet, a row's menu).
- [ ] **Web icon font (decision)**: `flutter build web --wasm` now ships 1,261,120 bytes of `MaterialIcons-Regular.otf` (469 KB gzipped) instead of 7,736. `material_3_expressive` declares every Material icon in `M3EIcons` without `@staticIconProvider`, and every component imports it. With that annotation added to a copy of the package the font is 9,624 bytes. Android is not affected (2,116 bytes). Choose: report it upstream and wait, or override the dependency with a patched copy.
- [ ] **Palette**: the brand scheme now uses `DynamicSchemeVariant.vibrant` (`lib/core/theme/app_theme.dart`). Keep it, or go back to the default variant in that one line.
- [ ] **Hub at 2.0x text**: the four header tiles take a line each, so the first row starts below the fold on an 800dp screen. The alternative is a 2×2 grid with smaller figures.
- [ ] **Critique items still open** (details in `.agents/session_logs/2026-11-16_session_1.md`). Adding Slang keys needs no discussion, so the string ones are plain work:
- [ ] **Motion that needs our own code** (asked 2026-11-17; the owner wants it from packages only, so none is built; details in part 2, section 5 of `.agents/session_logs/2026-11-17_session_1.md`):
- [ ] **Parts that travel: look at them on a device** (M17). Built for the customers list, the two deposit lists and a customer's deposit rows. The owner has seen films drawn by the test binding; the profile build is on the owner's Pixel 11 since 2026-11-18, and the customers list ran once on the emulator.
- [ ] **Try on a phone** (motion pass): a back swipe from a detail screen, from a form with something typed, from a tab's own screen, and with a sheet open, on Android 13, 14 or 15 if one is at hand, since only those depend on the new manifest flag; the swipe back from the left edge on an iPhone.
- [ ] **Community widgets held back (owner decision, 2026-11-17)**: search bar, chips, split button, app bar, toolbar, lists and bottom sheet were rendered and not adopted; the reasons are in part 3, section 3 of `.agents/session_logs/2026-11-17_session_1.md`. They fail at 2.0x text or in the screen reader's tree, or drop an unsaved-input guard. To adopt them the owner has to accept that, or wait for the package.
- [ ] **`material_ui` Expressive coverage**: when the official package ships an Expressive button group, FAB menu, navigation bar or loading indicator, move that `App*` wrapper onto it and drop the community widget.

## 🧰 Development experience (Merged into `main`, PR #21, 2026-11-19)
*Branch `chore/dev-experience`, rebased onto `main` (`d097a9e`, PR #20 merged). Logs in `.agents/session_logs/2026-11-16_session_3.md` and `.agents/session_logs/2026-11-19_session_2.md`.*
- [ ] See the two workflows pass on GitHub: `ci.yml` on the pull request, `release.yml` once by hand with the deploy option off before the next tag.
- [ ] Try on Pixel 11 from VS Code: `Local: Android (staging app)` and `Local: Android (staging app, profile)` entries, the seeded-agent button, `LocalBackendBanner`, and the staging app beside production.
- [ ] Try the iOS Simulator, macOS and `PRODUCTION:` entries; none was run.
- [ ] The Android emulator's storage is 94% full; the debug build does not install on it.

## 📜 Upcoming Milestone: India Post Policy & Domain Audit (`v2.5`)
- [ ] **1. Statutory Rulebook & Circular Reference Docs (`docs/india_post_schemes_policy.md`)**: Compile authoritative citations across `G.S.R. 916(E)`–`922(E)` (National Savings RD, TD, MIS, KVP, NSC Rules 2019 & subsequent Gazette amendments), DOP SB Orders, Finacle CBS / DOP Agent Portal behavior, and MPKBY / SAS agency rules.
- [ ] **2. RD Default-Fee & Discontinuation Verification (`G.S.R. 916(E)`)**: Verify ₹1 per ₹100 denomination default-fee calculation on ₹10-multiple installments (`₹250` RD -> exact `₹2.50` paise vs whole-rupee ceiling at Finacle CBS / DOP Agent Portal), maximum 4-default discontinuation threshold + 2-month revival window, and 6-month / 12-month advance deposit rebates.
- [ ] **3. Quarterly Rate Schedule & Maturity Formula Audit (`PostalRateService` & `ProjectionCalculator`)**: Cross-check all 2000–2026 Ministry of Finance DEA quarterly rate circulars across `RD`, `TD` (1/2/3/5Y), `MIS`, `NSC`, and `KVP`, Finacle CBS maturity rounding conventions (exact paise vs nearest rupee), and scheme denomination min/max/multiple invariants (`RD` min ₹100 + ₹10 multiples; `TD`/`MIS`/`KVP`/`NSC` min ₹1,000 + ₹100 multiples; `MIS` ₹9L single / ₹15L joint caps).
- [ ] **4. MPKBY (4%) & SAS (0.5%) Commission + Section 194H TDS Rules**: Verify current Section 194H TDS rate (`2%` post-Oct 2024 Finance Act amendment) and aggregate Financial Year exemption threshold (`₹20,000`/FY from FY 2025-26) plus SAS applicability per scheme before implementing commission tracking.

## 📅 Epic: RD Monthly Ledger & Transaction Tracking
- [x] **Phase 4.6: RD Ledger Architecture Redesign & Roadmap (Option 1+: Sparse Rollup + Allocation Lineage + In-Memory Hydration)**:
  - [ ] **Stage 5 (On Hold — RDL-9: First-Class PO Lot Builder & Advance Rebates)**: Model DOP Portal Schedules/Lots (`rd_po_batches` linked via `po_batch_id` already provisioned on `rd_installments`, ₹20,000 cash limit guardrail, 6M/12M India Post Advance Deposit Rebates, and 4% MPKBY Commission/TDS calculation).
- [x] **Phase 8: Ledger UI improvements (interview + review, `docs/rd_ledger_ui_improvement_plan.md`)**:
  - [ ] Deferred by decision: household lump-sum split (`collection_id` ready), one-tap collect without sheet, Today dashboard, arrears screen, receipt screen.

## ⚡ Supabase Query Optimizations (Prioritized)
- [ ] **P1.1 (On Hold / Deferred): Migrate to Two Channels CQRS Pattern**: Refactor the data & domain models to use separate, direct channels for reads vs writes, eliminating **Domain Pollution** and avoid mapping overhead (never decoupling/recombining views).
  - *Architectural Design:*
    - **Read Channel (Direct & Pragmatic)**: Database View (`one_time_deposit_details_view`) maps 1-to-1 to a read-only Presentation DTO (`OneTimeDepositWithCustomer`). The repository queries the view and outputs the DTO straight to the UI. The core write domain entity is never touched during reads.
    - **Write Channel (Pure & Controlled)**: UI Form maps to a pure domain model (`OneTimeDeposit` — stripped of `customerName`) to enforce domain calculations and logic validation (`OneTimeDeposit.create(...)`). The repository sends this pure model to the database write RPC (`save_one_time_deposit`).
  - *Benefits to achieve:*
    - **No Mapping Trap**: Eliminates complex intermediate mapping where fields are split and recombined.
    - **Strict Boundaries**: Core entities remain 100% focused on business logic/writes. Read-only DTOs represent exact screens.
    - **Performance & Safety**: No fallback checks, clean and fast JSON parsing directly from database views, and zero state desynchronization.
- [ ] **P2.5: Dedicated Database Views for Deposit Lists (`one_time_deposit_list_view` & `recurring_deposit_list_view`)**: Replace ad-hoc static `_listColumns` strings in Dart repositories with formal PostgreSQL database views. Define `one_time_deposit_list_view` and `recurring_deposit_list_view` in a migration with flat indexed joins omitting `nominees`, enabling repositories to cleanly query `.from('..._list_view').select()` without hardcoded column strings.
- [ ] **P3: Server-Side Searching, Filtering, and Sorting**: Offload sorting, filtering, and search matching to PostgREST/Supabase query builders instead of pulling entire tables into Dart in-memory lists.
- [ ] **P4b (Optional >5k Scale): Lazy UI Virtualized Pagination**: Pair `.range()` cursor/offset paging with `infinite_scroll_pagination` if single-agent list sizes ever exceed ~5,000 records.
- [ ] **P5: Database Fuzzy Search Indexes**: Enable `pg_trgm` extension and create GIN trigram indexes on text search targets (e.g. `idx_customers_name_trgm` on `customers(name)`) to avoid CPU-intensive sequential table scans.

## 📦 Release & Publication (Play Store)
- [x] **Play Store Build, CI & Migration Guide (`docs/play_store_setup.md`)**: Enabled `ndk.debugSymbolLevel = "SYMBOL_TABLE"` in `android/app/build.gradle.kts`, added `.aab` build + signed artifact upload + guarded `r0adkll/upload-google-play@v1` step to `.github/workflows/release.yml`, and documented the full Internal → Closed (12 testers / 14 days) → Production setup.
- [x] **Owner: Upload Keystore & GitHub Secrets**: Verified existing `upload-keystore.jks` matches Play Console, backed up to Bitwarden, and added `UPLOAD_KEYSTORE_BASE64` + `KEY_PROPERTIES` to GitHub Secrets.
- [x] **Owner: Play App Signing SHA-1/SHA-256, Internal Testers & CI Service Account**: Registered Play App Signing fingerprints in Firebase, added Internal Testing testers in Play Console, created `github-play-deployer` service account with Play Console permissions, and set `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` secret + `PLAY_STORE_RELEASE_STATUS=draft` variable.
- [x] **Owner: Finish Play Console Dashboard Setup**: Hosted Privacy Policy URL (`web/privacy-policy.html` + email in `docs/legal/privacy_policy.md`), completed App Content declarations & Store Listing (live on Closed Testing - Alpha `23 (2.4.0)`), and removed `PLAY_STORE_RELEASE_STATUS` draft override.
- [ ] **Owner: Closed Testing → Production (12 testers / 14 days)**: Run a Closed Test (`alpha`) with 12+ testers continuously opted in for 14 days, then apply for Production access.
- [x] **Owner: Retire Firebase App Distribution**: Removed the universal APK build and Firebase App Distribution upload step from `.github/workflows/release.yml`; all Play Store releases now default to Closed Testing (`alpha`).
- [x] **Native Splash Screen**: Implemented Android 12+ Light/Dark native splash (`values-v31`, `values-night-v31`, `drawable-xxhdpi/splash_logo.png`, `launch_background.xml`) on 2026-11-28 (iOS `LaunchScreen.storyboard` remains optional if custom art is desired later).
- [ ] **Firebase Production**: Configure production project, update `google-services.json`, and enable **App Check** (Security Hardening).

## 🧮 Domain Math & Business Logic
- [ ] **Commissions**: Auto-calculate Gross Commission, deduct 2% TDS, and derive Net Payout.
- [ ] **Penalties & Rebates**: Calculate RD Late Fees and Advance Deposit Rebates.
- [ ] **Premature Closure (RD)**: Prompt user for penalty interest rate and show the premature withdrawal amount.
- [ ] **Premature Closure (General)**: Implement early withdrawal calculation logic for all applicable schemes.
- [ ] **Data Integrity**: Implement `isDeleted` flag (Soft Deletes) to prevent orphaned records for Customers and Deposits.

## 📊 Dashboard & Analytics
- [ ] *Reserved for future dashboard widgets and analytics (e.g. commission estimates, maturing soon lists).*

## 🎨 UI/UX Polish & Features
- [ ] **Design Inspiration**: Refer to [flutterpro.design](https://flutterpro.design) for small details and micro-interactions that build "taste" in Flutter.
- [ ] **Nominee UI Overhaul**:
  - [ ] Update to an input widget/slider that strictly enforces the 100% rule.
  - [ ] Organize SB account number and associated nomination into a single cohesive UI section.
  - [ ] Ensure the relationship of each nominee is clearly displayed.
- [ ] **Visual Enhancements**:
  - [x] Redesign leading visual elements in deposit list tiles and detail headers (replace generic circular icons): OTD cards and detail headers display scheme short name (`TD`, `MIS`, `NSC`, `KVP`) with smaller tenure sub-label (`1Y`–`5Y` for TD); RD cards and detail headers display serial number (`#<serialNo>`) with `RD` fallback.
  - [ ] Apply distinct color coding for deposit types.
  - [x] Enhance visual prominence of scheme type in detail views and forms (Migrated Dropdowns to Segmented Buttons).
  - [x] Form inputs correctly format currency strings and auto-display localized amount in words.
  - [ ] Add relative time display (`timeago`).
  - [x] Implement dark theme support.
- [ ] **Media**: Implement image capture and display for customer profiles.
- [x] **Predictive Back Gesture**: on since M15 (2026-11-17): the theme's builder plus the manifest opt-in. Customer detail to the list works on an Android 17 emulator, release and cancel. Not tried on a phone or on Android 13 to 15.

## ⚙️ Architecture, Tooling & Security
- [ ] **Linting**: Add `riverpod_lint` and `custom_lint` for static analysis.
- [ ] **Firebase App Check**: Configure with Play Integrity/App Attest and local Debug Tokens.
- [ ] **Firebase Remote Config**: Integrate for dynamic rates, version enforcement, and feature flags.
- [ ] **Analytics & Tracing**: Add Firebase Analytics wrapper, `GoRouter` observer, and custom Performance traces.
- [ ] **Native Integration**: Integrate `share_plus` (reports). *(Android 12+ native splash screen completed on 2026-11-28; Local App Lock / Biometrics tracked in Phase 2.)*
- [ ] **Value Objects**: Explore migrating `termYears`/`termMonths` into a custom Domain-Driven Value Object.
- [ ] **Database Casing and Constraint Alignment**: Revisit database columns and serialization enums in a future phase to standardize all tables on Postgres snake_case enums paired with strict database-level `CHECK` constraints (currently using default camelCase to maintain parity with legacy enums).

## 📱 Future Epics
### Epic: Responsive Architecture
- [ ] Add `flutter_adaptive_scaffold`.
- [x] Implement adaptive navigation (BottomNavigationBar vs NavigationRail). *(`MainShellScaffold`)*
- [ ] Create Master-Detail layouts for large screens.
- [x] Conditionally render `BottomSheet` as `AlertDialog`/Side Panel on large screens. *(`AppAdaptiveSheet`)*

### Epic: Agent Profile
- [x] Build `Agent` domain model and mapping logic to rich business profile. *(`lib/features/profile/domain/agent_profile.dart`, Phase 1)*
- [x] Build `AgentProfileRepository` and `AgentProfileController`. *(`lib/features/profile/data/profile_repository.dart` & `profile_controller.dart`, Phase 1)*
