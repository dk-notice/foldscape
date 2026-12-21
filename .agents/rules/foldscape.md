---
trigger: always_on
description: Load Foldscape's project workflow rules and current state snapshot in every session.
---

# Foldscape Workspace Rules

Before proposing or making changes in this repository, read:
1. [CLAUDE.md](../../CLAUDE.md) — architecture boundaries, coding conventions, git flow, and testing rules.
2. [state.md](../../state.md) — current step, invariants, and owner decisions.

## How to run a session

The process lives in one place, shared with Claude Code. Its skills are plain Markdown: read the
whole file at the start of the session and follow it.

- A step from `docs/plan.md`: [.claude/skills/next-step/SKILL.md](../../.claude/skills/next-step/SKILL.md)
- Small work (tweaks, small bugs): [.claude/skills/light-step/SKILL.md](../../.claude/skills/light-step/SKILL.md)
- Going through bugs, tweaks and ideas between batches: [.claude/skills/triage/SKILL.md](../../.claude/skills/triage/SKILL.md)

After the proposal, stop and wait for the owner's reply; don't start code in the same turn.

## Where Antigravity differs from Claude Code

- **Start from GitHub's latest:** `.claude/settings.json` hooks don't run here, so run
  `python3 scripts/session-start.py` at session start and act on it as `CLAUDE.md` says.
- **The guard doesn't run here.** `scripts/guard.py` only checks Claude Code's commands; the
  portable `.githooks/pre-push` hook covers pushing `main` (`docs/howto.md`, "Project-specific
  checks"). The rest of what the guard blocks is still the rule: never force-push, use
  `git branch -D`, pass `--no-verify`, or run `xcodebuild test` instead of `scripts/test.sh`;
  merge into `main` only with `python3 scripts/land.py`, which runs `check-docs.py` and
  `check-tests.py` first.
- **Review:** where a skill says `/code-review` or `/simplify`, give the branch diff
  (`main..HEAD`) to a fresh-context subagent and ask for bugs, messy or duplicated code,
  redundant or slow tests, and Exposure boundaries (`CLAUDE.md`, "Exposure").
- **Choices:** where a skill says to use the question tool, ask in plain text with numbered
  options, the recommended one first.
- **Checking it works on screen:** no `app_click` / `app_ax_find` here. Use `--control` /
  `scripts/control.sh` (Screen Recording for `capture-window`; Accessibility / `AXUIElement` /
  `CGEvent` where needed), and queue what only a person can check in
  [docs/hand-checks.md](../../docs/hand-checks.md). When recording a check, say **who** checked
  (`owner`, `agent via --control`, or `agent via AXUIElement`) and **what** was exercised.
- **Commit subjects** under about 72 characters; what was built and how it was verified goes in
  the body.
- **Never hand-edit `template:start` / `template:end` blocks:** `scripts/check-docs.py` verifies
  them against `.template-lock.json`.
