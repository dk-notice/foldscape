# Foldscape — instructions for Claude Code

Foldscape is a native macOS app (SwiftUI + Metal) for exploring and path tracing kaleidoscopic IFS
(KIFS) 3D fractals. It is open source (MIT licence, `LICENSE`), in a public GitHub repository.

The owner does not read or review the code. They decide *what* gets built and check results in the app.
Claude owns *how*. So the code's real reader is the next Claude session: keep the project organised
enough that a fresh session can pick it up cleanly.

Read `state.md` at the start of every session.

## How we work

- Work on **one step or sub-step** from `docs/plan.md` per session. Never start the next one unasked.
- **Before writing code**, explain the plan in plain language: what it will do and what will be visible on
  screen when done. Wait for approval. Code-level details are Claude's call.
- **After a step**, tell the owner what changed and what to try in the app.
- Keep commits small, so any bad change can be undone cleanly. Split a step into sub-steps if needed.
- **A step is done when:** it works on screen (checked by Claude with a screenshot), the tests pass,
  it has had a review (below), and the docs are current: its feature page, the README, `testing.md`,
  `controls.md` and `how-it-works.md` wherever they became wrong, its step note, and `state.md`
  (checklist: `docs/howto.md`, "Docs for a step").
- **Review before merging:** no human reviews the code, so before a step merges into `main`, run
  `/simplify` (messy or duplicated code) or `/code-review` (bugs) on the step's changes and fix what's real.
- Ideas in `docs/ideas.md` are not part of the plan. Don't build them unasked. If one fits the current
  step well, suggest promoting it into the plan.
- If a decision is needed that `state.md` doesn't settle, ask. Don't guess.

## Architecture (fixed)

Three layers that never mix. Code lives in `Foldscape/`:

| Layer | Folder | Rules |
|---|---|---|
| Model | `Foldscape/Model/` | Plain Swift structs, `Codable` + `Equatable`. No Metal or SwiftUI imports. The single source of truth: camera, fractal, materials, lights, lens, post. Undo, save/load and presets all work on the model. |
| Renderer | `Foldscape/Renderer/` | Owns every Metal object. Each frame it receives an immutable snapshot of the model and never writes back (it only reports progress, `RenderProgress`). A changed snapshot resets accumulation. |
| UI | `Foldscape/UI/` | SwiftUI views that edit the model. Only `MetalViewport` creates renderer objects: it feeds the window's renderer a snapshot each frame and hands out closures for the one-off jobs (a final render and the Frame Shape / Get Out measurements for `AppState`, the surface probe for `ViewportView`). |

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

## Code style

- Plain over clever. No protocols or generics until a second concrete case exists.
  Duplicating once is fine; abstract on the third copy.
- **Spelling:** anything shown on screen (labels, menus, tooltips, alerts, undo names) uses US
  spelling: "color", not "colour" (owner, 2026-11-29). Code names and file keys keep "colour"
  (`planeColours`, `sunColour`, `ColourSwatch`): the keys are in every saved scene and preset.
- One concept per file, named in domain terms: `FoldPlane.swift`, `distanceEstimate()`, `accumulate()`.
  No `Manager`, `Helper` or `Utils`.
- The main kernel reads top to bottom like the algorithm: generate ray → march → shade → accumulate.
  Each stage is a named function.
- Comments explain *why* and what the math *means*, not what each line does. Note where a technique
  came from when it was borrowed.
- Debug views are first-class from step 1: normals, step count, depth, distance estimate.

## Documentation

The docs are written for a stranger reading on GitHub first, and organised by feature; a fresh
Claude session is the second reader. Update a doc in the same commit as the change that would make it
wrong. Which doc for what (the full checklist: `docs/howto.md`, "Docs for a step"):

- `README.md` — what the app is and how to use it. Anything a user would see differently.
- `docs/features/` — one page per feature (template in `docs/features/README.md`). A step updates the
  page of every feature it changes, or adds a page for a new one.
- `docs/controls.md` — every menu, key, toolbar item, gesture and inspector row, read from the code.
- `docs/how-it-works.md` — terms, folders, the three layers, one frame.
- `docs/testing.md` — what the tests check and what they don't. Update it when a suite, a kind of test
  or a gap changes.
- `docs/steps/NN-name.md` — one per step, short: what was built, key decisions and why, what to try in
  the app. History: not brought up to date later (only a plain error is fixed).
- Pictures come from `scripts/docs-pictures.sh`, never by hand.
- Before merging, run `scripts/check-docs.py` (links, named files and test suites exist), and a
  separate agent fact-checks every changed doc against the code; name only tests
  that exist, and label guesses as guesses.
- Writing style: short, plain language, an example instead of a paragraph. Delete out-of-date text
  instead of adding caveats. No filler, no marketing tone.

## Testing

- Build and test: **always `scripts/test.sh`** (one suite: `scripts/test.sh SceneFileTests`; one test:
  `scripts/test.sh SceneFileTests/roundTripKeepsEveryValue`). It prints a short summary and the failure messages, and keeps
  the full log in `build/test.log`; read that only when the summary isn't enough. Don't run
  `xcodebuild test` by hand: its output is thousands of lines (the script's header says what it guards).
- Model: unit tests for `Codable` round-trip and undo.
- From step 2: reference-image tests (fixed seed and resolution, compared to a stored PNG with a tolerance).
  On failure, save a difference image. A failure means "look at it", not "it's broken": after a macOS or
  Xcode update small differences are expected, and the stored image is re-approved after showing the owner, if it looks right (`docs/howto.md`).
- From step 5: the furnace test (a white object in a uniform white environment must disappear).

## Reference material

- `docs/plan.md` — the steps still to build, and a table of the finished ones.
- `docs/testing.md` — what is tested and what isn't.
- `docs/math.md` — how KIFS fractals and the renderer work.
- `docs/references.md` — where to look when stuck.
- `docs/howto.md` — building, testing, timing, checking on screen; checklists for a new scene part, a function constant and a step's docs.
- `docs/ideas.md` — parked ideas, grouped by theme.
- `reference/shadertoy/` — working GLSL versions of the target. Its `map()` is the reference for
  `distanceEstimate()`; its shape is `Fractal.reference` in the tests. It is not the default scene any
  more: step 17b made the Fractal Dodecahedron with a gradient the default, and step 13a had already
  moved away from its pale colours (owner).
