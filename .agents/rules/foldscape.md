---
trigger: always_on
description: What differs for Antigravity in Foldscape; the rules themselves are in AGENTS.md.
---

# Foldscape: where Antigravity differs

The rules are in [AGENTS.md](../../AGENTS.md), which Antigravity loads itself; its top says what an
agent that isn't Claude Code does (the session-start report, skills as files, the git hooks,
reviews, landing a step). This file holds only what is specific to Foldscape and Antigravity.

## Sandbox

These commands always need `BypassSandbox: true` in Antigravity on this Mac—skip the failed
sandboxed attempt and run them unsandboxed directly:

- `scripts/test.sh`
- `scripts/control.sh`
- `python3 scripts/land.py`
- `python3 scripts/session-start.py`
- `open`
- `git` commands that write or use the network (`fetch`, `pull`, `push`, `commit`, `checkout`,
  `branch`, `merge`)

Read-only checks stay in the sandbox: `scripts/check-docs.py`, `scripts/check-tests.py`,
`git status`, `git diff`, `git log`, and `grep`. Use `/usr/bin/grep` instead of `rg`.

## Other differences

- **Review** also asks the fresh helper for redundant or slow tests and Exposure boundaries
  (`AGENTS.md`, "Exposure").
- **Checking it works on screen:** no `app_click` / `app_ax_find` here. Use `--control` /
  `scripts/control.sh` (Screen Recording for `capture-window`; Accessibility / `AXUIElement` /
  `CGEvent` where needed), and queue what only a person can check in
  [docs/hand-checks.md](../../docs/hand-checks.md). When recording a check, say **who** checked
  (`owner`, `agent via --control`, or `agent via AXUIElement`) and **what** was exercised.
- **Commit subjects** under about 72 characters; what was built and how it was verified goes in
  the body.
- **Never hand-edit `template:start` / `template:end` blocks:** `scripts/check-docs.py` verifies
  them against `.template-lock.json`.
