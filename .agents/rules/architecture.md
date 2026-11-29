# Architecture & Infrastructure Conventions

## 1. State Management & DI
- **Riverpod**: Use `Notifier` or `AsyncNotifier` (via `@riverpod` generator).
- **Dependency Injection**: All services, repositories, and the `SupabaseClient` instance must be provided via Riverpod (`supabaseClientProvider`). No static singletons in domain or presentation code.
- **Feature-First Structure**: `lib/features/<feature>/` with `data`, `domain`, and `presentation` layers. Layers must be isolated: `domain` never imports `data` or `presentation`, and `data` never imports `presentation` (`test/core/architecture_invariants_test.dart` enforces this). Keep cross-cutting session providers such as `effectiveAgentIdProvider` in `lib/core/providers/session_provider.dart`.
- **Clock Injection & Determinism**: Read wall-clock dates through `currentDateProvider` / `clockProvider` (`lib/core/providers/clock_provider.dart`) and pass `DateTime` into pure domain `*At(now)` / `asOf` methods. Never call `DateTime.now()` inside `lib/features/**/domain/` or UI urgency/filtering logic (`test/core/architecture_invariants_test.dart` enforces this).
- **Session-Scoped Criteria & Ephemeral Presets**: List criteria controllers (`OneTimeListCriteria`, `RecurringListCriteria`, `RDHubFilters`) are session-scoped `@Riverpod(keepAlive: true)` watching `activeSessionKeyProvider`. Cross-tab navigation shortcuts (e.g., from Dashboard) use in-memory `applyPreset(...)` without overwriting persisted `SharedPreferences` filters.
- **A detail screen starts from the list's record**: `customerInListProvider(id)`, `oneTimeDepositInListProvider(id)` and `recurringDepositInListProvider(id)` read the entity out of the list that is already loaded (no fetch; null when the list is not loaded, as after a link). The screen passes it to `AsyncSingleEntityBuilder.seed`. What that record lacks is shown as a placeholder until the full record arrives when it is much of the screen (a customer's savings account and nominees: `EntityDetailScaffold.bodyLoading`), and simply arrives when it is one section at the end (a deposit's nominees). The builder must tell the seed from the cold-start stand-in (`entity.id == id`). An action that writes the whole record must not be offered on the seed.

## 2. Routing (`go_router`)
- **Navigation Policy (`go` vs `push`)**:
  - **`go()` (Declarative/Logical Navigation)**: Replaces the current navigation stack to match the exact route hierarchy defined in the router configuration.
    - **Use for**: Primary navigation (Tabs, Shell routes, Auth redirects), Deep Linking, and horizontal structural movement.
  - **`push()` (Imperative/Temporal Navigation)**: Pushes onto the navigation stack.
    - **Use for**: Master-Detail Flow (List -> Detail), Forms, Data Entry, and vertical hierarchical movement so hardware/predictive back returns cleanly.
- **Back and Predictive Back**: On Android a back swipe previews the screen beneath (`PredictiveBackPageTransitionsBuilder` in the theme, `android:enableOnBackInvokedCallback="true"` in the manifest). It works only while Flutter knows whether a pop is possible:
  - Intercept back with `PopScope` only. No `WillPopScope`, no back-button listener.
  - Set `canPop: false` only while there is unsaved input. A screen that refuses to pop gets no preview, and the swipe ends in its `onPopInvokedWithResult`.
  - Push detail and form screens on the root navigator (`$parentNavigatorKey`), so each tab's navigator holds one page and a tab's root leaves the swipe to the system's back-to-home animation.
  - `test/core/routing/predictive_back_test.dart` drives the gesture through the router; extend it when a new kind of screen or overlay is added.
  - A menu is an `AppMenu`. Back closes an open one first and leaves the screen where it is (`test/core/app_menu_test.dart`). The official `MenuAnchor` is an overlay that back skips, which left the app from a tab's own screen.
- **Deep Links**: Never pass complex objects via `extra`. Pass primitive IDs in the URL so Web page refreshes (`F5`) and deep links stay deterministic. The one thing sent in `extra` is the origin of the row that opened a detail screen (`$extra`, a short string, see `EntityHero.tagFrom`): it only decides whether the row's avatar and title travel to the screen. Without it, as after a refresh, the screen opens the same and nothing travels.
- **Keyboard Handling**: Let the outer `Scaffold` handle resizing. Use a `Builder` inside the body if `MediaQuery` modification is needed.

## 3. Backend & Telemetry ("Rules in Dart, Integrity in Postgres")
- **Persistence Boundary**:
  - **Business Rules Live in Dart (`domain/` & `controllers/`)**: Never encode Post Office scheme rules, fee math, state-machine transitions, financial-terms locks, or batch-undo ordering in SQL. Changing a rule must not need a migration.
  - **Dart Owns the Enum Vocabularies; Postgres Mirrors Them**: every enum column the client decodes strictly (`status`, `scheme_type`, `relationship`, `payment_mode`) has a `CHECK (... IN (...))` listing exactly the Dart enum's wire values. The database refuses a token no shipped client can decode, because one undecodable row makes a whole list unloadable. Adding an enum value takes a one-line migration extending the CHECK, shipped before the client; `test/core/sql_enum_contract_test.dart` fails if the lists drift.
  - **Guards That Exist Only in Dart Fail Closed**: a check that cannot read its inputs (e.g. the financial-terms lock when the ledger is unreachable) refuses the write.
  - **Postgres Owns Storage Integrity**: Row-Level Security (`agent_id = auth.uid()`), PKs, FKs (`ON DELETE NO ACTION` on financial parents; `ON DELETE CASCADE` on subordinate children/caches), exact `NUMERIC` scales, universal sign bounds (`amount > 0`), enum CHECKs, uniqueness constraints, and indexes.
  - **Reads**: Pre-joined `security_invoker = true` PostgreSQL views (`*_details_view`) fetched in `.range()` pages through `SupabasePaginatedQuery`, refreshed by agent-filtered Realtime change events; per-RD ledger facts use `.stream()`. The Hub's `rd_ledger_summary` list (a plain table, one row per account) is loaded once and then updated row by row from Realtime (`watchKeyedTable`), reloading only when a single row is not enough. Rows are decoded with `decodeRows`, which names the row that failed.
  - **Writes**: A write that must touch more than one table goes through one PL/pgSQL envelope, because PostgREST gives the client no `BEGIN...COMMIT`. Envelopes carry no rules: they stamp `agent_id`, delete, and `INSERT ... ON CONFLICT`; Dart decides what to write. Current envelopes: `save_customer_with_sb_account`, `delete_customer`, `save_one_time_deposit`, `save_recurring_deposit`, `set_deposit_status`, and `apply_rd_ledger_change` (RD ledger facts plus the summaries computed from them, built in Dart as an `RDLedgerChange`). Summary-only rebuilds use a plain bulk `.upsert(list)`. New envelopes are `SECURITY INVOKER` so RLS still applies. Internal `SECURITY DEFINER` helpers live strictly in the unexposed `private` schema.
  - **Centralized Supabase Identifiers**: Reference table, view, and RPC names through `SupabaseTables` and `SupabaseRpcs` (`lib/core/constants/supabase_constants.dart`) rather than scattering string literals across repositories.
  - **Facts-Only RD Ledger**: `rd_transactions`, `rd_po_deposits`, and `rd_fee_absorptions` store immutable domain facts; `RDLedgerProjector` derives the 60-month passbook, default fees, and rebuildable summary cache (`rd_ledger_summary`).
- **Error Sanitization**: Every `Supabase*Repository` routes caught exceptions through `SupabaseErrorMapper.describe(...)` before returning `Failure<T, String>`. Raw SQL identifiers, constraint names, or stack traces must never reach UI strings. Sanitizing must not discard: errors without a specific message go to `SupabaseErrorMapper.onUnexpected` (Crashlytics non-fatal on native, `app_error_logs` on web).
- **Crash & Error Telemetry**:
  - **Native (`!kIsWeb`)**: Firebase Crashlytics (`firebase_core` + `firebase_crashlytics`). No other Firebase SDKs (`cloud_firestore`, `firebase_auth`, `firebase_analytics`, `firebase_performance`) are permitted.
  - **Web (`kIsWeb`)**: `AppErrorReporter` writes rate-limited, truncated entries via `public.log_client_error` into bounded `public.app_error_logs` (capped at 500 rows). Web builds are hosted on **Firebase Hosting** (`postfolio-app`).
- **Environment & Flavor Isolation (`Env`)**:
  - Prefers `--dart-define` / `--dart-define-from-file=config/<env>.json` at compile time with `.env` (`envied`) fallback.
  - `Env.assertFlavorSafe(flavor: appFlavor)` runs in `main()` before `Supabase.initialize` and throws `StateError` if the `staging` flavor is pointed at production Supabase.

## 4. Local Storage & Demo Mode
- Use `SharedPreferences` (wrapped in `StorageService`) strictly for non-sensitive UI preferences (theme mode, sort/filter state, demo mode flag).
- Demo Mode (`demoModeProvider`) swaps data providers to deterministic in-memory `Fake*Repository` / `FakeDataSource` fixtures (zero network writes, 100% domain-valid data).
- Prohibited: `flutter_secure_storage`, `hive_ce`, `isar`, `drift`, `cloud_firestore`, `firebase_auth`.
