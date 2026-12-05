# Git & Commit Conventions

## 1. Commit Message Format
All commits MUST follow this EXACT casing: `<Type>(<scope>): <Summary>`.

### Types (STRICT CAPITALIZATION)
- `Feat`: New functionality.
- `Fix`: Bug fixes.
- `Refactor`: Structural changes.
- `Docs`: Updates to documentation or `.agents/`.
- `UI`: Visual-only changes.
- `Chore`: Dependencies/Build.

### Summary Rules
- **Sentence case**: Start with a Capital (e.g., "Add feature").
- **Imperative**: Use "Add" not "Added".
- **No trailing periods**.
- **No lowercase types**: `feat(...)` is a violation; use `Feat(...)`.

### Body Rules
- **Format preference**: The commit message should have a short summary line (the subject) of changes. If more details are needed, follow the summary line with a blank line and then optional short bullet points detailing the changes.

## 2. Agent Behavior
- **No Unsolicited Commits**: NEVER suggest, ask, or attempt to perform a git commit or push unless the user explicitly instructs you to do so. Assume the user has more edits to make until told otherwise.
- **Workflow Integrity (Zero Post-Push Docs Commits)**: All `.agents/` files (`progress.md`, `tasks.md`, session logs) and `docs/` updates MUST be written **before** committing and pushing. Never follow up a code or release push with an extra docs-only commit.
- **Docs Travel With the Change**: Documentation for a change (`.agents/`, `docs/`, `README.md`, `CHANGELOG.md`) belongs in the same commit/PR as the change.
- **Direct Pushes to `main` vs. PRs**: Small, focused changes (1–3 commits) may be pushed directly to `main` once local checks pass. Larger or longer-lived feature branches go through a Pull Request. Never create unsolicited follow-up `[skip ci]` docs commits after a push or release tag.
- **Default PR Merge Strategy**: Merge PRs with a **merge commit** (`--merge`) by default to preserve branch commit history. Do not default to squash or rebase merges unless explicitly requested.
- **Build Before Commit**: Ensure the codebase builds successfully and passes the analyzer (`dart analyze`) before making a commit.
- **Logical Commits**: Commits should only be made at logical stages and only when the codebase is in a working state.
