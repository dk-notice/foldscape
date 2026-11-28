# Foldscape — instructions for Claude Code

Foldscape is a native macOS app (SwiftUI + Metal) for exploring and path tracing
kaleidoscopic IFS (KIFS) 3D fractals. It is built step by step. The owner wants
to understand the code and use the docs, so clarity beats speed.

Read `state.md` at the start of every session.

## How we work

- Work on **one step or sub-step** from `docs/plan.md` per session. Never start the next one unasked.
- **Before writing code**, explain the plan in plain language: which files you will add or change, why,
  and what will be visible on screen when done. Wait for approval.
- **After writing code**, walk through the changes: what to read, in what order, and what to try.
- Keep commits small enough to review in about 15 minutes. Split a step into sub-steps if needed.
- A step is done when the owner can explain what changed. If they can't, fix the step note or simplify
  the code before moving on.
- Ideas in `docs/ideas.md` are not part of the plan. Don't build them unless the current step says so.
- If a decision is needed that `state.md` doesn't settle, ask. Don't guess.
- At the end of each step, rewrite `state.md` (don't append): current step, decisions, open questions.

## Architecture (fixed)

Three layers that never mix:

| Layer | Folder | Rules |
|---|---|---|
| Model | `Model/` | Plain Swift structs, `Codable` + `Equatable`. No Metal or SwiftUI imports. The single source of truth: camera, fractal, materials, lights, lens, post. Undo, save/load and presets all work on the model. |
| Renderer | `Renderer/` | Owns every Metal object. Each frame it receives an immutable snapshot of the model and never writes back. A changed snapshot resets accumulation. |
| UI | `UI/` | SwiftUI views that edit the model. Only the viewport passes snapshots to the renderer. |

- **Shared types:** every struct passed between CPU and GPU is defined once in `Shaders/SharedTypes.h`,
  used by Swift through the bridging header and by Metal directly. Never redefine one in Swift.
- **Formula boundary:** the only fractal-specific shader code is `distanceEstimate()` (plus its colour/trap
  output). The marcher, lighting, lens and post code must not know which formula is in use.
- **Function constants:** settings that change shader structure (iteration count, path depth,
  Fresnel on/off) are Metal function constants. Cache one pipeline per combination.
- **Platform:** Apple Silicon, macOS 14+, current Swift and Xcode. No third-party dependencies without asking.
- **Precision:** GPU math is `float`. The camera position is kept as `Double` on the CPU.

## Code style

- Plain over clever. No protocols or generics until a second concrete case exists.
  Duplicating once is fine; abstract on the third copy.
- One concept per file, named in domain terms: `FoldPlane.swift`, `distanceEstimate()`, `accumulate()`.
  No `Manager`, `Helper` or `Utils`.
- The main kernel reads top to bottom like the algorithm: generate ray → march → shade → accumulate.
  Each stage is a named function.
- Comments explain *why* and what the math *means*, not what each line does.
- Debug views are first-class from step 1: normals, step count, depth, distance estimate.

## Documentation

- `docs/architecture.md` — one page: the three layers and what happens in one frame. Update it in the
  same commit as any change that would make it wrong.
- `docs/steps/NN-name.md` — one per step: what was built, how it works, which files to read in order,
  what to try changing. Short.
- `docs/glossary.md` — add each term when it's first introduced.
- Writing style: short, plain language, an example instead of a paragraph. Delete out-of-date text
  instead of adding caveats. No filler, no marketing tone.

## Testing

- Model: unit tests for `Codable` round-trip and undo.
- From step 3: reference-image tests (fixed seed and resolution, compared to a stored PNG with tolerance).
- From step 5: the furnace test (white object in a uniform white environment must disappear).

## Licensing

- Never copy code from GPL projects (Mandelbulber, Fragmentarium/FragM). Read them for ideas only.
- MIT, BSD or public-domain code may be adapted, with attribution in a comment and in `docs/references.md`.
- Kaleo is closed source. We work from its public docs and the general KIFS literature, and never use its
  name or branding.

## Reference material

- `docs/plan.md` — the steps and what "done" means for each.
- `docs/math.md` — how KIFS fractals and the renderer work.
- `docs/references.md` — where to look when stuck.
- `docs/ideas.md` — parked ideas, tagged with the step they relate to.
- `reference/shadertoy/` — working GLSL versions of the target. Its `map()` is the reference for
  `distanceEstimate()`; its output is the visual target.
