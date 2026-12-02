# Build plan

Each step ends with something visible on screen, committed, with a step note in `docs/steps/`.
Steps 0–4 are foundation. They look boring and matter most.

**Status:** Part 1 (steps 0–14) is done and tagged `v1.0` (each step has a note in `docs/steps/`).
Part 2 (below, at the end) is planned as batches from step 15.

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
  weighted average, rescaled to length 1. Camera distance (12d): on a log scale. Fractal placement
  (23c): position straight, the turn as one rotation the shortest way (quaternions), size on a log
  scale. Smooth camera path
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
  written here before they're built. Finish a batch, the owner uses the app for a while, then re-read
  the next batch's outline with them and adjust it. Steps keep numbering on from 15; each still gets a note in `docs/steps/`.
- **Step sizes:** features follow the usual step process (`CLAUDE.md`). Tiny tweaks (a default, a label,
  a range) collect in `docs/ideas.md` under "Small tweaks" and are done together in one housekeeping
  session. Bugs get a short session of their own, with a test that would have caught them.
- **Cleanup:** every few steps, one session that only tidies (`/simplify` on one area at a time, no
  features), so the code stays easy for the next session.
- **Versions:** tag `main` at the end of each batch (`v1.1`, `v1.2`, …).
- Start a step's session with `/next-step` (`.claude/skills/next-step/`).

Planned with the owner 2026-11-30, from their wishes plus eight ideas from `docs/ideas.md` (marked
"Planned: step N" there; their details are in that file). Order: speed and defaults first (they change
what every later reference image and decision is based on), then lighting, materials, shapes, timeline. Deep zoom (Batches 7 and 8) added 2026-12-01.
Batch 1 is firm. Batches 2–5 are outlines: before starting each, re-read it with the owner after they've
used the app, and adjust.

## Batch 1 — Faster and fresher → `v1.1`

The owner sees no difference between ~12 and 128 samples on screen. Note: below 128 the window shows the
*denoised* picture (MetalFX, fading to raw by 128); final renders and movie frames are raw.

### 15 — Samples test (done, `docs/steps/15-samples.md`)
Offscreen sheets at 8, 12, 16, 32, 64, 128 and 1024 samples, raw and denoised, on ~4 scenes including hard
ones (deep crevices, wide aperture, Megastructure), with amplified difference images and a noise number
against 1024 (or higher) as reference. No app change.

**Done when:** the owner has seen the sheets and chosen new numbers: window sample target default, final
render lowest choice and default, video choices (incl. 12), and whether final renders get a denoised
option. Decisions in the step note and `state.md`.

### 16 — New sample settings (done, `docs/steps/16-sample-settings.md`)
Apply step 15's choices (owner, 2026-11-30): window target default 256, choices 16, 32, 64, 128, 256, 1024,
4096, 16384; final render from 32, default 256; video from 8 (adds 8, 12), default 32; no denoised final
render. Final renders below 128 no longer match the window's picture: say so where it matters (dialog
note). (The wide-aperture fade check was dropped with the owner: too small to matter; `docs/ideas.md`.)

**Done when:** the menus and defaults show the chosen numbers, tests pass.

### 17 — New default look
Two sub-steps, gallery first, so it proves the new default leaves presets and old files alone.

- **17a Picture gallery test** (done, `docs/steps/17a-gallery.md`; owner agreed 2026-11-30): today only one old scene is checked as a picture
  (`ReferenceImageTests`), so a shader change could alter Megastructure, Gradient coloring, symmetry
  presets or old files and every test would pass. Add a reference test that renders each built-in preset
  and two or three stored old files (a `v1.0`-era scene, `docs/clips/fly-around.foldscape`) small and
  quick (e.g. 160×100, 64 samples), each compared with its own stored PNG, same tolerance rules. On a
  failure, one sheet of old / new / difference per changed picture, to show the owner. Keep the whole
  test to a few seconds. Batches 2 and 3 rework lighting and surfaces, which is where this pays off.
- **17b New default look** (done, `docs/steps/17b-default-look.md`): default shape and colouring, something cooler, starting from the Fractal
  Dodecahedron preset and the Pastels gradient set. A sheet of 4–6 candidate whole looks; the owner picks
  (as in 13a). Older files needn't keep their look (owner, 2026-11-30): files with no `fractal` section,
  like the fly-around clip, will take the new default shape, and that's fine.

**Done when:** the gallery test passes with images the owner has seen; the app opens on the chosen look
and View/Reset returns to it; presets look exactly as before (the gallery test shows it); the default-scene reference images, and any
old-file gallery pictures the new default changes, re-approved after showing the owner.

### 18 — Window speed-ups
Split with the owner 2026-11-30:
- **18a Measure** (done, `docs/steps/18a-speed-measurements.md`): fps readout in the key, an on-screen
  orbit benchmark and an offscreen timing test for every candidate, plus thread-group shape, frame
  pacing (120 Hz cap, frames in flight) and the MetalFX spatial scaler. Finding: the window shows 30 fps
  where the GPU could give ~50 (60 Hz cap, one frame at a time). Adaptive sampling moved out (parked).
  Also fixed in 18a: real drags drew 16 fps (every mouse event made SwiftUI lay out the whole window);
  the moving camera now skips SwiftUI's observation until the move ends, 16 → 30 fps.
- **18b Build the winners** (done, `docs/steps/18b-speed-ups.md`): 120 Hz cap, 8×4 thread groups,
  adaptive preview size (½ down to ⅓), the sample pass sent before the denoiser is encoded, and
  playback's cursor and time drawn outside SwiftUI. Orbiting a full-size window: 30 → 60 fps.

Original outline: time each candidate against today's preview on the default scene and Megastructure, then build the clear
wins: preview at ⅓ or ¼ size while moving with MetalFX enlarging; a size that adapts to a target frame
rate; MetalFX frame interpolation while orbiting; over-relaxed sphere tracing; quick look lighting;
adaptive sampling (ideas: Rendering speed, Quick look). Final renders untouched.

**Done when:** a table of measured timings is in the step note, the owner has seen it, and orbiting is
measurably smoother while the still picture looks as before.

### 19 — Quality modes (parked)
Parked by the owner 2026-12-01: after 18b the window already orbits at 60 fps and the moving picture
looks finished, so Fast would gain little and High Quality would orbit slower. The design, the measured
gains and when to revisit are in `docs/ideas.md` (Rendering speed).

### 20 — Cleanup (done, `docs/steps/20-cleanup.md`)
Split by layer: **20a Model and Shaders**, **20b Renderer + final render and video**, **20c UI**, all done.
`/simplify` one area at a time, no features. For `Foldscape/UI/`, also run the `swiftui-pro` skill
(SwiftUI review; owner installed it 2026-11-30) and fix the real findings with no change on screen.
Ignore its feature-folder advice: the layer folders are fixed (owner agreed). For `Foldscape/Renderer/`
and the final-render and video code, also run `swift-concurrency-pro` (background work, Swift 6 isolation).
Then tag `v1.1`.

## Batch 2 — Lighting and setting → `v1.2` (outline)

### 21 — Sun control (done: `docs/steps/21a-sun-control.md`, `docs/steps/21b-light-ball.md`)
Today the sun is fixed in the world, so when orbiting the lighting stays stuck to the fractal. Two sub-steps:
- **21a Follows camera and the Move picker:** a **Light follows camera** switch (saved in the scene,
  undoable; follows the camera's side-to-side turn only, so the sun never drops below the horizon when
  tilting; owner agreed 2026-12-01). A **Move** picker in the toolbar chooses what the mouse moves (Camera,
  Sun; Light replaced Sun in 23b, Fractal joins in 23c): drag turns it, Shift-drag slides it, scroll moves it
  nearer or further, where that means something. **Option-drag** moves the sun whatever is picked.
- **21b Light ball:** in the Look tab (Light tab since 22c), the scene as the camera sees it with the sun as a dot to drag
  (idea: From gpucaster-mac, built as it is there); azimuth and elevation stay as number fields under it. Done.

**Done when:** with the switch on, orbiting keeps the lighting fixed on screen; dragging the sun moves the
shadows live and is one undo step; the light ball moves the sun.

### 22 — Camera conveniences (done: `docs/steps/22a-pointer-camera.md`, `docs/steps/22b-get-out-and-frame.md`)
Orbit a clicked point, scroll towards the pointer, Get out and Frame (ideas: Camera). 21's gesture work and
the surface probe's hit point are shared. Two sub-steps:
- **22a Moves at the pointer** (done, `docs/steps/22a-pointer-camera.md`): ⌘-double-click turns to the
  surface and orbits it; scroll and pinch zoom towards the surface under the pointer.
- **22b Get Out and Frame** (done, `docs/steps/22b-get-out-and-frame.md`): View → Frame Shape (⌘9) fits the
  shape actually seen (probe pictures from the current direction, centred with a margin); View → Get Out (⇧⌘0)
  backs out of the shape, orbiting its middle just beyond its farthest reach (owner's report, same day).

**Done when:** a modifier + double-click recentres the orbit there; scrolling zooms towards the pointer and
never passes through the surface; Get Out leaves a camera stuck inside Megastructure; Frame fits the shape.

### 22c — Inspector layout (done, `docs/steps/22c-inspector-layout.md`)
The Look tab split into **Surface** (material) and **Light** (sun, sky; later lights, ground, fog); Post
joined the Camera tab (owner agreed 2026-12-01). Layout only, no setting changes.

### 23 — Several lights
A list of up to 3 extra lights beside the sun (fixed maximum, a uniform loop), each with direction, size,
colour, brightness and its own "follows camera"; plus a **headlight** type at the camera position that
reaches interiors (idea: Headlight). The sun stays the main light, always there (brightness 0 turns it
off); extras are added only when wanted (owner agreed 2026-12-01). Split with the owner 2026-12-01:

- **23a Lights in the picture** (done, `docs/steps/23a-extra-lights.md`): add and remove lights in the Light tab (Directional or Headlight; a new
  directional light starts as a fill light opposite the sun at ⅓ of its brightness). Extra lights don't
  show in the sky. The headlight's brightness is set at the orbit distance: nearer surfaces brighter,
  farther darker, zooming keeps what you look at equally bright (owner chose). Mixer and timeline blend
  lights (a light on one end only fades in; different kinds fade out and in). Old files load with no
  extras. Measure the cost per light (if high: one random light per bounce).
- **23b Handling the lights** (done, `docs/steps/23b-handling-lights.md`): one dot per light on 21's light ball; lights named by where they shine
  from ("Upper left, in front"); a hold-down button to see one light alone (ideas: From gpucaster-mac).
  The Move picker becomes **Camera / Light**: Light moves the light selected in the Light tab, as does
  Option-drag (owner agreed 2026-12-01, instead of one picker entry per light).

Click the surface to light that spot stays parked (`docs/ideas.md`, Look).

**Done when:** two differently coloured lights show at once, a headlight lights a crevice, old files look
unchanged, the cost per light is in the step note (23a); every light has a dot on the ball and can be
dragged in the picture (23b).

### 23c — Fractal placement (done, `docs/steps/23c-fractal-placement.md`)
Place the finished fractal in the world as a whole: position, rotation, size (owner asked 2026-12-01).
Separate from the Shape tab's Center and transforms, which change the shape itself. Applied to the ray point
before `distanceEstimate()` (and to the bounding ball), so the formula boundary holds. Saved, undoable,
blended (position straight, rotation the short way round, size on a log scale). Fractal joins the Move
picker. Before the ground, so the shape can be tilted and lifted onto it.

**Done when:** the fractal turns and slides under a fixed sun and camera with the Move picker; saved and
undone like any setting; old files look unchanged.

### 24 — Ground
Split with the owner 2026-12-01:
- **24a Ground in the renderer** (done, `docs/steps/24a-ground-renderer.md`): a level plane met
  exactly by every ray (one division), not a second shape for the marcher, so the bounding ball
  stays and endless costs the same as a disc. Option sheet: the owner chose **matte, endless, with an
  optional disc** (shadow-only dropped).
- **24b Ground in the scene** (done, `docs/steps/24b-ground-scene.md`): a **Ground**
  section in the Light tab under Sky: Show Ground (off by default; switching on puts it touching
  the shape's lowest point), Height with a **Touch Shape** button (back to the lowest point after the
  fractal moved), Color (mid grey default; clamped 0–1), Endless / Disc with a Radius (the disc stays
  centred under the fractal's placement). A scene part of its own (`Ground`), saved (older files: no
  ground), one undo step per edit. Mixer and timeline: a ground on one end only dissolves in (a hidden
  amount, rays pass with probability 1 − amount), height and colour blend. Scroll towards the pointer,
  double-click and ⌘-double-click see the ground; Frame Shape and Get Out ignore it. Normals and Depth
  views show it. Seen from below: invisible (as in 24a). Tests: save, clamp, undo, blend, furnace with a
  white ground on, gallery unchanged, on-screen check. Fits one session.

**Done when:** a ground can be switched on under the fractal and catches its shadows, with height and
colour controls; the furnace test still passes.

### 25 — Horizon, fog and glow (done: `docs/steps/25a-fog-and-halo.md`, `docs/steps/25b-glow.md`)
Split with the owner 2026-12-01; the mirror or water ground (idea: Reflective floor) moved to step 30b,
which brings the glossy maths it needs anyway.
- **25a Fog and sun halo** (done, `docs/steps/25a-fog-and-halo.md`; default distance became 40): distance fog on camera rays, coloured like the sky in each direction, so an
  endless ground melts into the sky at the horizon (no separate horizon setting). Light tab **Fog**
  section between Sky and Ground: Show fog (off by default), Distance (half hidden there), Hug the ground
  (0 even everywhere, more: thick low down, measured from the ground's height). The sun's halo in the sky
  (and so in the fog) gets **Halo** and **Halo size** rows in the Sky section, defaults matching today's
  halo so older pictures and presets stay. Saved, undone, blended (a fog on one end only thins in).
  Picture fog only: no light shafts, sunlight not dimmed (light shafts parked in `docs/ideas.md`).
- **25b Glow** (done, `docs/steps/25b-glow.md`): an artistic post layer (idea: Glow). The owner chose
  glow along the camera ray (edges and crevices light up) over closest approach (a flat coat over the
  whole shape) from an option sheet, with its size a share of the shape's size. The samples gather it
  per pixel, so Show glow and Size restart the picture; Strength and Color only re-present.

**Done when:** a scene with a ground fades into fog at the horizon; fog and halo have their own controls
(25a); glow has its own controls, and its strength, its color and the other post settings never
restart the picture (25b).

### 26 — Cleanup (done, `docs/steps/26-cleanup.md`)
Also run the `swift-testing-pro` skill on `FoldscapeTests/` (tidier tests, same coverage; reference images
must stay identical; ignore its feature-folder advice). Then tag `v1.2`.

## Before Batch 3 — Housekeeping, sliders, headlight (part of `v1.3`)

Re-ordered with the owner 2026-12-01 (after `v1.2`): the open bug, small tweaks and a safety net first;
then the sliders, which bother the owner now and which every later step adds more of; then the
headlight's beam, so its controls use the new ranges.

### 27 — Housekeeping
- **27a Bug and small tweaks** (done, `docs/steps/27a-housekeeping.md`; videos kept the scene's name so resume still works): Fold twice sends a half-typed number first (with a
  test), "Center" on screen, the tab tooltips, the headlight's VoiceOver name, render file names with
  the date and time, and the preset sheet (each preset in Gradient beside Planes, for the owner to decide).
- **27b Autosave** (done, `docs/steps/27b-autosave.md`; every 15 s, owner): the scene is saved quietly to Application Support every so often and offered back
  after a crash (idea: Autosave / crash recovery). Not a document app; no change to Save.

**Done when:** the small tweaks and bugs lists in `docs/ideas.md` are empty; after a forced quit the
app offers the last scene.

### 27c — Documentation overhaul
Agreed with the owner 2026-12-01: the docs had fallen behind (the README was still step 0's) and were
organised by date (step notes) rather than by feature. Docs are now written for a stranger reading on
GitHub first. No code changes beyond the picture-making test. Several sessions, one part each:
- **27c-1 README and pictures:** a README a stranger can use the app from (what it is, pictures of every
  preset, build and run, a tour of the window, controls, docs index, credits, licence);
  `scripts/docs-pictures.sh` renders `docs/images/`.
- **27c-2 Controls and overview:** `docs/controls.md` (every menu, shortcut and mouse gesture);
  `docs/how-it-works.md` (a glossary, the folder tree, one frame) replacing most of `architecture.md`.
- **27c-3 Feature pages** (done, `docs/steps/27c-documentation.md`)**:** `docs/features/`, one page per feature, each with the same sections: what it
  does (a picture), how to use it, how it works, which files, how it was checked, what was not checked,
  known limits, the step notes that built it. Three or four pages per session, each checked against the code.
  13 pages, listed in `docs/features/README.md`. **Done** (all 13): Shape, Placement, Surface,
  Lights, Sky and fog, Ground, Camera, Lens and post, Rendering, Final render, Mixer, Timeline and
  video, Files and presets.
- **27c-4 Testing page and rules:** `docs/testing.md` (what is tested, how, and what isn't); the
  project `CLAUDE.md`, `/next-step` and `docs/howto.md` changed so every step updates its feature
  page and the README; `state.md` trimmed to a snapshot; every doc checked against the code.

**Done when:** a stranger can learn what Foldscape does, build it and use every feature from the README
and `docs/` alone, without reading a step note.

### 28 — Sliders
Every inspector slider (51 today) goes through one row (`SliderRow`), so both parts change every tab at once.
- **28a The slider control** (idea: Our own Photos-style slider; ideas from CompactSlider, written
  ourselves): fine control while dragging (move away from the slider to slow it down), fill from the
  middle for values that go both ways, compact rows (label, value and bar in one strip; double-click
  the value to type), scroll to nudge if it doesn't fight the inspector's scrolling. First a screenshot
  trial beside today's Xcode-style rows (12c chose that look on purpose); the owner picks before it's built.
- **28b Ranges:** every slider's range checked, tab by tab, from render sheets across the proposed
  range: the slider covers what's useful, typing can still go wider (saved files are clamped to the
  wide range, so nothing old breaks). A log scale where small values matter (brightness, sizes,
  distances). Example: the headlight's brightness slider runs 0–8 like the sun's, but its default is
  0.5, so all the useful values sit in the bottom 6 %. The Shape tab only gets its obviously too wide
  ranges here; its full review is steps 36–37.

**Done when:** the owner has chosen the slider look; every slider's useful values fill most of its
travel (checked on the sheets); one undo step per drag as today.

### 29 — Headlight beam
Today the headlight is a bare bulb at the camera, shining every way. Add a **beam**: cone width and a
soft edge, like a torch or a car's headlight (one more factor in the shader, a uniform, no function
constant), and a **size** for softer shadows, as the sun has. Directional lights are unchanged. A
patterned beam (a stencil in front of the light) is parked in `docs/ideas.md`.

**Done when:** a headlight can be a narrow spot or a wide flood with a soft or hard edge; old files keep
today's all-round headlight; blends carry the new settings.

## Batch 3 — Materials → `v1.3` (outline)

The surface is matte (Lambertian): chalk-like. Other materials come from a standard GGX microfacet model
(roughness, metal, Fresnel built in), importance-sampled, with the sun through next event estimation. Shiny
surfaces need more samples (sharp highlights, fireflies): step 31 measures how many.

### 30 — Roughness and metal
- **30a On the fractal:** Roughness and Metal sliders (Surface tab); GGX, importance-sampled, the sun's
  highlight through next event estimation.
- **30b Shiny ground:** the ground glossy or a mirror, maybe water ripples (idea: Reflective floor, moved
  here from step 25). Reflections of a second object: its own sub-step.

**Done when:** two sliders turn chalk into satin, polished stone or gold; the sun puts a highlight on
shiny surfaces; the ground can reflect the fractal; the furnace test passes (no material reflects more
than it receives); old files stay matte.

### 31 — Noise check
Shiny surfaces settle slower. Re-run step 15's samples test on shiny scenes (satin, gold, a mirror
ground) and show the owner the sheet. Then decide with them: today's sample numbers, new ones, or one of
the parked speed ideas (`docs/ideas.md`, Rendering speed: quality modes, adaptive sampling). Building one
is 31b, only if chosen.

**Done when:** the owner has seen the sheet and decided; `state.md` holds the sample numbers for shiny scenes.

### 32 — Clear coat
A glossy layer over the coloured base (idea: Fresnel / wet glossy coat).

**Done when:** a coloured fractal can look glazed or lacquered, with coat strength and roughness controls.

### 33 — Material presets
A menu (Chalk, Satin, Glazed ceramic, Polished stone, Gold, Copper, Brushed steel, …), each chosen from a
render sheet; check whether a material per fold colour looks good.

**Done when:** one click changes the material; the mixer and timeline blend materials.

### 34 — Cleanup and inspector check
`/simplify` as usual, plus an inspector layout check: screenshots of every tab (the Light and Surface
tabs will be at their longest) for the owner to decide whether anything should be regrouped. Then tag `v1.3`.

## Batch 4 — Shape review → `v1.4` (outline)

The owner wants every fold, transform and shape option checked for whether it helps make a pleasing image.

### 35 — Thumbnails
A thumbnail renderer: small pictures (~112 px, ~12 samples) on a background queue, never stalling the window.
- **35a Symmetry thumbnails:** a picture per choice in the Symmetry menu (idea).
- **35b Preset browser:** presets as a grid of pictures instead of the text menu, also for filling
  mixer B (idea).

**Done when:** both show pictures; the window keeps orbiting at 60 fps while they render.

### 36 — Review sheets
One sheet per shape control (folds, transforms, symmetry, base shape, megastructure options) across its
range. No app change.

**Done when:** the owner has decided per control: keep, cut, re-range, rename or merge; written in the
step note, plus which new options step 38b should try.

### 37 — Apply the review
The Shape tab: the decisions, a description on every setting (idea) and the morph slider in Base Shape (idea).

**Done when:** the Shape tab matches the decisions; old files and presets load and look the same (map or
clamp removed settings); every row has hover text.

### 38 — Slice and new shape options
- **38a Slice:** a cutting plane to see inside (idea).
- **38b New options:** those step 36 asked for. Candidates: plane offsets, free centre in the symmetry
  wedge, fold-and-cut base shapes, smooth folding (ideas: Shapes and formulas). May split further.

**Done when:** a slice opens the fractal to its inside; each new option is on screen and in the mixer.

### 39 — Randomize and Mutate
Buttons for a random scene and a variation of the current one, within the ranges the review set (idea);
"fill B with a variation of A" for the mixer. Recent results stay as a strip of small pictures (35's
thumbnails) to click back to, so a good one is never lost (idea: From gpucaster-mac).

**Done when:** most random results are worth looking at (judged on a sheet of ~20), each press is one
undo step.

### 40 — Cleanup
Then tag `v1.4`. **Then choose the next batch with the owner:** Batch 5 (timeline lanes), Batch 6 (new
kinds of shape) or Batch 7 (deep zoom I; where it fits is under Batches 7 and 8). Features first (owner, 2026-12-01): lanes only if making clips has started to hurt.

## Batch 5 — Timeline lanes → `v1.5` (outline)

Today every key holds the whole scene, so it's hard to tell what a key does. Split the timeline into lanes
(camera, shape, colour, light; maybe material), each with its own keys.

### 41 — Scene rules into the model
No change on screen. Lanes rewrite where an edit at time t goes, what undo records and how keys are
kept, and today those rules live in the UI (idea: Model rules living in the UI). Move them into a plain
`SceneDocument` in Model with tests, plus the smaller ones (reset rules, previous / next key,
`Playback.time(at:)`). Typed angles wrapping instead of stopping needs the owner's OK first.

**Done when:** the rules are model code with tests; every existing test and picture is unchanged.

### 42 — Design
A mock-up: lanes, how a key shows what it changes, what happens between keys, how today's timelines
convert. No code.

**Done when:** the owner has agreed the mock-up.

### 43 — Lanes in the model and file
Each lane plays back on its own; old timelines convert on load (file version bump).

**Done when:** an old clip plays exactly as before; a new clip can move the camera while colours change
on a different schedule.

### 44 — Lane editing
Add, move and delete keys per lane; easing per key as today.

**Done when:** the owner can build a short clip lane by lane, and each key shows what it changes.

### 45 — Mixer weight per group
Reuse the lanes' groups in the mixer: blend only colours, only shape, … (idea: Mixer).

**Done when:** a mix can take B's colours with A's shape.

### 46 — Polish and cleanup
Ruler zoom and whatever 42–45 turned up; `/simplify`. Then tag `v1.5`.

## Batch 6 — New kinds of shape (candidate)

Not yet agreed; chosen at the end of Batch 4 (step 40) instead of, or before, Batch 5. Steps numbered
when chosen. Fits the owner's taste for designed, architectural shapes, and is the first real test of
the formula boundary (only `distanceEstimate()` knows the formula).
- Sphere fold and box fold as options in the fold stack (Mandelbox-, Kali- and pseudo-Kleinian-like
  shapes the mixer can blend into; needs a running derivative in the distance estimate).
- Per-iteration fold recipes (which fold set runs on which iterations).
- Then, if wanted: a true second formula family (Mandelbulb), hybrids.

## Batches 7 and 8 — Deep zoom (agreed, not yet scheduled)

Owner, 2026-12-01: "it's a fractal — we want to zoom forever." Today float stops new detail at about
10⁻⁵ from the surface (`docs/steps/22d-iteration-detail.md`). Research, sources and a check against
the code: `docs/research/deep-zoom-precision.md`; read it before starting either batch. Steps numbered
when each batch is chosen at a batch boundary (from step 40 on).

**Where it fits.** After the formula has settled, so the precision work ports a finished formula once:
- After Batch 4 (step 38 may add shape options; each one needs its double-float version).
- Ideally after Batch 6 if that batch is chosen: double-float must cover sphere and box folds too, and
  perturbation only works exactly where every step is a fold, turn, shift or uniform scale. A sphere fold
  (an inversion) or a Mandelbulb is not one, so Batch 8 must know which steps the formula has.
  If Batch 6 comes later, each of its new steps needs a double-float version and either a perturbation
  rule or a stated depth limit.
- Independent of Batch 5 (lanes): the deeper camera in Batch 8 can be a new optional field (no file
  version bump), and zoom keys blend by the zoom's logarithm in whichever timeline exists then.
Claude's suggested order from step 40: Batch 6 → Batch 7 → Batch 8, with Batch 5 whenever making clips
starts to hurt. Batch 7 is the safe stage (established method); Batch 8 is research-grade and goes last.

At scale 2.75 every decade of zoom adds about 2.3 layers of detail, so iterations grow with depth:
about 27 at 10⁻¹², 68 at 10⁻³⁰, 115 at 10⁻⁵⁰. "Forever" in practice means as deep as render time allows.

### Batch 7 — Deep zoom I: double-float → about 10⁻¹²

- **Detail that follows the zoom.** The ray-march basics the rest needs: the iteration count chosen
  from the camera's distance per ray (today a function constant, max 20; measure a uniform loop's cost
  first), the same count for a hit's normal, shadow and bounce rays, analytic normals (the folds' and
  turns' matrix times the base shape's gradient: every base shape and the morph), bounce offsets with a
  float floor. Idea "Detail that grows as you zoom". **Done when:** zooming in on the default scene adds
  iterations by itself up to the float limit; the default view is no slower (measured); close-up
  normals no longer show float steps.
- **Double-float arithmetic.** Two-float add, multiply, divide in Metal under strict maths (fast maths
  silently removes the error terms), with a GPU test against Swift `Double`, rounding and denormal
  probes. **Done when:** the test shows about 14 digits on this Mac's GPU.
- **The formula in double-float.** Camera, ray positions, fractal placement, rotations and fold planes
  as float pairs (made from `Double`); the first k ≈ log_scale(1/distance) iterations in double-float,
  the rest in float; the surface probe reads back pairs; double-float only when zoomed in; camera's
  closest distance 10⁻⁶ → about 10⁻¹². **Done when:** a zoom to 10⁻¹² shows a new layer of detail at
  every 2.75× with no blocky tiles (a test like `IterationDetailTests` at 10⁻¹¹); the default view runs
  at today's speed; speed measured at 10⁻⁵, 10⁻⁸, 10⁻¹².
- **Cleanup.** `/simplify`; the research note updated with what was measured. Then tag a version.

### Batch 8 — Deep zoom II: perturbation → zoom forever

Unpublished for 3D: research-grade. Batch 7's pictures are its ground truth.
- **Perturbation prototype.** A reference point on the surface computed on the CPU in `Double`; each
  pixel iterates only its offset from it in float, with the four-case fold rule, fold passes until both
  pixel and reference stop, and a hand-over to plain float once the offset is about 1. Shadows and
  bounces that leave the reference's area fall back to Batch 7. **Done when:** between 10⁻⁸ and 10⁻¹²
  its pictures match Batch 7's (reference-image tolerance), and it reaches about 10⁻¹⁴ without tears
  at fold crossings.
- **Zoom forever.** The reference in higher precision: double-double first (about 10⁻³⁰), then our own
  arbitrary-precision numbers (no packages). The camera's position beyond `Double` (today
  `SIMD3<Double>`, which stops at about 10⁻¹⁵) in the model and file; zoom keys blend by logarithm.
  Offsets rescaled past float's smallest numbers (about 10⁻³⁸, "floatexp" in 2D programs). The exact
  skip: while no offset nears a fold plane, many iterations collapse into one scale and turn.
  **Done when:** a zoom movie from the default view to 10⁻⁵⁰ renders without tears or blocky tiles,
  and its file reopens at the same spot.
- **Cleanup.** `/simplify`; docs and the research note brought up to date. Then tag a version.
