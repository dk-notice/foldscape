# Build plan

Each step ends with something visible on screen, committed, with a step note in `docs/steps/`.
Steps 0–4 are foundation. They look boring and matter most.

## 0 — Skeleton
- Xcode project, SwiftUI app, an `MTKView` wrapped for SwiftUI, a render loop drawing a gradient.
- Folders: `Model/`, `Renderer/`, `Shaders/`, `UI/`, `docs/`, test target.
- `Shaders/SharedTypes.h` and the bridging header in place, with one shared struct actually used.
- Create `docs/architecture.md`.

**Done when:** the window shows a gradient that resizes correctly.

## 1 — Ray-march a sphere
- 1a: Orbit camera in the model (position, target, field of view). Mouse orbit, pan, scroll to dolly.
- 1b: Compute kernel that ray-marches a sphere's distance function and shades by normal.
- 1c: Debug views: normals, step count, depth.

**Done when:** you can fly around a lit sphere, switch debug views, and the camera math is documented.

## 2 — First KIFS
- `distanceEstimate()` with fixed Menger-style folds (see `reference/shadertoy/`).
- Pixel-cone hit threshold (already in from 1b). Simple direct light with soft shadows.
- Iteration count as a function constant.
- First reference-image test.

**Done when:** a crisp Menger-like fractal renders interactively, and the reference test passes.

(Swapped with the scene model on 2026-11-27: the renderer is where the risk is, and a real fractal
tests the marcher and the 1c debug views far better than a sphere.)

## 3 — Scene model and inspector
- The full model struct (camera plus the step 2 fractal settings, ready to grow), immutable snapshot per frame.
- SwiftUI inspector editing camera and fractal values. Undo/redo.
- Unit tests: `Codable` round-trip, undo.

**Done when:** editing a value in the inspector changes the picture, and undo restores it.

## 4 — Editable fold stack
- Fold planes (2–7), pre-transform and post-transform (rotate, translate), iterative scale, final shape size.
- Inspector UI for all of them. Presets. Save/load JSON.

**Done when:** you can discover new shapes by editing planes and reopen them from a saved file.
At this point Foldscape is a real exploration tool.

## 5 — Progressive path tracing
- Accumulation buffer, reset on any snapshot change, sample counter in the UI.
- Lambertian surfaces, next event estimation toward a sun with an angular size, sky light, bounces.
- Interactive preview mode (low res, 1 sample) vs refine mode.
- Furnace test.

## 6 — Denoiser
- MetalFX denoiser (macOS 26) on the path-traced image, so moving and the first seconds after a
  change look clean instead of grainy. The tracer also writes the guide images it needs (depth,
  normal, albedo, motion).
- A switch to compare denoised and raw. The furnace and reference tests keep checking the raw image.

(Promoted from `docs/ideas.md` on 2026-11-28.)

## 7 — Materials
- One colour per fold plane, driven by fold history. Orbit-trap and slope (normal direction) colour sources.

## 8 — Lens
- Thin-lens depth of field. Double-click to set focus distance.

## 9 — Post stack
- Exposure, tone mapping (Reinhard, ACES, others), RGB curves, grain, vignette, chromatic aberration.
- Post changes only re-present the picture: no restart, no lost samples.
- HDR on screen (EDR): highlights brighter than white on a screen that can show them.

## 10 — Final render
- Offscreen, tiled, high resolution. PNG with the scene JSON embedded (iTXt chunk).
- Also 16-bit PNG or OpenEXR (Image I/O, no extra tools), so HDR highlights can be kept.

## 11 — Symmetry and megastructure options
Before the mixer, because the mixer morphs between shapes and should be designed once the fold
stack can make both kinds (owner agreed, 2026-11-29). **One formula:** the folded megastructure is
our fold stack (rotate, abs-fold on x/y/z, shift) with scale 1, a rotation that grows each
round and a different shape at the end, so these become options on the fold stack, not a second
formula. Any shape can then morph into a megastructure and back (step 12). Two sessions:

- **11a Symmetry picker** (done 2026-11-29, `docs/steps/11a-symmetry.md`; needed fold passes and a third function constant):
  - Choose tetrahedral, octahedral or icosahedral symmetry and the fold planes are filled in
    (Wythoff triangle); vertex / edge / face places the centre.
  - Test whether icosahedral planes need repeating within an iteration (`docs/ideas.md`).
  - A few presets from Jos Leys's gallery.
  - Housekeeping: ask before quitting while a final render runs (left from the step 10 review).
- **11b Megastructure options** (done 2026-11-29, `docs/steps/11b-megastructure.md`; needed a fourth function constant; owner added a second fold and shift per iteration):
  - Base shape at the end of the fold stack: box (today's), bevelled box, cylinder, ring (torus),
    slab, with a bevel/rounding amount and one combining tool, a cylinder cut through the shape.
  - Scale exactly 1 (copies instead of shrinking), with its own bounding radius.
  - Rotation step: a rotation that grows with each iteration (angle × i).
  - Second fold: fold through the planes again after a shift between the folds, as the megastructure does.
  - A megastructure-style preset. Older files open unchanged (box, today's scale and no rotation step).
  - Measure first: base shape as a uniform vs a function constant (5 shapes would take 126
    pipelines to 630). Expected: uniform, since every pixel takes the same branch.
  - Housekeeping at the end: trim `docs/architecture.md` back towards one page, moving per-step
    detail into the step notes.
- **Done means:** marcher, lighting, lens and post untouched (only `DistanceEstimate.h` changes in
  the shaders); the default scene's Shaded reference image unchanged; each base shape has a GPU
  test that its bounding radius holds (like `BoundingBallTests`).

## 12 — Mixer and animation
- Mixer channels: weighted transform groups for morphing between shapes (KIFS and megastructure
  settings alike, as step 11 makes them one fold stack).
- Morphing between base shapes (owner asked, 2026-11-29): blend the two shapes' distances
  (`(1 − t)·d₁ + t·d₂`, still a safe estimate), each measured by `baseShapeDistance()` with its own
  settings; the second shape is only measured while a morph is under way. Bounding radius = the larger
  of the two shapes'; GPU-tested like `BoundingBallTests`.
- Then timeline and keyframes.

## 13 — Video export
- Render an animation frame by frame with the step 10 final renderer, at a chosen quality.
- Encode with AVFoundation (H.264, HEVC or ProRes, hardware encoders, no ffmpeg), plus a
  PNG-sequence option for encoding elsewhere.
- Progress display, cancel and resume (long renders take hours). A fixed noise pattern per frame
  so grain doesn't flicker. A quick preview-quality mode.
