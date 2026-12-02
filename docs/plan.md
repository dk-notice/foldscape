# Build plan

What gets built, in order. Each step ends with something visible on screen (or a measured result),
committed, with a step note in `docs/steps/`. Finished steps are listed in the table below; what
each built, why and how it was tested is in its step note, and how each feature works now is in
`docs/features/`.

**Status:** Part 1 (steps 0–14) is done and tagged `v1.0`; Part 2's Batch 1 is `v1.1`, Batch 2 is
`v1.2`. Now: step 27d, before Batch 3.

## Finished steps

| Step | What it built | Note |
|---|---|---|
| 0 | Skeleton: the Xcode project, an `MTKView` in SwiftUI, the shared-types header | [00](steps/00-skeleton.md) |
| 1a–c | Orbit camera, a ray-marched sphere, debug views | [01a](steps/01a-camera.md), [01b](steps/01b-sphere.md), [01c](steps/01c-debug-views.md) |
| 2 | First KIFS fractal, iterations as a function constant, the first reference-image test | [02](steps/02-first-kifs.md) |
| 3 | Scene model, inspector, undo | [03](steps/03-scene-model.md) |
| 4 | Editable fold stack, presets, saving and opening | [04](steps/04-fold-stack.md) |
| 5 | Progressive path tracing, the furnace test | [05](steps/05-path-tracing.md) |
| 6 | MetalFX denoiser | [06](steps/06-denoiser.md) |
| 7 | Materials: a color per fold plane | [07](steps/07-materials.md) |
| 8 | Lens: depth of field | [08](steps/08-lens.md) |
| 9 | Post: exposure, tone maps, grade, grain, vignette, HDR | [09](steps/09-post.md) |
| 10 | Final render: PNG, 16-bit PNG, EXR, HEIC, the scene stored inside | [10](steps/10-final-render.md) |
| 11a–b | Symmetry picker; the megastructure as options on the one formula | [11a](steps/11a-symmetry.md), [11b](steps/11b-megastructure.md) |
| 12a–d | Mixer, base-shape morph, window layout, timeline (blend rules: [Mixer](features/mixer.md)) | [12a](steps/12a-mixer.md), [12b](steps/12b-shape-morph.md), [12c](steps/12c-window-layout.md), [12d](steps/12d-timeline.md) |
| 13a–b | Color defaults fixed; Gradient coloring | [13a](steps/13a-colour-defaults.md), [13b](steps/13b-gradient.md) |
| 14a–b | Video: frames, then movie files (14c motion blur and 14d denoised drafts dropped) | [14a](steps/14a-frames.md), [14b](steps/14b-movies.md) |
| 15 | Samples test: sheets from 8 to 1024 samples, for choosing new numbers | [15](steps/15-samples.md) |
| 16 | New sample settings | [16](steps/16-sample-settings.md) |
| 17a–b | Picture gallery test; the new default look | [17a](steps/17a-gallery.md), [17b](steps/17b-default-look.md) |
| 18a–b | Speed measurements; speed-ups (orbiting 30 → 60 fps) | [18a](steps/18a-speed-measurements.md), [18b](steps/18b-speed-ups.md) |
| 19 | Quality modes: parked (design in `ideas.md`, Rendering speed) | — |
| 20a–d | Cleanup by layer; bug fixes | [20](steps/20-cleanup.md), [20d](steps/20d-bugs.md) |
| 21a–b | Sun follows camera and the Move picker; the light ball | [21a](steps/21a-sun-control.md), [21b](steps/21b-light-ball.md) |
| 22a–d | Camera moves at the pointer; Get Out and Frame Shape; inspector tabs; iteration detail fix | [22a](steps/22a-pointer-camera.md), [22b](steps/22b-get-out-and-frame.md), [22c](steps/22c-inspector-layout.md), [22d](steps/22d-iteration-detail.md) |
| 23a–c | Extra lights; handling the lights; fractal placement | [23a](steps/23a-extra-lights.md), [23b](steps/23b-handling-lights.md), [23c](steps/23c-fractal-placement.md) |
| 24a–b | Ground in the renderer; ground in the scene | [24a](steps/24a-ground-renderer.md), [24b](steps/24b-ground-scene.md) |
| 25a–b | Fog and sun halo; glow | [25a](steps/25a-fog-and-halo.md), [25b](steps/25b-glow.md) |
| 26 | Cleanup in four areas | [26](steps/26-cleanup.md) |
| 27a–c | Bug and small tweaks; autosave; the documentation overhaul | [27a](steps/27a-housekeeping.md), [27b](steps/27b-autosave.md), [27c](steps/27c-documentation.md) |

# Part 2 — improving a working app

Agreed with the owner 2026-11-30. How it works:
- **Batches:** work in themed batches of 3–5 steps, chosen with the owner from `docs/ideas.md` and
  written here before they're built. Finish a batch, the owner uses the app for a while, then re-read
  the next batch's outline with them and adjust it. Steps keep numbering on from 15; each still gets a note in `docs/steps/`.
- **Step sizes:** features follow the usual step process (`CLAUDE.md`). Tiny tweaks (a default, a label,
  a range) collect in `docs/ideas.md` under "Small tweaks" and are done together in one housekeeping
  session. Bugs get a short session of their own, with a test that would have caught them.
- **Cleanup:** every few steps, one session that only tidies (`/simplify` on one area at a time, no
  features), so the code stays easy for the next session. Also the review skills for each area:
  `swiftui-pro` on `Foldscape/UI/`, `swift-concurrency-pro` on the renderer, final render and video,
  `swift-testing-pro` on `FoldscapeTests/` (steps 20 and 26). Ignore their feature-folder advice:
  the layer folders are fixed (owner agreed).
- **Versions:** tag `main` at the end of each batch (`v1.1`, `v1.2`, …).
- **End of a batch:** before tagging, a code-only read of the docs: fresh agents, given only the code
  and one group of docs each (no step notes, `state.md` or `plan.md`), list every place where they disagree;
  the fixes are committed before the tag (from an outside code review, 2026-12-02; `docs/howto.md`).
  Also a fresh-eyes code review: one fresh agent, given only the repository, lists where the code
  could break silently; each point is fixed, planned, parked or noted as not taken (owner,
  2026-12-02; `docs/howto.md`, "Fresh-eyes code review").
- Start a step's session with `/next-step` (`.claude/skills/next-step/`).

Batches are chosen from the owner's wishes and `docs/ideas.md` (marked "Planned: step N" there; the
details stay in that file). The batches after the current one are outlines: before starting each,
re-read it with the owner after they've used the app, and adjust.

## Before Batch 3 — Housekeeping, sliders, headlight (part of `v1.3`)

Re-ordered with the owner 2026-12-01 (after `v1.2`): the open bug, small tweaks and autosave first
(27a, 27b, done), then the docs overhaul; then the sliders, which bother the owner now and which every later step adds more of; then the
headlight's beam, so its controls use the new ranges.

### 27c — Documentation overhaul
Agreed with the owner 2026-12-01: the docs had fallen behind (the README was still step 0's) and were
organised by date (step notes) rather than by feature. Docs are now written for a stranger reading on
GitHub first. No code changes beyond the picture-making test. Several sessions, one part each:
- **27c-1 README and pictures** (done)**:** a README a stranger can use the app from (what it is, pictures of every
  preset, build and run, a tour of the window, controls, docs index, credits, licence);
  `scripts/docs-pictures.sh` renders `docs/images/`.
- **27c-2 Controls and overview** (done)**:** `docs/controls.md` (every menu, shortcut and mouse gesture);
  `docs/how-it-works.md` (a glossary, the folder tree, one frame) replacing most of `architecture.md`.
- **27c-3 Feature pages** (done, `docs/steps/27c-documentation.md`)**:** `docs/features/`, one page per feature, each with the same sections: what it
  does (a picture), how to use it, how it works, which files, how it was checked, what was not checked,
  known limits, the step notes that built it. Three or four pages per session, each checked against the code.
  13 pages, listed in `docs/features/README.md`. **Done** (all 13): Shape, Placement, Surface,
  Lights, Sky and fog, Ground, Camera, Lens and post, Rendering, Final render, Mixer, Timeline and
  video, Files and presets.
- **27c-4a Testing page and rules** (done)**:** `docs/testing.md` (what is tested, how, and what isn't); the
  project `CLAUDE.md`, `/next-step` and `docs/howto.md` changed so every step updates its feature
  page, the README and `testing.md`; `state.md` trimmed to a snapshot; this plan's finished steps
  cut to a table (the blend rules moved to `docs/features/mixer.md`).
- **27c-4b Every doc checked against the code** (done)**:** the first code-only read (see "End of a batch"
  above): fresh agents, each with one group of docs and the code only, list where they disagree;
  the real ones are fixed. Split from 27c-4 with the owner 2026-12-02.

**Done when:** a stranger can learn what Foldscape does, build it and use every feature from the README
and `docs/` alone, without reading a step note.

### 27d — A missed field can't silently reset
Agreed with the owner 2026-12-02, from the outside code review (`docs/ideas.md`, "From an outside
code review"). `SceneModel.clamped()` and `SceneModel.blend` rebuild the scene field by field, and
`AppState.Undoable` and `AppState.swapMixerEnds` copy its parts one by one, so a new part left out
of any of them resets to its default, or isn't undone, with no build error. Batch 3 adds material
settings, where this would bite. Build `clamped()` and `blend` from `var copy = self` (as
`Fractal.blend` does); keep `Undoable` as the scene minus the camera; one test that changes every
part and checks that clamping, blending, undo and Swap all keep it. No change on screen.

**Done when:** a part added to `SceneModel` and nowhere else survives clamping and undo, and the new
test fails if a blend or Swap leaves a part out; every existing test and picture is unchanged.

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
