# State

Updated: 2026-12-04 (Batch 3 done and tagged `v1.3`)

The project's current snapshot: where things stand, what's next, and the decisions every step must
respect. Rules for this file:

- "Now" covers the current batch only. Finished batches are in `docs/plan.md`'s table; a finished
  step's detail is on its feature page and in its merge commit.
- Nothing in `state.md` repeats another doc. A line that would is a pointer instead.
- Rules are never cut to save space. A rule leaves `state.md` only to a place every session reads,
  or when a test enforces it (then name the test).
- Before deleting a line, give it a home if it holds anything not written elsewhere (a feature page,
  `docs/plan.md`, `docs/ideas.md`, `docs/tweaks.md`).
- At each batch end, a fresh agent lists stale or repeated lines (`docs/howto.md`, "Trimming
  state.md").

## Now

- Part 1 done (`v1.0`); Batches 1, 2 and 3 done (`v1.1`, `v1.2`, `v1.3`). Every finished step is in the
  table at the top of `docs/plan.md`.
- **Step 27c (documentation overhaul) is done**; its last part,
  27c-4b, was the first code-only read of every doc against the code. `scripts/check-docs.py` checks
  links and named files and suites; run it before every fact-check.
- **Step 27d is done:** a scene setting left out of clamping, blending, undo or Swap can no longer
  reset silently, and `EverySettingTests` reads the scene's settings from the saved JSON, so a
  new one is checked without being listed (what to do for a new part: `docs/howto.md`, "Adding a scene part").
- **Step 28a is done:** every inspector number that had a slider is one strip (`SliderRow`: our own bar, `SliderBar`,
  with the name on it and the number beside it), with fine control and fill from zero; Iterations
  is on it too. How it behaves: `docs/controls.md`, Inspector; how it works and why: `docs/features/inspector.md`.
- **Step 28b is done:** bars chosen from render sheets (`RangeSheets`, opt-in): a curved bar
  that still reaches zero for the lights' Brightness, Sky brightness and Glow Strength; a
  headlight's bar ends at 4; Repeat is logarithmic; Grain's bar is shorter, Fog Distance's and the
  ground's Radius longer. Typing limits and defaults unchanged. The Shape tab's bars wait for
  steps 36–37; five bars the sheets couldn't judge are in `docs/tweaks.md`.
- **Step 29 is done:** the headlight has Beam width, Soft edge and Fall-off, and the flashlight
  button switches one headlight on and off (it comes back as it was). A new headlight is an even
  fill light (all round, fall-off 0, brightness 0.25), chosen on `HeadlightSheets`: five views
  from inside hollows of sunlit presets, the owner's main use for it. A headlight in an older
  file stays an all-round real lamp. **29b:** Distance carries it ahead of the camera along the
  view (a share of the orbit distance; owner asked, 2026-12-02), where its shadows show and Size
  softens them. How and why: `docs/features/lights.md`.
- **Batch 3 (Materials) has begun; the owner kept its outline as written. Step 30a is done:**
  the Surface tab has Roughness (1 matte … 0 polished) and Metal (0 … 1); a shiny fractal shows
  highlights from every light and reflects the sky and itself. New scenes, presets and older
  files stay matte, and matte pictures are unchanged to the bit. The shine's code is
  `Foldscape/Shaders/Gloss.h`; how and why: `docs/features/surface.md`. A follow-up the same
  day changed the tint of light caught between the facets of a rough surface (owner chose it
  from three options after the research in `docs/research/rough-metal-energy.md`): colored
  rough metals are a little darker, as they should be.
- **Step 30b is done:** the ground has its own Roughness and Metal (Light tab, Ground), through
  the same `Gloss.h`: a mirror, brushed metal, still water. New and older grounds stay matte, and
  matte ground pictures are unchanged to the bit. A mirror bounce off the ground isn't counted
  against Bounces, so a reflection is lit as the shape is. How and why: `docs/features/ground.md`.
- **Step 30c is done:** the ground has Ripples (how steep), Ripple size and a Pattern (Waves,
  Rings, Choppy; Light tab, Ground), chosen by the owner from `GroundSheets.rippleSheets`. The
  ground stays a flat plane and only the way it faces is tilted; waves too small for a pixel
  fade out and roughen it instead. New and older grounds stay flat, and flat pictures are
  unchanged to the bit. Ripples stand still and Waves run along x: moving them is parked
  (`docs/ideas.md`, "Moving ripples"). How and why: `docs/features/ground.md`.
- **Step 31 is done (31a, 31b, 31c):** shiny scenes were measured on `SampleSheets` (`shinySheets`,
  `speckles`). **Sample numbers for shiny scenes:** the window's 256 stays; a non-metal's shine
  and a mirror ground settle like matte; a brushed metal ground and rippled water have about
  twice the grain at the same count; a metal surface (gold, steel) needs three to four times
  the samples, so 1024 or more for a still (table: `docs/features/rendering.md`,
  Decisions). The bright speckles of shiny grounds are cured: a light's highlight met after a
  matte bounce is widened to α = 0.4 (owner chose 0.4 from a sheet; `docs/features/surface.md`,
  Decisions). Cost: sunlight a shiny surface throws onto a matte one is blurred and 2 to 3 %
  dimmer; narrowing the widening as samples build up is parked (`docs/ideas.md`). Adaptive
  sampling and quality modes were weighed and stay parked. **31c, Glitter smoothing** (Surface
  tab, default 0, older files open at 0: owner, 2026-12-03): a polished shape with detail
  finer than a pixel glitters and settles slowly (the owner's scene: 16.6 % of pixels still
  off at 256 samples); the slider widens highlights where the surface bends within the pixel
  (3.2 % at 0.5) and makes the picture a little darker and softer, for 11 to 15 % more time
  per sample. At 0 nothing changes.
- **Step 32 is done:** the Surface tab has Coat and Coat roughness: a clear glossy layer over
  the fractal's surface, matte or shiny, with its own sharp reflections; the color under it is
  darkened as a wet stone's is (owner chose the full darkening from a one-off sheet and Coat roughness 0.1
  from `MaterialSheets.coatRoughness`). New scenes and older files have Coat 0, where every picture
  is unchanged to the bit. A coat costs 1 to 3 % per sample. Not on the ground. How and why:
  `docs/features/surface.md`.
- **Step 33a is done:** Material → Choose on the Surface tab: eight finishes (keep the colors)
  and three metals (Gold, Copper, Brushed Steel: also set one plain color). Values chosen on
  `MaterialSheets.presets`, whose sphere and rounded cube (`MaterialSheets.ball()`) showed the
  materials far better than the fractal did; the metals' measured colors came out pale and
  were made deeper (owner chose, 2026-12-04). How and why: `docs/features/surface.md`.
- **Step 33b is done:** Roughness and Metal per color (a checkbox under the Material menu,
  off by default; then each plane, gradient and top color's swatch has its own). Tried first on
  `FinishSheets.trial`; the owner chose to build it. Shows best with Gradient coloring: in
  Planes one plane covers nearly all of several presets, the default shape among them
  (`FinishSheets.planeCoverage`). Off, every picture is unchanged to the bit. How and why:
  `docs/features/surface.md`.
- **Step 34 is split in three (owner agreed, 2026-12-04). 34a is done:** the Surface tab has two
  sections, Color and Finish, each with its own Reset (every material setting is in exactly one
  half: `Material.takeColours` / `takeFinish`, held by `EverySettingTests`). View and Samples
  stay in the toolbar as menus that drop down. The Light tab stays whole; the Shape tab waits
  for the shape review (36–37). No second settings panel on the left; a left sidebar for things
  to browse (presets, step 39's strip) is to be raised at step 39 (`docs/plan.md`).
- **Step 34b is done:** steps 27–33's code tidied in four areas at once (Model, Shaders and
  Renderer, UI, Tests), each agent in its own worktree; nothing on screen changed. Checked: the
  gallery sheet, model results (clamp, blend, mixer, presets, resets) and uniform bytes identical
  to the byte before and after; the 70 docs pictures unchanged; orbit 60 fps before and after. A
  slider row now takes one `SliderTravel` (`bar:`); sheet suites share `TileGrid` and
  `SceneModel.builtInPreset`.
- **Step 34c is done:** every row of the Surface, Light and Camera tabs has a tooltip, written for
  someone making pictures rather than a fractal expert (owner asked for that tone, 2026-12-04: what
  you'll see, one explained term at most, never the label again, about 25 words). Computer use
  can't show tooltips: the owner hovers.
- **Step 34c-2 is done:** the Shape tab's rows have tooltips too, so every inspector row has one;
  a row's `help:` can no longer be nil, and `InspectorHelpTests` checks every tab. Step 37 rewrites the
  tips of the Shape rows the review changes.
- **Step 34d is done: Batch 3's end checks** (results: `docs/plan.md`, "Batch-end checks"). The
  code-only read of every doc found about 45 edge-case errors, all fixed; Metal validation was
  clean. Two Reset bugs were fixed: Fractal's put back the whole fractal, Base Shape's a box of
  size 1. The Shape and Light tabs' Resets are now listed in the model (`Fractal.Section`,
  `Lighting.Section`) with a test. Three fresh-eyes points were fixed; six model-to-GPU check
  gaps are parked (`docs/ideas.md`, "Checks between the model and the GPU"; suggested for step 40).
- **Releases (owner, 2026-12-04):** Foldscape 1.3 is published
  (https://github.com/dk-notice/foldscape/releases/tag/v1.3). Each batch's tag becomes a notarized
  download on GitHub Releases, made by `scripts/release.sh` (`docs/features/releases.md`; needs the
  `foldscape-notary` keychain profile, already set up on this Mac). Raise `MARKETING_VERSION`
  with each tag. The bundle ID is `io.github.dk-notice.Foldscape` since 1.3: computer use is
  granted to that ID now.
- **`v1.3` is tagged. Next: re-read Batch 4's outline (Shape review, steps 35–40) with the owner**
  after they've used the app. Open bugs and tweaks (`docs/bugs.md`, `docs/tweaks.md`) suit a
  housekeeping session first. Start each step with `/next-step`.
- **Sheets have a recipe:** `docs/howto.md`, "Choosing a look from render sheets", lists the kept
  sheet suites and how to make one. A bar the range sheets render is defined once, in
  `Foldscape/UI/InspectorBars.swift`, for the row and the sheet. `HeadlightSheets.caves` are the
  views to borrow for anything that must look right in the dark inside a shape. `MaterialSheets`
  (Roughness across, Metal down, five scenes; Coat and Coat roughness across six surfaces; every preset on a sphere, a rounded cube and the fractal) are the sheets to choose material values from (judge on the sphere first);
  `GroundSheets.shineSheets` is the same for the ground, and `rippleSheets` for its ripples.
- Parked, not planned: the rest of an outside code review's points (`docs/ideas.md`, "From an
  outside code review"; owner: park them; its code-only read became 27c-4b and a batch-end rule; its top point was step 27d);
  GPU profiling in speed steps (`docs/ideas.md`, Working on Foldscape).
- Metal validation (API and shader) was first run on the whole suite 2026-12-02: clean
  (`docs/testing.md`). It is now an end-of-batch check; `scripts/test.sh` fails on a validation report.

Where things are: rules in `CLAUDE.md`; the plan in `docs/plan.md`; how each feature works now in
`docs/features/`; terms, layers and one frame in `docs/how-it-works.md`; every control in
`docs/controls.md`; what is tested in `docs/testing.md`; recipes and checklists in `docs/howto.md`;
maths in `docs/math.md`; parked and not-wanted ideas in
`docs/ideas.md`; known bugs in `docs/bugs.md`; tiny changes waiting for a housekeeping session in
`docs/tweaks.md`.

**Every step:** the docs checklist in `docs/howto.md`, "Docs for a step" (feature page, README,
`testing.md`, pictures, Decisions, fact-check agent, this file).

## Decisions that steer future work

Only what a step in any area must respect, one line each. How a feature behaves, and why (its
"Decisions"), is on its page in `docs/features/`; working rules are in `CLAUDE.md` and
`docs/plan.md`, Part 2. Don't repeat those here.

### Project
- Swift 6, main-actor by default, model types `nonisolated`. Signed with the owner's Apple
  Development certificate (team `T2XFMRXG55`), so macOS keeps its permissions across rebuilds.
- Git: `main` plus one branch per step, deleted after its merge; remote https://github.com/dk-notice/foldscape, pushed by
  Claude when `main` is in a good state (owner, 2026-11-30), never force-pushed. Secret scanning
  and push protection are on (2026-12-02): a refused push is never bypassed.
- The project is outside iCloud since 2026-12-02 (moved out of the synced Documents folder, where
  "name 2.jpg"-style conflict copies kept appearing). `.gitignore` still ignores such copies and
  `scripts/docs-pictures.sh` still stops on them, in case the folder is ever synced again.
- Worktrees are off by default: one session at a time works in the main checkout on a step
  branch; worktrees only for parallel work (owner, 2026-12-02; `CLAUDE.md`, "How we work").
- MCP servers not used by Foldscape are denied in `.claude/settings.json` (owner, 2026-12-02);
  computer-use and the app's `ccd_*` servers stay. Connectors that belong to one person's account
  are denied in `.claude/settings.local.json`, which is not committed.

### Rules a step in any area can break
- **A new setting needs a blend rule** (`docs/features/mixer.md`; checklist in `docs/howto.md`,
  "Adding a scene part"), and `clamped()` and `blend` change a copy instead of rebuilding the value
  (`EverySettingTests` holds both). The renderer never sees the mixer or timeline: both blend on the CPU into
  one `SceneModel`.
- **Files:** a new setting is a new optional key, with no version bump: a missing field takes its
  default, and everything loaded is clamped. No new `forOlderFiles`; the existing three stay
  (`docs/features/files-and-presets.md`).
- **Built-in presets** lack the settings added since step 21, so a changed default for one of those
  changes every preset until the files are written out again (`docs/tweaks.md`).
- **Viewing choices** (debug view, sample target, Denoise, HDR, render settings, timeline cursor,
  the Move picker, the shown light, the remembered headlight, Solo) live in `AppState`: not saved, not undone. Undo covers
  everything in the scene but the camera; one user action is one undo step.
- **Inspector:** a section's Reset is listed in the model (`Material` halves, `Fractal.Section`,
  `Lighting.Section`), and `EverySettingTests` checks each setting is in exactly one list: a new
  Shape, Surface or Light setting goes in one. Every checkbox, and every button that changes the scene, goes through `FileMenu.afterEditing`; checkboxes use
  `toggleRow`; every row takes its tooltip as a required, non-optional `help:` (`row` for anything that isn't a slider;
  `InspectorHelpTests`), in the tone set in `docs/features/inspector.md`, Decisions; every number with a bar goes through `SliderRow`, and a new row's range and curve are chosen on a sheet, its bar defined once in `InspectorBars.swift` (`RangeSheets`; `docs/features/inspector.md`, Decisions). `InspectorCheckboxTests` reads only the `Inspector*` files, so keep inspector
  sections in them. Which tab a new control goes on: `docs/features/inspector.md`, Decisions.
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

- Drawn to **designed, symmetric, architectural** shapes as much as organic ones (folded
  megastructure, Jos Leys's polyhedral KIFS). Weigh this when choosing what comes after the planned
  steps.
- **Features first, layout and lanes when they're needed** (owner, 2026-12-01): no UI or timeline
  rework ahead of the features. Claude says when one is due: timeline lanes (Batch 5) after the
  lighting and materials batches, unless clip-making starts to hurt.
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
- Computer use can't drive the Save panel (movie export) or pop-up menus: the owner checks those.

## Machine setup

- Xcode 27.2 at `/Applications/Xcode.app` (checked 2026-11-29), Metal Toolchain downloaded.
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
