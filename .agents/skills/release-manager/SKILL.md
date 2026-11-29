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
    - **Minor**: New features (look for `Feat:` or `Add:`).
    - **Patch**: Bug fixes, UI tweaks, or refactoring (look for `Fix:`, `UI:`, `Refactor:`, `Chore:`).
- **Step 4**: Open `pubspec.yaml` and increment the **version** (X.Y.Z) and **build number** (+N) accordingly, and update `lib/core/constants/app_info.dart` (`version` & `buildNumber`) to stay in sync (`app_info_version_test.dart` enforces this in CI).
- **Step 5**: Draft new technical entries in `CHANGELOG.md` summarizing the analyzed commits (feeds GitHub Releases), and prepend a concise plain-text user-facing entry to `lib/features/whats_new/data/changelog_entries.dart` (single source of truth for **both** the in-app "What's New" sheet and Google Play Store's `whatsnew/whatsnew-en-US` exported by `tool/export_play_whatsnew.dart` in `release.yml`; unit tests enforce `latest.version == AppInfo.version` and `<= 500` chars with no Markdown).
- **Step 6**: Recommend a tag following the `v<version>+<build>` format (e.g., `v1.3.3+13`).
- **Step 7 (docs go in the same PR)**: Write the release entry in `.agents/progress.md`, `.agents/tasks.md` and the session log in the release PR itself, alongside the version bump and changelog. Describe what the release contains and list what is still to happen after merge (database push, tag, device smoke test) as open items. Do not leave the release record for a follow-up commit.

### 2. Pre-Release Validation
Before building, ensure the codebase is healthy.
- **Step 1**: Run `flutter analyze` to catch lints.
- **Step 2**: Run `flutter test` to ensure no regressions.
- **Step 3**: Verify [Release Checklist](./references/release-checklist.md).
- **Step 4 (before the release PR merges)**: Run the builds the release workflow runs, locally: `flutter build apk --flavor prod --release` and `flutter build web --wasm`. CI does not build Android, so a release-only failure (R8, signing, Gradle) otherwise first appears after the tag is pushed and needs a second PR. The v2.4.0+23 tag run failed this way.
- **Step 5 (when `supabase/migrations/` changed since the last tag)**: the database goes first. Take a backup, run `supabase db push`, and only then tag. Pushing the tag deploys the web build immediately, and a client that calls an RPC the database does not have yet fails in production. See "Release order when a migration is included" in `docs/setup_guide.md`.

### 3. Build & Finalize
- **Android**: Trigger via tag (e.g., `git tag v1.3.3+13 && git push origin v1.3.3+13`) or manual dispatch.
- **Distribution**: Artifacts are automatically uploaded to **Firebase App Distribution** (for testers) and **GitHub Releases**.
- **Web**: Automatically deployed to **Firebase Hosting**.
- **Finalize**: The release entry already exists from Step 7 of "Prepare Release". After the tag run, only tick the open items and note anything that went differently (a failed run, a moved tag). That docs-only follow-up may be pushed directly to `main` with `[skip ci]`.

## Resources
- [Release Checklist](./references/release-checklist.md): Comprehensive manual checks.
