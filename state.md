# State

Updated: 2026-12-18 (Docked resizable right Inspector fixing 30 pt color-brightness width jump)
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

- **`v2.0` shipped & hand-checked** (`e654637`, tagged `v2.0`, pushed; live hand checks recorded at
  `1f1138c`). Summary of Steps 48–51 is in `docs/plan.md`, "Finished steps": cleanup & bug fixes
  (48), per-plane fold offsets & solid symmetry morphs (49), structural coloring & emissive surface
  light (50), visual hunting studio (51a), and the 14-preset macro/mineral/specimen overhaul +
  `v2.0` batch-end checks (51b).
- **Right Inspector width-jump bug fixed (2026-12-18):** root-caused live (`314 ↔ 344 pt`, 30 pt
  oscillation during `ColourSwatch` Brightness drags) to `Inspector+Colour`'s `gradientSourcePicker`
  missing `.controlSize(.small)` (overflowing the `310 pt` Inspector at `344 pt`) combined with
  unconstrained `ScrollView` / SwiftUI `.inspector(isPresented:)` width negotiation. Added
  `.controlSize(.small)` to `colouringPicker` and `gradientSourcePicker`, locked `ScrollView` and
  content widths to `shownWidth` (with `.clipped()`) in both `Inspector` and `StudioBrowser`,
  replaced `.inspector(isPresented:)` with a docked, drag-resizable trailing `Inspector` pane in
  `ContentView` (`280–420 pt`, default `310 pt`, capped at `340 pt` on compact windows, remembered in
  `UserDefaults`, leading 7 pt divider with double-click reset, zero per-pixel `@Observable` writes),
  and guarded redundant `NSWindow.isDocumentEdited` / `representedURL` writes in `DocumentWindow`
  (`docs/features/inspector.md`).
- **Mutate & Vary black/red-screen prevention across Shape, Surface, and Light (2026-12-18):**
  upgraded `Renderer+CameraProbes` so shape probes run at Retina detail (`detailHeight = 1440`),
  expanded DoF lens-disc probing to 12 points (cardinal + diagonal + mid-disc), added a fast
  16 × 12 4-sample presented shaded-brightness probe (`probeShadedBrightness`) guarding Shape,
  Surface, and Light mutations and 3×3 Variations (`safeMutation` / `safeVariations`), kept
  dark-sky sole-sun elevations at or above `5°` (unless already lower) in `Mutation.mutateLighting`, and eliminated the
  unprobed `startedInside` fallback in `safeShapeVariations` (`docs/features/studio.md`).
- **Independent 4-pill toolbar toggles & collapsible bottom Pins strip (owner, 2026-12-18):**
  replaced the radio-style `Explore | Edit | Animate` toolbar picker and left/right sidebar icons
  with one centered 4-pill independent toggle bar (**Studio | Mix | Edit | Animate**; `⌥⌘B`, `⌥⌘M`,
  `⌃⌘I`, `⌃⌘T`) where each pill toggles only itself without closing other panels; moved session
  bookmarks from the drawer into a collapsible bottom **Pins** filmstrip (`PinsStrip.swift`) that
  auto-opens on `Pin` (`⌘B`), auto-hides when empty, and toggles via a companion count pill beside
  **Pin** or `⌥⌘P`, simplifying the Studio Drawer to 3 tabs (`Presets | Forms | Vary`; `--control`
  updated with `pins on|off`) (`docs/features/studio.md`, `docs/features/inspector.md`).
- **File → New Scene (`⌘N`) added (2026-12-18):** resets scene, camera, mixer, timeline, file link,
  pinned snapshots, and transient viewing modes (`Move`, `Solo`, debug view, `Vary`) back to a clean
  `Untitled` default workspace without closing the window, asking "Save changes?" first when dirty
  and staying undoable (`docs/features/files-and-presets.md`, `docs/controls.md`).
- **User presets Rename/Delete, Show Folder & live Finder sync fixed (2026-12-18):** fixed
  `PresetLibrary.existingUserPresetURL` comparing `.standardizedFileURL.path` (instead of trailing-slash-sensitive
  `URL == URL` that blocked all live Rename/Delete on `PresetLibrary.standard`), changed
  `PresetsMenu.showFolder()` to `NSWorkspace.shared.open(folder)` so Finder opens inside `Presets/`,
  moved `.contextMenu` onto the full preset tile, added `PresetFolderWatcher` (`O_EVTONLY`
  `DispatchSource` on `PresetLibrary.userFolder`, zero polling) for live Finder sync, and made
  `AppState.deleteUserPreset` / `renameUserPreset` refresh cleanly on missing files
  (`docs/features/files-and-presets.md`, `docs/features/studio.md`).
- **Sane sample defaults, caps & persisted viewport target (owner, 2026-12-18):** lowered the
  viewport default from `256` to `32` (`UserDefaults`-remembered across launches, choices
  `16…1024`), lowered final still renders from `256` to `128` (`32…2048`), and trimmed video choices
  to `8…512` (default `32`), based on 1:1 `1280 × 800` comparisons (`docs/features/rendering.md`,
  `docs/features/final-render.md`).
- **Studio Drawer thumbnail fidelity & progressive 4 → 16 rendering (2026-12-17 & 2026-12-18):**
  added optional `FrameUniforms.detailHeight` (offset 44, stride unchanged at 48; default `0` keeps
  normal renders bit-identical) and updated `ThumbnailRenderer` + `SceneThumbnail` across all Studio
  thumbnail views (`Presets`, `Forms`, `Vary`, and the bottom `Pins` strip) to unified `224 × 168`, `detailHeight =
  1440`, progressive `4 → 16` raw samples with a draft-first priority queue (~0.34 s for all 14
  built-in presets' 4-sample drafts, quiet background refinement to 16 samples, ~753 KB shared
  scratch textures, live-only; owner, 2026-12-18; `docs/features/studio.md`).
- **Control channel (`--control` UNIX socket + `scripts/control.sh`) built ahead of Step 52:**
  hardened POSIX `AF_UNIX` server (`ControlChannel.swift`, `ControlCommand.swift`,
  `AppState+Control.swift`, `scripts/control.sh`) drives `AppState` directly with stale-scene-safe
  `wait-samples`, permission-free viewport PNG `capture`, background-safe `window-id` / `window-size`
  / `capture-window`, and prompt-free `quit` with `Autosave/` skipped under `--control`
  (`docs/features/control-channel.md`).
- **Step 52a built (Darkroom shell, modes, Viewport Quality popover, floating HUD & decoupled bottom bars):**
  Darkroom default chrome (`View → Follow System Appearance` toggle), remembered `Explore | Edit | Animate`
  workspace modes (fresh launch: `Explore`, manual panel overrides, clean upgrade from pre-`workspaceMode`
  preferences), decluttered 6-item toolbar with collapsed **Viewport Quality** popover (`32 · Denoise` /
  debug view pill), floating translucent **Move** (top-center, below render strips) and **Pin** (bottom-right)
  canvas pills, unified compact bottom HUD row, decoupled standalone **Mixer** (`⌥⌘M`, 2-line wrap) and
  **Timeline** (`⌃⌘T`) bars, `< 1050 pt` Studio↔Inspector mutual exclusion, and matching `--control` commands
  (`mode`, `appearance`, `timeline`, `quality`). Live-verified via `--control` + `capture-window` at
  `1440×930`, `1100×760`, and `900×650`.
- **Step 52b built (Unified resizable 4-tab Studio Drawer):**
  replaced the 2-tab browser, fixed Variations `.sheet` modal (`VariationsSheet`), and stacked bottom
  `SnapshotStrip` with one drag-resizable left **Studio Drawer** (`Presets | Forms | Vary | Pins`,
  `220–480 pt`, default `256 pt`, remembered width, double-click reset, auto-widening to `336 pt` on
  `Vary`, capped at `340 pt` on compact windows `< 1050 pt`); grouped built-in presets into **Museum
  Specimens** and **Macros & Environments**; added right-click **Rename…** (collision-refusing) and
  **Delete** (confirmation alert + Move to Trash) under **Your Presets** (`PresetLibrary` +
  `PresetsMenu`, owner 2026-12-17); docked the camera-safe 3×3 Variations grid (`StudioVaryView`) and
  session bookmarks (`StudioPinsView`, count badge, `Mix Last 2`, `To Timeline`) beside the canvas;
  extended `--control` (`browser on|off [presets|forms|vary|pins]` with `symmetries` alias,
  `variations open|close`); and live-verified across all four tabs and `1440×930`, `1100×760`, and
  `900×650`.
- **Step 52c built (Live-lit `LightBall`, Darkroom Inspector polish, quick chips & `window.jpg` retake):**
  pure-Swift live spherical shading (`LightBall.Shading`, zero Metal/Renderer imports, zero drag-rate
  `@Observable` writes, respects **Solo**) with explicit **Front | Rim** toggle (`AppState.setLightSide`,
  keeping double-click-to-flip) and collapsible **Angles** disclosure (`LightAnglesDisclosure`, auto-opening
  when either angle is animated and showing animated angle rows directly under Show Only Animated Settings); Darkroom segmented pill Inspector tab bar
  (`Shape | Surface | Light | Camera`), refined section headings, framed `Mutate` strip, and bordered
  `SliderBar` tracks; 6 one-click **Material** finish chips (`Chalk`, `Satin`, `Stone`, `Glazed`, `Gold`,
  `Copper` with `Material.matches(_:)`) beside **More finishes…**; 4 camera-relative **Lighting Mood**
  chips (`Pure Black`, `Charcoal`, `Rim Lit`, `Golden Hour` in `LightingMood.swift`) above **Warm / Neutral /
  Cool**; modernized `scripts/window-picture.sh` (`--control`) and retaken `1440 × 930` Darkroom
  `docs/images/window.jpg`; live-verified across all four Inspector tabs, Darkroom/System appearance, and
  `1440×930`, `1100×760`, and `900×650`.
- **Next (owner, 2026-12-18, `docs/plan.md`):**
  1. Record completed live hand checks from `docs/hand-checks.md` onto their feature pages, do the
     optional small pre-release housekeeping (skip `startAutosaving` under `XCTestConfigurationFilePath`
     in `FoldscapeApp.swift`, set `ENABLE_HARDENED_RUNTIME = YES` in Release config, retake
     `docs/images/window.jpg` via `scripts/window-picture.sh` to show the 4-pill toolbar and docked
     Inspector), run pre-release checks (Metal validation, `scripts/test.sh`, guards), and cut
     notarized GitHub Release **`v2.1`** via `scripts/release.sh`.
  2. **`v2.2` creative arc:** Step 53 (**Smooth folding**) → Step 54 (**Geode cutout: Slice & Sphere Cut**) → Step 55 (**4D KIFS slice animations**).
- **Antigravity + Claude Code:** `.agents/rules/foldscape.md` mirrors the shared branch/test/doc
  workflow for Antigravity sessions.
- **Hand checks waiting:** `docs/hand-checks.md` has quick live checks for Step 52c live-lit
  `LightBall` / Front-Rim / Angles / quick chips, Step 52a Viewport Quality popover & Follow System
  Appearance, Step 52b Studio Drawer resize & Your Presets Rename/Delete, camera-safe Variations /
  Mutate Shape, the notarized GitHub Release download, and optional low-disk-space video export.

## Where things are

- Rules: `CLAUDE.md`. The plan, visual target, finished steps, backlog and dropped list:
  `docs/plan.md`. How each feature works now and why: `docs/features/`. Terms, layers and one frame:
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
- **A new document part** (beside the scene, mixer and timeline in `SceneDocument`) is stored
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
  open lanes, the inspector's "only animated" switch, the mixer's Tracks line, the Move picker, the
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
- **Function constants** only with a measured speed reason; five today (`docs/how-it-works.md`).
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
- **Darkroom UI overhaul — Step 52 complete & refined** (owner, 2026-12-16, 2026-12-17 & 2026-12-18):
  100 % native SwiftUI + AppKit bridges, zero third-party UI libraries (~7 MB release). Settled
  Darkroom design (owner, 2026-12-18): Darkroom default chrome with View menu toggle to follow macOS;
  one centered 4-pill independent toolbar toggle bar (**Studio | Mix | Edit | Animate**; `⌥⌘B`, `⌥⌘M`,
  `⌃⌘I`, `⌃⌘T`, remembered across launches, zero separate left/right sidebar icons); resizable 3-tab
  docked Studio Drawer (`Presets | Forms | Vary`, auto-widening to `336 pt` on `Vary`, with in-app
  user-preset Rename/Delete and live Finder sync); collapsible bottom `PinsStrip` (auto-opening on
  `Pin` `⌘B`, auto-hiding when empty, one-click count pill toggle beside `Pin` and `⌥⌘P`); collapsed
  Viewport Quality popover (`32` remembered default) + floating canvas HUD (`Move` top-center, `Pin`
  bottom-right); `< 1050 pt` compact-window Studio↔Inspector mutual exclusion; and live-lit `LightBall`
  with Front/Rim toggle, collapsible Angles disclosure, Darkroom pill-tab Inspector polish, and compact
  Material/Lighting quick chips.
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
- Both the Claude app and Antigravity have Screen Recording permission (verified live with
  `scripts/control.sh capture-window`), and Antigravity also has macOS Accessibility permission
  (used for live UI verification via `AXUIElement` / `CGEvent`).
- Note on test-host `Autosave/`: until `FoldscapeApp.swift` skips `startAutosaving` under
  `XCTestConfigurationFilePath`, a long `scripts/test.sh` run can leave `~/Library/Application Support/Foldscape/Autosave/`
  behind and trigger a modal `NSAlert` (`offerBackup()`) on the next test run; clear that folder if
  tests ever stall at launch. Owner also granted permission to quit Foldscape automatically before
  running `scripts/test.sh`.
