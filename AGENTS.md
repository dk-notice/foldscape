# Foldscape — instructions for coding agents

Foldscape is a native macOS app (SwiftUI + Metal) for exploring and path tracing kaleidoscopic IFS
(KIFS) 3D fractals. It is open source (MIT licence, `LICENSE`), in a public GitHub repository.

<!-- template:start rules -->
<!-- Shared by every project made from dk-notice/claude-project-template; /update-from-template
replaces this block. Don't edit it here: this project's own rules go below the block, and a change
meant for every project goes under "Workflow changes to upstream" in state.md. -->

Every coding agent that works here reads this file: Claude Code through `CLAUDE.md`, which only
imports it; Codex, Antigravity and others directly. "Claude" below means whichever agent is
working.

The owner does not read or review the code. They decide *what* gets built and check results by
using it. Claude owns *how*. So the code's real reader is the next Claude session: keep the project
organized enough that a fresh session can pick it up cleanly.

Start every session from GitHub's latest (below, "How we work"), then read `state.md`. Start a step with `/next-step`
(`.claude/skills/next-step/`): it holds the whole process, from reading to merging. The rules below
hold in every session, with or without it. Small work (tweaks, small bugs) starts with
`/light-step` instead: Claude reads, offers a menu, and the owner picks. A new project starts with
`/start-project`; an existing project being taken over (`TAKEOVER.md` exists), with
`/takeover-project`.

These rules win over an agent's own user-level rules and skills where they disagree (a softer git
rule, another way to merge); the owner's word in the session wins over both.

For an agent that isn't Claude Code:

- A command such as `/next-step` is a skill: the file `.claude/skills/<name>/SKILL.md`. Without
  that command, read the file and follow it when the owner asks for it by name.
- The session-start report and the guard are Claude Code hooks (`.claude/settings.json`), so
  they don't run by themselves. Start every session with `python3 scripts/session-start.py`
  and act on what it says. Keep the guard's rules yourself (`docs/howto.md`, "Guards"): the git
  hooks in `.githooks/` refuse an untested or forced push to `main` and a commit that holds a
  key, for every agent, once turned on (`git config core.hooksPath .githooks`; the report says
  when they aren't). Nothing stops the rest (`--no-verify`, `git branch -D`,
  `git reset --hard`). Land a step only with `scripts/land.py`, which runs the guard's merge
  and push checks whichever agent calls it (the one exception, a worktree session: `/next-step`,
  step 5).
- Where a rule names a Claude Code command or tool you don't have, do what it is for. A review
  (`/code-review`, `/simplify`, `/security-review`): a fresh helper with no memory of the
  session reads the branch's changes (`git diff main...HEAD`) for that one purpose, and what's
  real is fixed. A "Sonnet helper" or an "Opus helper" is a helper on your session's own
  model: don't pick another one for it unless the owner says so. Listing the other running
  sessions, naming the session, a side chat: skip them unless your tool does it without asking
  the owner for a permission (the owner decides which agent works when).

## How we work

- **Start from GitHub's latest.** Other sessions (on another computer, or in the cloud) push to
  GitHub too. A session-start hook (`scripts/session-start.py`) fetches and reports where `main`
  stands and the last CI run; it changes nothing. Before reading `state.md`, act on it: behind,
  `git pull --ff-only` on `main` (the guard refuses a new branch from a `main` that's behind);
  diverged or uncommitted changes, stop and tell the owner; CI
  failed, tell the owner, and fixing it comes before anything else. No report in the context:
  run `python3 scripts/session-start.py`. Then list the
  project's other running sessions (the app's session list, if the session has one it can read
  without asking the owner for a permission): if one is
  working in the main checkout (a step branch, a merge), tell the owner before starting anything
  there. Several sessions sharing one checkout show up otherwise only as a half-finished merge.
- **One step or sub-step** from `docs/plan.md` per session. Never start the next one unasked.
- **Plan first:** before writing code or creating the step's branch, explain in plain language what will change and what the
  owner will see when it's done, then wait for approval. Code-level details are Claude's call.
- Keep commits small, so any bad change can be undone cleanly.
- **Worktrees only for parallel work.** One session at a time, of any agent, works in the main checkout on a step
  branch. In parallel work, the orchestrating session gives each file-editing subagent its own
  worktree and merges their branches. Read-only agents don't need one. While a step is in
  progress the main checkout is on the step branch, so the owner shouldn't build or run the
  project from it until the merge.
- **Side sessions** (a `/btw` side chat or a fork beside a step session) don't edit `.claude/`,
  `AGENTS.md`, code or docs: they share the checkout, and `.claude/` edits are blocked there. They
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
  unasked. When the owner raises a new idea, say which planned step or batch it would fit (or
  that it fits none, and why), and let the owner choose between a line in `docs/plan.md` and
  `docs/ideas.md`. A request from the owner that belongs to a later planned step is not built now and
  doesn't change that step yet: add one line under that step in `docs/plan.md`, "Owner asked
  (date), not yet agreed: …", with what is still to settle, and tell the owner in one line that
  it was noted and where. That step's proposal asks about it as an open question, not as part of
  the plan; agreed, the line is rewritten into the step; declined or not taken up, it is deleted.
- **New exposure is the owner's call.** A change that makes the project read files or data other
  people made, accept connections (even a local server or socket), store a secret or personal
  data, or run outside code (plugins, scripts, downloaded models) needs the owner's OK, even
  inside an agreed step: say so in plain words, name the maintained library that handles the
  hard part, and once agreed add a line to "Exposure" below. Never write our own cryptography,
  login or session handling, or decoder for a format that comes from outside (images, archives,
  documents).
- **Git:** `main` plus one branch per step, deleted after its merge (`git branch -d`). The guard
  (`scripts/guard.py`, `docs/howto.md`, "Guards") blocks force-push, `-D`, `--no-verify`, a
  push to `main` that no full `scripts/test.sh` pass covers, a merge into `main` before the
  branch's checks and tests passed, and a commit that holds a key or token. Beyond it: an unmerged branch
  the owner agreed to drop is tagged (`git tag dropped/<branch> <branch>`), the tag pushed, and
  the owner given the `git branch -D` line to run; if GitHub refuses a push (secret scanning,
  say), stop and tell the owner, never work around it. The merge commands and their order:
  `/next-step`, step 5.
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
  owner for decisions `state.md` doesn't settle (never guess one), or when sources conflict.
- Record the owner's decisions with a date where they're kept, so a later session knows not to
  reopen them without a new reason, and say how each was made: "owner, 2026-12-04" only for what
  the owner chose or said themself; "recommended, owner OK'd, 2026-12-04" for a recommendation
  they accepted. A decision the owner doesn't remember making is open again if they ask.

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
  `docs/howto.md`, "Docs for a step". There are no per-step notes: a step's record is its row in
  `docs/finished.md` and its merge commit's message. `docs/plan.md` holds only the work ahead.
- Name only tests that exist (`scripts/check-tests.py` catches a removed or renamed one still
  named), and label guesses as guesses.
- Writing style: short, plain language, an example instead of a paragraph. Delete out-of-date text
  instead of adding caveats. No filler, no marketing tone.

## Testing

- Build and test: **always `scripts/test.sh`** (one group or one test: see its header), as a
  command of its own. It prints a short summary, keeps the full log in `build/test.log`, and
  guards against the traps listed in its header; the guard blocks running the tool by hand.
- A failed snapshot or reference comparison means "look at it", not "it's broken". Re-approve a
  stored reference only after showing the owner.
- **Never delete, weaken, skip or mark as expected-to-fail a test to make a check pass.**
  `scripts/check-tests.py` catches a removed or newly skipped test; a weakened one only a review
  catches. Removing a test is a change of its own, agreed with the owner, that names each test
  removed in `docs/testing.md`; a renamed test is listed there under "Renamed".
- How to write a good test: `docs/howto.md`, "Writing a test". What is tested and what isn't:
  `docs/testing.md`.
- **CI, if the project has it** ("Testing in this project" says whether): every push and pull
  request on GitHub runs `scripts/test.sh`, `scripts/check-tests.py` and `scripts/check-docs.py`
  (`.github/workflows/ci.yml`), on GitHub's machines: an independent check that the tests pass.
  Sessions don't wait for it (it's slow); the next session looks at the result when it starts
  ("Start from GitHub's latest"). A red run on `main` is fixed before anything else. Without CI,
  the full `scripts/test.sh` pass that covers each push to `main` (`docs/howto.md`, "Guards")
  is the check.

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
| UI | `Foldscape/UI/` | SwiftUI views that edit the model. Only `MetalViewport` creates renderer objects: it feeds the window's renderer a snapshot each frame and hands out closures for the one-off jobs (a final render, the export dialogs' trial render and the Frame Shape / Get Out measurements, the Meter's reading of the picture and the control channel's center probe and the spot under a light tool's click for `AppState`, the surface probe for `ViewportView`). |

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
- Batch ends skip the "Code-only read of the docs" by agents (`docs/howto.md`, "Batch-end checks").
  The fresh-eyes code review, the Metal validation run and the scripts stay (owner, 2026-12-15).

## Exposure

Where Foldscape meets the outside world (recommended, owner OK'd, 2026-12-19):

- **Scene files and presets other people made** (`.foldscape`, `.json`, and a scene stored in a PNG
  or HEIC's metadata): decoded by Apple's `JSONDecoder` and ImageIO, never a parser of our own;
  every loaded value is clamped (`SceneFile`). In the Presets folder only an ordinary file of
  at most 8 MB is read (`PresetLibrary`).
- **Photo Palette Drop** (user-dropped or picked `.png`, `.jpg`, `.heic`, `.tiff`, `.webp` images
  for gradient extraction): decoded and downsampled to a small thumbnail by Apple's ImageIO
  (`CGImageSource`), never a decoder of our own, after its size is checked (one that states
  none is refused); extracted colors are clamped to
  `Material.colourRange` (`PhotoPaletteExtractor`; owner OK'd, 2026-12-21).
- **Palette files other people made** (`.json` files in the user's Palettes folder, shown under
  My Palettes): decoded by Apple's `JSONDecoder` through `Material`'s own decoder, never a
  parser of our own; every value is clamped, and a file over 64 KB, a link, or a file without
  the palette marker is not used (`SavedPalette`, `PaletteLibrary`; step 70d; recommended, owner OK'd,
  2026-12-26).
- **Control channel:** a local UNIX-domain socket, opened only when launched with `--control`,
  readable and writable by this user only (mode `0600`). No network listener
  (`docs/features/control-channel.md`). Through it a local program can do what a click in the
  inspector, its popovers (color swatch editors), the menu bar, or an alert
  or dialog can: press buttons, set values, choose menu items, read and answer alerts and dialogs,
  and read on-screen notices (steps 65c-1, 65c-2; recommended, owner OK'd, 2026-12-22). Through
  it a local program can also render a video to a folder or movie path it names, without a file
  panel: in the frames folder it writes and deletes only Foldscape's own files (frames, whole
  or half-written, and its two record files), and with `on-existing=` the finished movie replaces the file at the movie's
  path (step 65g; recommended, owner OK'd, 2026-12-24). It can also read the gradient ramp's
  readouts of the picture on screen and click in the picture with the ramp's eyedropper
  (`eyedropper`, step 70b-2; recommended, owner OK'd, 2026-12-26), and the same for the
  Material Mask's band bar: its readouts, and a click that centers the band (`eyedropper
  mask`, step 70e-2; recommended, owner OK'd, 2026-12-27), and click in the picture with the
  shown light's Aim, Place and Highlight tools (`light-click`, step 82; recommended, owner
  OK'd, 2027-01-01). The palettes it saves,
  renames or deletes through the Palette Library's menu are in a temporary folder of that
  launch, never the user's, and its Move to Trash deletes there instead of using the Trash
  (step 70d).
- **No network access, no stored secrets, no outside code.** The notarization credential is in the
  macOS keychain (`foldscape-notary`), never in the repository.

## Code style for this project

- **Spelling:** anything shown on screen (labels, menus, tooltips, alerts, undo names) uses US
  spelling: "color", not "colour" (owner, 2026-11-29). Code names and file keys keep "colour"
  (`gradientColours`, `sunColour`, `ColourSwatch`): the keys are in every saved scene and preset.
- File and function names in domain terms: `FoldPlane.swift`, `distanceEstimate()`, `accumulate()`.
- The main kernel reads top to bottom like the algorithm: generate ray → march → shade → accumulate.
  Each stage is a named function.
- The debug views to keep working: normals, step count, depth, distance estimate.

## Documentation in this project

- Pictures come from `scripts/docs-pictures.sh`, never by hand.

## Where things are in this project

- `docs/how-it-works.md` (terms, layers, one frame) also before any step that touches the
  renderer or shaders.
- `docs/howto.md` also before timing a shader, or adding a scene part or a function constant.
- `docs/math.md` and `docs/references.md`: when the maths or a technique is unclear.
- `reference/shadertoy/`: the GLSL shaders Foldscape started from. Its `map()` is the reference for
  `distanceEstimate()`; its shape is `Fractal.reference` in the tests (not the default scene).

## Testing in this project

- **No CI on GitHub** (owner, 2026-12-05): GitHub's Macs are slow and virtual, with no real GPU,
  so a CI run could only cover part of the tests (every GPU job bigger than a tiny one hung there)
  and made each step wait. Step 38b-2 tried it and was dropped; its work is tagged
  `ci-attempt-2026-12-05`.
- One suite: `scripts/test.sh SceneFileTests`; one test:
  `scripts/test.sh SceneFileTests/roundTripKeepsEveryValue`.
- **Making pictures while a step is being built:** run the art copy, `scripts/art-copy.sh`
  (`main`'s app in a folder, socket and bundle ID of its own: `docs/howto.md`, "The art copy"),
  never the app in `build/`: that one is the step's unfinished branch, and `scripts/test.sh`
  refuses to run while it is open. Quit only a copy your own session started.
- The stored references are pictures: how to look at a failed one and re-approve it is in
  `docs/howto.md`, "Reference images".
