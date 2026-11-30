# State

Updated: 2026-11-29
Current step: **11b — Megastructure options** (done: tests pass, reviewed, merged 2026-11-29; checked on
screen by Claude; the owner checked it in the app 2026-11-29 and it looks good). Step 11 is complete.
Next step: **12 — Mixer and animation** (`docs/plan.md`), in a fresh session from `main`.
Step 11b's note is `docs/steps/11b-megastructure.md`.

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
  View → Reset Camera (⌘0), double-click to focus the lens (step 8). Details in `docs/steps/01a-camera.md`.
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
  - Shaded view was the reference preview's lighting (soft shadows, AO); replaced by the path tracer in step 5.
    Grade, vignette, grain arrived in step 9; haze/fog belongs with future sky settings.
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
- **Step 5** (details in `docs/steps/05-path-tracing.md`):
  - Accumulation in `rgba32Float`, present pass tone maps after averaging. Restart on any change to scene,
    debug view or size; stop at the samples target (viewing choice, default 1024, not saved or undone).
  - Path tracer = port of `kifs_pt_bufferA.glsl`: Lambertian, next event estimation to a sun cone, sky,
    cosine bounces. `Lighting` and `Material` in the model (saved, undoable). Undo covers everything but the camera.
  - Bounces: uniform with a fixed max of 8 (function constant measured ~1% faster). Debug views stay in the
    main kernel (~0.5%). Still 126 pipelines.
  - Preview: ½ resolution per axis while changing, full after 0.15 s still; debug views skip it. One frame in flight.
  - Random numbers from pixel + sample index only: offscreen renders repeat exactly. Shaded reference = 256
    samples, re-approved by the owner 2026-11-28. Furnace tests in `FurnaceTests`.
  - `FrameUniforms.time` removed (replaced by the sample index).
- **Step 6** (details in `docs/steps/06-denoiser.md`):
  - MetalFX `MTLFXTemporalDenoisedScaler`, all seven inputs required; specular albedo 0 and
    roughness 1 constant (matte). Guide images from the first hit in the main kernel, behind a
    uniform (cost not measurable), formula-independent (`Shaders/Guides.h`).
  - Preview: fresh one-sample frames (per-frame random offset, Halton jitter) denoised ½ → full size.
    Still: full-size denoiser on the running sum, faded to raw by 1 − log₂(samples)/7 (raw from 128;
    owner chose this over always-denoised, 2026-11-28).
  - Last frame's camera kept in `ViewportRenderer` for motion. Preview history wiped when anything
    but the camera changes (measured: keeping it helps only brightness drags).
  - Denoise is a viewing choice (Render section, View → Denoise ⌘D), on by default, not saved or
    undone; toggling restarts the picture. Debug views never denoised. Albedo ⌘6, Motion ⌘7 debug views.
  - Tests stay on the raw image; no stored denoised image (MetalFX may change with macOS).
- **Step 7** (details in `docs/steps/07-materials.md`):
  - Three colour layers: trap banding (dark → light), one colour per fold plane laid over it by
    Fold colour (keeping the banding's light and dark), top colour on up-facing surfaces.
  - Fold history comes out of `DistanceEstimate.h` as generic palette weights (`colourSources()`);
    the path tracer and guide images don't know what a fold plane is. Iteration i counts falloff^i.
  - **Strongest plane wins** (owner chose from comparison renders, 2026-11-28): average was muddy,
    last-fold ≈ strongest with late folds weighted. Fold detail 0…1 → falloff ½…2.
  - Defaults: earthy palette, Fold colour 0.8, Fold detail 0.1 (big patches). Older files open with
    these (no version bump). Coral, Lichen, Cathedral presets have their own palettes.
  - Colour editing: swatch → popover with hue/saturation/brightness sliders in screen (sRGB) values,
    so a drag or typed value is one undo step. Not the system colour picker (no drag start/end).
  - No new function constant: fold colours cost ~2% (default) / <1% (20 iterations, 7 planes).
    Still 126 pipelines. Shaded reference re-approved 2026-11-28.
- **Step 8** (details in `docs/steps/08-lens.md`):
  - `Lens` in the scene (saved, undoable): focus = multiple of the camera's distance to its target
    (1 keeps the target sharp), aperture = lens radius ÷ focus distance, shown as %. Owner agreed the
    relative form over a fixed distance (2026-11-28). Older files open with aperture 0.
  - Thin lens in `Shaders/CameraRay.h`. Aperture 0 draws no lens random numbers: the picture and the
    reference images are unchanged.
  - Shaded view takes a lens sample from sample 0, so the denoiser's guides blur like the colour (centre
    guides made the still denoiser re-sharpen the blur). Debug views always use the lens centre.
  - Double-click = focus on the surface under the cursor (one undo step, never orbits); sky does nothing.
    Measured by one pixel of the main kernel's internal `focusProbe` mode: no extra pipelines.
  - No function constant: pinhole 44 ms/sample (unchanged), wide aperture ~50 ms (incoherent rays).
    Still 126 pipelines. Aperture slider 0–2 %, box up to 50 %.
- **Step 9** (details in `docs/steps/09-post.md`, formulas in `docs/math.md` "Post"):
  - `Post` in the scene (saved, undoable): exposure (stops, default +0.14 = ×1.1), tone map (ACES
    default, AgX, Filmic, Reinhard, None), vignette, grain, chromatic aberration, `Grade` (lift /
    gamma / gain, All + per channel; owner chose this over a point-curve editor). Defaults = the
    old picture; Shaded reference unchanged. Older files open with the defaults (no version bump).
  - Post (and HDR headroom) never restart the picture: `ViewportRenderer` keeps them out of the
    restart comparison and re-runs only the present pass (`presentAgain`) once refining stops.
  - Order: denoised blend → chromatic aberration → exposure → vignette → tone curve → grade → grain → HDR.
    Grain seeded by pixel position only (offscreen renders repeat).
  - **HDR (owner agreed, 2026-11-28):** Render → HDR highlights, a viewing choice (not saved/undone),
    on by default. Window = 16-bit float, tagged extended linear sRGB (no visible colour change,
    measured). Linear 0.5…1 stretched to the screen's headroom, capped at 4×. Offscreen stays 8-bit sRGB.
  - The denoiser's exposure texture follows the post exposure.
  - No function constant: present pass ~0.2 ms. Still 126 pipelines.
- **Step 10** (details in `docs/steps/10-final-render.md`):
  - File → Render Final Image… (⌘R, also in the Render section): size (window ×1–4, HD, 4K, 8K, custom
    ≤ 16384, too big shrinks keeping the shape), samples 128–16384, format. Settings kept while the app
    runs, not saved or undone.
  - `FinalRender`: frozen scene, 512² tiles, GPU jobs of ~60 ms (re-measured), sample-major so Stop & Save
    keeps an even picture. Tiles give bit-identical results (`FrameUniforms.tileOrigin`). No denoiser
    (samples start at 128, where the window is raw too): a PNG equals the window's picture exactly.
  - The window stays usable: the render pauses while the window previews (and is still drawing); the
    window stops at 128 samples during a render. Mac kept awake, Dock progress bar, notification.
  - Formats (owner agreed): PNG, PNG 16-bit, HDR HEIC (our picture as the base + ISO gain map, headroom
    4, quality 0.95), OpenEXR (light before the tone curve; scene in `name.exr.json`). PNG and HEIC
    carry the scene as XMP; File → Open reads them (no current file afterwards).
  - Grain size = max(1, height ÷ 1800) pixels, smoothly blended, same strength: the window unchanged.
  - A failed save keeps the render and offers Save as PNG 16-bit.
  - No function constants. Still 126 pipelines. MetalFX for camera moves parked in `ideas.md` (owner asked).
  - Not done (review, skipped): `AppState` starts the render through a closure from `MetalViewport` (noted in architecture.md as the one exception).
- **Step 11a** (details in `docs/steps/11a-symmetry.md`, maths in `docs/math.md` "Symmetry"):
  - Symmetry menu in Fold Planes: tetrahedral / octahedral / icosahedral × vertex / edge / face / truncated.
    Fills planes, fold passes and the centre's direction (keeps its length, scale and transforms). One undo
    step. Not saved: the label is worked out from the planes ("Custom" otherwise).
  - `Fractal.foldPasses` (1–5, saved, older files 1): repeat the folds until a pass mirrors nothing.
    Icosahedral needs 5 (measured: 1 pass draws fragments).
  - **Third function constant `foldsRepeat`** (passes > 1): an unused repeat loop cost 6–19% on ordinary
    shapes. Launch still builds 126; repeat pipelines (21 per plane count, 252 at most) are built on first use.
  - Octahedral = the default six planes; tetrahedral = Sierpinski's three + three sort planes; icosahedral =
    the three Wythoff mirrors with 5 passes.
  - Presets: Sierpinski Octahedron, Fractal Dodecahedron, Sierpinski Icosahedron, Fractal Football (12 in all).
  - Final render: close button disabled while running; Quit asks (Keep Rendering / Save What's Done and
    Quit / Quit Without Saving). Escape doesn't dismiss that question (Return keeps rendering); left as is.
- **Step 11b** (details in `docs/steps/11b-megastructure.md`, maths in `docs/math.md` "Base shapes", "The bounding ball"):
  - `BaseShape` (box, bevelled box, cylinder, ring, slab; size, thickness, rounding/bevel; a cylinder cut
    along x/y/z) in its own inspector section; Shape size moved there. Older files' `shapeSize` → box size.
  - Scale range 1–3. Bounding radius: step 4's formula from 1.1 up (unchanged), a backward bound below
    (ρ + n·T at 1). GPU-tested per shape.
  - Rotation step (pre-rotation + i × step, 20 matrices built on the CPU) and Fold twice with a shift between
    (owner added it, 2026-11-29, so the preset is the real megastructure).
  - **Fourth function constant `extendedStack`** (owner agreed): left in, the options cost the default scene
    25% (15.3 → 19.3 ms); off it's 15.4. On when any option is used; those pipelines build on first use (≤ 504).
  - Megastructure preset = the reference's `fractal_position()` exactly (x/z swapped to match our rotation
    order), 4 rounds, its slab, seen from outside. 13 built-in presets.
  - Base shape morphing is planned for step 12 (blend two `baseShapeDistance()` results; owner asked).
  - `docs/architecture.md` trimmed to one page; detail lives in the step notes.
- **Function-constant rule (2026-11-27):** combinations multiply (21 → 126 in step 4), so a new
  function constant needs a measured speed reason; otherwise a uniform with a fixed maximum loop.
  Pipelines are built on demand plus likely neighbours, not all at launch, once there are hundreds. In `CLAUDE.md`.
- **Denoiser promoted (2026-11-28):** MetalFX denoiser is step 6, right after path tracing; later steps renumbered
  (materials 7, lens 8, post 9, final render 10, mixer 11, video 12).
- **Plan order (2026-11-29, owner agreed):** a new step 11, symmetry and megastructure options, comes before
  the mixer, so the mixer is designed once the fold stack can make both kinds of shape. Mixer and animation is
  now 12, video export 13. Two sessions: 11a symmetry picker (+ confirm before quitting during a final render),
  11b megastructure options (+ trimming `docs/architecture.md`). Both done.
- **One formula (2026-11-29, owner agreed):** the folded megastructure's map is our fold stack (rotate,
  abs-fold on x/y/z, shift) with scale 1, a rotation that grows each round and a different end shape, so
  these are options on the fold stack, not a second formula: no duplicated inspector or file format, and the
  mixer can morph between KIFS and megastructure. Testing the formula boundary waits for a truly different
  formula (Mandelbulb / Mandelbox). First base shapes: box, bevelled box, cylinder, ring, slab, with
  bevel/rounding and a cylinder cut. A full shape editor is parked in `docs/ideas.md`.
- **Video export** is planned as step 13 (AVFoundation, plus a PNG-sequence option; no ffmpeg).
- **Camera math** is documented in `docs/math.md`, "The camera".
- **Colour:** shading is in linear light; the drawable is sRGB, so the GPU encodes on write.
- **Default window 1440×930 points**, the shape of the owner's screen (1728×1117 points).
- **Trying a change:** Claude builds, then gives the owner a one-line `open …/Foldscape.app` command to run, not "open Xcode and press ⌘R".

## Owner's direction (discussion session 2026-11-28)

- The owner is drawn to **designed, symmetric, architectural** shapes as much as organic ones: wants "all of"
  the folded-megastructure shader and liked Jos Leys's polyhedral KIFS gallery. Weigh this when choosing
  what follows the planned steps.
- From that discussion, now **step 11**: symmetry picker (with repeated folds and Jos Leys gallery presets) and
  the folded megastructure's core as fold-stack options (base shapes, scale 1, rotation step). Still parked in
  `docs/ideas.md`: shape editor, endless repetition, fold-following textures, fly-through tunnel, keyframed
  folds, Mandelbulb family, hybrid formulas. Sources in `docs/references.md`; shader in `reference/shadertoy/folded_megastructure_*.glsl`.
- Our fold stack is exactly Leys's original KIFS algorithm (reflect, rotate, scale about centre), so his
  gallery should be reachable without new features.

- **Ideas while a step is under way (2026-11-29, owner agreed):** the owner mentions them, Claude parks them in
  `docs/ideas.md` tagged with the step they fit; none are built mid-step. Small viewing toggles can ride along
  with any step as housekeeping; anything touching shaders or the model goes with a related step or its own.
  Review the ideas list when planning each step.

## Open questions

- None.

## Notes

- The step 0 code was reviewed along with step 1a (`/code-review` on the 1a branch).
- `xcodebuild test` waits while a copy of the same build is running: quit the app (or check
  `pgrep -fl MacOS/Foldscape`) before testing.
- Background computer-use can't pick a file in an Open panel (another process); that one step needs
  full-screen control. Saving works by typing a plain name and expanding the panel first.
- ⌘1–⌘5 and the View-menu checkmark can't be driven by Claude's automation; the owner checked them by hand
  (2026-11-27) and they work.
- Re-approve the Shaded reference image only after showing the owner. Steps 9–11b left it unchanged.
- Timing a shader change: a throwaway test run alone with `-only-testing:FoldscapeTests/Suite/test()` (the
  parentheses matter for Swift Testing); alternate builds of the old and new shader (step 11a note). For the
  old build, a detached worktree of `main` in the scratchpad with its own derived-data folder (step 11b note).
- Never put a failing-prone `#expect` inside a per-pixel loop: thousands of recorded issues each get
  symbolicated and the test run looks hung for minutes. Count mismatches and expect once.
- The furnace and reference tests check the raw (undenoised) image; offscreen renders never denoise.
- Measuring the denoiser: warm it up first (it compiles in the background for its first frames), and
  remember its output is scaled by `preExposure` (step 6 note, "Gotchas").
- Temporary measurements: put timing code in a throwaway test file, and back up any shader file before a
  temporary edit (copy to the scratchpad, restore from there). Never `git checkout` a file with uncommitted work.
- `maxSteps` (256) and `maxBounceSteps` (160) are plain shader constants. If one becomes user-adjustable, measure before making it a function constant (CLAUDE.md rule).
- The View menu's Show/Hide Inspector comes from SwiftUI's `InspectorCommands`; its shortcut (probably ⌃⌘I)
  wasn't visible to Claude's tools.
- Driving the app with Claude's tools: launch with `open -g`, focus boxes with `app_focus`. Details in the step 3 note.
- Shift/right-drag pan, Option-scroll and pinch can't be driven by Claude's automation; the owner checked
  them by hand (2026-11-27) and they work.
- Opening the project in the Xcode app doesn't change the hand-made project file (checked 2026-11-27).

## Machine setup notes

- `xcode-select` points at `/Applications/Xcode.app` (Xcode 27.2).
- Metal Toolchain downloaded (`xcodebuild -downloadComponent MetalToolchain`).
- The Claude app has Screen Recording permission, so Claude can screenshot and resize the app window to check visuals.
- Computer use: the owner allowed it for step 9 (background control of Foldscape). Ask again each new session
  before relying on screenshots. Screenshots can't show HDR brightness; the owner checks that by eye.
- Background computer-use can drag, scroll, use menus and focus/type into inspector boxes in Foldscape (bundle `local.foldscape.Foldscape`). Launch the built app from `build/Build/Products/Debug/Foldscape.app`.
