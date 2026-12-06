# Foldscape — instructions for Claude Code

Foldscape is a native macOS app (SwiftUI + Metal) for exploring and path tracing kaleidoscopic IFS
(KIFS) 3D fractals. It is open source (MIT licence, `LICENSE`), in a public GitHub repository.

<!-- template:start rules -->
<!-- Shared by every project made from dk-notice/claude-project-template; /update-from-template
replaces this block. Don't edit it here: this project's own rules go below the block, and a change
meant for every project goes under "Workflow changes to upstream" in state.md. -->

The owner does not read or review the code. They decide *what* gets built and check results by
using it. Claude owns *how*. So the code's real reader is the next Claude session: keep the project
organized enough that a fresh session can pick it up cleanly.

Start every session from GitHub's latest (below, "How we work"), then read `state.md`. Start a step with `/next-step`
(`.claude/skills/next-step/`): it holds the whole process, from reading to merging. The rules below
hold in every session, with or without it. Small work (tweaks, small bugs) starts with
`/light-step` instead: Claude reads, offers a menu, and the owner picks. A new project starts with
`/start-project`.

## How we work

- **Start from GitHub's latest.** Other sessions (on another computer, or in the cloud) push to
  GitHub too. At the start of every session, before reading `state.md`: `git fetch`, and if
  `origin/main` is ahead of `main`, `git pull --ff-only` on `main`. If the two have diverged or
  the checkout has uncommitted changes, stop and tell the owner. Then, if the project has CI,
  look at the last run on `main` (`gh run list --branch main --limit 1`): if it failed, tell the
  owner; fixing it comes before anything else.
- **One step or sub-step** from `docs/plan.md` per session. Never start the next one unasked.
- **Plan first:** before writing code, explain in plain language what will change and what the
  owner will see when it's done, then wait for approval. Code-level details are Claude's call.
- Keep commits small, so any bad change can be undone cleanly.
- **Worktrees only for parallel work.** One session at a time works in the main checkout on a step
  branch. In parallel work, the orchestrating session gives each file-editing subagent its own
  worktree and merges their branches. Read-only agents don't need one. While a step is in
  progress the main checkout is on the step branch, so the owner shouldn't build or run the
  project from it until the merge.
- **Side sessions** (a `/btw` side chat or a fork beside a step session) don't edit `.claude/`,
  `CLAUDE.md`, code or docs: they share the checkout, and `.claude/` edits are blocked there. They
  send what they found or decided (ideas, bugs, tweaks, research, a workflow change, written out
  exactly) to the step session with SendMessage, and the step session commits it. Don't ask the
  owner which.
- **A step is done when** it works the way a user would use it (checked by Claude: `docs/howto.md`,
  "Checking it works"), the tests pass, it has had a review, and the docs are current (below).
  Then tell the owner what changed and what to try.
- **Review before merging:** no human reviews the code, so every step's changes get a review
  (`/code-review` for bugs, `/simplify` for messy or duplicated code; which level: `/next-step`,
  step 5) and what's real is fixed.
- **Nothing outside the step gets built.** Ideas in `docs/ideas.md` are not part of the plan: don't
  build them unasked; if one fits the current step well, suggest promoting it. A bug noticed in
  passing goes in `docs/bugs.md`, a tiny change in `docs/tweaks.md`; neither is fixed mid-step
  unasked. A request from the owner that belongs to a later planned step is not built now and
  doesn't change that step yet: add one line under that step in `docs/plan.md`, "Owner asked
  (date), not yet agreed: …", with what is still to settle; that step's proposal raises it, and
  once agreed the line is rewritten into the step.
- **Git:** `main` plus one branch per step, deleted after its merge (`git branch -d`, never `-D`).
  Claude pushes `main` only after a merge whose tests passed. Never force-push. If GitHub refuses
  a push (secret scanning, say), stop and tell the owner; never bypass it. The merge commands
  and their order: `/next-step`, step 5.
- **Report only what happened.** Tell the owner which checks ran and which didn't; never report a
  check that didn't run as passed. Never present partial or placeholder behavior as working, in
  the app or in a report.
- **Two tries, then stop.** If two different fixes for the same failing test or check haven't
  worked, stop and tell the owner what fails and what was tried.
- **Buttons for choices.** When the owner has to approve, choose, or pick what comes next, ask
  with the question tool (clickable options) if the session has one: two to four options, the
  recommended one first and marked "(Recommended)", each a short label with a one-line effect.
  The box can hide what was written before it, so explain first and make each question and its
  options make sense on their own. Buttons are for a quick pick between things already explained:
  when the owner asks a question or needs a recommendation, answer it in the reply, and ask in
  plain text. Ask in plain text too when there's no such tool or the answer is open-ended (a
  name, a description). Don't hand the owner a prompt to copy unless it's meant for a different
  session.
- **Look facts up; ask for decisions.** When a fact is uncertain (a spec, an API, a measurement),
  look it up online first and use it if a source is convincing, saying where it came from. Ask the
  owner only for decisions, or when sources conflict.
- If a decision is needed that `state.md` doesn't settle, ask. Don't guess.
- Record the owner's decisions with a date ("owner, 2026-12-04") where they're kept, so a later
  session knows not to reopen them without a new reason.

## Code style

- Plain over clever. No abstractions (interfaces, generics, plugins) until a second concrete case
  exists. Duplicating once is fine; abstract on the third copy.
- One concept per file, named in domain terms. No `Manager`, `Helper` or `Utils`.
- Comments explain *why* and what the logic *means*, not what each line does. Note where a
  technique came from when it was borrowed.
- Debugging aids (debug views, verbose modes, inspection commands) are first-class: keep them
  working.

## Documentation

- The docs are for a stranger reading on GitHub first, organized by feature; a fresh Claude
  session is the second reader. Update a doc in the same commit as the change that would make it
  wrong.
- Which doc a step must update, how decisions are recorded, and the fact-check before merging:
  `docs/howto.md`, "Docs for a step". There are no per-step notes: the merge commit's message is
  the step's record.
- Name only tests that exist, and label guesses as guesses.
- Writing style: short, plain language, an example instead of a paragraph. Delete out-of-date text
  instead of adding caveats. No filler, no marketing tone.

## Testing

- Build and test: **always `scripts/test.sh`** (one group or one test: see its header). Never run
  the underlying tool by hand: the script prints a short summary, keeps the full log in
  `build/test.log`, and guards against the traps listed in its header.
- A failed snapshot or reference comparison means "look at it", not "it's broken". Re-approve a
  stored reference only after showing the owner.
- **Never delete, weaken, skip or mark as expected-to-fail a test to make a check pass.** Removing
  a test is a change of its own, agreed with the owner, that names each test removed.
- How to write a good test: `docs/howto.md`, "Writing a test". What is tested and what isn't:
  `docs/testing.md`.
- **CI, if the project has it** ("Testing in this project" says whether): every push and pull
  request on GitHub runs `scripts/test.sh` and `scripts/check-docs.py`
  (`.github/workflows/ci.yml`), on GitHub's machines: an independent check that the tests pass.
  Sessions don't wait for it (it's slow); the next session looks at the result when it starts
  ("Start from GitHub's latest"). A red run on `main` is fixed before anything else. Without CI,
  the full `scripts/test.sh` run before each merge is the check.

## Where things are

`state.md` ("Where things are") lists the main docs and what each holds. Read before the work it
covers:

- `docs/plan.md` (the step's own section) before a step; `docs/how-it-works.md` before a step that
  touches code you haven't read. `/next-step` lists the reading by kind of step.
- `docs/howto.md`: before testing, checking it works, or extending the project in a way it
  documents.
<!-- template:end rules -->

<!-- Everything below is this project's own: /update-from-template never changes it. -->

## Architecture (fixed)

Three layers that never mix. Code lives in `Foldscape/`:

| Layer | Folder | Rules |
|---|---|---|
| Model | `Foldscape/Model/` | Plain Swift structs, `Codable` + `Equatable`. No Metal or SwiftUI imports. The single source of truth: camera, fractal, materials, lights, lens, post. Undo, save/load and presets all work on the model. |
| Renderer | `Foldscape/Renderer/` | Owns every Metal object. Each frame it receives an immutable snapshot of the model and never writes back (it only reports progress, `RenderProgress`). A changed snapshot resets accumulation. |
| UI | `Foldscape/UI/` | SwiftUI views that edit the model. Only `MetalViewport` creates renderer objects: it feeds the window's renderer a snapshot each frame and hands out closures for the one-off jobs (a final render, the export dialogs' trial render and the Frame Shape / Get Out measurements for `AppState`, the surface probe for `ViewportView`). |

- **Shared types:** every struct passed between CPU and GPU is defined once in
  `Foldscape/Shaders/SharedTypes.h`, used by Swift through the bridging header and by Metal directly.
  Never redefine one in Swift.
- **Formula boundary:** the only fractal-specific shader code is `distanceEstimate()` (plus its colour/trap
  output). The marcher, lighting, lens and post code must not know which formula is in use.
- **Function constants:** settings that change shader structure may be Metal function constants, one
  cached pipeline per combination (today's list and count: `docs/how-it-works.md`; path depth was
  measured and stays a uniform). Combinations multiply, so a new one must earn it: only when a measured speed gain justifies it,
  otherwise use a uniform with a fixed maximum loop. Build pipelines when first needed plus the
  likely next ones in the background, never every combination at launch once that's more than a few hundred.
- **Platform:** Apple Silicon, macOS 26+, current Swift and Xcode. Classic Metal API, not Metal 4: it runs
  on the same Macs, but its gains are on the CPU side (submitting work, residency, compiling) and this
  renderer's time is GPU math, while hand-managed synchronisation adds bug risk (owner agreed
  2026-11-30). Revisit only if a step needs something Metal 4 alone has (e.g. neural networks in shaders).
  No third-party dependencies (owner prefers none): borrow ideas from open-source code, write our own.
- **Precision:** GPU math is `float`. The camera position is kept as `Double` on the CPU.
- **Project file:** `Foldscape.xcodeproj` uses synchronized folders. Files added under `Foldscape/` or
  `FoldscapeTests/` are built automatically; don't hand-edit the project file to add them.

## Owner's decisions on the shared rules

- Worktrees only for parallel work (owner, 2026-12-02).
- Claude pushes `main` to GitHub after a merge whose tests passed (owner, 2026-11-30).
- Secret scanning and push protection are on (2026-12-02).

## Additions to the shared rules

Until the template has them (`state.md`, "Workflow changes to upstream"; owner, 2026-12-06):

- **Computer access at approval:** when the owner approves a proposal or light-step plan that
  includes checking in the app, request that access in the same turn, while they're at the
  screen. The grant lasts the session; a request made after the build often times out unanswered.
- **Wrap-up button:** a step or light step ends with the next-step box asking "Wrap up this
  session?", buttons "Wrap up" and "Not yet": the owner tries the app, then wraps up.
- **Dropping an unmerged branch** the owner agreed to drop: tag it, push the tag, then give the
  owner the `git branch -D` line to run (Claude never runs `-D`).

## Code style for this project

- **Spelling:** anything shown on screen (labels, menus, tooltips, alerts, undo names) uses US
  spelling: "color", not "colour" (owner, 2026-11-29). Code names and file keys keep "colour"
  (`planeColours`, `sunColour`, `ColourSwatch`): the keys are in every saved scene and preset.
- File and function names in domain terms: `FoldPlane.swift`, `distanceEstimate()`, `accumulate()`.
- The main kernel reads top to bottom like the algorithm: generate ray → march → shade → accumulate.
  Each stage is a named function.
- The debug views to keep working: normals, step count, depth, distance estimate.

## Documentation in this project

- Pictures come from `scripts/docs-pictures.sh`, never by hand.

## Testing in this project

- **No CI on GitHub** (owner, 2026-12-05): GitHub's Macs are slow and virtual, with no real GPU,
  so a CI run could only cover part of the tests (every GPU job bigger than a tiny one hung there)
  and made each step wait. Step 38b-2 tried it and was dropped; its work is tagged
  `ci-attempt-2026-12-05`.
- One suite: `scripts/test.sh SceneFileTests`; one test:
  `scripts/test.sh SceneFileTests/roundTripKeepsEveryValue`.
- The stored references are pictures: how to look at a failed one and re-approve it is in
  `docs/howto.md`, "Reference images".

## Where things are in this project

- `docs/how-it-works.md` (terms, layers, one frame) also before any step that touches the
  renderer or shaders.
- `docs/howto.md` also before timing a shader, or adding a scene part or a function constant.
- `docs/math.md` and `docs/references.md`: when the maths or a technique is unclear.
- `reference/shadertoy/`: the GLSL shaders Foldscape started from. Its `map()` is the reference for
  `distanceEstimate()`; its shape is `Fractal.reference` in the tests (not the default scene).
