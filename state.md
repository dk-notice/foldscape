# State

Updated: 2026-12-25 (Step 68b done: the scrubbable number tile, on the Fractal section; Step 68b-2, dragging and scrubbing speed on a keyed scene, next)
Last workflow retro: 2026-12-20 (`/workflow-retro`, after Step 60; Antigravity rules now point at the shared skills)

<!-- template:start state-rules -->
A current snapshot, rewritten at the end of every step, never appended to. How a feature behaves
belongs on its page in `docs/features/`; working rules are in `AGENTS.md` and `docs/plan.md`.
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

**Batch D — 3D Color, Materials, Studio Lighting & Optics** (Steps 63–67b) is finished and its end
checks are done (`docs/finished.md`; no release: last public release `v2.2`, after Step 66b).
- **Housekeeping is done** but for two entries in `docs/bugs.md`, each a `/next-step` bug session
  that starts with a choice for the owner (a short re-render replacing a whole movie; a kernel
  the system can't compile quitting the app).
- **Step 67c** (faster shader compiles and test runs) is done, 67c-1 to 67c-4b
  (`docs/finished.md`; the rule its shader changes were kept by: `docs/howto.md`, "Project
  additions", "Checking a cleanup").
- **Batch E — Inspector redesign** (`docs/plan.md`) is under way. Done (`docs/finished.md`):
  Step 68a, the UI structure cleanup, and Step 68b, the scrubbable number tile (`ScrubField`) on
  the Fractal section with the new Reset rule for Center. Every other section keeps its slider
  rows until its tab's step. Their hand checks wait in `docs/hand-checks.md`.
- **Next:** Step 68b-2, dragging and scrubbing speed on a keyed scene (`docs/plan.md`): measure
  first, fix only what shows.

## Where things are

- Rules: `AGENTS.md`, read by every coding agent (`CLAUDE.md` only imports it; what differs for Antigravity: `.agents/rules/foldscape.md`). The plan, visual target, backlog and dropped list: `docs/plan.md`. Finished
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
"Decisions"), is on its page in `docs/features/`; working rules are in `AGENTS.md` and
`docs/plan.md`, Part 2. Don't repeat those here.

### Project
- Swift 6, main-actor by default, model types `nonisolated`. Signed with the owner's Apple
  Development certificate (team `T2XFMRXG55`), so macOS keeps its permissions across rebuilds.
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
  default (`init()`), unknown or removed keys/enums fall back to defaults, and everything loaded is
  clamped (`docs/features/files-and-presets.md`).
- **Built-in presets** store every setting (`BuiltInPresetTests`): a new setting fails it until
  they are written out again (`docs/howto.md`, "Adding a scene part").
- **Viewing choices** (debug view, samples, preview size, Denoise, HDR, panel and timeline layout,
  navigation preferences, HUD notices, pins, Undo History) live
  in `AppState` and the area objects it holds: not saved in files, not undone (ruler zoom and live
  panel-resize drags are each view's own state). The window's layout is `AppState.workspace`
  (`WorkspaceState`), presets, pins and Variations choices `AppState.studio` (`StudioState`), how
  the picture is shown `AppState.viewport` (`ViewportState`), the timeline strip's layout
  `AppState.timelineView` (`TimelineViewState`). What decides which scene is edited and shown
  stays in `AppState` beside the edit and undo rules: the cursor, the selected row, playback,
  Loop, Auto-Key, the unkeyed preview, the Custom Camera, and a camera, light or placement while
  a drag moves it (recommended, owner OK'd, 2026-12-25). An area object never points back at
  `AppState` (what it needs from outside comes in as a closure `AppState` sets), and a view binds
  through it: `Bindable(state.workspace).showsMixer`, since `$state.workspace.…` doesn't compile. Tests build `AppState.forTests()`, so preferences
  never touch real macOS defaults. Undo covers `SceneDocument` (scene except the live camera,
  mixer, timeline with its Camera keys, camera slots, plus Mutate/Vary camera fallbacks); one user action is one undo step
  (`SceneDocumentTests`, `UndoTests`).
- **Inspector** (reasons: `docs/features/inspector.md`, Decisions):
  - A section's Reset is listed in the model (`Material` halves, `Fractal.Section`,
    `Lighting.Section`); a new Shape, Surface or Light setting goes in exactly one list
    (`EverySettingTests`).
  - Every checkbox, and every button that changes the scene, goes through
    `FileMenu.afterEditing`; checkboxes use `toggleRow` (`InspectorCheckboxTests`).
  - Every row and tile takes a required `help:` tooltip (`row` for anything that isn't a slider;
    `InspectorHelpTests`), in the tone set in the Decisions.
  - Every number with a bar is a `SliderRow` or, in a section already moved to tiles, a
    `ScrubField` in a `ScrubFieldRow` (a new draggable number builds on `EditDrag`); a vector
    axis is tagged with `marked(axis:of:)`, never an interpolated `.marked("…")` in a section
    file, which `InspectorMarkTests` would read as a wildcard. Its range and curve are chosen on a sheet
    (`RangeSheets`), and a bar the sheets render is defined once in `InspectorBars.swift` (the
    Camera, Fractal and Cutout rows define theirs in place).
  - Sections live in `Inspector+…` files: `InspectorHelpTests` and `InspectorMarkTests` read
    `Inspector+…`, `InspectorCheckboxTests` reads `Inspector*`. Which tab a
    new control goes on: the Decisions.
  - Every button, picker, menu and stepper in an `Inspector*.swift` file, `SectionKeys.swift`, or
    `GradientPopovers.swift` is one of `RegisteredControls.swift`'s registering types, so the control
    channel can work it (`InspectorControlTests`); rows that repeat in one section (a fold plane's,
    a material driver's) set `controlSection` so each has a name of its own
    (`ControlRegisterViewTests.everyControlOnATabHasANameOfItsOwn`). Every `NSAlert` runs through
    `ControlAlert.run(_:)` (`ControlAlertAndNoticeTests.everyNSAlertRunsThroughControlAlert`).
  - A section heading's `marks:` names one track (`InspectorMarkTests.everySectionBelongsToOneTrack`),
    and a new row is a labelled row or marked, or the "only animated" filter leaves it showing.
- **A new viewing choice the renderer reads is a field of `ViewportOptions`**; any other input
  it pulls each frame joins `MetalViewport`'s `readRenderInputs`, or a paused view won't wake
  for it (`docs/features/rendering.md`, Decisions).
- **Nothing SwiftUI observes may change at frame or mouse-event rate** (`docs/features/rendering.md`).
  Measure window speed with `OrbitBenchmark`, window in front (`docs/howto.md`).
- **Random numbers come from pixel and sample index only,** so renders repeat exactly.
- **Matte keeps its own statements in `radiance()`** (`if (glossy) … else …`), so matte pictures
  keep every bit; a matte ground likewise (`GroundModeMatte`), a flat one (`hasRipples`), and a surface without a coat (`coated`). A change to the path tracer is checked with the gallery sheet *and*
  `scripts/docs-pictures.sh` (no picture may change, but for a difference that is only the
  compiler's rounding: owner, 2026-12-24, and how to tell): the gallery alone missed a few changed
  pixels in step 30a (`docs/howto.md`, "Checking a cleanup").
- **A light's highlight goes through `Gloss.lightAlpha`,** which `radiance()` widens by the
  path's `blur` (step 31b): a new shiny layer must use it for its own
  highlight and set `blur` after its bounce, as the clear coat does (step 32), or the speckles come back
  (`GlossRenderTests.aShortRenderOfAShinyGroundHasFewSpeckles` covers the ground only). The
  same lines add Glitter smoothing's widening (`bendFromGradient()`, sharing `surfaceGradient()`
  with `normalFromGradient()`, step 61a): a new shiny layer on the fractal should take it too.
- **The fractal's Roughness, Metal and Coat at a hit come from `surfaceColour()`'s resolved values**,
  not straight from `material.roughness`/`metal`/`coat`, because `MaterialDriver` and `CutFace`
  override them per hit. A new shiny layer or guide reads the resolved per-hit values.
- **No sample may carry on more light than a white surface would** (`GlossTests`, `FurnaceTests`):
  a new material layer splits the light of one sampled facet, as the clear coat does (`coatAt()`,
  step 32); it doesn't add a lobe on top (`docs/features/surface.md`, Decisions).
- **A new fold or warp that stretches space unevenly** (like the sphere fold or Twist/Bend) multiplies
  the running `stretch` in both `iterate()` and `iterate4D()` (or pre-iteration in `distanceEstimate()` for warps) and gets a case in `SafeDistanceTests`; one read under its own constant
  goes in `PipelineKey` like `boxAndSphereFolds` (`docs/features/shape.md`, Decisions).
- **Post never restarts the picture** (`docs/features/lens-and-post.md`).

### Owner decided: ask before changing
The reasons are on the pages named; the feature pages don't say whose choice it was.
- Docs are for a stranger reading on GitHub first (2026-12-01). No per-step notes; bugs and tweaks
  in files, not GitHub issues (2026-12-02). Open source, MIT, public (2026-12-01).
- No third-party packages (2026-11-30).
- Older files must still open, but needn't keep their look (2026-11-30).
- Skip per-batch version bumps and GitHub Releases while only the owner uses the app (owner,
  2026-12-19; supersedes 2026-12-04's per-batch release rule): keep batch-end checks, and tag /
  notarize a release only when ready for a public milestone (`releases.md`). `v2.2` was a one-off
  mid-Batch D release so a friend could try the app (owner, 2026-12-23); the rule stands.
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
  original Fractal Dodecahedron shape and view, Gradient coloring, Cool light, AgX. All 20 curated
  built-in presets use Gradient coloring, and the 6 museum-specimen presets share a matched centered
  framing and dark studio backdrop for smooth Mixer/Shuffle B crossfades (51b, owner 2026-12-16;
  curated lineup refreshed, owner 2026-12-22).
- Sample numbers (viewport default `32` remembered across launches, choices `16…1024`; final image
  default `128`, choices `32…2048`; video default `32`, choices `8…512`; owner, 2026-12-18), and
  final renders and video raw, never denoised (steps 15, 16; `rendering.md`).
- Over-relaxed marching, frame interpolation and two frames in flight stay dropped (2026-12-01;
  `rendering.md`).
- Test speed: no GPU test is shrunk or dropped to save time (owner, 2026-12-06, when a full
  `scripts/test.sh` run took 15–33 s). Reopened for the cold run only (owner, 2026-12-23): a full
  run after a shader edit had grown to about 5 minutes and now warms its kernels first, 76–93 s
  measured then, 36 s with nothing to compile (`docs/features/rendering.md`, "Warming the tests'
  kernels"); after step 67c-1, 88 and 93 s against 155 and 182 s with the shaders before it;
  96–105 s on 2026-12-25 (step 67c-3), 37 s with nothing to compile; 92 and 94 s with step
  67c-4b's change. Asked again on 2026-12-25
  (recommended, owner OK'd): `Slice4DTests`' unfold loop keeps every built-in preset, no render
  is made smaller, and the lean pass's list of tests to remove was dropped; what was left
  untaken is in `docs/tweaks.md` and `docs/ideas.md` ("Profiling and code cleanup").

## Owner's direction

- **The Darkroom window is settled** (owner, 2026-12-18): native SwiftUI with AppKit bridges and
  no third-party UI libraries; the layout and its reasons are in `docs/features/studio.md` and
  `docs/features/inspector.md`, Decisions.
- **Everything moves independently** (owner, 2026-12-01): camera, fractal, sun and each extra light.
  Click the surface to light that spot stays parked (`docs/ideas.md`).
- **The control channel should be as capable as agents need** to check their own work, instead
  of handing checks to the owner (owner, 2026-12-22): a gap an agent meets there is worth
  proposing as a step or an idea (`docs/features/control-channel.md`).
- A 2D Fractint-style app is a separate project for later.

## Known limits

Each feature page lists its own. Cross-cutting:
- Float precision limits deep zoom and high iteration counts (`docs/features/shape.md`, Known
  limits; double-float deep zoom is in `docs/plan.md`'s Optional backlog).

## Workflow changes to upstream

Changes to how we work that aren't specific to this project, to copy back into
`dk-notice/claude-project-template`. Delete a line once it's been copied.

None waiting. `/triage` stays Foldscape-only, not copied to the template (owner, 2026-12-20).

## Machine setup

- Git hooks are on in this clone (`git config core.hooksPath .githooks`); another clone needs that
  command once, and its session-start report says so.
- The `foldscape-notary` keychain profile for `scripts/release.sh` is set up on this Mac.
- Xcode 27.2 at `/Applications/Xcode.app` (checked 2026-11-29), Metal Toolchain downloaded.
- Both the Claude app and Antigravity have macOS Screen Recording permission (verified live with
  `scripts/control.sh capture-window`), and Antigravity has macOS Accessibility permission.
- Owner granted standing permission to quit Foldscape automatically before running `scripts/test.sh`.
