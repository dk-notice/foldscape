# State

Updated: 2026-12-19 (Step 58a done; next: Step 58b in Batch A)
Last workflow retro: 2026-12-06 (`/workflow-retro`, after step 47a)

<!-- template:start state-rules -->
A current snapshot, rewritten at the end of every step, never appended to. How a feature behaves
belongs on its page in `docs/features/`; working rules are in `CLAUDE.md` and `docs/plan.md`.
Don't repeat those here: point to them.

Keeping it short without losing anything:
- **"Now" covers the current batch only**, and says where it stands and what's next: a finished
  step gets one line at most (its number, its name, anything still open). Its detail (sizes,
  sources, what was tried) is on its feature page and in its merge commit, not here. Finished
  batches and steps are in `docs/finished.md`.
- **Nothing here repeats another doc.** A line that would is a pointer instead.
- **Rules are never cut to save space.** A rule leaves this file only to a place every session
  reads, or when a test enforces it (then name the test).
- **Before deleting a line, give it a home** if it holds anything not written elsewhere (a feature
  page, `docs/plan.md`, `docs/finished.md`, `docs/ideas.md`, `docs/tweaks.md`).
- At each batch end, a fresh agent lists stale or repeated lines (`docs/howto.md`, "Batch-end
  checks").
- **"Workflow changes to upstream" holds only what the owner changed or agreed**, tagged as
  decisions are: never a session's own lessons (those are for `/workflow-retro`).
<!-- template:end state-rules -->

## Now

Batch A — Feel, Flow & Darkroom Calm is under way (`docs/plan.md`, "Upcoming steps"). The last
release is `v2.1` (`8dfa4b3`).

- **Step 56 (done):** Viewport navigation, timeline camera path & camera slots (`docs/features/camera.md`, `lights.md`, `timeline-and-video.md`).
- **Step 57a (done):** Timeline usability overhaul, Quick Loops, Auto-Key & Custom Camera (`docs/features/timeline-and-video.md`).
- **Step 57b (done):** Spline Curve Editor — toggleable in-place graph view inside the Timeline strip (`Curves` pill & `Timeline → Show Curve Editor`) plotting any numeric parameter over time with direct 2D key dragging, optional normalized `[0, 1]` cubic Bézier timing handles on `Track.Key`, **`Smooth Tangents`** (Fritsch–Butland monotone C¹ slopes), and **`Init Keys [0,1]`** (start/end keys preserving current values and middle keys) (`docs/features/timeline-and-video.md`).
- **Step 58a (done):** Inspector darkroom calm & settings pruning — neutral graphite resting slider fills (accent tint on hover/drag only), modified dots & double-click single-parameter reset, inline header `SectionSwitch` on `4D Slice`/`Box & Sphere`/`Fog`/`Ground`/`Glow`, monochrome collapsed status pills (`InspectorStatus`), pruned inactive rows (`Ripple size`/`Pattern`, `Halo size`, `Top color`/`Slope angle`), `Placement` moved to the bottom of `Shape`, `Field of view` above collapsed `Camera → Coordinates`, and `Glitter smoothing` / `Mirror planes` in shared `InspectorDisclosure` sub-groups (`docs/features/inspector.md`).
- **Next:** Step 58b (Chrome polish, Clean Canvas `Tab`, Viewport Quality preview presets/FPS floor & Undo History — ends Batch A, followed by Batch A end checks and optional `/triage`).
- **Antigravity + Claude Code:** `.agents/rules/foldscape.md` mirrors the shared branch, review,
  doc, landing, UI-verification, and hand-check attribution rules for Antigravity sessions.
- **Hand checks waiting:** `docs/hand-checks.md` holds the Step 58a Inspector slider/switch/disclosure check, the Step 57b Curve Editor 2D-drag/Bézier-handle/double-click check, the Step 57a hover-thumbnail/Custom Camera/Auto-Key check, the Step 56 trackpad/mouse/Headlight/slots check, the Step 53 Smoothness check, the Batch 1 duplicate-preset alert and empty-variation/beep checks, the Batch 2 Forms-drag/Iterations-scrub check, plus the optional low-disk-space video export check.

## Where things are

- Rules: `CLAUDE.md`. The plan, visual target, backlog and dropped list: `docs/plan.md`. Finished
  steps (the key to "step N") and batch-end checks: `docs/finished.md`. How each feature works now and why: `docs/features/`. Terms, layers and one frame:
  `docs/how-it-works.md`. Every control: `docs/controls.md`. What is tested: `docs/testing.md`.
  Maths: `docs/math.md`; sources: `docs/references.md`; research write-ups: `docs/research/`.
- Recipes and checklists: `docs/howto.md` ("Docs for a step", "Choosing a look from render sheets",
  "Batch-end checks").
- Parked and not-wanted ideas: `docs/ideas.md`. Known bugs: `docs/bugs.md`. Checks only a person can
  do in the app: `docs/hand-checks.md`. Tiny changes waiting for `/light-step`: `docs/tweaks.md`.
  Going through all three lists between batches: `/triage`.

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
- **A new document part** (beside the scene, mixer, timeline and camera slots in `SceneDocument`) is stored
  by `AppState.document` and saved through `SceneFile.Contents`; every place it needs a line is in
  `docs/howto.md`, "Adding a scene part" (`EveryDocumentPartTests`).
- **Files:** a new setting is a new optional key, with no version bump: a missing field takes its
  default, and everything loaded is clamped. No new `forOlderFiles`; the existing three stay
  (`docs/features/files-and-presets.md`).
- **Built-in presets** store every setting (`BuiltInPresetTests`): a new setting fails it until
  they are written out again (`docs/howto.md`, "Adding a scene part").
- **Viewing choices** (debug view, sample target, Denoise, HDR, render settings, workspace mode,
  window appearance, Viewport Quality popover, Studio Drawer width and active tab, Inspector width,
  decoupled Mixer/Timeline/Studio/Inspector visibility, timeline cursor, the selected key row, the
  open lanes, `showsEmptyLanes`, `showsCurveEditor`, `selectedCurveParameterID`, `autoKey`, transient `unkeyedPreview`, `usesCustomCamera` /
  `customCamera`, `hoveredTimelineKey`, the inspector's "only animated" switch, the mixer's Tracks line, the Move picker,
  trackpad/mouse navigation preferences, transient viewport HUD notices, the
  shown light, the remembered headlight, Solo, variations/shortcuts visibility and ephemeral pinned
  snapshots) live in `AppState`: not saved in files, not undone (the ruler's zoom and active
  drawer/Inspector drag widths are each view's own local state: a pinch or divider drag changes them
  at gesture rate). Tests construct
  `AppState.forTests()` (injected ephemeral `UserDefaults` suite) so remembered preferences never
  touch real macOS preferences. Undo covers everything in the scene but the camera (except a camera
  change that adds a timeline Camera key); one user action is one undo step. Where an edit at the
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
- **Function constants** only with a measured speed reason; eight today (`docs/how-it-works.md`).
- **A new fold that stretches space unevenly** (like the sphere fold) multiplies the running
  `stretch` in `iterate()` and gets a case in `SafeDistanceTests`; one read under its own constant
  goes in `PipelineKey` like `boxAndSphereFolds` (`docs/features/shape.md`, Decisions).
- **Formula boundary:** `DistanceEstimate.h` is the formula's only file; placement wraps it in
  `Placement.h`. There is one formula today (the megastructure options live on it, so the mixer can
  morph between both kinds), so the boundary is untested.
- **Post never restarts the picture,** except glow's Show, Size, or Strength crossing 0
  (`Post.forSamples`; `docs/features/lens-and-post.md`).
- Tests worked out on the first default shape use `Fractal.reference` / `SceneModel.reference`.

### Owner decided: ask before changing
The reasons are on the pages named; the feature pages don't say whose choice it was.
- Docs are for a stranger reading on GitHub first (2026-12-01). No per-step notes; bugs and tweaks
  in files, not GitHub issues (2026-12-02). Open source, MIT, public (2026-12-01).
- No third-party packages (2026-11-30).
- Older files must still open, but needn't keep their look (2026-11-30).
- Skip per-batch version bumps and GitHub Releases while only the owner uses the app (owner,
  2026-12-19; supersedes 2026-12-04's per-batch release rule): keep batch-end checks, and tag /
  notarize a release only when ready for a public milestone (`releases.md`).
- Batch ends skip the multi-agent read of the docs against the code (2026-12-15; `CLAUDE.md`,
  "Owner's decisions on the shared rules").
- One window, not a document app; a crash backup every 15 s (27b; `files-and-presets.md`).
- The Move picker, with no click-to-select (`lights.md`).
- Zooming out gently recenters an off-center orbit target toward the shape's placed middle
  (recommended, owner OK'd, 2026-12-19, revisiting 2026-12-01); Frame Shape and Get Out turn the
  shape about its placed middle (22a, 22b, 56; `camera.md`).
- Camera Memory Slots `[1–4]` persist in `.foldscape` scene files (omitted when empty; recommended,
  owner OK'd, 2026-12-19; `camera.md`, `files-and-presets.md`).
- Dragging a Headlight in `Move: Light` (or with Option-drag) leaves the camera still and displays a
  HUD notice instead of silently orbiting (recommended, owner OK'd, 2026-12-19; `lights.md`).
- The sun stays the main light; at most three extra lights (`lights.md`). The flashlight button
  is an on/off switch for one headlight, which is one of the three (owner asked, 2026-12-02).
- The headlight is first a low fill light for views from inside a shape (owner, 2026-12-02); its
  starting values were Claude's choice from sheets, on the owner's say (`lights.md`, Decisions).
- The default launch look (`SceneModel()`, 17b, kept unchanged in 51b on owner's OK 2026-12-16): the
  original Fractal Dodecahedron shape and view, Gradient coloring, Cool light, AgX. All 14 curated
  built-in presets use Gradient coloring (10 Cavity, 3 Crease, 1 Orbit), and the 6 museum-specimen
  presets share a matched centered framing and dark studio backdrop for smooth Mixer/Shuffle B
  crossfades (51b, owner 2026-12-16).
- Sample numbers (viewport default `32` remembered across launches, choices `16…1024`; final image
  default `128`, choices `32…2048`; video default `32`, choices `8…512`; owner, 2026-12-18), and
  final renders and video raw, never denoised (steps 15, 16; `rendering.md`).
- Over-relaxed marching, frame interpolation and two frames in flight stay dropped (2026-12-01;
  `rendering.md`).
- A reference or gallery picture is re-approved only after the owner has seen it.
- On-screen text in US spelling (2026-11-29; `CLAUDE.md`).
- Test speed left as it is (2026-12-06): measured then, a full `scripts/test.sh` run took
  15–33 s (the tests themselves about 10 s, in parallel) and `scripts/docs-pictures.sh` 50 s;
  shrinking the GPU tests would cost coverage for a few seconds.

## Owner's direction

- Visual target, backlog, and dropped ideas: `docs/plan.md`.
- **The Darkroom window is settled** (owner, 2026-12-18): native SwiftUI with AppKit bridges and
  no third-party UI libraries; the layout and its reasons are in `docs/features/studio.md` and
  `docs/features/inspector.md`, Decisions.
- **Everything moves independently** (owner, 2026-12-01): camera, fractal, sun and each extra light.
  Click the surface to light that spot stays parked (`docs/ideas.md`).
- A 2D Fractint-style app is a separate project for later.

## Known limits

Each feature page lists its own. Cross-cutting:
- Float precision: past about 14 iterations at scale 2.75 nothing more appears, and closer than
  about 10⁻⁵ to the surface the picture turns blocky (`docs/features/shape.md`; double-float deep
  zoom is in `docs/plan.md`'s Optional backlog).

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
- Both the Claude app and Antigravity have macOS Screen Recording permission (verified live with
  `scripts/control.sh capture-window`). Antigravity lacks Claude Code's `app_click`/`app_ax_find`
  MCP tools, but has macOS Accessibility permission so live UI checks can use `--control` /
  `scripts/control.sh` (plus `AXUIElement` / `CGEvent` where available) alongside automated tests
  and owner checks in `docs/hand-checks.md`.
- Owner granted standing permission to quit Foldscape automatically before running `scripts/test.sh`.
