# Step 27c — Documentation overhaul

The docs had fallen behind: the README still described step 0, and everything else was organised by
date (one note per step), so learning how one feature works meant reading several notes. 27c rewrites
the docs for a stranger reading on GitHub, organised by feature. Parts (`docs/plan.md`): 27c-1 README
and pictures (done), 27c-2 controls and overview (done), 27c-3 feature pages (done), 27c-4a testing page and rules (done), 27c-4b every doc checked against the code (done).

## 27c-1 README and pictures (done)

- **`README.md`** rewritten: what Foldscape is, what it can do, a picture of every built-in preset,
  build and run (including choosing another signing team), a tour of the window with a screenshot,
  mouse controls, the inspector's tabs, every menu command and key, mixer and timeline, files, a docs
  index, credits and licence.
- **`FoldscapeTests/DocsPictures.swift`** (opt-in, like the other sheets) renders the default scene and
  every built-in preset at 960 × 600, 512 samples, raw like a final render.
  **`scripts/docs-pictures.sh`** runs it and copies the pictures into `docs/images/` as JPEG (quality
  88: about 70–250 KB each, 1.9 MB for all 14, against about ten times that as PNG).
- **`docs/images/window.jpg`**: the window in its restored size, taken with `screencapture -l` on the
  app's window (Screen Recording permission, no computer use needed), cropped above the mixer strip.

## Decisions

- Pictures are made by the app, not by hand, so they can be remade when a preset or the default look
  changes: run `scripts/docs-pictures.sh`, look at them, commit them with that change.
- JPEG, not PNG: git keeps every version of every picture, and these are for reading, not comparing.
  The reference images used by tests stay PNG.
- The README lists facts read from the code (menus from `FoldscapeApp.swift`, `FileMenu.swift`,
  `PresetsMenu.swift`; mouse controls from `ViewportView.swift`; formats from `FinalRenderSettings` and
  `VideoRenderSettings`; symmetry and base shape names from the model), not from step notes.

## Checked

- All tests pass (375, plus the 6 opt-in sheets skipped). `DocsPictures` passes and writes 14 pictures;
  three were looked at (default, Megastructure, Lichen).
- The screenshot showed one fault, parked in `docs/ideas.md` (Bugs): in a window about 1000 points
  wide the timeline row is clipped.

## 27c-2 Controls and overview (done)

- **`docs/controls.md`**: every gesture in the picture (and what each Move setting changes), the
  toolbar, the keys, every menu command, every inspector section and row, the mixer and timeline
  strip, both render dialogs and every question the app asks. Read from the code: `FoldscapeApp.swift`,
  `FileMenu.swift`, `PresetsMenu.swift`, `ContentView.swift`, `ViewportView.swift`, the `Inspector*`
  files, `LightBall`, `MixerStrip`, `TimelineRow`, `TimelineRuler`, the render dialogs and strips, and
  the alerts in `FoldscapeApp`, `AppState+Files` and `AppState+Autosave`.
- **`docs/how-it-works.md`** replaces `docs/architecture.md`: terms (a glossary), the folders, the three
  layers (each layer's files grouped by job), the shaders and the formula boundary, function
  constants, one frame, the debug views with pictures, mixer and timeline, final renders and video,
  files, presets and undo.
- **Debug-view pictures:** `DocsPictures.debugViewPictures` renders the default scene in Normals,
  Steps, Depth, Distance Estimate and Albedo at 480 × 300 (`docs/images/debug-*.jpg`, 14–76 KB).
  Motion is left out: it is gray while nothing moves. `scripts/docs-pictures.sh` now empties its
  temporary folder first, so a picture no longer made isn't copied again.
- **README:** the full menu table and gesture list moved to `controls.md`; the README keeps the five
  everyday gestures, the tabs, the everyday keys and links. Its docs index lists both new pages.

### Decisions

- `architecture.md` removed rather than kept as a pointer: a pointer page is one more thing to keep
  current. `CLAUDE.md`, the `/next-step` skill, `docs/howto.md` and `state.md` now name
  `how-it-works.md`; `CLAUDE.md` also lists `controls.md` as a doc to update with any control. Old step
  notes keep their mentions as history.
- The README keeps a short version of the controls and links to `controls.md`, so there is one full
  copy.

### Checked

- Every new picture looked at: each view shows what its caption says (the Steps view also shows the
  bounding ball as a disc). Re-running the script left the 14 existing pictures byte-for-byte the same.
- Facts checked against the code while writing (two first-draft errors fixed: colors don't blend in
  Oklab; final renders are tiled for the GPU watchdog, not for memory), then by a separate review
  agent that read both pages against the code. It found six errors, all fixed: the final render's
  default samples are always 256; video sizes are their own list (720p, no 8K); the mixer never blends
  the camera (also wrong in the README since 27c-1); Camera's Reset and rows are never undone, and
  several Resets keep a part; a double-click's focus is an undo step; zooming in moves the target only
  part way towards the spot. It also found a few missing rows and strip buttons, now listed.
- Found while reading: the More sets tooltip says twelve sets, the menu has thirteen. Parked in
  `docs/ideas.md`, Small tweaks (no app code changes in this step).
- All tests pass (375, plus the 7 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.

## 27c-3 Feature pages (done)

One page per feature in `docs/features/`, three or four per session. Each has the same sections (what
it does with a picture, how to use it, how it works, files, how it was checked, not checked, known
limits, history), listed and linked in `docs/features/README.md` (13 pages).

### First session: Shape, Placement, Surface

- **`docs/features/README.md`** (the index and the page template), **`shape.md`**, **`placement.md`**,
  **`surface.md`**. The README's docs list links the folder.
- **Pictures:** `DocsPictures.featurePictures` renders nine at 480 × 300, 256 samples, each the
  default scene with one thing changed: iterations 1, 2, 3 and 12; unplaced and placed; Gradient,
  Gradient at Repeat 4, and Planes (`docs/images/feature-*.jpg`, 280 KB together). A Fold detail 1
  picture was tried and dropped: on the default shape it came out one plain color.

### Decisions

- **Pages don't repeat every row:** "How to use it" walks through the controls that matter and links
  the section of `controls.md` that lists them all, so there is one full list to keep current.
- **The maths stays in `math.md`;** a page explains the idea in a few paragraphs and links the
  sections.
- **"How it was checked" names real tests,** each looked up in `FoldscapeTests/`; measurements come
  from the step notes.

### Checked

- Every new picture looked at. Re-running the script left every existing picture byte-for-byte the
  same.
- A separate review agent read the four pages against the code and the step notes. It found eight
  errors, all fixed: "Mixed" shows only after Keep Mix part-way or between timeline keys, not while
  mixing (`controls.md` said the same; fixed there too); the Symmetry menu was checked with full-screen
  computer use, not by hand, and no check of the Shape pop-up is recorded; each function constant has
  its own reason (only two were timed as loops); the timeline morphs shapes as well as the mixer; the
  twelve More sets came from a recipe, not a sheet; a Shift-drag moves the shape by the pointer's
  movement; one invented number dropped; "same settings" became "same controls". Its gaps were added
  (a morph is saved; Option-drag and right-drag while Move is Fractal).
- All tests pass (375, plus the 8 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.

### Second session: Lights, Sky and fog, Ground

- **`docs/features/lights.md`**, **`sky-and-fog.md`**, **`ground.md`**, linked from the index in
  `docs/features/README.md`.
- **Pictures:** `DocsPictures.featurePictures` now also renders ten more (`feature-lights-*`,
  `feature-sky-*`, `feature-ground-*`, `feature-fog-*`, 252 KB together): the sun alone, plus a fill
  light, plus a headlight; the Warm sky; an endless ground and a disc at the shape's lowest point
  (measured with `Renderer.lowestPoint`, as Show ground does); the ground from a level camera without
  and with fog; that foggy view backlit by a low sun with the default halo and a strong, wide one.
  The test became `async` for the measurement.
- Tried and dropped: the sun flipped to the front (on the default scene it looked the same as the
  default), and the halo in the default view (the sun sits behind the shape, and the halo only
  whitened the sky).

### Decisions

- **Some pictures change more than one thing** when one change alone shows nothing: fog and halo
  need the horizon or the sun in view, so those pictures also lower the camera and turn the ground
  on. The captions say what changed.
- The Sky and fog page shares the default picture (`feature-lights-sun.jpg`) for "Cool" instead of
  rendering the same scene twice.

### Checked

- Every new picture looked at. Re-running the script left every existing picture byte-for-byte the
  same.
- A separate review agent read the three pages against the code and the step notes. It found three
  errors and a near-error, all fixed: the halo has a fixed factor of 0.08 (the reference's); Glow is
  its own Camera tab section, not under Post; the Sky section's Reset doesn't put back the sun's
  color (the Lights section's Reset does); the lowest-point probes go narrow, wide, narrow, not wide
  then narrow. Its smaller points were taken too (headlights can't be dragged or typed in as angles;
  the furnace test has the sun off; `LightColoursTests` checks Cool and Warm only; Ground Reset makes
  a dissolved ground whole; Albedo view and denoiser guides see the ground; the shader functions per
  light). `controls.md` now says Solo also turns fog off.
- All tests pass (375, plus the 8 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.

### Third session: Camera, Lens and post, Rendering

- **`docs/features/camera.md`**, **`lens-and-post.md`**, **`rendering.md`**, linked from the index in
  `docs/features/README.md`.
- **Pictures:** `DocsPictures.featurePictures` now also renders nine more (`feature-camera-*`,
  `feature-lens-*`, `feature-post-*`, `feature-rendering-*`): fields of view 20° and 80°, each with
  the distance changed so the shape keeps its size; depth of field (Aperture 2 %, Focus 0.72 ×, on
  the nearest cubes); glow on; the reference shader's post look; tone map None; and the default
  scene raw at 1 and 16 samples and one sample through the denoiser (full size, no history, as
  `DenoiserTests` does). The pages reuse `feature-lights-sun.jpg` for the default.
- Tried and changed: depth of field at Aperture 1 %, Focus 0.8 barely showed; 2 % and 0.72 do.
- **`controls.md`** now describes the key at the bottom left of the picture and its progress line.
- **Removed** 28 duplicate pictures (`default 2.jpg` and so on), byte-for-byte copies committed by
  mistake in the previous session; nothing linked them.
- **Fixed while reading:** `math.md` gave the default exposure as +2 EV (it is +1.2 since 17b). A
  known limit in `state.md` and steps 22a and 22b ("while mixing towards B with another camera …")
  can't happen: the mixer never carries a camera (`Mixer.swift`), so it was removed. The same +2 EV
  in a code comment (`Post.swift`) is parked in `docs/ideas.md`, Small tweaks.

### Checked

- Every new picture looked at. Re-running the script left every existing picture byte-for-byte the
  same.
- A separate review agent read the three pages and the new `controls.md` paragraph against the code
  and the step notes. It found four errors, all fixed: scrolling back returns exactly only over the
  sky (over a surface the target has moved); the Samples target, HDR and post don't restart the
  picture, and a debug view restarts without a preview; the "done" line also shows the time per
  sample; the 60 fps came from `OrbitBenchmark` and a drag by hand, not from computer use. Its
  smaller points were taken too (a move between keys adds an undoable key; the gallery covers the
  presets' tone curves, not the default post; the denoised picture is a move's first frame; the
  glow multiplies the average glow; Frame Shape beeps with no shape in sight; moves pause playback;
  HDR is on by default; a one-key glow fades in; two known limits added).
- All tests pass (375, plus the 8 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.

### Fourth session: Final render, Mixer, Timeline and video, Files and presets

- **`docs/features/final-render.md`**, **`mixer.md`**, **`timeline-and-video.md`**,
  **`files-and-presets.md`**, linked from the index in `docs/features/README.md`. All 13 pages are
  done, so 27c-3 is done.
- **Pictures:** `DocsPictures.featurePictures` now also renders four more: the default scene mixed
  50 % and 100 % towards Coral (`feature-mixer-coral-*`), and a two-key timeline (the second key
  orbited 60° with the Warm light) at 2 s and 4 s (`feature-timeline-*`). The pages reuse
  `default.jpg` (made like a final render), `feature-lights-sun.jpg` (the default scene, also the
  timeline's first key) and four `preset-*.jpg`.
- **Tried and dropped:** Sierpinski Octahedron, Cathedral and Carved Cube as the mixer's B: their
  halfway mix shows nothing at all (Sierpinski Octahedron from about 25 % to 75 %, also from 40 units
  away). Recorded as a known limit on the Mixer page and parked in `docs/ideas.md` (Exploring).
- **Stray picture copies removed again:** 34 files such as `default 3.jpg`, byte-for-byte copies,
  had come back in the third session's commit, ten minutes after the first 28 were removed. Most
  likely iCloud Drive conflict copies (the project is in a synced Documents folder).
  `scripts/docs-pictures.sh` now stops when it finds any. They kept appearing after the script ran
  (47 "name 2.jpg" copies were committed with this session's pages and removed in the next commit),
  so `.gitignore` now ignores any `name N.ext` file.
- **`controls.md`:** File → Open also accepts older `.json` scenes; the quit button is written as on
  screen (`Save What’s Done and Quit`).
- A wrong example in a code comment (`FinalRenderDialog.swift`, 1.7 GB) is parked in
  `docs/ideas.md`, Small tweaks.

### Checked

- Every new picture looked at. Re-running the script left all 48 existing pictures byte-for-byte the
  same (md5 before and after).
- A separate review agent read the four pages and the linked `controls.md` sections against the code
  and step notes. It found two errors, both fixed: the dialog's example memory figure (taken from the
  wrong code comment; 0.5 GB, not 1.7 GB, for a PNG at 5760 × 3600); and a claim that the Presets
  menu and Save panel can't be driven in the background (menus can, and 12c did save to a new file;
  what's missing is any recorded check of the Presets menu). Its smaller points were taken too:
  timeline keys also blend placement; JSON fields, not timeline keys, are sorted; `MovieTests` checks
  the sRGB tag, the Rec. 709 failure was a trial while building; `GrainSizeTests` checks neighbours
  alike, not a measured grain size; more by-hand items from 14a and 14b; and four things users would
  trip over (a mix never reaches a video or a key without Keep Mix; Save as Preset replaces a preset
  of the same name; the dot stays after orbiting, since undo never moves the camera; the window can't
  be closed during a render).
- All tests pass (375, plus the 8 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.


## 27c-4a Testing page and rules (done)

Split from 27c-4 with the owner (2026-12-02): 27c-4a writes the testing page and the rules;
27c-4b checks every doc against the code.

- **`docs/testing.md`** (new): how tests run, the kinds of test with an example each, a table of
  each feature's suites, the furnace test, reference and gallery pictures and their tolerance, the
  opt-in sheets and pictures, and what isn't tested (gathered from the feature pages' "Not checked"
  sections). Linked from the README.
- **Rules:** `CLAUDE.md` (Documentation, "done when"), the `/next-step` skill (step 5, batch end) and
  `docs/howto.md` (new "Docs for a step" checklist) now say every step updates its feature page, the
  README and `testing.md`, makes pictures with the script, and has a separate agent fact-check the
  changed docs. `howto.md`'s reference-image section keeps the recipes; what the tests render and
  their tolerance moved to `testing.md`.
- **The code-only read** (from the outside code review parked in `docs/ideas.md`): at the end of
  every batch, before tagging, fresh agents read one group of docs each against the code only and
  list where they disagree. Written into `docs/plan.md` (Part 2) and `howto.md`; 27c-4b is the first.
- **Blend rule in "Adding a scene part"** (`howto.md`): the review found the checklist missed it,
  though every setting needs one; the checklist now also says `clamped()` and `SceneModel.blend`
  rebuild the scene field by field, so a part left out silently resets.
- **`docs/plan.md`:** the finished steps (0–27b, about 390 lines) became a table with links to the
  step notes. The blend rules that lived under step 12 moved to `docs/features/mixer.md`, which now
  lists all of them. Three items that existed only in the plan were parked in `docs/ideas.md`
  (timeline ruler zoom, fading between iteration levels, floating tool windows).
- **`state.md`:** trimmed to a snapshot (220 → 151 lines): "Now" is a few lines; the decisions
  keep every rule a step must respect and drop descriptions of how a feature behaves, which are on
  the feature pages.
- **Parked:** a Metal validation run and GPU profiling with Apple's command-line tools
  (`docs/ideas.md`, Working on Foldscape); `Blend.swift`'s comment still pointing at the plan's
  step 12 (Small tweaks: no app code changes in this step).

### Checked

- Three separate review agents: `testing.md` against the tests and scripts; the rules, the plan and
  the Mixer page's blend rules against the code and each other; the `state.md` trim against the old
  version, the docs and the code. Fixed what they found:
  - **`testing.md`:** the script's summary line starts "Passed", not "Succeeded"; the white fractal's
    furnace shortfall comes from paths trapped past 8 bounces, not the marcher; the reference scene
    is the reference fractal, not a box; sample sheets start at 4; GlowSheets' default scenes; HDR
    and older files are tested in part (only how they look isn't); two suites placed in the right
    rows.
  - **Blend rules:** shape kinds morph rather than switch; follows-camera applies to every light; the
    camera, placement, lens and post rules are timeline-only; only four sizes use a log scale; the
    smooth path needs more than two keys.
  - **Lost from the plan:** the review skills used in cleanup steps, and "ignore their feature-folder
    advice", restored in Part 2's Cleanup rule; the reason the mixer is two-way, added to its idea.
  - **Lost from `state.md`:** that glow stays a uniform (it costs nothing measurable), the ground's
    uniforms living in `LightingUniforms`, and the fog's default distance, now on their pages or in
    `state.md`.
  - Two step notes (12a, 13b) pointed at the removed blend rules in the plan; now `mixer.md`.
- All tests pass (375, plus the 8 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.


## 27c-4b Every doc checked against the code (done)

The first code-only read (`docs/howto.md`, "Docs for a step").

- **`scripts/check-docs.py`** (new) settles what a script can: every relative link and `#section`
  resolves (all 77 Markdown files), and every file, test suite and test named in backticks in the current
  docs exists. It found nothing wrong; planted errors of each kind were caught. It runs before every
  fact-check from now on (`CLAUDE.md`, `/next-step`, `howto.md`).
- **Six fresh agents**, each given one group of docs and the code only (no step notes, `state.md` or
  plan): the README and `controls.md`; `how-it-works.md` and `math.md`; three groups of feature
  pages; `testing.md`, `howto.md` and the feature index. Each finding was checked against the code
  before anything was changed. None turned out to be wrong; a few were judged too small to take.
  A seventh agent then checked the corrections themselves and found three of them wrong (undo for
  a new scene part, a camera move while playing, when a notification comes) and four loose; fixed.

### What was wrong

Most errors were a sentence right for the common case and wrong at an edge, or a number left from
the old default scene.

- **Left from the old defaults** (`math.md`): the post-transform's "small twist" (none since 17b),
  the bounding ball "exactly 1.8" (1.78 for today's default), the lens example's camera distance
  (2.3, now 5.6). The README still said the feature pages covered three features "so far".
- **Older files:** three docs said a missing setting takes its default; material, lighting and post
  take the look older files had (`forOlderFiles`), and a newer file is refused.
- **Built-in presets don't store their whole look:** the 13 files hold nothing added since step 21
  (Follows camera, placement, ground, fog, halo, extra lights, glow), and the test that guards this checks six part
  names. The docs now say so; rewriting the files is parked (`docs/ideas.md`, Small tweaks).
- **OpenEXR** holds the glow too, and its scene goes beside it as `name.exr.json` (missing from the
  README and `how-it-works.md`).
- **Final render:** it renders the Shaded view with every light, whatever the window shows, and
  takes the scene when the Save panel is confirmed. The suggested name starts with the scene
  file's name, or "Foldscape", never "Scene".
- **Window:** a debug view restarts at full size, not as a preview; the preview is denoised only
  with Denoise on; the key is in the picture's corner, not under it; dark red doesn't mean "inside"
  in the Distance Estimate view; the window also stops at 128 samples during a video render.
- **Blend rules** (`how-it-works.md`): only the placement turns by quaternion, and only four
  settings use a log scale. Shape page: fold passes take the larger end's, Fold twice either end's;
  a third base shape keeps the two heaviest.
- **Timeline:** Add Key and the key's controls are all always shown (greyed when they don't apply);
  a camera move between keys adds a key, the one camera change Undo takes back; the inspector is
  off during playback.
- **Tests described too strongly:** shared-struct layouts are compared with hand-written numbers,
  not with Metal; the glow test doesn't check where the brightest glow is; resumed video frames
  are pixel-identical (the test compares decoded pixels); three mixer tests render, not two; the
  ground's "from below" test compares four corner pixels; no stored picture uses the default Cool
  light; difference pictures are written by `ReferenceImageTests` only.
- **Checklists** (`howto.md`): a new scene part inside `SceneModel` needs `AppState.Undoable` but no `setX`; `Mixer.Channel`
  has two initializers; `AppState.swapMixerEnds` copies B's parts one by one and was missing;
  `BoundingBallTests` sets every function constant itself.
- **Smaller:** the sun isn't behind the shape in the default view, it is off to the side; a camera
  under the ground still sees the shape lit by it; the fill light sits at least 15° up; toolbar
  labels' capitals; which commands are off when; opening from Finder; the window's title; the
  Dock's progress and the notifications.

### Parked, not fixed (no app code changes in this step)

`docs/ideas.md`, Small tweaks: the built-in presets and their test; five code comments the code has
outgrown.

### Not taken

Slider ranges and rows hidden while a section is off, on the feature pages (`controls.md` is the
full list); the files missing from `how-it-works.md`'s folder tree and tables (small helpers); the
maths of the ground, fog, halo, extra lights and placement, which `math.md` doesn't cover yet and
the feature pages do in words.

### Checked

- `scripts/check-docs.py` passes after the fixes.
- All tests pass (375, plus the 8 opt-in sheets and pictures skipped).
- Not checked on screen: this step changes no app code.
