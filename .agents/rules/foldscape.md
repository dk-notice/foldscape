---
trigger: always_on
description: What differs for Antigravity in Foldscape; the rules themselves are in AGENTS.md.
---

# Foldscape: where Antigravity differs

The rules are in [AGENTS.md](../../AGENTS.md), which Antigravity loads itself; its top says what an
agent that isn't Claude Code does (the session-start report, skills as files, the git hooks,
reviews, landing a step). Read [state.md](../../state.md) before proposing anything. This file
holds only what is specific to Antigravity here.

- **After a skill's proposal,** stop and wait for the owner's reply; don't start code in the
  same turn.
- **Tests:** never run `xcodebuild test` instead of `scripts/test.sh`.
- **Review** also asks the fresh helper for redundant or slow tests and Exposure boundaries
  (`AGENTS.md`, "Exposure").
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
