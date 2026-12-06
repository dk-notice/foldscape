# State

Updated: 2026-12-05 (step 40c-2 done)
Last workflow retro: 2026-12-05, afternoon (`/workflow-retro`, after step 38c; the next one covers what came after)

<!-- template:start state-rules -->
A current snapshot, rewritten at the end of every step, never appended to. How a feature behaves
belongs on its page in `docs/features/`; working rules are in `CLAUDE.md` and `docs/plan.md`.
Don't repeat those here: point to them.

Keeping it short without losing anything:
- **"Now" covers the current batch only.** Finished batches are in `docs/plan.md`'s table; a
  finished step's detail is on its feature page and in its merge commit.
- **Nothing here repeats another doc.** A line that would is a pointer instead.
- **Rules are never cut to save space.** A rule leaves this file only to a place every session
  reads, or when a test enforces it (then name the test).
- **Before deleting a line, give it a home** if it holds anything not written elsewhere (a feature
  page, `docs/plan.md`, `docs/ideas.md`, `docs/tweaks.md`).
- At each batch end, a fresh agent lists stale or repeated lines (`docs/howto.md`, "Batch-end
  checks").
<!-- template:end state-rules -->

## Now

- **Batch 3 (Materials) is done and tagged `v1.3`, and Foldscape 1.3 is published**
  (https://github.com/dk-notice/foldscape/releases/tag/v1.3). Every finished step is in the table
  at the top of `docs/plan.md`; Batch 3's end checks are under "Batch-end checks" there.
- **Releases (owner, 2026-12-04):** each batch's tag becomes a notarized download on GitHub
  Releases, made by `scripts/release.sh` (`docs/features/releases.md`). The `foldscape-notary`
  keychain profile is already set up on this Mac.
- **Order chosen** (2026-12-04; `docs/plan.md`): the open bugs (one session each) and export
  timing; Batch 4, timeline lanes (steps 35–40, owner: lanes kept being pushed off); Batch 5,
  shape review (41–46); Batch 6, new kinds of shape; Batches 7 and 8, deep zoom; Batch 9,
  architecture (candidate).
- **Batch 4 (timeline lanes) under way.** Step 35 done (2026-12-04): the edit rules are
  `SceneDocument` in Model (`docs/features/timeline-and-video.md`); typed Yaw and light Azimuth
  wrap round (owner agreed). Step 36 done (2026-12-05): the lanes design is agreed, eight tracks
  shown as five lanes (`docs/research/timeline-lanes.md`, "The design"; the owner's six choices are
  in `docs/plan.md`, step 36). Step 37 split in two (owner agreed 2026-12-05); 37a done: tracks in
  the model and file, old clips converted. 37b done: an edit keys only the tracks it changes, any
  edit that adds a key is an undo step, Add Key fills a mark only some tracks key
  (`docs/features/timeline-and-video.md`). Light ids were parked, and the file says version 2 only
  when it has keys. Step 38 split in four (owner agreed 2026-12-05); 38a done: the lanes strip
  (All keys and five lanes, a selected key, hollow keys, lanes fold away, two control lines when
  narrow; the clipped timeline row is fixed). 38b done: hovering a key lists what it changes, from one table naming every saved
  value (`SettingName`). 38c done: inspector marks (a red dot for what the clip animates, a tint
  for what the selected key changes, on headings too; a lane's key opens its tab). 38d done: full
  turns, a Turns box on a Camera or Shape lane's key; the shape spins about the world's up axis
  (owner chose it, 2026-12-05). Step 39 done: a weight per track in the mixer (Shape, Surface,
  Lights, Sky; bars, owner chose 2026-12-05; `docs/features/mixer.md`); mixes between unrelated
  symmetries went to step 42 (owner agreed). Step 40 split in four (owner agreed 2026-12-05;
  `docs/plan.md`): value strips parked, and the mixer keeps resting between keys for every track
  (owner decided). 40a done: Shape, Light and Look open into a row per track with its own keys,
  and the ruler zooms (−, +, Fit, pinch) and scrolls (`docs/features/timeline-and-video.md`).
  40b done: ◀ ◆ ▶ on inspector section headings step through their track's keys (a filled ◆
  does nothing, owner decided), and a filter button shows only the animated settings, tabs kept,
  with red dots on animated tabs (owner chose it). Step 40c split in two (owner agreed
  2026-12-05); 40c-1 done: tests that every setting reaches the GPU, that the megastructure list
  misses no option and that the gradient strip matches the shader, and one `PipelineKey(for:)`
  for the renderer and the test kernels (`docs/plan.md`, step 40c). 40c-2 done: Batch 4's code
  tidied with every result byte-identical, step history out of the comments of its timeline, lane, mark and
  mixer-weight files; bigger caches for
  the strip and inspector parked under "The window while scrubbing" (`docs/ideas.md`).
- **No CI** (owner, 2026-12-05): step 38b-2 (CI on GitHub) was dropped. GitHub's virtual Macs
  have no real GPU, so CI could only run part of the tests and made steps wait. The attempt is
  tagged `ci-attempt-2026-12-05`; `docs/plan.md`, step 38b-2, says what was found.
- **Next:** step 40d (Batch 4's end checks, then tag `v1.4` and publish the release). The reopened-file key cameras (`docs/bugs.md`) waits for its own session. Start each with `/next-step`.

## Where things are

- Rules: `CLAUDE.md`. The plan and finished steps: `docs/plan.md`. How each feature works now and
  why: `docs/features/`. Terms, layers and one frame: `docs/how-it-works.md`. Every control:
  `docs/controls.md`. What is tested: `docs/testing.md`. Maths: `docs/math.md`; sources:
  `docs/references.md`; research write-ups: `docs/research/`.
- Recipes and checklists: `docs/howto.md`. Every step follows its "Docs for a step" checklist.
- Render sheets: `docs/howto.md`, "Choosing a look from render sheets" (the kept sheet suites,
  which to borrow, how to make one).
- Parked and not-wanted ideas: `docs/ideas.md`. Known bugs: `docs/bugs.md`. Tiny changes waiting
  for a `/light-step` session: `docs/tweaks.md`.

## Decisions that steer future work

Only what a step in any area must respect, one line each. How a feature behaves, and why (its
"Decisions"), is on its page in `docs/features/`; working rules are in `CLAUDE.md` and
`docs/plan.md`, Part 2. Don't repeat those here.

### Project
- Swift 6, main-actor by default, model types `nonisolated`. Signed with the owner's Apple
  Development certificate (team `T2XFMRXG55`), so macOS keeps its permissions across rebuilds.
- Git and worktree rules are in `CLAUDE.md`, "How we work"; don't repeat them here.
- The project is outside iCloud since 2026-12-02 (moved out of the synced Documents folder, where
  "name 2.jpg"-style conflict copies kept appearing). `scripts/docs-pictures.sh` still stops on
  such copies; `.gitignore` no longer hides them (2026-12-05), so a stray one shows in
  `git status` instead of a real file like `Batch 4.png` being silently ignored.
- MCP servers not used by Foldscape are denied in `.claude/settings.json` (owner, 2026-12-02);
  computer-use and the app's `ccd_*` servers stay. Connectors that belong to one person's account
  are denied in `.claude/settings.local.json`, which is not committed.

### Rules a step in any area can break
- **A new setting needs a blend rule** (`docs/features/mixer.md`; checklist in `docs/howto.md`,
  "Adding a scene part"), and `clamped()` and `blend` change a copy instead of rebuilding the value
  (`EverySettingTests` holds both). The renderer never sees the mixer or timeline: both blend on the CPU into
  one `SceneModel`.
- **A new setting needs a timeline track:** a line in `TrackSetting.all`
  (`TrackTests.everySettingIsInExactlyOneTrack`), and an on-screen name in `SettingName.all`
  (`KeyChangesTests.everySavedValueHasAName`), and its inspector row tagged with that name
  (`.marked(…)`; `InspectorMarkTests.everySavedValueHasATaggedRow`).
- **A new setting must reach the GPU:** changed alone, it must change the uniforms or the kernel
  (`SettingReachesGPUTests`; one that rightly doesn't goes in its `staysOnTheCPU` with the
  reason). A setting `DistanceEstimate.h` reads only under `extendedStack` goes in
  `Fractal.usesExtendedStack` (`ExtendedStackTests`). A new uniform built in
  `Renderer.encodeSample` or `encodePresent` is added to `SettingReachesGPUTests.sent` too.
- **Files:** a new setting is a new optional key, with no version bump: a missing field takes its
  default, and everything loaded is clamped. No new `forOlderFiles`; the existing three stay
  (`docs/features/files-and-presets.md`).
- **Built-in presets** store every setting (`BuiltInPresetTests`): a new setting fails it until
  they are written out again (`docs/howto.md`, "Adding a scene part").
- **Viewing choices** (debug view, sample target, Denoise, HDR, render settings, timeline cursor,
  the selected key row, the open lanes, the inspector's "only animated" switch, the mixer's Tracks line, the Move picker, the shown light, the remembered headlight, Solo) live in `AppState`: not saved, not undone (the ruler's zoom is the strip's own view state: a pinch changes it at gesture rate). A test that changes a remembered preference puts it back: the test host is the app and shares its preferences. Undo covers
  everything in the scene but the camera; one user action is one undo step. Where an edit at the
  cursor goes and what undo puts back are `SceneDocument`'s rules (`SceneDocumentTests`).
- **Inspector:** a section's Reset is listed in the model (`Material` halves, `Fractal.Section`,
  `Lighting.Section`), and `EverySettingTests` checks each setting is in exactly one list: a new
  Shape, Surface or Light setting goes in one. Every checkbox, and every button that changes the scene, goes through `FileMenu.afterEditing`; checkboxes use
  `toggleRow`; every row takes its tooltip as a required, non-optional `help:` (`row` for anything that isn't a slider;
  `InspectorHelpTests`), in the tone set in `docs/features/inspector.md`, Decisions; every number with a bar goes through `SliderRow`, and a new row's range and curve are chosen on a sheet, its bar defined once in `InspectorBars.swift` (`RangeSheets`; `docs/features/inspector.md`, Decisions). `InspectorCheckboxTests` reads only the `Inspector*` files, so keep inspector
  sections in them. Which tab a new control goes on: `docs/features/inspector.md`, Decisions. A section heading's `marks:` must name one track (its ◀ ◆ ▶; `InspectorMarkTests.everySectionBelongsToOneTrack`), and a new row must be a labelled row or marked, or the "only animated" filter leaves it showing.
- **Nothing SwiftUI observes may change at frame or mouse-event rate** (`docs/features/rendering.md`).
  Measure window speed with `OrbitBenchmark`, window in front (`docs/howto.md`).
- **Random numbers come from pixel and sample index only,** so renders repeat exactly.
- **Matte keeps its own statements in `radiance()`** (`if (glossy) … else …`), so matte pictures
  keep every bit; a matte ground likewise (`GroundModeMatte`), a flat one (`hasRipples`), and a surface without a coat (`coated`). A change to the path tracer is checked with the gallery sheet *and*
  `scripts/docs-pictures.sh` (no picture may change): the gallery alone missed a few changed pixels
  in step 30a (`docs/howto.md`, "Checking a cleanup").
- **A light's highlight goes through `Gloss.lightAlpha`,** which `radiance()` widens by the
  path's `blur` (step 31b): a new shiny layer must use it for its own
  highlight and set `blur` after its bounce, as the clear coat does (step 32), or the speckles come back
  (`GlossRenderTests.aShortRenderOfAShinyGroundHasFewSpeckles` covers the ground only). The
  same lines add Glitter smoothing's widening (`surfaceBend()`, step 31c; never fold it into `surfaceNormal()`: that changed a matte picture's bits): a new
  shiny layer on the fractal should take it too.
- **The fractal's Roughness and Metal at a hit come from `surfaceColour()`'s `finish`**, not
  straight from `material.roughness`/`metal`, which are only the banding's while per-color
  finishes are on (step 33b). A new shiny layer or guide reads the per-hit values.
- **No sample may carry on more light than a white surface would** (`GlossTests`, `FurnaceTests`):
  a new material layer splits the light of one sampled facet, as the clear coat does (`coatAt()`,
  step 32); it doesn't add a lobe on top (`docs/features/surface.md`, Decisions).
- **Function constants** only with a measured speed reason; four today (`docs/how-it-works.md`).
- **Formula boundary:** `DistanceEstimate.h` is the formula's only file; placement wraps it in
  `Placement.h`. There is one formula today (the megastructure is options on it, so the mixer can
  morph between both kinds), so the boundary is untested.
- **Post never restarts the picture,** except the glow's Show and Size
  (`docs/features/lens-and-post.md`).
- Tests worked out on the first default shape use `Fractal.reference` / `SceneModel.reference`.

### Owner decided: ask before changing
The reasons are on the pages named; the feature pages don't say whose choice it was.
- Docs are for a stranger reading on GitHub first (2026-12-01). No per-step notes; bugs and tweaks
  in files, not GitHub issues (2026-12-02). Open source, MIT, public (2026-12-01).
- No third-party packages (2026-11-30).
- Older files must still open, but needn't keep their look (2026-11-30).
- One window, not a document app; a crash backup every 15 s (27b; `files-and-presets.md`).
- The Move picker, with no click-to-select (`lights.md`).
- Zooming out keeps the orbit centre; Frame Shape and Get Out turn the shape about its placed
  middle (22a, 22b; `camera.md`).
- The sun stays the main light; at most three extra lights (`lights.md`). The flashlight button
  is an on/off switch for one headlight, which is one of the three (owner asked, 2026-12-02).
- The headlight is first a low fill light for views from inside a shape (owner, 2026-12-02); its
  starting values were Claude's choice from sheets, on the owner's say (`lights.md`, Decisions).
- The default look (17b, chosen from sheets): the Fractal Dodecahedron's shape and camera, Gradient
  coloring, Cool light, AgX. Fractal Dodecahedron and Fractal Football use Gradient; the other
  presets Planes (27a).
- Sample numbers, and final renders and video raw, never denoised (steps 15, 16; `rendering.md`).
- Over-relaxed marching, frame interpolation and two frames in flight stay dropped (2026-12-01;
  `rendering.md`).
- A reference or gallery picture is re-approved only after the owner has seen it.
- On-screen text in US spelling (2026-11-29; `CLAUDE.md`).

## Owner's direction

- Likes **both organic and architectural** shapes (owner, 2026-12-05). Weigh both when choosing
  what comes after the planned steps.
- **Features first, layout when it's needed** (owner, 2026-12-01): no UI rework ahead of the
  features. Timeline lanes were the exception: the owner moved them to Batch 4, right after the
  bugs (2026-12-04).
- **Everything moves independently** (owner, 2026-12-01): camera, fractal, sun and each extra light.
  Click the surface to light that spot stays parked (`docs/ideas.md`).
- **Zoom forever** (owner, 2026-12-01): no depth limit is the goal. Double-float first (Batch 7),
  then perturbation (Batch 8), after the formula settles; research in
  `docs/research/deep-zoom-precision.md`.
- A 2D Fractint-style app is a separate project for later.

## Open questions

- None.

## Known limits

Each feature page lists its own. These two cut across:

- Float precision: past about 14 iterations at scale 2.75 nothing more appears, and closer than
  about 10⁻⁵ to the surface the picture turns blocky (`docs/features/shape.md`; the fix is Batches
  7 and 8).
- Computer use can't drive the Save panel (movie export), and pop-up menus need full-screen
  control (`docs/howto.md`, "Checking it works").

## Workflow changes to upstream

Changes to how we work that aren't specific to this project, to copy back into
`dk-notice/claude-project-template`. Delete a line once it's been copied.

## Machine setup

- Xcode 27.2 at `/Applications/Xcode.app` (checked 2026-11-29), Metal Toolchain downloaded.
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
