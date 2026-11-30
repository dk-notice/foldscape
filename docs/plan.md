# Build plan

Each step ends with something visible on screen, committed, with a step note in `docs/steps/`.
Steps 0–4 are foundation. They look boring and matter most.

**Status:** Part 1 (steps 0–14) is done and tagged `v1.0` (each step has a note in `docs/steps/`).
Part 2 (below, at the end) is being planned with the owner.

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
Decided with the owner 2026-11-29. **Blending is on the CPU:** model values are blended into one
ordinary `SceneModel`, which is all the renderer ever sees. Renderer, shaders and pipelines are
unchanged, except the base-shape morph (12b, `DistanceEstimate.h` only).

- **12a Mixer: an A↔B crossfader** (done, `docs/steps/12a-mixer.md`). A is the current scene (what the
  inspector edits), B a stored shape and look (fractal, base shape, material, lighting) filled from the
  current scene or a preset. One Mix slider; Keep Mix makes the blend the current scene; Swap A and B.
  Camera, lens and post stay the current scene's. Saved in scene files beside `scene` (no version bump),
  undoable. Presets stay single scenes: choosing one changes A and keeps B. Rides along: sun and sky
  colour swatches. Two-way first (owner agreed): averaging several fractals tends to mush, and the
  timeline blends two keys at a time anyway; more channels or per-group weights can come later.
- **12b Base-shape morph** (done, `docs/steps/12b-shape-morph.md`): different shape kinds or cut axes
  blend their distances (`(1 − t)·d₁ + t·d₂`, still a safe estimate) instead of switching at 50 %.
  `Fractal.shapeMorph`, saved when Keep Mix leaves one; shown as a note in Base Shape.
- **12c Window layout** (done, `docs/steps/12c-window-layout.md`; owner agreed 2026-11-29): the inspector had grown into one 12-section column
  with the fractal at the bottom, before 12d adds a timeline. Layout and Mac basics only: no setting,
  saving, undo or rendering changes. Two sub-steps:
  - **Layout:** inspector tabs **Shape** (fractal, base shape, fold planes, transforms), **Look**
    (material, lighting, post), **Camera** (camera, lens); ⌘⌥1/2/3 switch tabs. Viewing choices
    (samples, denoise, HDR, debug view) and Render Final move to the toolbar. The mixer moves to a strip
    under the picture that View → Show/Hide shows and hides (12d puts the timeline there too), with a
    clear "showing mix" label while mixing. Mixer menu commands with shortcuts (Keep Mix, Swap A and B).
    The chosen tab and open/closed sections are remembered across launches (a viewing choice, not saved
    in scene files). Busy sections (fold planes, transforms) start closed.
  - **Look: like Xcode's inspector** (owner's reference screenshot, 2026-11-29): icon tabs at the top
    with tooltips (SF Symbols, e.g. cube / palette / camera); two columns, labels right-aligned on the left
    and controls on the right (built as a fixed label column, `InspectorRow`: `.formStyle(.columns)` sized
    the column to the longest label and overflowed the panel); plain section
    headings with thin dividers. Sliders differ from Xcode: label and number box share the row, the slider
    sits on its own line under them in the right column, so it stays long enough to use. Default panel
    width may grow to ~320 points.
  - **Mac basics:** File → Open Recent; the window's unsaved-changes dot; a "Save changes?" question
    before closing or opening another file over unsaved edits. Added (owner chose): scenes are
    `.foldscape` files, so Finder opens them in Foldscape.
  Not in 12c: floating tool windows, a multi-window document app (the renderer is built around one
  window), reworking the fold-plane editor (with the shape editor), a preset browser with thumbnails
  (`docs/ideas.md`).
- **12d Timeline and keyframes** (done, `docs/steps/12d-timeline.md`): a second line in the strip under
  the picture: play/pause, ruler in seconds, cursor, key marks shaped by easing (diamond steady, hourglass
  ease in/out, circle hold), drag to retime, Add/Delete Key, Loop, Timeline menu. One lane of whole-scene
  keys (camera included), saved and undoable (cameras still not undone, except a key's comes and goes with
  it); the cursor is a viewing choice. On a key the inspector edits it; between keys an edit adds a key
  (owner agreed). The mixer works on a key; between keys and while playing the picture is the timeline's
  (owner agreed). Playback at preview quality in real time (time from the clock, frames skipped). Camera
  path straight or smooth, a switch (owner asked after the test clip): smooth is a monotone cubic through
  the keys, so it never swings wider than them.
  Possible later: two lanes, Camera and Scene, so a fly-through can be retimed apart from a morph; ruler zoom.

**Blending rules** (12a and 12d, `Model/Blend.swift`, `Model/CameraPath.swift`):
- Numbers and colours (linear light) blend straight. Rotation angles, sun azimuth and camera yaw the
  short way round (170° and −170° meet at 180°); rotation step is a rate, so straight. Plane normals:
  weighted average, rescaled to length 1. Camera distance (12d): on a log scale. Smooth camera path
  (12d): a monotone cubic through all keys instead of straight blends, camera only.
- Plane count: the shorter list repeats its last plane (folding twice through one plane does nothing),
  then the normals blend. Iterations and bounces: rounded. Fold passes: the larger. Fold twice: on if
  either has it, the other side's shift starting at 0 (no change for the symmetric presets, a small jump
  for hand-made planes). Tone map (12d): switches at the halfway point. Easing (12d) only reshapes `t`.
- Base shapes (12b): same kind and cut axis (or a cut on one end only) blend setting by setting; otherwise
  the result morphs from A's shape towards B's. An end already morphing merges with matching shapes;
  with three different kinds the two heaviest are kept.
- Colouring (13b): Planes ↔ Gradient crossfade (the shader mixes the two finished colours, so a
  half-way Keep Mix shows "Mixed"). Gradient colours blend one by one; with different counts the
  shorter ramp is resampled at the longer one's steps (nearly the same loop), so no colour pops in.
  Offset blends straight, not the short way round: a key from 0 to 1 runs the colours one whole loop
  (and 0.9 → 0.1 sweeps back most of one).
- At Mix 0 the scene is exactly A, at 1 exactly B: the blend is skipped, so nothing else changes.
- Watch in animations: iterations step one level of detail at a time. Fading levels needs a shader
  change; only if it shows on a clip.

## 13 — Colour pass
Added 2026-11-30 (owner): the default look is pastel and the fold-plane patches aren't pleasing. Before video,
so long renders start from a good look; after 12d, so new colour settings get mixer and timeline blend rules
designed once. Causes found (reading `Material.swift`, `surfaceColour()`, lighting and post defaults):
- Default colours were written like screen (sRGB) values but are stored as linear light, so they show far
  paler: terracotta (0.70, 0.25, 0.14) shows as salmon (0.85, 0.54, 0.41), slate as pale blue, the light
  banding as near-cream.
- Albedos near snow (light 0.86, top 0.92): with 3 bounces crevices fill with light and contrast drops. Most
  real materials reflect 0.1–0.5.
- Fold colour 0.8 mixes 20 % sandstone beige into every plane colour; warm sun and beige horizon grey out
  blues and greens; ACES washes out bright colours.
- Strongest-plane patches follow the mirror geometry, not the form: wedges or blotches.

Two sub-steps, each chosen by the owner from side-by-side renders (as in step 7):
- **13a Fix what's there (done, `docs/steps/13a-colour-defaults.md`):** defaults written as screen colours
  and converted, Fold color 1, Warm/Neutral light buttons (Neutral default), AgX at +2 EV; presets store
  their whole look and were retuned by the owner; older files keep their look.
- **13b New colouring (done, `docs/steps/13b-gradient.md`):** a Gradient coloring beside strongest
  plane (still the default): a looping ramp of 2–5 colours along the formula's orbit average, blended in
  Oklab, with Repeat and Offset and named sets (Geode, Kaleido, Orchid, Earth, From planes, and twelve
  adapted from FractalSet in a More sets menu). Chosen by
  the owner from render sheets after comparing gradient palettes, axis and plane traps, colour by level
  and crevice tint, and three reference videos. Presets unchanged.

## 14 — Video export
Split with the owner 2026-11-30. Each frame is `Timeline.scene(at: n ÷ rate)` through the step 10
`FinalRender`; the renderer never sees the timeline. Frames are always PNG files in a folder first, so
finished work is never lost and resume is just "skip the frames already there".
- **Noise (decided 2026-11-30, from two test clips):** per-frame. Frame `n` seeds its random numbers at
  sample `n × 65536`, so renders still repeat exactly. Grain (Post) stays fixed per pixel.
- **14a (done, `docs/steps/14a-frames.md`):** File → Render Video… (⇧⌘R), PNG / PNG 16-bit sequence,
  size, draft half size, frame rate, samples from 16, seconds from/to, resume, disk-space check, quit
  question.
- **14b (done, `docs/steps/14b-movies.md`):** movie files (H.264, HEVC 10-bit, ProRes 422 HQ) with
  AVFoundation's hardware encoders, made from the frames at the end; frames removed after unless "Keep
  frames"; HEVC and ProRes read 16-bit frames.
- **14c motion blur and 14d denoised preview: dropped** (owner, 2026-11-30). Most videos will be 60 fps,
  which removes most strobing without blur, and raw drafts at ~12–16 samples already look finished.
  Both parked in `docs/ideas.md`.

# Part 2 — improving a working app

Agreed with the owner 2026-11-30. How it works:
- **Batches:** work in themed batches of 3–5 steps, chosen with the owner from `docs/ideas.md` and
  written here before they're built. Finish a batch, the owner uses the app for a while, then pick the
  next. Steps keep numbering on from 15; each still gets a note in `docs/steps/`.
- **Step sizes:** features follow the usual step process (`CLAUDE.md`). Tiny tweaks (a default, a label,
  a range) collect in `docs/ideas.md` under "Small tweaks" and are done together in one housekeeping
  session. Bugs get a short session of their own, with a test that would have caught them.
- **Cleanup:** every few steps, one session that only tidies (`/simplify` on one area at a time, no
  features), so the code stays easy for the next session.
- **Versions:** tag `main` at the end of each batch (`v1.1`, `v1.2`, …).
- Start a step's session with `/next-step` (`.claude/skills/next-step/`).

## Batch 1 — to be decided with the owner

Candidates (from `docs/ideas.md`): free centre in the symmetry wedge, plane offsets, box and sphere
folds in the fold stack, camera conveniences (zoom to pointer, get out and frame, orbit a clicked
point), HDR video.
