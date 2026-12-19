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
- **A step is done when:** it works the way a user would use it (live check or automated coverage + queued hand checks), the full test suite and doc/test scripts pass, it has had a pre-merge review and doc fact-check with real findings fixed, and the docs (affected feature pages, `docs/testing.md`, `docs/finished.md`, `docs/plan.md`, and `state.md`) are current. Then report what changed, what to try, and explicitly which checks ran vs. didn't.
- **Review before merging:** no human reviews the code, so every step's branch diff (`main..HEAD`) gets a fresh-context subagent review for bugs, messy or duplicated code, redundant/slow tests, and Exposure boundaries (`CLAUDE.md`, "Exposure"), plus a doc fact-check against the code (`docs/howto.md`, "Docs for a step", item 7). Fix every real finding (and re-run tests if non-doc files changed) before landing.
- **Tests, guards, and landing:** always run `scripts/test.sh` (never raw `xcodebuild test`), `python3 scripts/check-tests.py`, and `python3 scripts/check-docs.py`. Never force-push, use `git branch -D`, pass `--no-verify`, or push `main` without a full `scripts/test.sh` pass that covers that commit (`docs/howto.md`, "Guards"). Land with `python3 scripts/land.py <branch> "Step NN: …"`, carrying what was built/changed and how it was tested in the merge commit message.
- **UI verification and attribution:** Antigravity lacks Claude Code's `app_click`/`app_ax_find` MCP tools. Use automated unit/GPU/reference tests plus live window checks via `--control` / `scripts/control.sh` (with Screen Recording for `capture-window`, and macOS Accessibility / `AXUIElement` / `CGEvent` where available and needed), and queue anything only a person can check in [docs/hand-checks.md](../../docs/hand-checks.md). Whenever recording a live or hand check in commits or docs, state **who** checked (`owner`, `agent via --control`, or `agent via AXUIElement`) and **what** was exercised—never an unattributed "checked by hand".
- **Never hand-edit `template:start` / `template:end` blocks:** `scripts/check-docs.py` verifies them against `.template-lock.json`.
