# Postfolio Project Guidelines

These guidelines define how AI agents must behave and interact with this repository. Adhere to these behavioral and architectural choices at all times.

## 1. The Agent Handshake (Mandatory)
All progress, tasks, and architectural conventions are stored in the `.agents/` folder. 
**CRITICAL INSTRUCTION FOR ALL AI AGENTS:** 
- DO NOT rely on the internal Copilot `/memories/repo/` system for core state.
- The `.agents/` folder is the **single source of truth**.
- When starting a new conversation, you MUST immediately read:
  1. `.agents/progress.md` (Current state — recent releases; older history lives in `.agents/historical_progress_archive.md`)
  2. `.agents/tasks.md` (Active & open roadmap; completed history lives in `.agents/historical_tasks_archive.md`)
  3. The latest 1–2 files in `.agents/session_logs/` (Recent session history)
  4. `docs/setup_guide.md` when working on environment config, CI/CD, releases, or local Supabase setup

## 2. Core Rule Library
Detailed technical conventions are modularized. Read these files when working on relevant parts of the system:
- **Git & Commits**: [`.agents/rules/git.md`](.agents/rules/git.md) (Format, behavior, workflow)
- **Architecture**: [`.agents/rules/architecture.md`](.agents/rules/architecture.md) (Riverpod, Firebase, Routing)
- **UI & Presentation**: [`.agents/rules/ui.md`](.agents/rules/ui.md) (Theming, widgets, formatting)
- **Logic & Purity**: [`.agents/rules/logic.md`](.agents/rules/logic.md) (Immutability, Records, Patterns)
- **Hot Reload & MCP Tooling**: [`.agents/rules/flutter-hot-reload.md`](.agents/rules/flutter-hot-reload.md) (generated from `.rulesync/rules/flutter-hot-reload.md`; edit `.rulesync/` and run `rulesync generate` rather than editing generated rules/MCP configs directly. Requires `dart` matching `.fvmrc` on `PATH` for `dart mcp-server`.)

## 3. Agent Workflow Rules
- **Maintain Markdown State**: You MUST actively update `.md` files in `.agents/` (progress, tasks, session logs) as part of your workflow. Create a new session log for every session (`YYYY-MM-DD_session_N.md`).
- **No Unsolicited Commits**: NEVER suggest or ask to commit code. The user will provide the command when ready.
- **Dumb Widgets**: UI code must be strictly declarative. Logic belongs in Notifiers or Hooks.
- **Releases & Upgrades**: Use the **`release-manager`** skill for version bumping and changelog updates, and **`upgrade-dependencies`** for SDK/package upgrades.

## 4. Logical Workflow
1. Read the "Handshake" files.
2. Formulate a plan and update `tasks.md`.
3. Execute changes cleanly across the affected layers.
4. Verify locally before concluding:
   - `dart format lib test tool integration_test test_driver` and `git ls-files -z '*.dart' | xargs -0 dart format --output=none --set-exit-if-changed` (CI fails on an unformatted tracked file).
   - `dart analyze --fatal-infos`.
   - `flutter test --exclude-tags integration --concurrency 8`.
   - When touching build/platform/env code: `flutter build web --wasm --web-content-hash --no-deprecated-js-interop --dart-define-from-file=config/local.json` and/or `flutter build apk --flavor staging --release --dart-define-from-file=config/local.json`.
5. Update `.agents/session_logs/YYYY-MM-DD_session_N.md` and `.agents/progress.md`.
6. **Pre-Commit Check**: When the user asks to commit, verify commit messages against `.agents/rules/git.md` (strict casing: `Feat` NOT `feat`).
