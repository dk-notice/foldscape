---
name: next-step
description: Start the next Foldscape step the way the owner works - read the project state, find the next step in docs/plan.md (or the one named), propose a plain-language plan and wait for approval, then build, test, check on screen, review, merge and update the docs. Use when the owner types /next-step, optionally followed by a step number or a short description of what to work on.
---

# Next step

The owner starts each Foldscape session with this command. Arguments, if any, name the step or say
what to work on ("15", "housekeeping", "fix: the timeline jumps when…"). Without arguments, take the
next unfinished step of the current batch in `docs/plan.md` (Part 2).

## 1. Read first (before saying anything about the plan)

Every step:

- `state.md` in full: current status, decisions, open questions, known limits.
- `CLAUDE.md` (rules), the step's own section of `docs/plan.md` and the top of its Part 2 (how
  batches work), and "Tests" (how to run them; short) and "Docs for a step" in `docs/howto.md`.
- The feature pages in `docs/features/` for the areas the step touches (their "Decisions" say why
  things are as they are), the `docs/ideas.md` entries the step comes from (they often hold
  measurements and sources), and `docs/bugs.md` for an open bug in the same area.
- The code the step touches. Name the files you read in the plan.

Only when the step is of that kind (a model-only step with nothing on screen needs none of these):

- It touches the renderer or the shaders, or you don't know a term: `docs/how-it-works.md` (terms,
  layers, one frame).
- It shows on screen: `docs/howto.md`, "Checking on screen".
- It adds or changes a test: "Writing a test" there.
- It changes a shader's speed or adds a function constant: "Timing a shader change" and "Adding a
  function constant" there. A new scene part: "Adding a scene part". A cleanup: "Checking a
  cleanup". The Metal validation section is for the end of a batch.


Once you know which step it is, rename the session to the step number and its short name from
`docs/plan.md`, e.g. "Step 17a: Picture gallery test" (`mcp__ccd_session_mgmt__set_session_title`
with `session_id` "self"; load it with ToolSearch if it's deferred). For other kinds of session use the
kind and a few words: "Housekeeping: small tweaks", "Bug: timeline jumps on loop", "Cleanup: UI".
If the plan later splits the step (17 → 17a), rename it again to the sub-step being built.

## 2. Propose, then stop

- Work on a new branch from `main` in the main checkout. A worktree only when sessions run in
  parallel (`CLAUDE.md`, "How we work").
- **Is there a better way?** (the owner used to ask this every session, and it often paid off.) Before
  proposing, challenge the step as written: is it still the right step, given what earlier steps found?
  Is there a simpler approach, or a standard technique the plan misses? Should an idea from
  `docs/ideas.md` join or replace part of it? What could go wrong? Is anything in the plan, `state.md`
  or the rules now out of date? If the step's section in the plan has an "Owner asked … not yet
  agreed" line (below, 3), put it to the owner in the proposal. Open the proposal with **Recommended changes**, each with a one-line
  reason, or say plainly "None: the plan holds." Change the plan only when the owner agrees.
- Explain the plan in plain language, briefly: what will change, what the owner will see on screen when
  it's done, any choice the owner must make (with a recommendation), and how it will be tested
  (including the on-screen check).
- If the step will be checked on screen, ask in the same proposal for computer-use access to
  Foldscape, and whether you may quit the owner's own Foldscape yourself when the check starts
  (through its menu; if it asks to save, stop and ask). One OK then covers the plan and the check.
- If the step is bigger than one session, propose sub-steps (15a, 15b) and do only the first.
- **Stop and wait for the owner's OK.** Code-level details are Claude's call; what gets built is theirs.

Kind of session, from the arguments or the plan:
- **Feature step:** the full process below.
- **Housekeeping:** the list in `docs/tweaks.md`: list them with what each will do, do
  them together, one review, remove them from the list when done.
- **Bug:** from `docs/bugs.md` or the owner's report: reproduce it first (a failing test if at all
  possible), then fix; the test stays. Delete its entry from `docs/bugs.md` in the fixing commit.
- **Cleanup:** `/simplify` on one area at a time, no behaviour change; tests and reference images must
  stay identical.

## 3. Build

- Small commits, each working. Keep the three layers apart (`CLAUDE.md`).
- A bug or tiny change noticed on the way that isn't part of the step goes in `docs/bugs.md` or
  `docs/tweaks.md`, not into the step.
- A request from the owner that belongs to a later planned step is not built now and doesn't change
  that step yet: add one line under that step in `docs/plan.md`, starting "Owner asked (date), not
  yet agreed:", with what is still to settle. That step's proposal raises it; once agreed, the
  line is rewritten into the step.
- Run the tests with `scripts/test.sh` (`CLAUDE.md`) after each meaningful change; all must pass.
- Measure before adding a function constant (`CLAUDE.md`).

## 4. Check on screen

- Only one Foldscape may run (`docs/howto.md`). Unless the owner agreed in the proposal, ask now for
  computer-use access and for their own Foldscape to be quit.
- Build, launch with `open -g`, check the change with screenshots. List what background control can't
  do for the owner to check by hand (what it can and can't: `docs/howto.md`, "Checking on
  screen"; don't repeat the list here).

## 5. Review and merge

- Run `/code-review` (bugs) or `/simplify` (messy code) on the branch's changes; fix what's real and
  re-run the tests. Give `/code-review` its level: `high` for a feature step or a bug fix, `medium`
  for housekeeping (`/code-review high`). `max` and `ultra` only when the owner asks: they cost
  much more.
- Update the docs, following `docs/howto.md`, "Docs for a step": the feature page of everything the
  step changed (or a new page), the README if a user would see it, `docs/testing.md` if tests were
  added or removed, `docs/controls.md` and `docs/how-it-works.md` if anything there became wrong,
  pictures through `scripts/docs-pictures.sh`. Put each key decision and its reason in the feature page's
  "Decisions" section, and add the step to the table of finished steps in `docs/plan.md`. There is
  no separate step note: the merge commit's message is the step's record, so start it "Step NN: …"
  and say what was built and how it was tested, with the details of any one-off check (a planted
  fault, a before/after comparison). Then run `scripts/check-docs.py`, and a separate
  agent fact-checks every changed doc against the code; fix what it finds.
- Update `state.md` (a current snapshot: rewrite, don't append; follow the rules at its top). Tell the owner in one line that it was
  updated.
- Merge into `main`, then rebuild and test `main`. The session is in the main checkout, on the
  step branch. If `git status --short` shows uncommitted changes, stop and tell the owner.
  Otherwise `git checkout main`, `git merge --no-ff <branch> -m "Step NN: …"`, then
  `scripts/test.sh`, and after it passes `git push origin main` (below). Run the merge as a
  command of its own, with no pipe (`| tail`) and no `&&` after it, and read its result before
  testing: a pipe hides a failed merge, and the tests then run on a conflicted checkout (step
  28a). On a conflict, resolve it, check `git status` shows nothing unmerged, commit, then test. After the push, delete
  the step branch: `git branch -d <branch>` (lower-case `-d` refuses a branch with work `main`
  lacks; never `-D`).
  Then give the owner the one-line command to open the app:
  `open <main checkout>/build/Build/Products/Debug/Foldscape.app` (fill in the main checkout's absolute path)
- Only in a worktree session (parallel work, rare): merge from where you are, don't `cd` out. The
  first line of `git worktree list` is the main checkout's path, and `git -C` runs git there:
  `git -C <main checkout> merge --no-ff <branch> -m "Step NN: …"`, then
  `<main checkout>/scripts/test.sh`, and after it passes `git -C <main checkout> push origin main`
  (the merge on its own and checked first, as above).
  If the main checkout isn't on `main` or has uncommitted changes, stop and tell the owner.
- Tell the owner what changed and what to try. Push `main` to GitHub after a merge that passed its
  tests (owner, 2026-11-30: push when it is the right time); never force-push. If GitHub refuses
  the push (secret scanning's push protection is on), stop and tell the owner; never bypass it.
- If this step ends a batch: before tagging, run the code-only read of the docs (`docs/howto.md`,
  "Docs for a step"), the fresh-eyes code review, the Metal validation run and
  trimming `state.md` (all three in `docs/howto.md`), deal with what they find, and note each under "Batch-end checks" in
  `docs/plan.md`; then suggest tagging `main` (`v1.1`, …) and picking the next batch with the owner.
- Don't start the next step unasked.
- After the merge, answer quick questions here. Anything that needs research, code or a file change
  goes to a `/btw` side chat (the owner uses them) or a new session: suggest one rather than growing this session.
