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

## 11 — Symmetry and a second formula
Before the mixer, because the mixer morphs between shapes and needs to know what a shape is
(owner agreed, 2026-11-29).
- **11a Symmetry picker:** choose tetrahedral, octahedral or icosahedral symmetry and the fold
  planes are filled in (Wythoff triangle); vertex / edge / face places the centre. Uses the
  existing fold stack only. Test whether icosahedral planes need repeating within an iteration
  (`docs/ideas.md`). A few presets from Jos Leys's gallery.
- **11b Formula choice:** a second formula beside KIFS, the folded megastructure's core: a base
  shape at the end of the fold stack (bevelled slab, ring, cylinder, not only a box), scale
  exactly 1 with its own bounding radius, and a rotation that grows with each iteration. Own
  inspector settings, a preset or two. Older files open as KIFS.
- **Done means:** only `distanceEstimate()` (and its colour output) knows which formula is in use;
  marcher, lighting, lens and post are untouched. The formula choice's effect on pipelines is
  measured and decided (function constant or uniform) before it's built. Shaded reference image
  unchanged for the default scene.
- **Housekeeping, in the same step:** ask before quitting while a final render runs (left from the
  step 10 review); trim `docs/architecture.md` back towards one page, moving per-step detail into
  the step notes.

## 12 — Mixer and animation
- Mixer channels: weighted transform groups for morphing between shapes (of either formula, as
  step 11 defines a shape).
- Then timeline and keyframes.

## 13 — Video export
- Render an animation frame by frame with the step 10 final renderer, at a chosen quality.
- Encode with AVFoundation (H.264, HEVC or ProRes, hardware encoders, no ffmpeg), plus a
  PNG-sequence option for encoding elsewhere.
- Progress display, cancel and resume (long renders take hours). A fixed noise pattern per frame
  so grain doesn't flicker. A quick preview-quality mode.
