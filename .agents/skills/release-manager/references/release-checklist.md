# Release Checklist

Ensure all items are checked before finalizing a production release.

## 🧱 Foundation
- [ ] Version bumped in `pubspec.yaml` and synced in `lib/core/constants/app_info.dart` (e.g., `3.0.0+24`).
- [ ] `CHANGELOG.md` updated with human-readable changes (GitHub Release notes).
- [ ] `lib/features/whats_new/data/changelog_entries.dart` prepended with a plain-text `<= 500`-char entry matching `AppInfo.version` (feeds both in-app "What's New" and Play Store `whatsnew/whatsnew-en-US` via `tool/export_play_whatsnew.dart`).
- [ ] No `TODO` or `FIXME` comments left in critical business logic.

## 🧪 Testing & Quality
- [ ] `dart format --output=none --set-exit-if-changed lib test tool` passes with zero unformatted files.
- [ ] `dart analyze --fatal-infos` passes with zero issues.
- [ ] `flutter test --exclude-tags integration --concurrency 8` passes 100%.
- [ ] `flutter build appbundle --flavor prod --release --dart-define-from-file=config/prod.json` and `flutter build web --wasm --web-content-hash --no-deprecated-js-interop --dart-define-from-file=config/prod.json` succeed locally before the release PR merges (CI does not build Android).
- [ ] Release entry written in `.agents/progress.md`, `.agents/tasks.md` and the session log inside the release PR.
- [ ] CI Promotion Gate is green on `main` for the exact release commit (`ci.yml` — analyzer, tests, coverage ratchet, SQL contracts & integration suite) **before** pushing the `v*` tag.
- [ ] App launches against the local Supabase stack (`supabase start`).
- [ ] Smoke test: Login, Create Deposit, View Dashboard, record an RD payment on the Monthly Hub.

## 🗄️ Database (when `supabase/migrations/` changed since the last tag)
- [ ] Hosted database backed up (schema + data, git-ignored).
- [ ] Migration rehearsed on a current copy of production (row counts unchanged, no constraint aborts).
- [ ] `supabase db push` applied **before** the tag is pushed. See "Release order when a migration is included" in `docs/setup_guide.md`.

## 🔒 Security & Config
- [ ] GitHub Secrets `SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` / `GOOGLE_WEB_CLIENT_ID` point at the production project (verified fail-closed in `release.yml` before generating `config/prod.json`).
- [ ] Native deployment targets (`ios/`, `macos/`, `android/`) match any upgraded SDK, Firebase BoM, or plugin minimums, and no stale references remain for dropped packages.
- [ ] `firebase.json` keeps `/` and `index.html`/`flutter_bootstrap.js`/`precache_manifest.json` on `max-age=0, must-revalidate`, keeps `/canvaskit/**` non-immutable, and ignores `**/*.symbols` / `flutter.js.map`.
- [ ] ProGuard/R8 rules are checked for Android (if any new packages were added).
- [ ] Upload keystore (`UPLOAD_KEYSTORE_BASE64`, `KEY_PROPERTIES`) and Play service account (`GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`) are valid and accessible.

## 📱 Platform Specifics
- [ ] **Google Play Store**: Verify `PLAY_STORE_TRACK` (defaults to `alpha`) and `PLAY_STORE_RELEASE_STATUS` (defaults to `completed`) match the intended rollout track.
- [ ] **GitHub Releases**: Ensure the tag follows the `v*` pattern (e.g., `v3.0.0+24`) to trigger `.github/workflows/release.yml`.
- [ ] **Web**: Verify Firebase Hosting project ID (`postfolio-app`) and `SKIP_WEB_DEPLOY` variable match the intended deploy behavior.

## 📝 Post-Release
- [ ] Git tag created and pushed (`git tag v3.0.0+24 && git push origin v3.0.0+24`) after the `main` CI run turns green.
- [ ] Verify `.github/workflows/release.yml` succeeds, `.aab` appears on the target Play Console track, and split APKs are attached to the GitHub Release.
- [ ] *(Only if store copy or screenshots changed)* Run `.github/workflows/sync-store-listing.yml` **after** `release.yml` completes (never concurrently).
- [ ] Release build installed and smoke-tested on a device.
- [ ] `.agents/progress.md`, `.agents/tasks.md`, and the session log updated with the final run URLs.
