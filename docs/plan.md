# Build plan

What gets built, in order. Each step ends with something visible on screen (or a measured result),
committed. Finished steps are listed in the table below. How each feature works now, how it was
checked and why it is built that way (its "Decisions") is on its page in `docs/features/`; the
detail of a step is in its commits (`git log --grep "Step 22d"`). Until 2026-12-02 each step also
had a note in `docs/steps/`; the last commit that has them is tagged `step-notes-archive`.

**Status:** Part 1 (steps 0–14) is done and tagged `v1.0`; Part 2's Batch 1 is `v1.1`, Batch 2 is
`v1.2`, Batch 3 (Materials) is done, steps 30 to 34d, and tagged `v1.3`; Batch 4 (timeline lanes) is done, steps 35 to 40d (38b-2, CI on GitHub, dropped), tagged `v1.4`. Batch 6 (new kinds of shape) comes before the rest of Batch 5: step 47a done.

## Finished steps

| Step | What it built |
|---|---|
| 0 | Skeleton: the Xcode project, an `MTKView` in SwiftUI, the shared-types header |
| 1a–c | Orbit camera, a ray-marched sphere, debug views |
| 2 | First KIFS fractal, iterations as a function constant, the first reference-image test |
| 3 | Scene model, inspector, undo |
| 4 | Editable fold stack, presets, saving and opening |
| 5 | Progressive path tracing, the furnace test |
| 6 | MetalFX denoiser |
| 7 | Materials: a color per fold plane |
| 8 | Lens: depth of field |
| 9 | Post: exposure, tone maps, grade, grain, vignette, HDR |
| 10 | Final render: PNG, 16-bit PNG, EXR, HEIC, the scene stored inside |
| 11a–b | Symmetry picker; the megastructure as options on the one formula |
| 12a–d | Mixer, base-shape morph, window layout, timeline (blend rules: [Mixer](features/mixer.md)) |
| 13a–b | Color defaults fixed; Gradient coloring |
| 14a–b | Video: frames, then movie files (14c motion blur and 14d denoised drafts dropped) |
| 15 | Samples test: sheets from 8 to 1024 samples, for choosing new numbers |
| 16 | New sample settings |
| 17a–b | Picture gallery test; the new default look |
| 18a–b | Speed measurements; speed-ups (orbiting 30 → 60 fps) |
| 19 | Quality modes: parked (design in `ideas.md`, Rendering speed) |
| 20a–d | Cleanup by layer; bug fixes |
| 21a–b | Sun follows camera and the Move picker; the light ball |
| 22a–d | Camera moves at the pointer; Get Out and Frame Shape; inspector tabs; iteration detail fix |
| 23a–c | Extra lights; handling the lights; fractal placement |
| 24a–b | Ground in the renderer; ground in the scene |
| 25a–b | Fog and sun halo; glow |
| 26 | Cleanup in four areas |
| 27a–d | Bug and small tweaks; autosave; the documentation overhaul; no scene setting can be silently lost (`EverySettingTests`) |
| 28a–b | The inspector's own slider: one strip per number, fine control, fill from zero; bars chosen from render sheets, with a curved bar for brightness |
| 29, 29b | The headlight as a fill light: beam width, soft edge and fall-off, an on/off switch, the new headlight chosen on sheets of views from inside hollows; each sheet bar defined once. Then Distance, to carry it ahead of the camera, and Size for its shadows there |
| 30a | Roughness and Metal on the fractal: a shine with highlights from every light and reflections of the sky and the shape; matte scenes unchanged to the bit; the denoiser told about the shine |
| 30b | Roughness and Metal on the ground: a mirror, brushed metal, still water; the reflection lit as the shape is; a matte ground unchanged to the bit |
| 30c | Ripples on the ground: steepness, size and three patterns (Waves, Rings, Choppy) chosen from sheets; waves too small to see roughen the ground instead; a flat ground unchanged to the bit |
| 31a–b | Noise check: sample sheets for shiny surfaces and grounds beside their matte twins; the bright speckles of shiny grounds cured by widening a highlight met after a matte bounce; matte pictures unchanged to the bit |
| 31c | Glitter smoothing: a slider (default 0) that widens highlights where the surface bends within a pixel, so a polished shape with fine detail settles in far fewer samples; at 0 every picture unchanged to the bit |
| 32 | Clear coat on the fractal: Coat and Coat roughness, a second colorless shine that splits the light with the surface below; the color under it darkened as a wet stone's is (chosen from a sheet); at Coat 0 every picture unchanged to the bit |
| 33a | Material presets: a menu on the Surface tab of eight finishes (keep the colors) and three metals (set their own color), chosen on a sheet of a sphere, a rounded cube and the fractal; metal colors made deeper than measured |
| 33b | Roughness and Metal per color: a checkbox, then each plane, gradient and top color's swatch has its own; tried on a sheet before the controls were built; shows best with Gradient and on presets whose planes mix |
| 34a | Inspector layout: the Surface tab in two sections, Color and Finish, each with its own Reset; the toolbar's View and Samples as menus that drop down; no second panel on the left |
| 34b | Cleanup of steps 27–33's code in four areas at once: a slider row takes one bar definition, `Finish` laid out like the other model types, the sheet suites share one tile layout (`TileGrid`) and preset lookup, stale comments fixed; every picture and model result unchanged to the byte |
| 34c | Tooltips on every row of the Surface, Light and Camera tabs, written for someone making pictures; the tooltip a required argument of every row, a source test for the rest; each tip fact-checked against the code |
| 34c-2 | Tooltips on every row of the Shape tab, in the same voice; a row's tooltip can no longer be nil, and the source test covers every tab; each tip fact-checked against the shaders |
| 34d | Batch 3's end checks (below): every doc read against the code and corrected; the Shape and Light tabs' Resets listed in the model with a test (Fractal's Reset had put back the whole fractal, Base Shape's the wrong size); three small fixes from the fresh-eyes review, six points parked; Metal validation clean |
| Release 1.3 | The first download: `scripts/release.sh` builds, signs with Developer ID, notarizes and staples; bundle ID `io.github.dk-notice.Foldscape`, version 1.3; checked as a quarantined download on screen ([Releases](features/releases.md)) |
| Housekeeping | After 1.3: a click into a number box selects its value; "Focus at"; the built-in presets store every setting (`BuiltInPresetTests`); the app icon, cut from a render; two build warnings |
| Bug | The light ball: a light dragged from behind past the rim no longer comes back in front; a drag past the rim is held half a degree inside it, so a light let go there keeps its side |
| Export timing a | The render dialogs' time estimate from a short trial render through the export's own code (a video: up to eight frames spread over the chosen stretch), plus measured save and movie costs; the old guess was 0.67 × the real time for stills and 0.37 × for a clip flying in |
| Export timing b | A video's frames are written while the next renders, up to three at once: HD at 32 samples in 7 % less time, at 8 samples 25 % less, 4K 16-bit drafts 62 % less; frames byte-identical; the estimate counts the overlap |
| 35 | Scene rules into the model: `SceneDocument` decides where an edit at the cursor goes, what deleting the last key leaves and how undo leaves cameras alone, with its own tests; previous / next key, the playing clock, plane color top-up and focusing at a distance moved into the model too; typed Yaw and light Azimuth wrap round (270 → −90) |
| 36 | Timeline lanes design: eight tracks shown as five lanes, a key holding its whole track, edits keyed to their own track, old clips converted exactly; a mock-up agreed, research on other programs ([research/timeline-lanes.md](research/timeline-lanes.md)) |
| 37a | Timeline tracks: eight tracks of keys in the model, each playing on its own, a track without keys showing the live scene; the track list as data with a test that every setting is in one track; files store tracks by name (version 2 only with keys); old clips convert to the fewest keys and play frame for frame as before; the strip works on moments ([Timeline and video](features/timeline-and-video.md)) |
| 37b | Edit rules per track: an edit keys only the tracks it changes (orbiting only Camera), a track without keys takes edits in the live scene, a new key takes the easing before it; Add Key fills a mark only some tracks key; any edit that adds a key is an undo step; clearing a track (model only) keeps its value at the cursor ([Timeline and video](features/timeline-and-video.md)) |
| 38a | The lanes strip: a control line above a full-width ruler with an All keys row and five lanes (Camera, Shape, Surface, Light, Look), each with a + and Clear Lane; a clicked key is selected and the key controls act on it alone; keys that change nothing drawn hollow; the lanes fold away; the controls take two lines in a narrow strip, fixing the clipped row ([Timeline and video](features/timeline-and-video.md)) |
| 38b | The hover list: hovering a key lists what it changes against its track's key before (`Yaw -126° → -66°`), headed by track on a row of several, first keys on one line, cut to eight lines; every saved value named in one table with a test that none is missing ([Timeline and video](features/timeline-and-video.md)) |
| 38c | Inspector marks: a red dot on every row that changes in the clip, a tint on the rows the selected key changes, marks on section headings; clicking a lane's key opens its tab; every row tagged with its saved name, with a test that none is missing ([Timeline and video](features/timeline-and-video.md)) |
| 38d | Full turns: a Camera or Shape lane's key adds whole turns on the way to the next (a Turns box and a right-click menu), so two keys make a perfect orbit or spin; the shape spins about the world's up axis; a key added inside a spin shares its turns, a deleted one passes them on; hover lines, solid end keys and red dots count a spin; saved only on keys that turn ([Timeline and video](features/timeline-and-video.md)) |
| 39 | Mixer weight per track: a Tracks button on the mixer line opens a weight for Shape, Surface, Lights and Sky, each a share of the main slider, so a mix can take B's colors with A's shape; Swap and Keep Mix keep the picture with any weights, and Swap leaves B its own part for a track at 0; the note on the picture names held-back tracks; weights saved only when one isn't 100 % ([Mixer](features/mixer.md)) |
| 40a | Lanes open and ruler zoom: Shape, Light and Look open into a row per track, each with its own keys, + and Clear Track, its key selected and edited alone (Turns on a Placement key), the open lanes remembered; the ruler zooms with −, + and Fit buttons or a pinch, up to 1000 points a second, scrolls sideways and keeps the cursor in view, turning the page while playing ([Timeline and video](features/timeline-and-video.md)) |
| 40b | Inspector navigation: ◀ ◆ ▶ on a section heading step through its track's keys and select them (opening a closed two-track lane), a hollow ◆ adds a key to that track; a filter button (and View menu item) shows only the settings that change in the clip, with a red dot on each animated tab ([Timeline and video](features/timeline-and-video.md)) |
| 40c-1 | Checks between the model and the GPU: a test that every saved setting changes what the renderer sends the GPU, a GPU test that the megastructure list misses no option, one `PipelineKey(for:)` shared by the renderer and the test kernels, a GPU test that the gradient strip matches the shader; every picture unchanged to the byte |
| 40c-2 | Cleanup of Batch 4's code: repeated key loops, same-moment tests and turn rules each written once, the camera at the frame's time worked out once (up to three camera blends a frame instead of four), simpler ruler drag and pinch, step history out of the comments of Batch 4's timeline, lane, mark and mixer-weight files; model results, gallery and docs pictures byte-identical |
| 40d | Batch 4's end checks (below): every doc read against the code and corrected; the Bounces tooltip counted one bounce too many; a file with an unknown ground Shape or Pattern opens with the default; three timeline bugs fixed (reopening the open file brings its keys' saved views; an edit a hair off a key starts from that key; a half-typed number is sent before the cursor moves), three more in `bugs.md`; Metal validation clean |
| Bug | A file with a damaged timeline key or mixer: only the damaged part is left out, an alert says what, and the window opens Untitled so Save can't write over the file without it (also for a restored crash backup); a test that a new document part is stored, saved and undone ([Files and presets](features/files-and-presets.md)) |
| 47a | Box and sphere folds: two optional folds after the planes in every iteration (the Mandelbox's own), with Fold limit and Inner and Outer radius; the sphere fold's stretch tracked per point and stepped at 0.9; their own function constant, so shapes without them render byte-identical and no slower; Mandelbox starting values, bars chosen on range sheets; a test that the distance doesn't overshoot ([Shape](features/shape.md)) |

## Batch-end checks

One line per check: when, what it covered, how many points came back and where each went.

- 2026-12-02, code-only read of the docs (step 27c): every doc read against the code in groups;
  real points in every group, all fixed in the docs before the merge.
- 2026-12-02, Metal validation run (whole suite): API validation and shader validation both clean
  (`docs/testing.md`, "Metal validation").
- 2026-12-04, code-only read of the docs (step 34d, end of Batch 3): seven agents, every doc;
  about 45 points, all real, almost all a sentence right for the common case and wrong at an
  edge; fixed in the docs, two in code comments. Two were code bugs, fixed: Fractal's and Base
  Shape's Resets (now listed in the model, with a test). A further agent checked the corrections:
  one was wrong and five loose (a coat's guide value, the random offset, test descriptions), all fixed.
- 2026-12-04, fresh-eyes code review (step 34d): ten points. Fixed: the Shape and Light tabs'
  Resets moved into the model with a test (also a doc-read finding); the window's glow no longer
  depends on the glow's default strength (test added); Frame Shape and Get Out drop an answer when
  the fractal changed meanwhile; iterations clamped where the pipeline is chosen. Parked, six:
  checks between the model and the GPU (`docs/ideas.md`, "Checks between the model and the GPU").
- 2026-12-04, Metal validation run (step 34d): API and shader validation clean, 463 tests;
  warnings only of the known kinds (`docs/howto.md`).
- 2026-12-04, trimming `state.md` (first run, after `v1.3`): 257 lines before, 164 after (with
  the new rules at its top). "Now" went from 120 lines on steps 27c–34d to 11; every line removed
  was already on a feature page, in `docs/plan.md`, `docs/ideas.md`, `docs/howto.md` or its merge
  commit. The sheets pointer moved to "Where things are". Two lines no longer true were fixed
  (timeline lanes' timing, pop-up menus in Known limits); the rule sections were left as they were.
- 2026-12-05, code-only read of the docs (step 40d, end of Batch 4): seven agents, every doc;
  about 70 points, nearly all a sentence right for the common case and wrong at an edge (Bounces
  counted one too many, Keep Mix and the mixer off a key, deleting the last key's turns, opening
  a render, camera undo's timeline exception); fixed in the docs. Two led to code: the Bounces
  tooltip had the same off-by-one, and a file with an unknown ground Shape or Pattern was refused
  instead of taking the default (fixed, `SceneModelTests.anUnknownGroundChoiceKeepsItsDefault`).
  One UI point went to `docs/tweaks.md` (Sky and Banding swatches). A further agent checked the
  corrections: five loose or left contradicting a line on the same page, all fixed.
- 2026-12-05, fresh-eyes code review (step 40d): seven points, all real. One fixed (the ground
  choices, also a doc-read finding). Five bugs to `docs/bugs.md`; the owner chose to fix two
  before the tag (an edit a hair off a key; a half-typed number at a moved cursor). Two guards
  parked in `docs/ideas.md` ("Two guards from step 40d's fresh-eyes review").
- 2026-12-05, Metal validation run (step 40d): API validation clean (611 tests; warnings only of
  the known kinds). Shader validation clean on a second run; the first had three video tests
  fail while another checkout's tests ran at the same time without the shared lock
  (`docs/howto.md`, "Tests"), and they passed alone and on the locked rerun.
- 2026-12-05, trimming `state.md` (step 40d): 214 lines before, 184 after. "Now" went from
  Batch 4's step-by-step account to the current step; everything removed was already in this
  file's table and step sections or on feature pages. The releases decision moved to "Owner
  decided", the notary profile to "Machine setup"; the undo rule now names the timeline's
  camera-key exception (no longer true without it). Rule lines that repeat `CLAUDE.md` were left.

# Part 2 — improving a working app

Agreed with the owner 2026-11-30. How it works:
- **Batches:** work in themed batches of 3–5 steps, chosen with the owner from `docs/ideas.md` and
  written here before they're built. Finish a batch, the owner uses the app for a while, then re-read
  the next batch's outline with them and adjust it. Steps keep numbering on from 15.
- **Kinds of session:** feature steps, bigger bugs and a cleanup every few steps run through
  `/next-step` ("Kind of session"); tweaks and small bugs run through `/light-step`.
- **Cleanup** also uses the review skills for each area:
  `swiftui-pro` on `Foldscape/UI/`, `swift-concurrency-pro` on the renderer, final render and video,
  `swift-testing-pro` on `FoldscapeTests/` (steps 20 and 26). Ignore their feature-folder advice:
  the layer folders are fixed (owner agreed).
- **Versions:** tag `main` at the end of each batch (`v1.1`, `v1.2`, …). `v2.0` is the end of
  Batch 8 (zoom forever); every batch before it stays `v1.x` (owner, 2026-12-06). Before the `v2.0`
  tag, beyond the usual batch end: every item in `docs/hand-checks.md` done, the README and its
  pictures showing deep zoom first, and release notes covering everything since `v1.0`.
- **End of a batch:** before tagging, every check in `docs/howto.md`, "Batch-end checks" (the
  code-only read of the docs and the fresh-eyes code review: owner, 2026-12-02), plus its
  "Project-specific checks". What each found is noted under "Batch-end checks" below.
- Start a step's session with `/next-step` (`.claude/skills/next-step/`).

Batches are chosen from the owner's wishes and `docs/ideas.md` (marked "Planned: step N" there; the
details stay in that file). The batches after the current one are outlines: before starting each,
re-read it with the owner after they've used the app, and adjust.

## Before Batch 3 — Housekeeping, sliders, headlight (part of `v1.3`)

Re-ordered with the owner 2026-12-01 (after `v1.2`): the open bug, small tweaks, autosave and the
docs overhaul first, then making a missed field unable to reset silently (27a–d, done); then the sliders, which bother the owner now and which
every later step adds more of; then the headlight's beam, so its controls use the new ranges.

### 28 — Sliders
Done (28a the slider control, 28b its ranges): `docs/features/inspector.md`. Left for later: the
Shape tab's bars (steps 41–42, with sheets across the presets). The bars that small sheets
couldn't judge were judged on bigger tiles in a light session (2026-12-05): a far light's Size
became curved, the rest were kept.

### 29 — Headlight beam
Done: [Lights](features/lights.md). The headlight has a beam (width, soft edge), a fall-off and an
on/off switch; a new one is an even fill light. 29b (owner asked, 2026-12-02): Distance carries
it ahead of the camera along the view, and Size softens the shadows that show there.

## Batch 3 — Materials → `v1.3` (outline)

The surface was matte (Lambertian): chalk-like. Other materials come from a standard GGX microfacet model
(roughness, metal, Fresnel built in), importance-sampled, with the lights through next event estimation
(on the fractal since 30a). Step 31
measured how many more samples a shine needs: a metal three to four times, a non-metal's shine almost none.

### 30 — Roughness and metal
- **30a On the fractal:** done: [Surface](features/surface.md). Roughness and Metal sliders
  (Surface tab); GGX, importance-sampled, every light's highlight through next event estimation.
- **30b Shiny ground:** done: [Ground](features/ground.md). The ground has its own Roughness and
  Metal (Light tab), through the same shine as the fractal.
- **30c Ripples:** done: [Ground](features/ground.md). Ripples, Ripple size and a Pattern
  (Waves, Rings, Choppy) tilt what the ground reflects; the ground itself stays flat.

**Done when:** two sliders turn chalk into satin, polished stone or gold; the sun puts a highlight on
shiny surfaces; the ground can reflect the fractal; the furnace test passes (no material reflects more
than it receives); old files stay matte.

### 31 — Noise check
Done: [Rendering](features/rendering.md) (Decisions, "Sample numbers") and
[Surface](features/surface.md) (Decisions). 31a measured shiny scenes on `SampleSheets`: a
non-metal's shine costs almost nothing, metals three to four times the samples, and shiny
grounds were held back by bright speckles. 31b cured the speckles (a highlight met after a matte
bounce is widened). The parked speed ideas were weighed and not chosen.

31c (owner asked, 2026-12-03, from a saved scene of a polished metal shape on a mirror ground
that still glittered at 1024 samples): done, [Surface](features/surface.md). Glitter smoothing,
a slider on the Surface tab, default 0.

### 32 — Clear coat
Done: [Surface](features/surface.md). Coat and Coat roughness (Surface tab): a clear glossy
layer over the surface, matte or shiny, with the color under it darkened as a wet stone's is.

### 33 — Material presets
- **33a The menu:** done: [Surface](features/surface.md). Material → Choose on the Surface tab:
  finishes keep the colors, metals set their own; one click, one undo step; the mixer and
  timeline blend the numbers.
- **33b A material per color:** done: [Surface](features/surface.md). Roughness and Metal per
  color (a checkbox under the Material menu, then in each color's swatch), for plane, gradient
  and top colors; tried on `FinishSheets.trial` first (owner chose to build it, 2026-12-04).

### 34 — Inspector layout, cleanup, batch-end checks
Split in four (owner agreed, 2026-12-04; 34c added the same day), layout first so the cleanup also tidies any regrouped code:
- **34a Inspector layout:** done: [Inspector](features/inspector.md) (Decisions). The Surface
  tab became two sections, Color and Finish, each with its own Reset; the Light tab stays
  whole; the Shape tab waits for steps 41–42. View and Samples stay in the toolbar as menus that
  drop down. No second settings panel on the left (owner agreed, 2026-12-04).
- **34b Cleanup:** done. Four areas tidied in parallel, as in step 26; the stale-comment tweaks
  were folded in. The Metal validation warnings on the tweaks list turned out to come from MetalFX
  and SwiftUI, not Foldscape's calls (`docs/howto.md`, "Metal validation run").
- **34c Tooltips:** done: [Inspector](features/inspector.md) (Decisions). Every row of the
  Surface, Light and Camera tabs has a tooltip, written for someone making pictures rather than
  someone who knows fractals; the tooltip is a required argument of every row, and
  `InspectorHelpTests` holds the rest.
- **34c-2 Shape tab tooltips** (owner agreed, 2026-12-04): the same for the Shape tab's rows
  (Placement, Fractal, Base Shape, Fold Planes, the transforms), in the same tone, so the tab is
  explained while the owner uses the app between batches. Moved forward from the shape review (now step 42), which now
  only updates the tooltips of rows the shape review changes. **Done when:** no Shape row passes
  `help: nil` and `InspectorHelpTests` checks every tab (its Shape list goes), checked by hand.
  Done: [Inspector](features/inspector.md) (Decisions).
- **34d Batch-end checks:** done: "Batch-end checks" above. Then tag `v1.3`.

## Before Batch 4 — Bugs and export timing (part of `v1.4`)

Re-ordered with the owner 2026-12-04 (after `v1.3`): the open bugs first, then timeline lanes
(owner: "we keep pushing the timeline improvements off"), then the shape review.
- **Bugs:** each open entry in `docs/bugs.md` gets a short session of its own. The clipped
  timeline row goes in a housekeeping session with `docs/tweaks.md`, unless step 38's lane rows
  replace it first.
- **Export timing** (Claude suggested 2026-12-04): the export-time bug together with
  faster draft videos (`docs/ideas.md`, Rendering speed; owner asked 2026-12-03). Split in two
  (owner agreed 2026-12-04):
  - **a, done:** measured, and the dialogs' time now comes from a short trial render
    ([Final render](features/final-render.md), Decisions).
  - **b, done:** frames are written while the next renders, up to three at once (owner chose
    three over one, 2026-12-04; [Timeline and video](features/timeline-and-video.md), Decisions).

## Batch 4 — Timeline lanes → `v1.4` (outline)

Today every key holds the whole scene, so it's hard to tell what a key does. Split the timeline into
tracks, each with its own keys, shown as lanes. The design, what other programs do and the sources:
[research/timeline-lanes.md](research/timeline-lanes.md) (agreed with the owner 2026-12-05, step 36).

### 35 — Scene rules into the model
Done: [Timeline and video](features/timeline-and-video.md) (How it works, Decisions). The edit
rules are `SceneDocument` in Model with tests; the reset rules had already moved in step 34d.
Typed Yaw and light Azimuth wrap round (owner agreed, 2026-12-04).

### 36 — Design
Done: [research/timeline-lanes.md](research/timeline-lanes.md), "The design". Eight tracks in the
file (Camera, Placement, Shape, Surface, Lights, Sky, Lens, Post), five lanes on screen (Camera,
Shape, Surface, Light, Look) that open into their tracks; a key holds its whole track; an edit keys
only its own track. Owner's choices (2026-12-05): lanes that open, the name "Look", a key pinning
its whole track, a red dot for animated settings, an edit between keys adds a key at once, a
full-turns number rather than a Spin behavior.

### 37 — Tracks in the model and file
Split in two (owner agreed 2026-12-05). Light ids were left out: a missing field takes a default,
so lights can get ids by their place in the list whenever a lane per light needs them
(`docs/ideas.md`). The file version goes up only for files with keys, so presets, rendered images
and files without keys still open in 1.3.

**37a — Tracks, playback and file** (nothing new on screen). Done:
[Timeline and video](features/timeline-and-video.md) (How it works, Decisions).
- The track list as data in the model: every setting, where it lives in `SceneModel`, which track
  holds it; a test that every setting is in exactly one track. Lanes are display only.
- Keys per track, each holding its whole track; each track plays on its own with today's blend
  rules and easing; a track with no keys uses the live scene's value. The smooth path stays on the
  Camera track. A light that follows the camera takes its turn from the Camera track.
- The file stores tracks by name (version 2 when there are keys). Old timelines convert: each key
  becomes a key in every track, then keys equal to both neighbours are dropped, and a track whose
  keys are all equal keeps only its first; converted key ids are worked out from the old key and
  the track, so old video folders still resume.
- The strip shows one mark per moment where any track has a key; moving, easing and Delete act on
  every track's key there (step 38's All keys row). Edits key every track, as today.

**Done when:** an old clip plays exactly as before (the gallery's fly-around picture unchanged, and
converted clips compared frame by frame), and files and video folders round-trip.

**37b — Edit rules per track.** Done: [Timeline and video](features/timeline-and-video.md)
(How it works, Decisions). In `SceneDocument`, an edit keys only its own track (on a key it
changes the key; between keys it adds one; in an empty track it changes the live value); Add Key
keys every track; a new key between two others takes the easing of the key before it, one before
the first the default (on a mark another track keys, that mark's easing); clearing a track keeps
its value at the cursor. Also: any edit that adds a key is an undo step, a camera move included,
and Add Key fills in the tracks a mark lacks.

**Done when:** a new clip can move the camera while colors change on a different schedule (a model
test, nothing new on screen yet).

### 38 — Lane editing
Split in four (owner agreed 2026-12-05; 38b split from the first 38b the same day).

**38a — The lanes strip.** Done: [Timeline and video](features/timeline-and-video.md) (How to
use, Decisions). A control line above a full-width ruler (two lines in a narrow strip); All keys
and five lanes, each with a +, Clear Lane, dimmed while empty; clicking a key selects it and the
key controls act on it; hollow keys; the lanes fold away. Fixed the clipped timeline row.

**38b — Hover list.** Done: [Timeline and video](features/timeline-and-video.md) (How to use,
How it works, Decisions). Hovering a key lists what it changes against its track's previous key
("Yaw -126° → -66°"), one list per track keyed there; a track's first key says so; long lists are
cut short; colors say only "changed". The list compares the keys' saved settings value by value,
with a table in the model naming each value; a test fails for a value with no name.

**38c — Inspector marks.** Done: [Timeline and video](features/timeline-and-video.md) (How to
use, How it works, Decisions). A red dot on every row that changes in the clip; a tint on the
rows the selected key changes (any selected key, not only a clicked one; none while playing);
section headings carry their rows' marks, open or closed; vectors marked per axis (owner agreed
2026-12-05). Clicking a lane's key opens its tab (Look opens Camera); an All keys key leaves the
tab alone.

**38d — Full turns.** Done: [Timeline and video](features/timeline-and-video.md) (How to use,
How it works, Decisions). A Turns box on a Camera or Shape lane's key; the shape spins about the
world's up axis (owner chose it over the shape's own axis and a per-key choice, 2026-12-05).

The step as first planned:
- The strip: one ruler, an All keys row (dragging a key there moves every track's key at that time,
  refused if a key would pass its neighbour), five closed lanes showing their tracks' keys merged,
  dimmed while empty, a + per lane. Clicking a key selects it; time, easing and Delete act on it.
  Laid out to fit a narrow window (fixes the clipped timeline row, `docs/bugs.md`).
- Seeing what a key does: hovering lists what it changes against the track's previous key; a key
  that changes nothing is drawn hollow; clicking a key highlights the inspector rows it changes; a
  red dot marks every setting that changes in the clip.
- **Full turns** (owner agreed, 2026-12-04): a Camera or Placement key can add whole turns on the way
  to the next, so two keys make a perfect spin (built in 38d, above). Its key
  field is stored with step 37's new file format, so no second file change is needed.

**Done when:** the owner can build a short clip lane by lane, and each key shows what it changes.

### 38b-2 — CI on GitHub: dropped (owner, 2026-12-05)

Tried in one session, then dropped. GitHub's Macs are slow and virtual, with no real GPU: the build
and `scripts/check-docs.py` worked there, but any GPU job bigger than a tiny one hung, and with it
the whole test run (most tests run on the main actor, so one stuck GPU wait blocks the rest). CI
could only have run the model tests, and every step would have waited on it. The tests run with
`scripts/test.sh` on the Mac in each session instead. The work (`.github/workflows/ci.yml`,
`scripts/test.sh --ci`) is kept under the tag `ci-attempt-2026-12-05`.

### 39 — Mixer weight per track
Done: [Mixer](features/mixer.md) (How to use, How it works, Decisions). A Tracks button opens a
weight per track B carries (Shape, Surface, Lights, Sky), each a share of the main slider; Swap
works track by track. Owner chose bars over on/off switches (2026-12-05). The mixer resting
between keys only for tracks with keys was moved to step 40 (owner agreed 2026-12-05), and fixing
mixes between unrelated symmetries to Batch 5.

### 40 — Polish and cleanup
Split in four (owner agreed 2026-12-05). Value strips on lane rows were parked (owner agreed
2026-12-05; `docs/ideas.md`, "Timeline lanes, later"): a Surface strip has no one color to show,
and the hover list already says what a key changes. The mixer keeps resting between keys for every
track (owner decided 2026-12-05; [Mixer](features/mixer.md), Decisions).

- **40a — Lanes open, ruler zoom.** Done: [Timeline and video](features/timeline-and-video.md)
  (How to use, How it works, Decisions). The Shape, Light and Look lanes open into one row per
  track, each with its own keys, + and Clear Track; a track row's key is selected and edited on
  its own (Turns on a Placement key). The ruler zooms (−, +, Fit, and pinch, up to 1000 points a
  second) and scrolls sideways; the cursor stays in view, also while playing.
- **40b — Inspector navigation.** Done: [Timeline and video](features/timeline-and-video.md)
  (How to use, How it works, Decisions). ◀ ◆ ▶ on a section heading, shown while its track has
  keys, step through that track's keys and select them; a hollow ◆ adds one, a filled ◆ does
  nothing (owner, 2026-12-05); a filter button shows only the animated settings, keeping the tabs,
  with a red dot on each animated tab (owner, 2026-12-05).
- **40c — Cleanup.** Split in two (owner agreed 2026-12-05).
  - **40c-1 — Checks between the model and the GPU.** Done ([Rendering](features/rendering.md),
    How it was checked; `docs/testing.md`): every setting changed alone must change what the GPU is
    sent (`SettingReachesGPUTests`); the megastructure list misses no option
    (`ExtendedStackTests`); one `PipelineKey(for:)` for the renderer and the test kernels; the
    gradient strip agrees with the shader (`GradientAgreementTests`). The other two points were
    left (`docs/ideas.md`).
  - **40c-2 — `/simplify` on Batch 4's code.** Done ([Timeline and video](features/timeline-and-video.md),
    How it was checked): one helper for a moment's keys, one same-moment test, the camera at the
    frame's time worked out once, simpler ruler gestures, step history out of the comments in
    Batch 4's timeline, lane, mark and mixer-weight files (the `AppState` and `Inspector` files
    still have theirs); every picture and model result unchanged. Bigger caches were parked (`docs/ideas.md`).
- **40d — Batch-end checks.** Done ("Batch-end checks" above), then tagged `v1.4`. The owner had
  three of the bugs found fixed before the tag (2026-12-05), each in a session of its own.

## Batch 5 — Shape review → `v1.6` (outline)

The owner wants every fold, transform and shape option checked for whether it helps make a pleasing
image. Re-ordered 2026-12-04 (owner agreed): the review comes before the thumbnails, so no
thumbnail is drawn for an option the review cuts.

### 41 — Review sheets
One sheet per shape control (folds, transforms, symmetry, base shape, megastructure options) across its
range, including the Shape tab's bars that step 28b left (`docs/features/inspector.md`). No app change.

**Done when:** the owner has decided per control: keep, cut, re-range, rename or merge; written in the
Shape page's Decisions, plus which new options step 44b should try.

### 42 — Apply the review
The Shape tab: the decisions, updating the tooltips of the Shape rows it changes (written in 34c-2) and the morph slider in Base Shape (idea).
Also consider: mixes between unrelated symmetries vanish part-way (`docs/ideas.md`, Mixer; moved
from step 39, owner agreed 2026-12-05).

**Done when:** the Shape tab matches the decisions; old files and presets load and look the same (map or
clamp removed settings); every row has hover text.

### 43 — Thumbnails
A thumbnail renderer: small pictures (~112 px, ~12 samples) on a background queue, never stalling the window.
- **43a Symmetry thumbnails:** a picture per choice in the Symmetry menu (idea).
- **43b Preset browser:** presets as a grid of pictures instead of the text menu, also for filling
  mixer B (idea). Decide here, with the owner, whether it goes in a left sidebar for things to
  browse and pick from (this browser, then step 45's strip), while settings stay in the one
  inspector on the right (raised 2026-12-04).

**Done when:** both show pictures; the window keeps orbiting at 60 fps while they render.

### 44 — Slice and new shape options
- **44a Slice:** a cutting plane to see inside (idea).
- **44b New options:** those step 41 asked for. Candidates: plane offsets, free centre in the symmetry
  wedge, fold-and-cut base shapes, smooth folding (ideas: Shapes and formulas). May split further.

**Done when:** a slice opens the fractal to its inside; each new option is on screen and in the mixer.

### 45 — Randomize and Mutate
Buttons for a random scene and a variation of the current one, within the ranges the review set (idea);
"fill B with a variation of A" for the mixer. Recent results stay as a strip of small pictures (43's
thumbnails) to click back to, so a good one is never lost (idea: From gpucaster-mac), in the place
step 43b chose.

**Done when:** most random results are worth looking at (judged on a sheet of ~20), each press is one
undo step.

### 46 — Cleanup
Then the batch-end checks and tag `v1.6`.

## Batch 6 — New kinds of shape → `v1.5`

Chosen 2026-12-04. Started before Batch 5 is finished (owner, 2026-12-05): nothing here depends on
Batch 5, and Batch 5's review sheets, thumbnails and Randomize then cover the new folds too. Whichever
batch finishes first takes the next version tag, so this one is `v1.5` and Batch 5 becomes `v1.6`
(owner agreed, 2026-12-05). Steps numbered on from Batch 5's.
Brings in softer, more organic shapes beside today's architectural ones (the owner likes both), and is
the first real test of the formula boundary (only `distanceEstimate()` knows the formula).

### 47 — Box fold and sphere fold
- **47a Box and sphere folds:** optional steps after the mirror planes in each iteration (box fold
  with a fold limit; sphere fold with inner and outer radii), a running derivative in the distance
  estimate so the sphere fold's stretch is undone per point, the bounding ball widened for them; off
  by default, so every existing scene draws as before. Mandelbox-, Kali- and pseudo-Kleinian-like
  shapes the mixer can blend into (Julia-style: each copy still scales about the centre).
- **47b Mandelbox mode and presets:** adding each point's starting position every iteration (the true
  Mandelbox), negative scale if sheets show it earns a place, and presets chosen from sheets.

**Done when:** turning the folds on gives rounded, porous shapes on screen; with them off every picture
is unchanged to the bit; the default scene is no slower (measured).

### 48 — Per-iteration fold recipes
Which fold set (planes, box, sphere) runs on which iterations, e.g. "CTT" (dom767's hybrid KIFS).

### 49 — Second formula family (if wanted)
A true second formula (Mandelbulb), hybrids. Re-read with the owner before starting.

### 50 — Cleanup
Then the batch-end checks and tag `v1.5`.

## Batches 7 and 8 — Deep zoom (agreed; after Batch 6)

Owner, 2026-12-01: "it's a fractal — we want to zoom forever." Today float stops new detail at about
10⁻⁵ from the surface (`docs/features/shape.md`, Known limits). Research, sources and a check against
the code: `docs/research/deep-zoom-precision.md`; read it before starting either batch. Steps numbered
when each batch starts.

**Where it fits** (order chosen 2026-12-04: Batch 6 → 7 → 8). After the formula has settled, so the
precision work ports a finished formula once:
- After Batch 5 (step 44 may add shape options) and Batch 6: double-float must cover sphere and box
  folds too, and perturbation only works exactly where every step is a fold, turn, shift or uniform
  scale. A sphere fold (an inversion) or a Mandelbulb is not one, so Batch 8 must know which steps the
  formula has. A shape option added after Batch 7 needs a double-float version and either a
  perturbation rule or a stated depth limit.
- Independent of the lanes (Batch 4): the deeper camera in Batch 8 can be a new optional field (no
  file version bump), and zoom keys blend by the zoom's logarithm in the lanes.
Batch 7 is the safe stage (established method); Batch 8 is research-grade and goes last.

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
- **Cleanup.** `/simplify`; the research note updated with what was measured. Then tag the next `v1.x`.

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
- **Cleanup.** `/simplify`; docs and the research note brought up to date. Then tag `v2.0`
  ("Versions" in Part 2 lists what it needs beyond a normal batch end).

## Batch 9 — Architecture (candidate)

Not yet agreed; three of the owner's own requests point here (2026-11-29 and 2026-11-30). Chosen
after Batch 8, or between Batches 7 and 8 if the owner wants it sooner; each part then needs a
double-float version (Batches 7 and 8, "Where it fits").
- **Shape editor:** the base shape built from parts (`docs/ideas.md`, Shapes and formulas).
- **KIFS buildings:** a slice of the fold stack wrapped onto a building outline (same section).
- **Fly camera:** WASD and mouse-look, slowing near surfaces, for flying through a fractal city
  (`docs/ideas.md`, Camera).
