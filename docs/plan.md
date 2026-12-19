# Build plan

What gets built, in order. Each step ends with something visible on screen (or a measured result),
committed. Finished steps are listed in the table below. How each feature works now, how it was
checked and why it is built that way (its "Decisions") is on its page in `docs/features/`; the
detail of a step is in its commits (`git log --grep "Step 22d"`). Until 2026-12-02 each step also
had a note in `docs/steps/`; the last commit that has them is tagged `step-notes-archive`.

**Status:** Part 1 (steps 0–14) is `v1.0`; Batch 1 is `v1.1`, Batch 2 is `v1.2`, Batch 3 (Materials) is `v1.3`, Batch 4 (timeline lanes) is `v1.4`, Steps 47a and 48–51 shipped as `v2.0`, and Step 52 (52a–52c Darkroom UI overhaul) plus Studio progressive thumbnails, sane sample defaults, and live Finder preset sync are complete on `main`. On 2026-12-18 the roadmap below was updated in priority order: ship **`v2.1`** first, then build the **`v2.2`** creative arc (Smooth Folding, Geode Cutout, and 4D KIFS slices).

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
| 48 | Cleanup, bug fixes & license hygiene: removed 4 third-party Shadertoy GLSL files; `sphereFold` overflow bailout, finite half-float clamp before MetalFX and OpenEXR, `NaN`/zero-length/vertical-ray guards, shiny-ground bounce tolerance, preview glow un-jitter, GPU error checks, 1-tile `FinalRender` start; autosave quit cancellation, `MovieWriter` backpressure/cancellation, final-render retry guard, `NumberField` commit races, wheel-move save race, `placeGround` cancellation, `NaN`-safe `clamped`, `SceneFile` `DecodingError`, monotonic `Playback`; test `UserDefaults`/temp-dir isolation and `SWIFT_DEFAULT_ACTOR_ISOLATION`; idle `MTKView` pause, launch prewarm fix, drag-rate `KeyChangeCache` deferral, denoiser VRAM & `FinalImage` texture release; portable `.githooks/pre-push` hook |
| 49 | Per-plane fold offsets & solid shape morphs: signed `offset` per fold plane packed into `simd_float4 planes` (zero extra uniform bytes, byte-identical at offset 0), negative-offset bounding radius term, `Offset` row (−0.6…+0.6 bar from `RangeSheets`, typed −2…2) with per-row animation mark and `SettingName`; nearest-normal optimal fold-plane matching and wedge-safe scaling-center folding in `Blend.swift` so built-in symmetry morphs stay solid at 50 % while keeping Swap A/B symmetry (`MorphSheets`, `MixerTests`); optional 47b true Mandelbox evaluated on a sheet and skipped (owner, 2026-12-15) |
| 50 | Structural coloring & emissive surface light: per-plane and per-gradient-stop **Emission** (curved 0…12 bar from `RangeSheets`, typed 0…100, sun badge on glowing swatches, works without per-color finishes, casts real multi-bounce path-traced light onto surrounding matte/shiny surfaces while keeping non-emissive scenes byte-identical and energy-conserving in `FurnaceTests` + `EmissionTests`); structural gradient **Source** picker (**Orbit**, **Cavity** from `history.trap`, **Creases** from fold-plane proximity in `DistanceEstimate.h` with `PathTracer.h` formula-agnostic, smooth Swap-symmetric crossfade across Mixer/Timeline morphs); optional **Plane blend** (0…1) in Planes mode to soften competing fold-plane seams without muddying weak planes (`StructuralColorSheets`, `ColourSourcesTests`, `GradientAgreementTests`) |
| 51a | Visual hunting studio & UX smoothing: background `ThumbnailRenderer` (112 × 84, 12 samples, serialized/cancellable/yielding to viewport interaction, reusing one scratch texture pair + LRU cache, wired only through `MetalViewport`); collapsible left-hand **Preset & Symmetry browser** (`⌥⌘B`); **3×3 Variations grid** (`⌥⌘V`) + per-tab **Scoped Mutate** (Shape / Surface / Light, Gentle / Medium / Wild, pure-Swift `Mutation`); ephemeral **Pin Snapshot strip** (`⌘B`) with jump-back, Mixer A/B and Timeline handoffs; **Shuffle B** (`⇧⌘B`, nudging 0 % Mix to 50 %); slider-touch auto-pause during timeline playback; `?` **Shortcuts & Gestures** popover (`⌘/`) ([Visual hunting studio](features/studio.md)) |
| 51b | Curated macro/mineral/specimen preset overhaul & `v2.0` batch-end checks: hunted all 14 presets and 6-specimen morph strips on `PresetStudioSheets` (kept opt-in); cut 6 weak/redundant presets (`Megastructure`, `Box Dust`, `Carved Cube`, `Twisted Tetrahedron`, `Sierpinski Tetrahedron`, `Fractal Football`); salvaged & restaged 5 (`Brain Coral`, `Mossy Tangle`, `Cathedral Vault`, `Travertine`, `Redrock Strata`), refined 2 anchors (`Fractal Dodecahedron`, `Sierpinski Octahedron`), and added 7 showcase presets (`Ivory Radiolarian`, `Obsidian Geode`, `Kintsugi Basalt`, `Fossil Reliquary`, `Glazed Celadon`, `Tidal Monolith`, `Bioluminescent Cavern`) with matched centered framing/scale/dark studio backdrop across the 6 museum specimens; kept `SceneModel()`'s launch default unchanged (owner, 2026-12-16); added test-only `SceneModel.megastructureFixture()` from `Mix halfway.foldscape` and migrated tests, sheets, Fold twice tooltip, approved gallery references, `docs/images/`, and docs ([Files and presets](features/files-and-presets.md)) |
| Bug | Camera-safe & visible Shape Variations / Mutate Shape: 16 × 12 GPU `.focusProbe` check (plus up to 4 cardinal thin-lens rim passes when depth of field is on) re-rolls colliding or empty/off-screen shape seeds (up to 8 primary attempts, plus up to 4 Gentle retries on Medium/Wild) without moving the camera, falling back to `getOut` / `frameShape` only if every attempt fails and refusing to strand **Mutate Shape** on an empty scene; fixes both solid-red tiles and blank/black chained mutations ([Visual hunting studio](features/studio.md)) |
| Control channel | Optional `--control` local UNIX-domain socket (`ControlChannel.swift`, `ControlCommand.swift`, `AppState+Control.swift`) + `scripts/control.sh` ahead of Step 52: hardened POSIX `AF_UNIX` server (`DispatchSourceRead`, `0600`, stale-socket/non-socket/inode checks, `SIGPIPE` ignored, 4 KB cap, 5 s whole-line deadline, concurrent I/O queue, `Synchronization.Mutex` shutdown), UI/studio/camera/file/undo commands driving `AppState`, stale-scene-safe `wait-samples`, permission-free in-app viewport PNG `capture`, background-safe `window-id` + `window-size` + `capture-window` helper, and prompt-free `quit` with `Autosave/` isolated ([Control channel](features/control-channel.md)) |
| 52a | Darkroom shell, workspace modes & decoupled bottom bars: Darkroom default chrome with View → Follow System Appearance toggle; remembered `Explore | Edit | Animate` workspace modes (fresh launch: `Explore`, with manual panel overrides and clean upgrade migration); decluttered 6-item toolbar with collapsed **Viewport Quality** popover (`256 · Denoise` / debug view summary pill holding View, Samples, Denoise, HDR); floating translucent canvas HUD (**Move** pill top-center stacking below render strips, compact bottom-left status pill, unified bottom-right **Mix** + **Pin** row); decoupled standalone **Mixer** (`⌥⌘M`, responsive 2-line wrap) and **Timeline** (`⌃⌘T`) bars; compact-window (`< 1050 pt`) Studio↔Inspector mutual exclusion; matching `--control` commands (`mode`, `appearance`, `timeline`, `quality`) and `WorkspaceModeTests`; live-verified across `1440×930`, `1100×760`, and `900×650` ([Inspector](features/inspector.md), [Control channel](features/control-channel.md)) |
| 52b | Unified resizable 4-tab Studio Drawer: replaced the 2-tab browser, fixed Variations `.sheet` modal (`VariationsSheet`), and stacked bottom `SnapshotStrip` with one drag-resizable left **Studio Drawer** (Presets, Forms, Vary, Pins; `220–480 pt`, remembered width, double-click reset, auto-widening to `336 pt` on `Vary`); grouped built-in presets into **Museum Specimens** and **Macros & Environments**, added right-click **Rename…** (collision-refusing) and **Delete** (confirmation alert + Move to Trash) under **Your Presets** (`PresetLibrary` + `PresetsMenu`), moved the live camera-safe 3×3 Variations grid (`StudioVaryView`) and session bookmarks (`StudioPinsView`, count badge, `Mix Last 2`, `To Timeline`) beside the canvas, extended `--control` (`browser on\|off [presets\|forms\|vary\|pins]` with `symmetries` alias, `variations open\|close`), added unit tests, and live-verified across all four tabs and `1440×930`, `1100×760`, and `900×650` ([Visual hunting studio](features/studio.md), [Files and presets](features/files-and-presets.md), [Control channel](features/control-channel.md)) |
| 52c | Live-lit `LightBall`, Darkroom Inspector polish, quick chips & `window.jpg` retake: pure-Swift live spherical shading (`LightBall.Shading`) reflecting active directional lights, headlight fill, sky tint, and **Solo** with zero Metal imports or drag-rate `@Observable` writes; explicit **Front \| Rim** toggle (`setLightSide`) under the ball keeping double-click-to-flip; collapsible **Angles** disclosure (`LightAnglesDisclosure`) with compact degree readout in its header that auto-opens whenever either angle is animated (and reveals animated angle rows directly under Show Only Animated Settings); Darkroom segmented pill tab bar (`Shape \| Surface \| Light \| Camera`), refined section headings, framed `Mutate` strip, and bordered `SliderBar` tracks; 6 one-click **Material** quick chips (`Chalk`, `Satin`, `Stone`, `Glazed`, `Gold`, `Copper`, with `Material.matches(_:)`) beside **More finishes…**; 4 camera-relative **Lighting Mood** chips (`Pure Black`, `Charcoal`, `Rim Lit`, `Golden Hour` in `LightingMood.swift`) above **Warm / Neutral / Cool**; modernized `scripts/window-picture.sh` (`--control`) and retaken `1440 × 930` Darkroom `docs/images/window.jpg`; added `LightBallTests`, `MaterialPresetTests`, and `LightingMoodTests` cases and live-verified across all four tabs, Darkroom/System appearance, and `1440×930`, `1100×760`, and `900×650` ([Lights](features/lights.md), [Surface](features/surface.md), [Inspector](features/inspector.md)) |
| Studio thumbnails | Retina thumbnail fidelity & progressive `4 → 16` rendering: optional `FrameUniforms.detailHeight` (offset 44, stride 48; default `0` keeps normal renders bit-identical) with unified `224 × 168`, `detailHeight = 1440`, and draft-first `4 → 16` raw-sample progressive rendering across all four Studio Drawer tabs (~0.34 s for all 14 preset drafts on M4 Max, quiet background refinement to `16`, ~753 KB shared scratch textures, LRU draft eviction) ([Visual hunting studio](features/studio.md)) |
| Sample defaults | Sane sample defaults, caps & persisted viewport target: lowered viewport default to `32` (`UserDefaults`-remembered across launches, choices `16…1024`), lowered final still default to `128` (`32…2048`), trimmed video choices to `8…512` (default `32`), based on 1:1 `1280 × 800` crop comparisons ([Rendering](features/rendering.md), [Final render](features/final-render.md)) |
| Bug | Live user-presets Finder sync & resilient Delete/Rename: added `PresetFolderWatcher` (`O_EVTONLY` `DispatchSource` on `PresetLibrary.userFolder`, zero polling) so presets added, renamed, or deleted in Finder update the Studio Drawer and Presets menu immediately; `deleteUserPreset` refreshes silently on `.notFound` and `renameUserPreset` refreshes on error so ghost tiles never linger ([Files and presets](features/files-and-presets.md), [Visual hunting studio](features/studio.md)) |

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
- 2026-12-15, fresh-eyes review (Antigravity, read-only + live `scripts/test.sh` pass: 617 passed,
  0 failed, 21 skipped in 15 s, zero compiler warnings): logged Priority 1 & key Priority 2 bugs
  into `docs/bugs.md` (shader `NaN`/half-float overflows, autosave quit race, `MovieWriter` hang &
  Stop race, `NumberField` commit races, test `UserDefaults` leak, 120 Hz idle wakeup, pipeline
  prewarm mismatch, drag-rate JSON diffing, plus 4 third-party Shadertoy GLSL files in
  `reference/shadertoy/`). Reset upcoming roadmap to Steps 48–51.
- 2026-12-16, fresh-context diff & doc review (step 51b, end of Steps 48–51 / `v2.0`; 7-agent
  doc-polish ceremony skipped per owner 2026-12-15): 8 points, all real and fixed before merge
  (`PresetColoringSheets` forced `gradientAmount = 0` on its Planes tile; `FinishSheets.trial`
  swapped to truncated icosahedron for distinct plane wedges and updated labels; `PresetStudioSheets`
  relabelled `"Current: …"` and loaded the 6 museum specimens via `builtInPreset`; removed stale
  preset names/instructions in `shape.md`, `mixer.md`, `surface.md`, `final-render.md`, `camera.md`,
  `howto.md`, and `testing.md`).
- 2026-12-16, Metal validation run (step 51b, end of `v2.0` arc, 689 tests / 660 active): API
  validation (`MTL_DEBUG_LAYER=1`) enabled and clean (660 passed, 0 failed, 41 s). Shader validation
  (`MTL_SHADER_VALIDATION=1`, `Metal GPU Validation Enabled`, 292 s) reported zero `Invalid Metal
  usage` faults across all 660 tests; 659/660 passed and `GalleryTests` showed sparse single-pixel
  Monte Carlo diffs (0.15–0.90 / 255) on the 4 glossy/metallic/emissive presets (`Bioluminescent
  Cavern`, `Fossil Reliquary`, `Kintsugi Basalt`, `Obsidian Geode`) from shader-validation
  instrumentation FMA rounding (normal and API-validation runs pass `GalleryTests` cleanly).
- 2026-12-16, trimming `state.md` (step 51b, end of `v2.0` arc): 227 lines before, 197 after.
  Removed finished Steps 48–51 step-by-step recap from "Now" (already in `docs/plan.md`'s table and
  feature pages), removed duplicated visual-target/backlog/dropped lines from "Owner's direction"
  (already in `docs/plan.md`), dropped the obsolete step 44b open question (both ideas live in
  `docs/ideas.md`), updated preset coloring/default-look facts, viewing choices, `Post.forSamples`
  glow-strength rule, hand-checks order, and Batches 7–8 backlog pointers.
- 2026-12-16, "Is the part done?" check (Steps 48–51 → `v2.0`): Step 48 `docs/bugs.md` clear and
  regression tests green; Step 49 plane offsets (`SafeDistanceTests`), byte-identical offset-0
  renders, and solid symmetry morphs (`MixerTests`, `MorphSheets`) green; Step 50 emissive bounce
  light (`EmissionTests`, `FurnaceTests`) and structural gradient sources (`ColourSourcesTests`,
  `GradientAgreementTests`, `StructuralColorSheets`) green; Step 51a visual hunting studio
  (`ThumbnailRendererTests`, `MutationTests`, `StudioTests`) and Step 51b curated 14-preset lineup
  (`BuiltInPresetTests`, `GalleryTests`, `PresetStudioSheets`) green; manual live-window items
  queued in `docs/hand-checks.md`.
- 2026-12-18, Metal validation run (`v2.1` pre-release, 755 tests / 726 active): API validation
  (`MTL_DEBUG_LAYER=1`, `Metal API Validation Enabled`, 55 s) clean (726 passed, 0 failed, known
  MetalFX/SwiftUI redundant-setting warnings only). Shader validation (`MTL_SHADER_VALIDATION=1`,
  `Metal GPU Validation Enabled`, 305 s) reported zero `Invalid Metal usage` faults across all 726
  active tests; 725/726 passed, with the same 4 glossy/metallic/emissive `GalleryTests` presets
  (`Bioluminescent Cavern`, `Fossil Reliquary`, `Kintsugi Basalt`, `Obsidian Geode`, 0.15–0.90 /
  255) showing shader-validation FMA rounding diffs (normal and API-validation runs pass cleanly).

# Part 2 — improving a working app

How it works (revised with the owner, 2026-12-15):
- **Steps & cadence:** work one focused step per branch and per fresh session, stopping to confirm
  the plan before changing code. Completed batches 1–4 are summarized in the `Finished steps` table
  above and documented in `docs/features/` (their old outline prose was trimmed on 2026-12-15).
- **Cleanup & review:** run `scripts/test.sh`, `scripts/check-tests.py`, and `scripts/check-docs.py`,
  plus a fresh-eyes code review on the branch diff before merging. Keep Metal validation at batch
  ends; drop the heavy 7-agent code-only doc-polish ceremony (owner, 2026-12-15).
- **Versions:** tag `main` at the end of each major milestone (`v1.5`, …). `v2.0` is when the
  creative arc below (Steps 48–51) is complete and checked, replacing the old Batch 8 deep-zoom
  gate (owner, 2026-12-15).

## Visual target (owner, 2026-12-15)

Matte mineral, coral, bone, and carved-stone KIFS macro photography plus smooth, hypnotic
shape-morph loops (inspired by Tamas Melykuti's Kaleo gallery at
https://blood2oo1.github.io/fractals/gallery/index.html):
- Two main framings: museum specimens floating on pure black or soft cyclorama vignettes, and
  wall-to-wall macro close-ups with deep shadow in crevices.
- Color that follows structure (symmetry veins, cavity-to-tip gradients, restrained mineral tones)
  plus glowing emissive pockets inside dark cavities.
- Visual discovery by eye—no fractal math required to find interesting shapes and build morph loops.

---

## Upcoming steps (owner, 2026-12-18)

### 1. Release `v2.1` — Ship Darkroom UI (Step 52) & Studio polish
Lock in the completed Step 52 Darkroom shell (with independent `Studio | Mix | Edit | Animate` toolbar toggles), 3-tab Studio Drawer + collapsible bottom Pins strip, live-lit `LightBall`, `File → New Scene`, progressive `4 → 16` Retina thumbnails, sane sample defaults (`32` remembered viewport / `128` final), and live Finder preset sync before starting new shader work:
- **Live hand checks (done, 2026-12-18):** recorded all Step 52 and Studio hand-check results onto their feature pages (`docs/features/lights.md`, `docs/features/inspector.md`, `docs/features/studio.md`, `docs/features/files-and-presets.md`) and cleared them from `docs/hand-checks.md`.
- **Pre-release housekeeping (done on `v2.1-prep`):** set `ENABLE_HARDENED_RUNTIME = YES` in the Release build configuration, bumped `MARKETING_VERSION` to `2.1`, skipped `startAutosaving` under Xcode test-host runs (`XCTestConfigurationFilePath`), retook `docs/images/window.jpg`, and ran Metal API + Shader validation.
- **Verify, tag & publish:** run `scripts/test.sh`, `python3 scripts/check-tests.py`, `python3 scripts/check-docs.py`, tag `main` as `v2.1`, and build/notarize/upload via `scripts/release.sh` (`docs/features/releases.md`).

**Done when:** `v2.1` is tagged, notarized, published on GitHub Releases, and spot-checked as a quarantined download.

---

### 2. Step 53 — Smooth folding (`v2.2` part 1)
Unlock soft, organic bone, coral, melted mineral, and eroded-stone forms across every existing preset without changing the formula family:
- **Smooth mirror creases (`DistanceEstimate.h`):** add a single **Smoothness** slider (`ε` in a smooth fold such as `sqrt(x² + ε²)` or smooth-max mirror, default `0`) so sharp planar mirror folds round smoothly into organic curves while `0` keeps every existing render bit-identical.
- **Model, Inspector & animation:** add to `Fractal`, `Fractal.Section`, `TrackSetting`, `SettingName`, `Blend` (smooth Mixer/Timeline morphs), and `InspectorBars` (range/curve chosen on `RangeSheets`), with `SafeDistanceTests`, `SettingReachesGPUTests`, `EverySettingTests`, and `BuiltInPresetTests` green.

**Done when:** Smoothness rounds fold creases smoothly without marching holes (`SafeDistanceTests`), `0` leaves every reference/gallery picture bit-identical, and Mixer/Timeline morphs blend cleanly between sharp and smooth shapes.

---

### 3. Step 54 — Geode cutout: Slice & Sphere Cut (`v2.2` part 2)
Crack open any solid fractal on demand to reveal glowing emissive interior chambers:
- **Distance-field cutout (`DistanceEstimate.h` / `Placement.h`):** add an optional flat cutting plane (**Slice**) or spherical cavity scoop (**Sphere Cutout**) applied to the final distance estimate (`max(d, cut)`), keeping the fold stack and shading untouched and `off` bit-identical with zero overhead.
- **Model, Inspector & presets:** clean undoable controls on the Shape tab, smooth Mixer/Timeline transitions, safe distance and framing/probe behavior (`SafeDistanceTests`, `CameraProbeTests`), and optional 1–2 showcase geode presets chosen on render sheets.

**Done when:** any specimen can be sliced open cleanly to expose lit/emissive interiors with safe ray marching, full undo/blend/file support, and zero regressions to existing presets.

---

### 4. Step 55 — 4D KIFS slice animations (`v2.2` part 3 or `v2.3`)
Add continuous, non-collapsing inside-out morph loops for video and animation:
- **4th coordinate & 4D rotation (`DistanceEstimate.h`):** extend the KIFS fold stack with a 4th coordinate (`w`) and 4D rotation plane(s) taking a 3D slice, so animating one angle unfolds structures continuously without losing symmetry.
- **Zero cost when unused:** keep 3D scenes bit-identical and measure whether 4D warrants a function constant (`docs/howto.md`, "Adding a function constant") before adding one.

**Done when:** animating the 4D slice angle produces smooth, hole-free morph loops on GPU and video export while standard 3D scenes stay bit-identical and equally fast.

---

## Optional / lower-priority backlog (only if missed later)
- **Fly camera (WASD):** only if deep interior presets like `Bioluminescent Cavern` feel cramped with orbit, Shift-pan, scroll-toward-pointer, and `Get Out`.
- **2D XY exploration pad:** drag two linked parameters simultaneously (lower priority now that the docked 3×3 **Vary** grid paints fast progressively).
- **Double-float deep zoom (~10⁻¹²):** only if the ~10⁻⁵ float zoom wall gets in the way of making pictures (research stays in `docs/research/deep-zoom-precision.md`).
- **Low-urgency housekeeping (`docs/tweaks.md`):** Swift Testing hygiene (`#require`, `== false`, `.model`/`.gpu` `@Tag`s), framing/probe/Mixer tooltip UX nits, and safe `DebugViewAlbedo`/`DebugViewMotion`/`strongestPlane` shader cleanups.

## Dropped from the plan (owner, 2026-12-15)
- **Mandelbulb** (second formula family — narrow visual fit for the target aesthetic).
- **True Mandelbox mode (`+ p₀` per iteration and negative scale, optional 47b)** — evaluated side-by-side on a render sheet in Step 49 and skipped; leans cubic/mechanical with floating edge dust and adds a second formula mode, whereas per-plane offsets already unlock rich organic craters, hollow cages, and webs inside KIFS.
- **Batch 8 ("Zoom forever" / unpublished 3D perturbation to 10⁻⁵⁰)** — research-grade complexity
  that doesn't work with sphere folds or organic shapes and isn't needed for macro stills/clips.
- **Batch 9 (KIFS buildings / architectural-only shape editor)** — shifted away from architectural-only
  focus.
