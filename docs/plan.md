# Build plan

Each step ends with something visible on screen, committed, with a step note in `docs/steps/`.
Steps 0–4 are foundation. They look boring and matter most.

**Status:** steps 0–11 are done (each has a note in `docs/steps/`). Next: step 12.

## 0 — Skeleton (done)
- Xcode project, SwiftUI app, an `MTKView` wrapped for SwiftUI, a render loop drawing a gradient.
- Folders: `Model/`, `Renderer/`, `Shaders/`, `UI/`, `docs/`, test target.
- `Shaders/SharedTypes.h` and the bridging header in place, with one shared struct actually used.
- Create `docs/architecture.md`.

**Done when:** the window shows a gradient that resizes correctly.

## 1 — Ray-march a sphere (done)
- 1a: Orbit camera in the model (position, target, field of view). Mouse orbit, pan, scroll to dolly.
- 1b: Compute kernel that ray-marches a sphere's distance function and shades by normal.
- 1c: Debug views: normals, step count, depth.

**Done when:** you can fly around a lit sphere, switch debug views, and the camera math is documented.

## 2 — First KIFS (done)
- `distanceEstimate()` with fixed Menger-style folds (see `reference/shadertoy/`).
- Pixel-cone hit threshold (already in from 1b). Simple direct light with soft shadows.
- Iteration count as a function constant.
- First reference-image test.

**Done when:** a crisp Menger-like fractal renders interactively, and the reference test passes.

(Swapped with the scene model on 2026-11-27: the renderer is where the risk is, and a real fractal
tests the marcher and the 1c debug views far better than a sphere.)

## 3 — Scene model and inspector (done)
- The full model struct (camera plus the step 2 fractal settings, ready to grow), immutable snapshot per frame.
- SwiftUI inspector editing camera and fractal values. Undo/redo.
- Unit tests: `Codable` round-trip, undo.

**Done when:** editing a value in the inspector changes the picture, and undo restores it.

## 4 — Editable fold stack (done)
- Fold planes (2–7), pre-transform and post-transform (rotate, translate), iterative scale, final shape size.
- Inspector UI for all of them. Presets. Save/load JSON.

**Done when:** you can discover new shapes by editing planes and reopen them from a saved file.
At this point Foldscape is a real exploration tool.

## 5 — Progressive path tracing (done)
- Accumulation buffer, reset on any snapshot change, sample counter in the UI.
- Lambertian surfaces, next event estimation toward a sun with an angular size, sky light, bounces.
- Interactive preview mode (low res, 1 sample) vs refine mode.
- Furnace test.

## 6 — Denoiser (done)
- MetalFX denoiser (macOS 26) on the path-traced image, so moving and the first seconds after a
  change look clean instead of grainy. The tracer also writes the guide images it needs (depth,
  normal, albedo, motion).
- A switch to compare denoised and raw. The furnace and reference tests keep checking the raw image.

(Promoted from `docs/ideas.md` on 2026-11-28.)

## 7 — Materials (done)
- One colour per fold plane, driven by fold history. Orbit-trap and slope (normal direction) colour sources.

## 8 — Lens (done)
- Thin-lens depth of field. Double-click to set focus distance.

## 9 — Post stack (done)
- Exposure, tone mapping (Reinhard, ACES, others), RGB curves, grain, vignette, chromatic aberration.
  (Built with a lift / gamma / gain grade instead of RGB curves; owner's choice.)
- Post changes only re-present the picture: no restart, no lost samples.
- HDR on screen (EDR): highlights brighter than white on a screen that can show them.

## 10 — Final render (done)
- Offscreen, tiled, high resolution. PNG with the scene JSON embedded (iTXt chunk).
- Also 16-bit PNG or OpenEXR (Image I/O, no extra tools), so HDR highlights can be kept.
  (Built with HDR HEIC too; the scene is stored as XMP, which in a PNG is an iTXt chunk.)

## 11 — Symmetry and megastructure options (done)
Before the mixer, so it is designed once the fold stack can make both kinds of shape. **One formula:**
the folded megastructure became options on the fold stack, not a second formula (`state.md`).
- **11a Symmetry picker** (`docs/steps/11a-symmetry.md`): tetrahedral / octahedral / icosahedral planes,
  fold passes, Jos Leys gallery presets, a question before quitting during a final render.
- **11b Megastructure options** (`docs/steps/11b-megastructure.md`): base shapes with rounding and a
  cut, scale down to 1, rotation step, Fold twice, the Megastructure preset.

## 12 — Mixer and animation
- Mixer channels: weighted transform groups for morphing between shapes (KIFS and megastructure
  settings alike, as step 11 makes them one fold stack).
- Morphing between base shapes (owner asked, 2026-11-29): blend the two shapes' distances
  (`(1 − t)·d₁ + t·d₂`, still a safe estimate), each measured by `baseShapeDistance()` with its own
  settings; the second shape is only measured while a morph is under way. Bounding radius = the larger
  of the two shapes'; GPU-tested like `BoundingBallTests`.
- Then timeline and keyframes.

**Decide first** (with the owner, before code; then split into sub-steps, e.g. 12a mixer, 12b base
shape morph, 12c timeline):
- What a "mixer channel" / "weighted transform group" means here, in plain words and on screen.
- Where blending happens. Suggested: on the CPU, blending model values into one ordinary `SceneModel`
  each frame, so the renderer, shaders and pipelines are unchanged (only the base-shape morph touches
  `DistanceEstimate.h`).
- Settings that can't be blended: iterations, plane count, fold passes, Fold twice, base shape kind,
  tone map. Switch halfway, require equal, or something else? Some of these are function constants, so
  switching swaps pipelines mid-morph (a first-use pause for repeat / extended ones).
- How to blend angles (degrees, the long way round ±180°?) and plane normals (unit vectors: slerp?).
- Animation and undo: is the timeline part of the scene (saved, undoable)? The camera isn't undoable,
  but an animation needs camera keyframes. Is the current time a viewing choice?
- Playback restarts the picture every frame, so it shows preview quality; full quality is step 13.

## 13 — Video export
- Render an animation frame by frame with the step 10 final renderer, at a chosen quality.
- Encode with AVFoundation (H.264, HEVC or ProRes, hardware encoders, no ffmpeg), plus a
  PNG-sequence option for encoding elsewhere.
- Progress display, cancel and resume (long renders take hours). A quick preview-quality mode.
- Decide: grain already stays fixed (seeded by pixel), and so does the path tracer's noise (random
  numbers from pixel + sample only). Fixed noise can look like a dirty screen when the camera moves;
  varying it per frame flickers. Pick one, by eye, on a test clip.
- Motion blur (parked in `docs/ideas.md`).
