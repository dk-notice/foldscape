# State

Updated: 2027-01-01
Last workflow retro: 2026-12-26 (`/workflow-retro`, after Step 70a)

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

**Batch F — Framing and the macro light** (Steps 74 to 90, `docs/plan.md`) is under way.
- Steps 74 to 90 done: every step of the batch is built. **Next:** Batch F's batch-end
  checks (`docs/howto.md`, "Batch-end checks"), a stretch for making pictures, then Batch G
  (Step 91).
- **Left open:** `docs/bugs.md`, `docs/tweaks.md`, `docs/ideas.md`,
  `docs/plan.md` (Polish batch inputs) and `docs/hand-checks.md`.

## Where things are

- Rules: `AGENTS.md`, read by every coding agent (`CLAUDE.md` only imports it; what differs for Antigravity: `.agents/rules/foldscape.md`). The plan, visual target and backlog: `docs/plan.md`. Finished
  steps (the key to "step N") and batch-end checks: `docs/finished.md`. How each feature works now and why: `docs/features/`. Terms, layers and one frame:
  `docs/how-it-works.md`. Every control: `docs/controls.md`. What is tested: `docs/testing.md`.
  Maths: `docs/math.md`; sources: `docs/references.md`; research write-ups: `docs/research/`.
- Recipes and checklists: `docs/howto.md` ("Docs for a step", "Choosing a look from render sheets",
  "Batch-end checks").
- Parked, not-wanted and dropped ideas: `docs/ideas.md`. Known bugs: `docs/bugs.md`. Checks only a person can
  do in the app: `docs/hand-checks.md`. Tiny changes waiting for `/light-step`: `docs/tweaks.md`.
  Going through all three lists between batches: `/triage`.

## Decisions that steer future work

Only what a step in any area must respect, one line each. How a feature behaves, and why (its
"Decisions"), is on its page in `docs/features/`: don't repeat it here.

### Project
- Swift 6, main-actor by default, model types `nonisolated`. Signed with the owner's Apple
  Development certificate (team `T2XFMRXG55`), so macOS keeps its permissions across rebuilds.
- The project is outside iCloud since 2026-12-02 (its synced Documents folder made
  "name 2.jpg" conflict copies). `scripts/docs-pictures.sh` still stops on such copies;
  `.gitignore` no longer hides them (2026-12-05), so a stray one shows in `git status` and
  a real file like `Batch 4.png` isn't ignored.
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
  (`.marked(…)`; `InspectorMarkTests.everySavedValueHasATaggedRow`). A number also needs a
  `CurveParameter` (`CurveEditorTests`).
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
- **A saved palette's file** (`SavedPalette`) holds the material's own gradient keys and is read
  by `Material`'s decoder: a new gradient setting that belongs to the ramp joins
  `Material.takePalette` and `SavedPalette`'s keys (`docs/features/surface.md`, Decisions).
- **A new finish value the Material Mask should vary** needs an accent value in
  `MaterialMask`, a line in `MaterialMask.blend` and in `maskWeight()`'s caller in
  `surfaceColour()`; a `MaterialDriver` that is on still wins over the mask for its value
  (`docs/features/surface.md`, Decisions). The decoder turns drivers saved before the mask
  into one (`Material.replaceSharedDriversWithMask()`): don't remove it as a legacy shim. A
  file is decided as a whole (`Material.blendWithoutAStep(_:)`): a new place in a scene file
  that holds a `Material` joins `SceneFile.Envelope.materials`, or it escapes that check.
- **Built-in presets** store every setting (`BuiltInPresetTests`): a new setting fails it until
  they are written out again (`docs/howto.md`, "Adding a scene part").
- **Viewing choices and `AppState`'s area objects** (what is saved or undone, where a new
  preference lives): `docs/how-it-works.md`, "Viewing choices". Read it before adding a
  preference or touching `AppState`.
- **Inspector:** the rules for a new or moved control, with the tests that hold them:
  `docs/features/inspector.md`, "Rules for a new control".
- **The picture's view is one view whatever the aspect lock's shape** (`aspect-lock.md`,
  Decisions).
- **A new viewing choice the renderer reads is a field of `ViewportOptions`**; any other input
  it pulls each frame joins `MetalViewport`'s `readRenderInputs`, or a paused view won't wake
  for it (`docs/features/rendering.md`, Decisions).
- **The sun's halo blends across two Timeline tracks:** `mixer.md`, the blend rules.
- **Nothing SwiftUI observes may change at frame or mouse-event rate** (`docs/features/rendering.md`).
  Measure window speed with `OrbitBenchmark`, window in front, and scrubbing with
  `scripts/scrub-benchmark.py` (`docs/howto.md`).
- **A new input to `AppState.scene` or `keyIndexAtCursor`** clears the kept value in its
  `didSet` and gets an `access(keyPath:)` (`SceneAtCursorTests`).
- **A new place that compiles a kernel goes through `CompileLimit.shared.run`**
  (`docs/features/rendering.md`, "One compile at a time under shader validation").
- **Random numbers come from pixel and sample index only,** so renders repeat exactly.
- **Matte keeps its own statements in `radiance()`** (`if (glossy) … else …`), so matte pictures
  keep every bit; a matte ground likewise (`GroundModeMatte`), a flat one (`hasRipples`), and a surface without a coat (`coated`). A change to the path tracer is checked with the gallery sheet *and*
  `scripts/docs-pictures.sh` (no picture may change, but for a difference that is only the
  compiler's rounding: owner, 2026-12-24, and how to tell): the gallery alone missed a few changed
  pixels in step 30a (`docs/howto.md`, "Checking a cleanup").
- **How much of the ground is there comes from `groundThere()`,** never `ground.amount` alone;
  a new way out of `radiance()` past the camera ray's ground hit applies `groundShare`
  (`ground.md`, Decisions).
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
- **A new caller of `extraLightReach()` says whether it is fog** (`lights.md`, Decisions).
- **Fog on the camera's ray goes through `cameraFogClearance()` and
  `sampleCameraFogDistance()`** (its Start), light paths not; its Distance and Hug ground
  are read through `Fog.density(cameraDistance:)` and `falloff(cameraDistance:)`, never
  raw (`sky-and-fog.md`).
- **A new kind of light goes in `extraLightReach()`, `extraLightWeight()`,
  `LightClickTool.works(on:)` and `Light.putHighlight`**; a Local
  light's place is read with `Light.localPosition(camera:around:)`, never from its raw
  angles (counted from its aim); written with `Light.stand` (`lights.md`, Decisions).
- **A new number a travelling Local light counts in the camera's terms** is converted in
  `Light.held` (Placement, Leave It Here, the blend); **one a headlight or Local light sends
  the renderer** also in `Light.asTravellingLocal` (a headlight as a Local light) and
  `TravellingLightTests.difference` (`lights.md`, Decisions).
- **A light read from JSON without `aimOffset` opens all round** (an older file's; not a
  headlight): code writing one as JSON adds it, as `ScenePatch` does.
- **A scene file stored for a test is `.json`** unless it is meant as a gallery picture:
  `GalleryTests` renders every `.foldscape` in the test bundle and wants a stored reference
  for each (`FoldscapeTests/MoodScenes/`, step 90).
- **A mood with a new kind of light or a new number a light reads** adds it to what
  `Lighting.matches(_:)` compares, or the chip stays lit after that number changes
  (`lights.md`, Decisions).
- **Post never restarts the picture** (`docs/features/lens-and-post.md`).
- **What the window reads back about the first hit comes out of the path tracer's own
  functions** (the gradient driver image, step 70b-2: an output of `surfaceColour()`), never a
  second evaluation beside them: that puts another copy of the formula in every kernel
  (`docs/features/surface.md`, Decisions). A new reader of the driver image reads `DriverImage`,
  which also holds the Material Mask pattern's value (step 70e-2); the gradient ramp's readers
  answer in the Shaded view only, the mask's band bar in the Material Mask view too.

### Owner decided: ask before changing
The reasons are on the pages named; not every page says whose choice it was.
- Docs are for a stranger reading on GitHub first (2026-12-01). No per-step notes; bugs and tweaks
  in files, not GitHub issues (2026-12-02). Open source, MIT, public (2026-12-01).
- No third-party packages (2026-11-30).
- Older files must still open, but needn't keep their look (2026-11-30).
- Skip per-batch version bumps and GitHub Releases while only the owner uses the app (owner,
  2026-12-19): keep batch-end checks, and tag /
  notarize a release only when ready for a public milestone (`releases.md`).
- One window, not a document app; a crash backup every 15 s (27b; `files-and-presets.md`).
- The Move picker, with no click-to-select (`lights.md`).
- Zooming out gently recenters an off-center orbit target toward the shape's placed middle
  (recommended, owner OK'd, 2026-12-19, revisiting 2026-12-01); Frame Shape and Get Out turn the
  shape about its placed middle (22a, 22b, 56; `camera.md`).
- Camera Memory Slots `[1–4]` persist in `.foldscape` scene files (omitted when empty; recommended,
  owner OK'd, 2026-12-19; `camera.md`, `files-and-presets.md`).
- Dragging a Headlight in `Move: Light` (or with Option-drag) leaves the camera still and shows a
  notice instead of orbiting (recommended, owner OK'd, 2026-12-19; `lights.md`).
- The sun stays the main light; at most three extra lights (`lights.md`). The headlight has
  a switch of its own and is one of the three (owner asked, 2026-12-02); since step 71b-1
  that is the On switch every light has, on the Light Stack's Headlight row, and off keeps
  it in the scene (recommended, owner OK'd, 2026-12-27).
- Steps 74 to 76 (recommended, owner OK'd, 2026-12-31; `aspect-lock.md`, `final-render.md`,
  `composition-guides.md`, Decisions): the aspect lock, its export sizes, the guides.
- Steps 78-1 to 84 but 80 (2027-01-01; `lights.md`, Decisions; 83: `light-guide.md`): a
  travelling or Local light, the In picture tools, Kelvin.
- Steps 80 and 85 to 89 (2027-01-01; Decisions in `lens-and-post.md`, `sky-and-fog.md`,
  `ground.md`, `surface.md`): Meter; sky, backdrop, fog; ground; Directionality.
- Step 90 (2027-01-01; `lights.md`, Decisions): the two macro moods' reach (lights and sky
  only) and their values, chosen on `MoodSheets`.
- Step 72-1 (recommended, owner OK'd, 2026-12-27; `camera.md`): the camera's numbers are
  always-visible tiles.
- Step 72-2 (2026-12-27; `lens-and-post.md`, Decisions): Post's six sections.
- Steps 71b-1 to 71b-2b (recommended, owner OK'd, 2026-12-27; `lights.md`, Decisions): the
  On switches, the Kind picker, the new bulb's start, Solo, stops, Sky off.
- The headlight is first a low fill light for views from inside a shape (owner, 2026-12-02); its
  starting values were Claude's choice from sheets, on the owner's say (`lights.md`, Decisions).
- The default launch look (`SceneModel()`, 17b, kept unchanged in 51b on owner's OK 2026-12-16): the
  original Fractal Dodecahedron shape and view, the default gradient (`Slope amount` `0`
  since step 70-1; recommended, owner OK'd, 2026-12-26), Cool light, AgX. Of the 20 curated
  built-in presets, the 6 museum-specimen presets share a matched centered
  framing and dark studio backdrop for smooth Mixer/Shuffle B crossfades (51b, owner 2026-12-16;
  curated lineup refreshed, owner 2026-12-22).
- Sample numbers (viewport default `32` remembered across launches, choices `16…1024`; final image
  default `128`, choices `32…2048`; video default `32`, choices `8…512`; owner, 2026-12-18), and
  final renders and video raw, never denoised (steps 15, 16; `rendering.md`).
- Over-relaxed marching, frame interpolation and two frames in flight stay dropped (2026-12-01;
  `rendering.md`).
- Test speed: no GPU test is shrunk or dropped to save time (owner, 2026-12-06, when a full
  `scripts/test.sh` run took 15–33 s). Reopened for the cold run only (owner, 2026-12-23): a full
  run after a shader edit (about 5 minutes then) now warms its kernels first
  (`rendering.md`, "Warming the tests' kernels"). Asked again on
  2026-12-25 (recommended, owner OK'd): `Slice4DTests`' unfold loop keeps every built-in
  preset, no render is made smaller, and the lean pass's list of tests to remove was
  dropped; the rest is in `docs/ideas.md` ("Profiling and code cleanup").

## Owner's direction

- **The Darkroom window is settled** (owner, 2026-12-18): native SwiftUI with AppKit bridges and
  no third-party UI libraries; the layout and its reasons are in `docs/features/studio.md` and
  `docs/features/inspector.md`, Decisions.
- **Everything moves independently** (owner, 2026-12-01): camera, fractal, sun and each extra light.
- **Batches F to M: all agreed, built before Polish, none dropped untried, sessions no
  limit** (owner, 2026-12-27; M, the shutter, 2026-12-29; `docs/plan.md`).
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

None waiting. `/triage` stays Foldscape-only (owner, 2026-12-20).

## Machine setup

- Git hooks are on in this clone (`git config core.hooksPath .githooks`); another clone needs that
  command once, and its session-start report says so.
- The `foldscape-notary` keychain profile for `scripts/release.sh` is set up on this Mac.
- Xcode 27.2 at `/Applications/Xcode.app`, Metal Toolchain downloaded.
- The Claude app and Antigravity have macOS Screen Recording permission; Antigravity also has Accessibility.
- Owner's standing permission: quit Foldscape before running `scripts/test.sh`.
