---
name: release-manager
description: 'Manage the application release process. Use for version bumping, CHANGELOG updates, pre-release validation, and building Flutter artifacts.'
argument-hint: 'prepare | build | finalize'
---

# Release Manager Skill

This skill automates the end-to-end release process for the Postfolio application, ensuring version consistency and proper documentation.

## When to Use
- When preparing a new version for testing or production.
- When you need to bump the version in `pubspec.yaml`.
- When generating a release summary from git logs.
- When performing pre-release checks (lints, tests, build).

## Procedures

### 1. Prepare Release
Analyze commits and update versioning to ensure consistency.
- **Step 1**: Identify the last git tag using `git describe --tags --abbrev=0`.
- **Step 2**: List all commits since that tag using `git log <last_tag>..HEAD --oneline`.
- **Step 3**: Analyze commit messages to determine the release type:
    - **Major**: Breaking changes or significant architectural shifts.
    - **Minor (`X.Y.0`)**: User-facing product or domain features (e.g. new schemes, lifecycle flows, redesigned screens).
    - **Patch (`X.Y.Z`)**: Bug fixes, UI tweaks, refactoring, and platform/infra plumbing (e.g. in-app updates, telemetry, CI/backup hardening) even if committed as `Feat(...)`.
- **Step 4**: Open `pubspec.yaml` and increment the **version** (X.Y.Z) and **build number** (+N) accordingly, and update `lib/core/constants/app_info.dart` (`version` & `buildNumber`) to stay in sync (`app_info_version_test.dart` enforces this in CI).
- **Step 5**: Draft new technical entries in `CHANGELOG.md` summarizing the analyzed commits (feeds GitHub Releases), and prepend a concise plain-text user-facing entry to `lib/features/whats_new/data/changelog_entries.dart` (single source of truth for **both** the in-app "What's New" sheet and Google Play Store's `whatsnew/whatsnew-en-US` exported by `tool/export_play_whatsnew.dart` in `release.yml`; unit tests enforce `latest.version == AppInfo.version` and `<= 500` chars with no Markdown).
- **Step 6**: Recommend a tag following the `v<version>+<build>` format (e.g., `v1.3.3+13`).
- **Step 7 (docs go in the same PR)**: Write the release entry in `.agents/progress.md`, `.agents/tasks.md` and the session log in the release PR itself, alongside the version bump and changelog. Describe what the release contains and list what is still to happen after merge (database push, tag, device smoke test) as open items. Do not leave the release record for a follow-up commit.

### 2. Pre-Release Validation
Before building, ensure the codebase is healthy.
- **Step 1**: Run `flutter analyze` to catch lints.
- **Step 2**: Run `flutter test` to ensure no regressions.
- **Step 3**: Verify [Release Checklist](./references/release-checklist.md).
- **Step 4 (before the release PR merges)**: Run the builds the release workflow runs, locally: `flutter build appbundle --flavor prod --release --dart-define-from-file=config/prod.json` and `flutter build web --wasm --web-content-hash --no-deprecated-js-interop --dart-define-from-file=config/prod.json`. CI does not build Android, so a release-only failure (R8, signing, Gradle) otherwise first appears after the tag is pushed and needs a second PR. The v2.4.0+23 tag run failed this way.
- **Step 4b (when SDK, Firebase, or native plugins changed)**: Verify native deployment targets stay in parity (`ios/Runner.xcodeproj/project.pbxproj` `IPHONEOS_DEPLOYMENT_TARGET`, `macos/Podfile` + `macos/Runner.xcodeproj/project.pbxproj` `MACOSX_DEPLOYMENT_TARGET`, and `android/` `minSdk`/AGP/manifest `maxSdkVersion` entries), and run a repo-wide stale-reference `rg` sweep across `lib/`, `test/`, `docs/`, `README.md`, `.github/`, `.vscode/`, and `.agents/` whenever dropping or replacing a package or config mechanism.
- **Step 5 (when `supabase/migrations/` changed since the last tag)**: the database goes first. Take a backup (schema + data), run `supabase db push`, and only then tag. Pushing the tag can trigger live deploys immediately, and a client that calls an RPC or column the database does not have yet fails in production. See "Release order when a migration is included" in `docs/setup_guide.md`.
- **Step 6 (CI Promotion Gate)**: Merge/push the release commit to `main` and wait for `CI Quality & Database Contract Gate` (`.github/workflows/ci.yml`) to pass on that exact commit SHA before pushing the `v*` tag. `.github/workflows/release.yml` enforces this promotion gate and rejects tags whose commit has no green `main` CI run.

### 3. Build & Finalize
- **Android**: Trigger `.github/workflows/release.yml` via tag (e.g., `git tag v3.0.0+24 && git push origin v3.0.0+24`) or manual dispatch.
- **Distribution**: Signed `.aab` + R8 `mapping.txt` + exported `whatsnew/whatsnew-en-US` are automatically uploaded to **Google Play Store** (`PLAY_STORE_TRACK` variable, defaulting to `alpha` closed testing), and split APKs are published to **GitHub Releases**.
- **Web**: Deployed to **Firebase Hosting** unless repository variable `SKIP_WEB_DEPLOY=true` is set.
- **Play Store Listing Sync (Separate & Sequential)**: Keep `.github/workflows/sync-store-listing.yml` separate from `release.yml`. Run it manually **only after** `release.yml` finishes (never concurrently, to avoid Play Developer API edit collisions) and only when store descriptions or screenshots changed. If Play Console review is already pending, re-run with `changes_not_sent_for_review=true` to save as a draft.
- **Finalize**: Do **not** create a post-tag docs-only commit just to tick off boxes after a successful release — the release record already lives in the release commit from Step 7. Only update `.agents/` in a follow-up commit if a release run failed or the user explicitly asks.

## Resources
- [Release Checklist](./references/release-checklist.md): Comprehensive manual checks.
