---
trigger: always_on
description: Load Foldscape's project workflow rules and current state snapshot in every session.
---

# Foldscape Workspace Rules

Before proposing or making changes in this repository, read:
1. [CLAUDE.md](../../CLAUDE.md) — architecture boundaries, coding conventions, git flow, and testing rules.
2. [state.md](../../state.md) — current step, invariants, and owner decisions.

## Operating rules (shared with Claude Code)
- **Start from GitHub's latest:** `.claude/settings.json` hooks do not auto-run in Antigravity, so check repo status (`python3 scripts/session-start.py` or `git fetch` + `git status`) at session start.
- **One step per branch and session:** create a dedicated branch off `main`, explain the plain-language plan and wait for the owner's OK before editing code, keep commits small, and delete the branch after merging (`git branch -d`).
- **Tests and guards:** always run `scripts/test.sh` (never raw `xcodebuild test`), `python3 scripts/check-tests.py`, and `python3 scripts/check-docs.py`. Never force-push, use `git branch -D`, pass `--no-verify`, or push `main` without a full `scripts/test.sh` pass that covers that commit (`docs/howto.md`, "Guards"). A finished step lands with `python3 scripts/land.py <branch> "Step NN: …"`.
- **Pre-merge review:** run a fresh-context subagent diff review before merging a feature or bug-fix step to `main`.
- **UI verification:** macOS background computer-use (`app_click` / `app_ax_find`) is not available in Antigravity—rely on automated unit/GPU/reference tests and note any live-window checks for the owner in [docs/hand-checks.md](../../docs/hand-checks.md).
- **Never hand-edit `template:start` / `template:end` blocks:** `scripts/check-docs.py` verifies them against `.template-lock.json`.
