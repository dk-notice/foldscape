# State

Updated: 2026-12-16 (Step 51a complete)
Last workflow retro: 2026-12-06 (`/workflow-retro`, after step 47a)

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

- **Roadmap reset (owner, 2026-12-15):** After a fresh-eyes review and aligning on the visual target
  (Tamas Melykuti's Kaleo gallery — matte mineral/coral/stone KIFS macro photography and smooth
  non-vanishing shape-morph loops), the upcoming plan in `docs/plan.md` is now four steps toward
  `v2.0`:
  - **Step 48 (done)** — cleanup, Priority 1/2 bug fixes
    (`docs/bugs.md` clear), license hygiene (removed 4 third-party Shadertoy GLSL files), test
    isolation, idle `MTKView` pause / VRAM & texture release, and portable `.githooks/pre-push` hook.
  - **Step 49 (done)** — per-plane fold offsets (`simd_float4 planes`, −0.6…+0.6 slider bar,
    byte-identical at offset 0) + solid (non-vanishing) Mixer/Timeline crossfades via nearest-normal
    plane matching and wedge-safe scaling-center folding. Optional 47b true Mandelbox evaluated on a
    sheet and skipped (owner, 2026-12-15).
  - **Step 50 (done)** — per-swatch emissive surface light (curved 0…12 bar, typed 0…100, real
    path-traced bounce illumination, byte-identical when 0) + structural gradient sources (Orbit,
    Cavity, Creases with smooth Swap-symmetric crossfade) + soft fold-plane blending (0…1,
    byte-identical at 0).
  - **Step 51a (done)** — visual hunting studio & UX smoothing: background `ThumbnailRenderer`
    (112 × 84, 12 samples, serialized/cancellable/yielding to viewport interaction, single scratch
    texture pair + LRU cache, wired through `MetalViewport`), collapsible Preset & Symmetry browser
    (`⌥⌘B`), 3×3 Variations grid (`⌥⌘V`) + per-tab Scoped Mutate (`Mutation.swift`), ephemeral Pin
    Snapshot strip (`⌘B`) with Mixer A/B & Timeline handoffs, Shuffle B (`⇧⌘B`, nudging 0 % Mix to
    50 %, owner 2026-12-16), slider-touch auto-pause during playback, and `?` shortcuts popover (`⌘/`).
  - **Next: Step 51b** — curated macro/mineral/specimen preset overhaul (contact sheets first, cut 6
    weak presets, restage 5, refine 2 anchors, add 7 showcase presets, verify museum-specimen morph
    strips, update references/`docs/images/`) + `v2.0` batch-end checks (Metal API & shader
    validation, fresh-eyes review, `state.md` trim, optional `v2.0` tag).
- Finished work on `main`: `v1.4` + step 47a (box and sphere folds) + step 48 (cleanup, bug fixes & license hygiene) + step 49 (per-plane fold offsets & solid shape morphs) + step 50 (structural coloring & emissive surface light) + step 51a (visual hunting studio, pending merge).
- **Antigravity + Claude Code:** `.agents/rules/foldscape.md` loads `CLAUDE.md` and `state.md` in
  Antigravity sessions; both tools share the same branch, test, and doc workflow.
- **Hand checks waiting:** `docs/hand-checks.md` gathers everything only a person can check
  in the app (step 47a's mixer fade first).

## Where things are

- Rules: `CLAUDE.md`. The plan and finished steps: `docs/plan.md`. How each feature works now and
  why: `docs/features/`. Terms, layers and one frame: `docs/how-it-works.md`. Every control:
  `docs/controls.md`. What is tested: `docs/testing.md`. Maths: `docs/math.md`; sources:
  `docs/references.md`; research write-ups: `docs/research/`.
- Recipes and checklists: `docs/howto.md`. Every step follows its "Docs for a step" checklist.
- Render sheets: `docs/howto.md`, "Choosing a look from render sheets" (the kept sheet suites,
  which to borrow, how to make one).
- Parked and not-wanted ideas: `docs/ideas.md`. Known bugs: `docs/bugs.md`. Checks only a person can do in the app: `docs/hand-checks.md`. Tiny changes waiting
  for a `/light-step` session: `docs/tweaks.md`. Going through all three lists between batches:
  `/triage`.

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
- **A new document part** (beside the scene, mixer and timeline in `SceneDocument`) is stored
  by `AppState.document` and saved through `SceneFile.Contents`; every place it needs a line is in
  `docs/howto.md`, "Adding a scene part" (`EveryDocumentPartTests`).
- **Files:** a new setting is a new optional key, with no version bump: a missing field takes its
  default, and everything loaded is clamped. No new `forOlderFiles`; the existing three stay
  (`docs/features/files-and-presets.md`).
- **Built-in presets** store every setting (`BuiltInPresetTests`): a new setting fails it until
  they are written out again (`docs/howto.md`, "Adding a scene part").
- **Viewing choices** (debug view, sample target, Denoise, HDR, render settings, timeline cursor,
  the selected key row, the open lanes, the inspector's "only animated" switch, the mixer's Tracks line, the Move picker, the shown light, the remembered headlight, Solo) live in `AppState`: not saved in files, not undone (the ruler's zoom is the strip's own view state: a pinch changes it at gesture rate). Tests construct `AppState.forTests()` (injected ephemeral `UserDefaults` suite) so remembered preferences never touch real macOS preferences. Undo covers
  everything in the scene but the camera (except a camera change that adds a timeline Camera key); one user action is one undo step. Where an edit at the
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
- **Function constants** only with a measured speed reason; five today (`docs/how-it-works.md`).
- **A new fold that stretches space unevenly** (like the sphere fold) multiplies the running
  `stretch` in `iterate()` and gets a case in `SafeDistanceTests`; one read under its own constant
  goes in `PipelineKey` like `boxAndSphereFolds` (`docs/features/shape.md`, Decisions).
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
- Each batch's tag becomes a notarized download on GitHub Releases (2026-12-04; `releases.md`).
- `v2.0` is the end of Steps 48–51 (owner, 2026-12-15; replaces the old Batch 8 deep-zoom gate).
  Batch-end checks keep fresh-eyes code review, Metal validation, and mechanical scripts, without
  the 7-agent doc-polish ceremony (owner, 2026-12-15).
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
- Test speed left as it is (2026-12-06): measured then, a full `scripts/test.sh` run took
  15–33 s (the tests themselves about 10 s, in parallel) and `scripts/docs-pictures.sh` 50 s;
  shrinking the GPU tests would cost coverage for a few seconds.

## Owner's direction

- **Target look (owner, 2026-12-15):** Matte mineral, coral, bone, and carved-stone KIFS macro
  photography + hypnotic, non-vanishing shape-morph loops (museum specimens on pure black or soft
  cyclorama vignettes, edge-to-edge macro coral/sandstone, symmetry veins, glowing emissive cores).
  Not architectural-only.
- **Visual discovery over fractal math (owner, 2026-12-15):** Owner is not a programmer and doesn't
  work from fractal equations; prioritize visual browsing, variations, snapshots, and mixer morphing.
- **Dropped from the plan (owner, 2026-12-15):** Mandelbulb, true Mandelbox mode (`+ p₀` / negative
  scale, 47b — evaluated on a sheet in Step 49 and skipped), Batch 8's 10⁻⁵⁰ perturbation math, and
  Batch 9's KIFS buildings. Double-float deep zoom (~10⁻¹², `docs/research/deep-zoom-precision.md`)
  stays in the optional backlog if the ~10⁻⁵ float limit ever gets in the way.
- **Features first, layout when it's needed** (owner, 2026-12-01): no UI rework ahead of the
  features.
- **Everything moves independently** (owner, 2026-12-01): camera, fractal, sun and each extra light.
  Click the surface to light that spot stays parked (`docs/ideas.md`).
- A 2D Fractint-style app is a separate project for later.

## Open questions

- **Two organic options for 44b** (Claude suggested 2026-12-05, not agreed): add "twist that
  grows per iteration" and "uneven scale per iteration" to step 44b's candidates.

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

- `/triage` (`.claude/skills/triage/`, 2026-12-06): lists bugs, tweaks and ideas, gives the owner
  a checklist page (fix now / keep / drop, with notes) and applies the choices. Uses only the
  shared lists; the artifact URL in its SKILL.md is Foldscape's own, so the template copy needs a
  "first run creates the page" step instead. Its hook in the batch-end procedure is under
  howto's "Project additions" here; in the template it belongs in "Batch-end checks" itself.

## Machine setup

- The `foldscape-notary` keychain profile for `scripts/release.sh` is set up on this Mac.
- Xcode 27.2 at `/Applications/Xcode.app` (checked 2026-11-29), Metal Toolchain downloaded.
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
