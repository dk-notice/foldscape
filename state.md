# State

Updated: 2026-11-29
Current step: steps 0–11, **12a (A↔B mixer)** and **12b (base-shape morph)** done
(`docs/steps/12a-mixer.md`, `docs/steps/12b-shape-morph.md`; 12b merged and pushed 2026-11-29).
Next: **12c window layout** (`docs/plan.md`, step 12: inspector tabs, toolbar, mixer strip, Mac basics),
then **12d timeline and keyframes**. Each in a fresh session from `main`.

Where things are: rules in `CLAUDE.md`; layers and one frame in `docs/architecture.md`; recipes and
checklists in `docs/howto.md`; per-step detail in `docs/steps/`; maths in `docs/math.md`.

## Decided

### Project
- Name: Foldscape (working name). Private: not for sale or sharing (no licensing rules needed).
- Native macOS app, SwiftUI + Metal, Apple Silicon, **minimum macOS 26** (shader logging, MetalFX
  denoiser). Classic Metal API, not Metal 4.
- Hand-made Xcode project with synchronized folders, shared scheme `Foldscape`. One test target,
  `FoldscapeTests`, Swift Testing, hosted in the app for the GPU.
- Swift 6, main-actor isolation by default; model types are `nonisolated`.
- Bundle ID `local.foldscape.Foldscape`, signed to run locally (no developer account).
- **Git:** `main` plus one branch per step, merged when done. Remote: private GitHub repo
  https://github.com/dk-notice/foldscape (`origin`).
- A 2D Fractint-style app is a separate project for later.

### Working rules (owner, 2026-11-27)
- The owner doesn't review code; they approve plans by what they'll see and check results in the app.
  Done = works on screen, tests pass, `/simplify` or `/code-review`, docs current (`CLAUDE.md`).
- **Ideas mid-step (2026-11-29):** the owner mentions them, Claude parks them in `docs/ideas.md` tagged
  with the step they fit; none are built mid-step. Small viewing toggles may ride along with any step as
  housekeeping; anything touching shaders or the model goes with a related step or its own. Review the
  ideas list when planning each step.
- Re-approve a reference image only after showing the owner.

### App and controls
- One window (no New Window; closing it quits). Default size 1440×930 points, the shape of the owner's
  screen (1728×1117 points).
- Camera: drag orbit, right/Shift-drag pan, scroll or pinch dolly (scroll "up" = closer, owner
  confirmed), Option-scroll field of view, View → Reset Camera (⌘0), double-click focuses the lens.
- View menu: debug views ⌘1–⌘7 (Shaded, Normals, Steps, Depth, Distance Estimate, Albedo, Motion),
  Denoise ⌘D. File: Open, Save, Save As, Render Final Image… (⌘R). Presets menu.
- Inspector: SwiftUI `.inspector` on the right, open at launch. Colours are edited with a swatch and
  HSB sliders (one drag = one undo step), not the system colour picker.

### Model, files, undo
- `SceneModel` = camera + fractal + lighting + material + lens + post. **Undo covers everything but the
  camera** (orbiting shouldn't bury shape edits). One step = one drag, typed value, click, Reset,
  preset or Open.
- **Viewing choices** live in `AppState`, not saved or undone: debug view, samples target (default
  1024), Denoise (on), HDR highlights (on), final-render settings.
- Files: JSON with `format` + `version` 1. Missing fields keep defaults (no version bump for new
  settings); everything loaded is clamped. PNG and HEIC renders carry the scene as XMP and File → Open
  reads them. No unsaved-changes prompt: undo covers an accidental Open.
- 13 built-in presets (`Foldscape/Presets/`), the user's in `~/Library/Application Support/Foldscape/Presets/`.

### Renderer
- Progressive path tracer: matte surfaces, next event estimation to a sun with a size, sky, bounces
  (uniform, max 8). Linear light throughout; random numbers from pixel + sample index only, so offscreen
  renders repeat exactly.
- Window: 16-bit float, extended linear sRGB; offscreen and 8-bit PNG: sRGB, encoded by the GPU.
- Preview at ½ resolution while changing, full after 0.15 s still; one frame in flight.
- **Denoiser:** MetalFX in preview; on the still picture it fades to raw by 128 samples (owner chose
  this over always-denoised, 2026-11-28). Final renders use no denoiser (they start at 128 samples).
- Post and HDR headroom never restart the picture. HDR stretch capped at 4× (owner agreed 2026-11-28).
- **Function constants:** only with a measured speed reason (`CLAUDE.md`). Four today: iterations,
  plane count, folds repeat, extended stack. 126 pipelines built at launch, others on first use, ≤ 504.
  Bounces, debug views, guides, lens, post, base shape and its morph: uniforms (each measured, see step
  notes; the morph check costs megastructure-style scenes ~4 %, accepted).
- `maxSteps` (256) and `maxBounceSteps` (160) are plain shader constants. If one becomes adjustable,
  measure before making it a function constant.

### Formula and look
- **One formula (owner agreed 2026-11-29):** the KIFS fold stack. The folded megastructure is options on
  it (base shapes, scale 1, rotation step, Fold twice), not a second formula, so the mixer can morph
  between both kinds. Testing the formula boundary waits for a truly different formula (Mandelbulb /
  Mandelbox).
- Default scene = the reference shader's shape, camera (distance 2.3, yaw −126°, pitch 24°, fov 42°) and
  light; its Shaded reference image has been unchanged since step 7.
- Colour: trap banding, then **strongest fold plane wins** (owner chose from renders 2026-11-28), then a
  top colour on up-facing surfaces.
- Lens: focus and aperture relative to the camera's distance (owner agreed 2026-11-28).
- Grade as lift / gamma / gain, not a point-curve editor (owner chose, step 9).
- Final-render formats (owner agreed): PNG, PNG 16-bit, HDR HEIC (gain map), OpenEXR.

### Plan
- **Step 12 (owner agreed 2026-11-29):** blending on the CPU into one ordinary `SceneModel`; the renderer
  never sees the mixer or timeline. 12a an **A↔B crossfader** (not several channels: averaging many
  fractals tends to mush), 12b base-shape morph (owner asked; straight distance blend, no easing, owner
  chose from renders; a kept morph is saved in the file, owner chose 2026-11-29), 12c window layout
  (owner agreed 2026-11-29: tabs Shape / Look / Camera, viewing choices in the toolbar, mixer and later
  timeline in a strip under the picture; Xcode-style inspector look), 12d timeline (keys = whole scene incl.
  camera, saved and undoable; current time a viewing choice; per-key easing, owner agreed 2026-11-29). Mixer and timeline are saved beside
  `scene` in the file; presets stay single scenes. Blending rules: `docs/plan.md`, step 12.
- Step 13 video export: AVFoundation plus a PNG-sequence option, no ffmpeg.
- MetalFX for faster camera moves is parked in `docs/ideas.md` (owner asked).

## Owner's direction (2026-11-28)

- Drawn to **designed, symmetric, architectural** shapes as much as organic ones: wanted "all of" the
  folded-megastructure shader and liked Jos Leys's polyhedral KIFS gallery. Our fold stack is Leys's
  original KIFS algorithm, so his gallery is reachable without new features. Weigh this when choosing
  what follows the planned steps. The rest of the megastructure (shape editor, tunnel, endless
  repetition, fold-following textures) is in `docs/ideas.md`.

## Open questions

- 12d direction agreed (details in `docs/plan.md` 12d): one lane of whole-scene keys; per-key easing
  shown by key shape (diamond steady, hourglass ease in/out, circle hold); time ruler in seconds with
  draggable keys. Still open: does the camera also need a smooth path through keys (decide on a test
  clip)? Camera/Scene two-lane split is a possible later sub-step, not part of 12d's first cut.

## Known limits

- The quit question during a final render doesn't close with Escape (Return keeps rendering); left as is.
- `AppState` starts a final render through a closure from `MetalViewport` (see `docs/architecture.md`).

## Machine setup

- `xcode-select` points at `/Applications/Xcode.app` (Xcode 27.2, checked 2026-11-29). Metal Toolchain
  downloaded (`xcodebuild -downloadComponent MetalToolchain`).
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
