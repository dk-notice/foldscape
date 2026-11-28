# State

Updated: 2026-11-27
Current step: **4 — Editable fold stack** (done: checked by screenshot, tests pass, reviewed, merged).
Next step: **5 — Progressive path tracing** (accumulation, Lambertian surfaces, next event estimation
toward a sun with an angular size, sky light, bounces, preview vs refine, furnace test). Details in
`docs/plan.md`; step 4's note is `docs/steps/04-fold-stack.md`.

## Decided

- Name: Foldscape (working name).
- Native macOS app: SwiftUI + Metal, Apple Silicon.
- **Minimum macOS 26.** Every Apple Silicon Mac can run it, and it unlocks shader logging and the MetalFX
  denoiser. We use the classic Metal API, not Metal 4.
- **Xcode project with synchronized folders**, hand-made, no generator tool. Shared scheme `Foldscape`.
- **One test target, `FoldscapeTests`, using Swift Testing**, hosted in the app so tests can use the GPU.
- **Git:** `main` plus one branch per step, merged when the step is done. Remote: private GitHub repo
  https://github.com/dk-notice/foldscape (`origin`).
- Code lives in `Foldscape/{Model,Renderer,Shaders,UI}`; the repo root holds the project, docs and reference.
- Swift 6 with main-actor isolation by default (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`).
- Bundle ID `local.foldscape.Foldscape`, signed to run locally (no developer account).
- UI: SwiftUI, including the inspector panels (not Dear ImGui).
- First formula family: KIFS. Mandelbox and pseudo-Kleinian later.
- Rendering target: progressive path tracer with next event estimation, a sun with an angular size,
  a sky, thin-lens depth of field, and a post stack.
- Build step by step. Readable code and usable docs matter more than speed.
- **Working rules (revised 2026-11-27):** the owner doesn't review code; they approve plans by what
  they'll see, and check results in the app. A step is done when it works on screen (screenshot), tests pass,
  it has had `/simplify` or `/code-review`, and docs are current. Docs are written for future sessions.
  Glossary dropped. Licensing rules dropped (private project, not shared or sold). Details in `CLAUDE.md`.
- A 2D Fractint-style app is a separate project for later.
- **1a visibility:** a live camera readout plus a debug sky (grid, horizon, sun), not 1a+1b together.
  The grid sky was replaced in step 2 by the reference shader's soft sky.
- **Camera controls:** drag orbit, right/Shift-drag pan, scroll or pinch dolly, Option-scroll field of view,
  View → Reset Camera (⌘0). Double-click is kept free for focus in step 8 (lens). Details in `docs/steps/01a-camera.md`.
- One window for now (New Window removed; closing it quits the app).
- Scroll/swipe "up" dollies closer (owner confirmed it feels right).
- **1b marcher** (details in `docs/steps/01b-sphere.md`): the formula lives only in
  `Shaders/DistanceEstimate.h` (`distanceEstimate()` + `boundingRadius`); rays are clipped to the bounding
  ball instead of a max distance; hit tolerance is one pixel's width; 256 max steps, running out counts as a
  hit; tetrahedron normals; simple sun + sky-fill lighting.
- **1c debug views** (details in `docs/steps/01c-debug-views.md`): Shaded, Normals, Steps, Depth, Distance
  Estimate on View → ⌘1–⌘5, with a key overlay bottom-left. The choice is a plain uniform
  (`FrameUniforms.debugView`), not a function constant, because it changes no loop. It lives in `AppState`, not the
  model (not saved, not undone). Camera inside the shape is detected (`MarchEnd::startedInside`) and shown dark red.
- **Plan order (2026-11-27):** First KIFS is now step 2, scene model + inspector is step 3, so the marcher meets
  a real fractal sooner. Step 3's model includes the fractal settings from step 2.
- **Step 2** (details in `docs/steps/02-first-kifs.md`):
  - Formula: the reference shader's Menger-style KIFS, no time drift; `orbitTrap()` beside
    `distanceEstimate()`; bounding radius 1.8 (measured). Checked first against the textbook Menger sponge.
  - Iteration count is a function constant, one cached pipeline per count; `Fractal` model (iterations
    only, default 11, range 0–20); temporary Fractal menu ⌘[ / ⌘] until the step 3 inspector.
  - Default camera = the reference's opening view (distance 2.3, yaw −126°, pitch 24°, fov 42°).
  - Shaded view = the reference's lighting: low warm sun with Quílez soft shadows, sky fill, ground bounce,
    AO, trap-based sandstone colour, fixed ACES tone map. Haze, grade, vignette, grain wait for step 9 (post stack).
  - Shadow start/min step and AO spacing scale with pixel size / camera distance, so they work at any zoom.
  - `Renderer` (snapshot → image, window or offscreen) and `ViewportRenderer` (the window's delegate).
  - Reference images: Normals and Shaded, 400×300, in `FoldscapeTests/ReferenceImages/`. Failures write the
    render and a difference image to the temp folder (`$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages`).
    Re-approve by copying `<name>-actual.png` from there over the stored PNG (see step 2 note).
- **Step 3** (details in `docs/steps/03-scene-model.md`):
  - `SceneModel` = camera + fractal; renderer gets one snapshot per frame. Fractal scale, centre and two
    rotations (degrees) go to the GPU as `FractalUniforms`; iterations stay a function constant.
  - Bounding radius `max(1.8, 1.03·|centre|)`, computed in `DistanceEstimate.h`.
  - Inspector: SwiftUI `.inspector` panel on the right, open at launch, toggled from the toolbar or
    View menu. Two-line rows (label + number box, full-width slider). Ranges in the step 3 note.
  - **Undo covers the fractal only** (owner agreed 2026-11-27); camera edits and mouse moves aren't
    undoable. One step = one drag / typed value / stepper click / Reset. Lives in `AppState`.
  - Camera readout overlay and the Fractal menu removed (owner agreed); the inspector shows the values.
  - All iteration pipelines are built in the background at launch.
  - **Tests never touch the source folder** (~/Documents is guarded; ad-hoc signing makes every build a
    "new app", so macOS asked for folder access after each build). Owner confirmed the prompts stopped.
- **Step 4** (details in `docs/steps/04-fold-stack.md`):
  - Fold stack: pre-transform → 2–7 fold planes → post-transform → scale about centre; final box of
    `shapeSize`. Defaults reproduce step 3's shape (reference images unchanged).
  - Plane count is a function constant (126 pipelines with iterations), built in the background,
    current plane count first. Rotations go to the GPU as 3×3 matrices.
  - Bounding radius `max(1.8·size, 1.03·(|c| + T·s/(s−1)))`, T = total shift length; GPU-tested
    (`BoundingBallTests`).
  - Planes edited as azimuth/elevation (camera convention), stored as unit vectors. Add Plane faces (−1, 1, 1).
  - Files: plain `.json` with `format` + `version` (1); missing fields keep defaults; everything clamped
    on load. Standard Open/Save panels, single window, no unsaved-changes prompt (undo covers Open).
  - Presets: 8 built-in (`Foldscape/Presets/*.preset.json`, shipped in the app) and the user's in
    `~/Library/Application Support/Foldscape/Presets/`.
  - Opening a file or choosing a preset = one undo step for shape + current file; camera not undone.
- **Function-constant rule (2026-11-27):** combinations multiply (21 → 126 in step 4), so a new
  function constant needs a measured speed reason; otherwise a uniform with a fixed maximum loop.
  Pipelines are built on demand plus likely neighbours, not all at launch, once there are hundreds. In `CLAUDE.md`.
- **Denoiser promoted (2026-11-28):** MetalFX denoiser is step 6, right after path tracing; later steps renumbered
  (materials 7, lens 8, post 9, final render 10, mixer 11, video 12).
- **Video export** is planned as step 12 (AVFoundation, plus a PNG-sequence option; no ffmpeg).
- **Camera math** is documented in `docs/math.md`, "The camera".
- **Colour:** shading is in linear light; the drawable is sRGB, so the GPU encodes on write.
- **Default window 1440×930 points**, the shape of the owner's screen (1728×1117 points).
- **Trying a change:** Claude builds, then gives the owner a one-line `open …/Foldscape.app` command to run, not "open Xcode and press ⌘R".

## Open questions

- None.

## Notes

- The step 0 code was reviewed along with step 1a (`/code-review` on the 1a branch).
- Step 5: new scene settings (lights, samples) need tolerant decoding (`decodeIfPresent` with defaults)
  and a `clamped()`, like the step 4 model structs, so step 4 files keep opening.
- `xcodebuild test` waits while a copy of the same build is running: quit the app (or check
  `pgrep -fl MacOS/Foldscape`) before testing.
- Background computer-use can't pick a file in an Open panel (another process); that one step needs
  full-screen control. Saving works by typing a plain name and expanding the panel first.
- ⌘1–⌘5 and the View-menu checkmark can't be driven by Claude's automation; the owner checked them by hand
  (2026-11-27) and they work.
- If the path tracer (step 5) shares the main kernel, check whether the debug-view branch costs registers;
  if so, make the debug view a function constant.
- `maxSteps` and `maxShadowSteps` are plain shader constants. If one becomes user-adjustable, make it a function constant (CLAUDE.md rule).
- The View menu's Show/Hide Inspector comes from SwiftUI's `InspectorCommands`; its shortcut (probably ⌃⌘I)
  wasn't visible to Claude's tools.
- Driving the app with Claude's tools: launch with `open -g`, focus boxes with `app_focus`. Details in the step 3 note.
- Step 5: the Shaded reference image will need re-approving when the look changes (also steps 7 and 9).
- The default view is dark-ish (low sun, backlit, the bumpy surface shades itself); the owner checked step 2 in the app (2026-11-27) and is happy with it.
- `FrameUniforms.time` is unused since the gradient went; kept for later animation. Remove it if still unused at step 5.
- Shift/right-drag pan, Option-scroll and pinch can't be driven by Claude's automation; the owner checked
  them by hand (2026-11-27) and they work.
- Opening the project in the Xcode app doesn't change the hand-made project file (checked 2026-11-27).

## Machine setup notes

- `xcode-select` points at `/Applications/Xcode.app` (Xcode 27.2).
- Metal Toolchain downloaded (`xcodebuild -downloadComponent MetalToolchain`).
- The Claude app has Screen Recording permission, so Claude can screenshot and resize the app window to check visuals.
- Background computer-use can drag, scroll, use menus and focus/type into inspector boxes in Foldscape (bundle `local.foldscape.Foldscape`). Launch the built app from `build/Build/Products/Debug/Foldscape.app`.
