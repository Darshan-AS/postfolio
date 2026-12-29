---
name: upgrade-dependencies
description: >-
  Structured checklist and workflow for upgrading Flutter, Dart, Android/Apple
  native build tooling, and pub packages in Postfolio without missing M3E
  graduations, native target minimums, prerelease pinning, or stale docs.
---

# Postfolio SDK & Package Upgrade Playbook

Use this skill whenever upgrading Flutter/Dart, bumping `pubspec.yaml` dependencies, or evaluating whether community wrappers can graduate onto official SDK APIs.

## Procedure

### 1. Plan & Classify Changes Before Editing
1. Inspect available upgrades (`flutter pub outdated`, official Flutter/Dart release notes, package changelogs).
2. Group changes cleanly: **SDK upgrades** (Flutter/Dart/AGP/Gradle) before **package upgrades** before **API adoptions/graduations**, so breaking changes are isolated.
3. Evaluate every dependency honestly (**no "native for native's sake"**): drop a package only when native Flutter/Dart or an already-shipped package is strictly simpler/safer; keep packages that handle subtle domain or UX edge cases cleanly.

### 2. Platform & Native Target Parity Check
Whenever upgrading Flutter, Firebase BoM, or native plugins, check all three native platform baselines in the same change:
- **Android**: `android/settings.gradle.kts` (AGP/KGP versions), `android/gradle/wrapper/gradle-wrapper.properties`, `android/app/build.gradle.kts` (`minSdk`/`compileSdk`), and `android/app/src/main/AndroidManifest.xml` (dead `android:maxSdkVersion` permissions or release Intent changes).
- **iOS**: `ios/Runner.xcodeproj/project.pbxproj` (`IPHONEOS_DEPLOYMENT_TARGET` across Debug/Release/Profile).
- **macOS**: `macos/Podfile` (`platform :osx`) and `macos/Runner.xcodeproj/project.pbxproj` (`MACOSX_DEPLOYMENT_TARGET`).

### 3. `material_ui` M3E Graduation Audit
After every `material_ui` minor upgrade:
1. List `lib/src/generated/*_m3e.g.dart` inside the resolved `material_ui` package in `~/.pub-cache`.
2. Check whether any wrapper in `lib/core/widgets/expressive/` still backed by `package:material_3_expressive` now has full official parity (e.g., `AppButtonGroup`, `AppExtendedFab`/`AppFabMenu`, `AppNavigationBar`/`AppNavigationRail`, `AppMenu`, `AppDialog`, `AppRefreshIndicator`).
3. Verify `styleFrom` disabled-state behavior (`iconColor`, `disabledBackgroundColor`) and `IconTheme` inheritance before graduating a button/indicator wrapper.

### 4. Dependency, Config & CI Hygiene
1. **Exact-pin prereleases**: Any `-dev`, `-alpha`, `-beta`, or `-rc` dependency in `pubspec.yaml` must be exact-pinned (no `^`) with a follow-up item in `.agents/tasks.md` to graduate once stable (`test/core/architecture_invariants_test.dart` enforces exact-pinning).
2. **Verify documented env defaults against code**: Cross-check `String.fromEnvironment` / `bool.fromEnvironment` `defaultValue`s in `lib/core/env/env.dart` against `README.md`, `docs/setup_guide.md`, and `.agents/rules/architecture.md`.
3. **Sync CI triggers**: If workflows begin reading new root config files or directories (`config/**`, `build.yaml`, `firebase.json`, etc.), update `dorny/paths-filter` in `.github/workflows/ci.yml`.
4. **Repo-wide stale-reference sweep**: Whenever dropping or replacing a package, config file, or API, run `rg` across `lib/`, `test/`, `docs/`, `README.md`, `.github/`, `.vscode/`, and `.agents/` to clean up stale imports, comments, and instructions before running `ship-audit`.

### 5. Full Verification Gate
Run all checks before concluding:
- `dart run slang && dart run build_runner build` (verify `0` analyzer warnings).
- `dart format lib test tool integration_test test_driver` & `git ls-files -z '*.dart' | xargs -0 dart format --output=none --set-exit-if-changed`.
- `dart analyze --fatal-infos`.
- `flutter test --exclude-tags integration --concurrency 8 --coverage` + `dart run tool/check_coverage.dart --min-domain=87 --min-controllers=83 --min-data=75 --min-ui=83 --min-total=83`.
- `flutter build web --wasm --web-content-hash --no-deprecated-js-interop --dart-define-from-file=config/local.json`.
- `flutter build apk --flavor staging --release --dart-define-from-file=config/local.json` (watch for AGP/KGP deprecation warnings).
