---
trigger: always_on
description: What differs for Antigravity in Foldscape; the rules themselves are in AGENTS.md.
---

# Foldscape: where Antigravity differs

The rules are in [AGENTS.md](../../AGENTS.md), which Antigravity loads itself: how sessions start,
skills as files to read, the guard's rules and landing a step with `scripts/land.py`. Read
[state.md](../../state.md) before proposing anything. This file holds only what is specific to
Antigravity here.

- **Skills:** `/triage` is [.claude/skills/triage/SKILL.md](../../.claude/skills/triage/SKILL.md),
  like the others. After a skill's proposal, stop and wait for the owner's reply; don't start
  code in the same turn.
- **Pushing `main`:** the portable `.githooks/pre-push` hook covers it, since the guard doesn't
  run here (`docs/howto.md`, "Project-specific checks"). Never run `xcodebuild test` instead of
  `scripts/test.sh`.
- **Review:** where a skill says `/code-review` or `/simplify`, give the branch diff
  (`main..HEAD`) to a fresh-context subagent and ask for bugs, messy or duplicated code,
  redundant or slow tests, and Exposure boundaries (`AGENTS.md`, "Exposure").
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
