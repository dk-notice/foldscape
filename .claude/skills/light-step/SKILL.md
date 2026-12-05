---
name: light-step
description: A light Foldscape session for small work - read the lists of tweaks, bugs and parked ideas, come back with a short menu of what could be done, agree with the owner what to do, then do it with a lighter checklist than /next-step. Use when the owner types /light-step, or asks for housekeeping, a light step or a small session. The owner doesn't need to say what to work on.
---

# Light step

For small work: tweaks, small bugs, stale docs, an "Owner asked" note that turned out tiny. The
owner may type nothing after `/light-step`, or a hint ("housekeeping", "the timeline bug"). Either
way, Claude reads first and proposes; the owner doesn't have to work out what to ask for.

The rules in `CLAUDE.md` all hold. This skill only shortens the reading and the doc checks.

## 1. Read (short)

- `state.md`, `CLAUDE.md`.
- `docs/tweaks.md`, `docs/bugs.md`, `docs/ideas.md` (skim for anything one session could do).
- `docs/plan.md`: the status line and any "Owner asked … not yet agreed" lines.
- `git status` and `git log --oneline -10`, to see where things stand.

Don't read code yet, except a quick look where you need it to judge an item's size.

## 2. Come back with a menu, then stop

Offer what you found, in plain language, one line each: what it is, what the owner would notice
after it's done, and its size. Group it:

- **Fits a light session:** a recommended bundle first (things in the same area go well
  together), then the rest. A good session is roughly 1–6 small items, or one small bug.
- **Too big for a light session:** say why in a few words ("needs a new feature page", "changes
  how two layers talk to each other") and that it belongs in `/next-step`.

If the owner gave a hint, put what matches it first. If the lists are empty, say so and suggest
what you noticed instead (stale docs, a failing check), or that there's nothing to do.

Ask the owner to pick (the question tool with multiple choice). The owner may also add something
of their own: if it's small, take it; if not, say so and park it (`CLAUDE.md`, "Nothing outside
the step gets built").

## 3. Confirm the plan

Read the code the chosen items touch. Then, in one line per item, say exactly what will change.
Mention anything that turned out bigger than it looked, and offer to drop it or move it to
`/next-step`. If anything will be checked on screen, ask in the same message for computer-use
access to Foldscape and whether you may quit the owner's own Foldscape (as in `/next-step`, step 2).
**Wait for the owner's OK.** Then rename the session "Light: " plus a few words
(`mcp__ccd_session_mgmt__set_session_title` with `session_id` "self"; load it with ToolSearch if
it's deferred).

## 4. Build

- A new branch from `main` in the main checkout, named `light-<YYYY-MM-DD>` (add `-2` if that
  name is taken).
- Small commits. A bug fix starts with a test that fails before the fix (`docs/howto.md`,
  "Writing a test"); the test stays.
- `scripts/test.sh` after each change; all must pass.
- Something new turns up on the way: park it, don't add it.
- If the session is growing past light (a new file in a new area, an architecture question, a
  new feature page), stop and tell the owner; offer to finish what's done and move the rest to
  `/next-step`.

## 5. Check, review, docs

- **Check on screen** only for changes a user would see, as in `/next-step`, step 4. List anything
  the owner should try by hand.
- **Review:** `/code-review medium` on the branch's changes; fix what's real, re-run tests.
- **Docs:**
  - Delete each finished item from `docs/tweaks.md` or `docs/bugs.md` in the commit that does it.
  - Update any doc the change makes wrong (`docs/howto.md`, "Docs for a step", says which),
    including pictures through `scripts/docs-pictures.sh` if the look changed.
  - Run `scripts/check-docs.py`.
  - The separate fact-check agent runs **only if** a doc other than `tweaks.md`, `bugs.md`,
    `ideas.md` or `plan.md` changed (a feature page, the README, `controls.md`,
    `how-it-works.md`, `testing.md`).
  - `state.md`: update only if something in it is no longer true. Tell the owner in one line if
    it changed.
- No row in `docs/plan.md`'s finished-steps table: light sessions aren't steps (owner,
  2026-12-05). The merge commit is the record.

## 6. Merge

Exactly as in `/next-step`, step 5 (the merge, test, push and open-the-app bullets), with the
merge message starting "Light: …" and listing what was done. Then tell the owner what changed and
what to try. Don't start anything else unasked; quick questions are fine, anything bigger goes to
a `/btw` side chat or a new session.
