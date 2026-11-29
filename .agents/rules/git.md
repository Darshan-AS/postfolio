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
- **Workflow Integrity**: All relevant `.md` files in `.agents/` (progress, tasks, session logs) MUST be updated **before** a commit is made. This ensures that every commit reflects the accurately documented state of the project.
- **Docs Travel With the Change**: Documentation for a change (`.agents/`, `docs/`, `README.md`, `CHANGELOG.md`) belongs in the same PR as the change. Do not open or plan a separate docs commit for work a PR already contains.
- **Direct Pushes to `main`**: Code reaches `main` only through a PR. A docs-only commit may be pushed directly to `main` (use `[skip ci]`) when it records something that happened after the PR merged; it must not touch code, workflows, or migrations.
- **Default PR Merge Strategy**: Merge PRs with a **merge commit** (`--merge`) by default to preserve branch commit history. Do not default to squash or rebase merges unless explicitly requested.
- **Build Before Commit**: Ensure the codebase builds successfully and passes the analyzer (`dart analyze`) before making a commit.
- **Logical Commits**: Commits should only be made at logical stages and only when the codebase is in a working state.
