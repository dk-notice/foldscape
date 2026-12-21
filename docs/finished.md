# Finished work

What has been built, batch by batch and step by step. The docs and code comments say "step N";
this is where N is looked up. The detail of a step is in its merge commit
(`git log --grep "Step 7"`) and on its feature page in `docs/features/`. The work still ahead is
in `docs/plan.md`.

## Finished batches

| Batch | Version | Steps | What it gave the owner |
|---|---|---|---|
| Part 1 | `v1.0` | 0–14 | The app itself: a path-traced KIFS explorer with presets, a mixer, a timeline, final renders and video |
| Batch 1 | `v1.1` | 15–20 | New sample numbers and default look, orbiting at 60 fps, a cleanup |
| Batch 2 | `v1.2` | 21–26 | Lights and camera moved at the pointer, extra lights, placement, the ground, fog and glow |
| Batch 3 (Materials) | `v1.3` | 27–34 | Shiny surfaces (roughness, metal, clear coat, ripples, material presets), the inspector's own slider, tooltips |
| Batch 4 (Timeline lanes) | `v1.4` | 35–40 | Timeline tracks and lanes, the hover list, inspector marks, mixer weights per track |
| Creative arc | `v2.0` | 47a, 48–51 | Box and sphere folds, per-plane offsets, structural color and emission, the Studio, 14 curated presets |
| Darkroom | `v2.1` | 52 | The Darkroom window: four-pill toolbar, Studio Drawer, Pins strip, docked Inspector |
| Smooth, cut and 4D shapes | none (no release) | 53–55 | Smooth folding, the geode cutout (Slice and Sphere), 4D slices with a looping Unfold |
| Batch A (Feel, Flow & Darkroom Calm) | none (no release) | 56–58b | Surface-aware navigation & Camera Slots, Timeline Quick Loops / Auto-Key / Custom Camera / Spline Curve Editor, Darkroom Inspector calm & pruning, Clean Canvas (`Tab`), Preview presets & Undo History |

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
| Bug & polish | Independent 4-pill `Studio \| Mix \| Edit \| Animate` toolbar + collapsible bottom `PinsStrip` + 3-tab Studio Drawer, `File → New Scene` (`⌘N`), Retina-detail + 12-point DoF + shaded-brightness Mutate/Vary guards across Shape/Surface/Light, and docked resizable right Inspector (`280–420 pt`, `.controlSize(.small)` pickers, locked `ScrollView` width) fixing the 30 pt color-brightness width jump ([Inspector](features/inspector.md), [Visual hunting studio](features/studio.md), [Files and presets](features/files-and-presets.md)) |
| Release 2.1 | Notarized GitHub Release `v2.1` (`8dfa4b3`, `Foldscape-2.1.zip`, 7.3 MB): skipped `startAutosaving` under `XCTestConfigurationFilePath` (`AutosaveTests`), set `ENABLE_HARDENED_RUNTIME = YES` in Release config, bumped `MARKETING_VERSION` to `2.1`, retook `docs/images/window.jpg`, ran Metal API + Shader validation, recorded all Step 52 & Studio live hand checks, and published via `scripts/release.sh` ([Releases](features/releases.md)) |
| 53 | Smooth folding (`v2.2` part 1): optional C² compact cubic mirror fillet (`foldSmoothness` in `Fractal`, default `0`, curved `0…0.6` bar from `RangeSheets`, typed `0…2`, in Shape → Fractal + `Reset Fractal`) that rounds sharp V-creases into organic bone, coral, and eroded-stone forms while staying strictly contractive (`SafeDistanceTests` zero overshoots) with an exact `k/3` per-plane bounding-ball margin (`BoundingBallTests`), gated by `FunctionConstantSmoothFolds` (avoiding a 5.5–35 % uniform-branch slowdown and keeping `0` bit-identical); full Mixer/Timeline blending, `SettingName`, `Mutation`, built-in presets, `SmoothFoldingTests`, and `feature-shape-smooth-folding.jpg` ([Shape](features/shape.md), [Math](math.md)) |
| 54 | Geode cutout (`v2.2` part 2): optional post-iteration flat **Slice** (`p·n ≤ offset`) or concave **Sphere** cavity scoop (`|p − c| ≥ r`) in fractal space (`Cutout` in `Fractal`, dedicated Shape → **Cutout** section + `Reset Cutout`, Offset −2…2 / Radius 0…2.5 / Center −2…2 bars from `RangeSheets`, Face Camera / Flip / Scoop Front / Center actions), gated by `FunctionConstantCutout` (seventh function constant; avoiding a 5.6–7.5 % register-pressure slowdown on Megastructure and keeping `Off` bit-identical); pop-free Swap-symmetric Mixer/Timeline retraction blends, `Mutation` preservation, `CutoutTests`, `SafeDistanceTests`, `BoundingBallTests`, `CameraProbeTests`, and `feature-shape-cutout-slice.jpg` / `feature-shape-cutout-sphere.jpg` ([Shape](features/shape.md), [Math](math.md)) |
| 55 | 4D KIFS slice animations (`v2.2` part 3): optional 4th coordinate `w`, two 4D mirrors (`w ≥ 0` and `p·u ≥ w`, with C² smooth folding), symmetric `(u, w)` **Unfold** rotation, **Slice W** offset, 4D **Center w**, and **Slice XW / YW / ZW** hyperplane rotation (`Slice4D` in `Fractal`, dedicated Shape → **4D Slice** section + `Reset 4D Slice`, bars tuned on `RangeSheets`), gated by `FunctionConstantSlice4D` (eighth function constant; avoiding a 5.2–5.6 % Megastructure slowdown and keeping 3D scenes bit-identical with 126 launch pipelines unchanged); straight 0° → 360° seamless loop blending and Swap-symmetric 3D ↔ 4D blends, `Mutation` preservation, `Slice4DTests`, `SafeDistanceTests`, `BoundingBallTests`, and `feature-shape-4d-unfold-60.jpg` / `feature-shape-4d-unfold-240.jpg` ([Shape](features/shape.md), [Math](math.md)) |
| 56 | Viewport navigation, timeline camera path & camera slots (Batch A part 1): coupled `OrbitCamera.blend` and `Timeline.smoothCamera` `target` interpolation to normalized log-distance progress `s(t) = (d(t) − d_a) / (d_b − d_a)` (blending smoothly back to `MonotoneCubic` on constant-distance pans) so deep timeline zooms fly straight along the view ray without plunging inside; upgraded `Renderer+SurfaceProbe` to a single-command-buffer 5 × 5 cursor ray-grid probe (lacy-gap fallback) + 7 × 7 forward-clearance probe (`nearestAhead`) with `surfaceAwareDollyFactor` front-edge slowing, gentle zoom-out recentering toward `placement.position`, and a zero-observation `CALayer` fading center orbit pivot reticle; separated trackpad (`hasPreciseScrollingDeltas`: Pinch zooms, two-finger drag orbits / Shift pans, zero momentum coasting) from mouse wheel with remembered **View → Navigation** preferences (`Trackpad Scroll Zooms`, `Invert Mouse Scroll Zoom`); moved canvas light dragging (`Light.swing`) into camera view space matching `LightBall`, replaced silent Headlight orbiting in `Move: Light` and Option-drag with a non-orbiting HUD notice, tinted `Move: Light / Fractal` pills with a subtle viewport perimeter hairline, and added file-persisted **Camera Memory Slots (`[1–4]`)** (`CameraSlots`, top-center HUD pill, `View → Camera Slots`, bare `1–4` / `⌃⌘1–4`) ([Camera](features/camera.md), [Lights](features/lights.md), [Timeline and video](features/timeline-and-video.md)) |
| 57a | Timeline usability overhaul, Quick Loops, Auto-Key & Custom Camera (Batch A part 2a; split 57b Curve Editor for next session): responsive fixed-height transport bar (`⏮ ◀ ▶/❚❚ ▶ ⏭`, Loop, Smooth camera, Custom Camera, Auto-Key, Quick Loops, Length, direct `Export Video…` button) paired with a fixed-height contextual selected-key bar (`Time`, `Easing`, `Turns` only when applicable, `Duplicate`, `Delete`, no greyed-out clutter and zero viewport height jump); composable per-track 1-click **Quick Loops** (`Turntable 360°`, `4D Unfold 0°→360°`, `Color Flow 0→1`, `A↔B Ping-Pong`) plus **Close Loop**, **Duplicate Key**, and **Stretch Keys to Length** (`Timeline+Actions.swift`, `TimelineActionsTests`); active-only lanes hidden when empty by default (`showsEmptyLanes`, `+` hidden-lane menu) with taller `24 pt` ruler rows; debounced non-interactive floating `KeyThumbnailPreviewCard` over `MetalViewport` reusing `ThumbnailRenderer`; explicit remembered **Auto-Key** toggle with transient `unkeyedPreview` and **Add Key / Discard** when off; **Custom Camera** free-camera preview override (`CustomCameraBanner`, orbit/zoom freely during playback without pausing or modifying Camera keys); matching `Timeline` menu items and `--control` commands (`quick-loop`, `close-loop`, `stretch-keys`, `key duplicate`, `time`, `auto-key`, `custom-camera`, `empty-lanes`) ([Timeline and video](features/timeline-and-video.md), [Control channel](features/control-channel.md)) |
| 57b | Spline curve editor (Batch A part 2b): toggleable in-place **Spline Curve Editor** (`Curves` pill in the Timeline transport bar and `Timeline → Show Curve Editor`, remembered across launches) plotting any numeric parameter over time (`CurveParameter.swift`, `Timeline+Curves.swift`, `TimelineCurveEditor.swift`) with animated-first parameter picker, log-scale plotting, continuous angle/turn unrolling, direct 2D key dragging (horizontal time + vertical value, `Shift` axis lock, `Option` free snap, double-click insert, one drag = one undo step, Camera key persistence), optional normalized `[0, 1]` cubic Bézier timing handles (`CurveHandle.swift`, stored on `Track.Key`, omitted from JSON when `nil` or on first/last/Hold boundaries, clamped on load, leaving `Blend.swift` and existing files untouched), **Reset Handles** contextual button, **`Smooth Tangents`** (Fritsch–Butland monotone C¹ slopes mapped directly into `[0, 1]` handles), **`Init Keys [0,1]`** (adds missing `0 s` and `Length` keys preserving current values and middle keys), matching `Timeline` menu items, `--control` commands (`curves`, `smooth-tangents`, `init-keys`), and `CurveEditorTests` ([Timeline and video](features/timeline-and-video.md), [Control channel](features/control-channel.md)) |
| 58a | Inspector darkroom calm & settings pruning (Batch A part 3a; split 58b chrome polish for next session): neutral graphite resting `SliderBar` fills (accent tint on hover/drag only), subtle neutral modified dots (`SliderTravel.isModified`) and double-click single-parameter reset across Inspector, swatch, and Mixer weight sliders; inline header `SectionSwitch` on optional sections (`4D Slice`, `Box & Sphere`, `Fog`, `Ground`, `Glow`, defaulting collapsed on fresh launch and auto-expanding on enable) plus monochrome collapsed status pills (`InspectorStatus`, backed by model `withDefaults` helpers); pruned inactive secondary rows (`Ripple size`/`Pattern` at `Ripples = 0`, `Halo size` at `Halo = 0`, `Top color`/`Slope angle` under `Slope amount = 0`), moved `Placement` to the bottom of `Shape`, kept `Field of view` at the top of `Camera` above a collapsed `Coordinates` `InspectorDisclosure` (owner OK'd, 2026-12-19), tucked `Glitter smoothing` (`Finish → Advanced`) and per-plane `Mirror planes` (`Fold Planes`) into shared auto-opening `InspectorDisclosure` sub-groups (reused by `LightAnglesDisclosure`), added `InspectorStatusTests` + `SliderTravelTests` case, retaken `docs/images/window.jpg` (`scripts/window-picture.sh`), and live-verified across all four Inspector tabs via `--control` ([Inspector](features/inspector.md)) |
| 58b | Chrome polish, Clean Canvas (`Tab`), preview controls & Undo History (Batch A part 3b, finishing Batch A): hover-only `B` (Presets) and `Pin`/`B` (Vary) overlays via per-tile local `@State` plus camera-ignoring active preset highlight (`StudioBrowser.presetMatches`, drag-frozen via `formsBaseScene`); de-segmented independent `Studio`, `Mix`, `Edit`, and `Animate` toolbar pills (`.sharedBackgroundVisibility(.hidden)`); one-key **Clean Canvas** (`Tab` in `AppDelegate`'s local key monitor when no text field/sheet/popover is active, plus **View → Clean Canvas**) hiding all docked panels and floating viewport HUD pills with non-persistent layout restore and panel-open auto-exit; remembered **Preview** resolution presets (`Auto`, `720p`, `540p`, `360p`, `180p`) with 3× MetalFX preview output cap (`PreviewSize.denoiserOutputSize`) and **Target fps** floor (`30` / `60` / `120 fps`) in `ViewportQualityPopover`; collapsible chronological **Undo History** toolbar popover (`⌥⌘Z`, `UndoHistory` synced to `UndoManager` notifications with one-click multi-step `jumpToUndoHistory`); matching `--control` commands (`clean-canvas`, `history`, `history-jump`, `preview-res`, `fps-floor`), retaken `docs/images/window.jpg`, and live-verified via `--control` ([Inspector](features/inspector.md), [Visual hunting studio](features/studio.md), [Rendering](features/rendering.md), [Control channel](features/control-channel.md)) |
| 59 | Menger fold, interleaved mid-fold transforms & per-iteration schedules (Batch B part 1): continuous mirror-form conditional-Z **Menger fold** (`mengerFold` + `mengerOffset` 0…1, matching Knighty's `Menger3` on octahedral sponges while staying 1-Lipschitz under arbitrary rotations, custom mirrors, Smoothness, and 4D Slice with zero bounding-ball growth); **Mid-fold** upgrade in Fold Planes (**Off** / **Repeat all** / **Split planes** with `Split after` `1…N−1`, `Rotate between` x/y/z, and `Shift between` x/y/z, preserving legacy `foldsTwice` scenes identically); collapsible **Hybrid Schedule** section (`IterationSchedule`: macro `0..<Switch at` vs. detail `Switch at..<Iterations` with 5 symmetry presets, detail scale/center, and independent detail Menger/Box/Sphere toggles, running scale product in `stretch`, and exact backward bounding-ball induction); measured and gated behind `FunctionConstantMengerFold` (saving 2.6–4.5 %) and `FunctionConstantSchedule` (saving 70.8–94.4 %), full Mixer/Timeline/CurveParameter/Reset/preset support, `RangeSheets` verification, `MengerAndScheduleTests` + `SafeDistanceTests` + `BoundingBallTests`, `feature-shape-menger-fold.jpg` / `feature-shape-mid-fold-split.jpg` / `feature-shape-hybrid-schedule.jpg`, and live window verification via `--control` ([Shape](features/shape.md), [Math](math.md), [Mixer](features/mixer.md)) |
| 60 | Space warps & infinite spatial mirroring (Batch B part 2): pre-iteration `SpaceWarp` in fractal space (**Off-center Sphere Inversion** with exact conformal lower bound `r²·d' / (R² + r·d')` and empty hole-ball bound `R² / (B + |c|) − r` eliminating center singularities and overflow; **Global Twist & Bend** around selectable `X / Y / Z` axis with norm-preserving C∞ 2D rotations and conservative local Jacobian stretch bound; **Infinite spatial repetition** in both seamless triangle-wave **Mirror** and periodic modulo **Tile** modes along any combination of `X`, `Y`, `Z` with per-axis spacing and `Max distance` horizon cutoff, plus central-tile **Frame Shape**, **Get Out**, and **Touch Shape** probing); collapsible Shape → **Space Warp** section (`Inspector+SpaceWarp.swift`), measured and gated behind `FunctionConstantSpaceWarp` (eleventh function constant, saving 5.7–34.9 % on untouched scenes), full Mixer/Timeline/CurveParameter/Reset/preset support, `RangeSheets` bar tuning, `SpaceWarpModelTests` + `SpaceWarpGPUTests` + `SafeDistanceTests` + `BoundingBallTests`, `feature-shape-sphere-inversion.jpg` / `feature-shape-twist-bend.jpg` / `feature-shape-mirror-tiling.jpg`, and live window verification via `--control` ([Shape](features/shape.md), [Math](math.md), [Mixer](features/mixer.md)) |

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
- 2026-12-19, trimming `state.md` and `docs/plan.md` (after the template update to `4af11a6`):
  `state.md` 253 lines before, 211 after; "Now" cut to one line per `v2.2` step, the Darkroom
  paragraph replaced by a pointer to `features/studio.md` and `features/inspector.md`. `plan.md`
  230 lines before, 58 after: its history moved here. `STATE_LIMIT` set to 18,000 bytes in
  `scripts/check-docs.py`. The rules in `state.md` that name the test enforcing them were left
  in place.
- 2026-12-19, "Is the part done?" check (Steps 53–55): Step 53 `SmoothFoldingTests`, Step 54
  `CutoutTests`, Step 55 `Slice4DTests`, with `SafeDistanceTests`, `BoundingBallTests`,
  `CameraProbeTests`, `MixerTests`, `MutationTests` and `BuiltInPresetTests` over all three: green in
  the normal run and both validation runs. Step 53's on-screen check is still in
  `docs/hand-checks.md`; who did the on-screen checks of Steps 54 and 55 was not recorded.
- 2026-12-19, fresh-eyes code review: the independent review of Steps 52–55 (`e654637..81c8533`)
  made the same day stands as this batch's; no second whole-code review was run. 26 points fixed
  (`d0b889e`, `4ca5765`, `a755530`, `0c1e62e`), 11 lower-priority ones put in `docs/bugs.md` and
  `docs/tweaks.md`.
- 2026-12-19, Metal validation run (811 tests, 782 active): no Metal fault in either run. API
  validation (160 s; 55 s at `v2.1`): 781 passed, 1 failed. Shader validation (597 s; 305 s at
  `v2.1`): 780 passed, 2 failed. The failure in both is
  `ThumbnailRendererTests/yieldsWhileViewportIsBusyAndResumesOnceIdle`, whose 30 s limit ran out; its
  suite passes alone under either validation (6 s, 15 s), so the likely cause is waiting for the
  main thread behind the other GPU tests (`docs/tweaks.md`). The other is `GalleryTests`, on the same
  4 presets and with the same size of rounding difference as at `v2.1` (0.15–0.90 of 255).
- 2026-12-19, test time (measured only, no pruning pass): 811 tests in 23 s including the build,
  755 at `v2.1`; inside the 15–33 s accepted on 2026-12-06. Longest to finish: `MutationTests` and
  `CameraProbeTests` (about 18 s each, waiting included).
- 2026-12-19, trimming `state.md` and `docs/plan.md` (no helper: only "Now" and the plan's
  finished-batch paragraph were stale): `state.md` 219 lines before, 215 after; `plan.md` 154
  before, 148 after. The note on who checked Steps 54 and 55 moved here.
- 2026-12-20, Metal validation run (end of Batch A, 851 tests / 822 active): zero Metal faults in
  either run. API validation (`MTL_DEBUG_LAYER=1`, `Metal API Validation Enabled`, 30 s) passed all
  822 active tests cleanly. Shader validation (`MTL_SHADER_VALIDATION=1`, `Metal GPU Validation
  Enabled`, 90 s) reported zero `Invalid Metal usage` faults across all 822 active tests;
  `ThumbnailRendererTests/yieldsWhileViewportIsBusyAndResumesOnceIdle` hit its timeout under
  parallel shader-validation contention (passed cleanly when run alone) and `GalleryTests` showed
  the known shader-validation FMA rounding diff (`0.903 / 255`) on `Bioluminescent Cavern` (normal
  and API-validation runs pass cleanly).
- 2026-12-20, fresh-eyes code review (end of Batch A, 1 fresh `research` subagent reading only code,
  `README.md`, and `CLAUDE.md`): 10 points returned. 6 small fixes applied before closing Batch A
  (mid-drag undo/history-jump restoring `beforeDrag` before stepping + stronger `UndoTests` redo
  assertion; centralizing `AppState.registerUndoStep`; clamping `Inspector+Camera` `target(_:)`;
  clearing `InspectorSection.pendingSwitchExpansion` on manual toggle/`.onDisappear`; stale-scene
  guard on async `ViewportView` probes + cancelling `pendingZoom` on `mouseDown`; wrapping
  `resetCamera`/`frameShape`/`getOut`/`setCameraPath` in `FileMenu.afterEditing` and extending
  `InspectorCheckboxTests`), 3 bigger items parked in `docs/bugs.md` (Auto-Key OFF vs Mutate/Vary,
  wide-aspect zoom probe `aheadTex`, `CurveParameter` reverse coverage + `material.gradientAmount`),
  and 1 parked in `docs/ideas.md` (`MetalViewport.updateNSView` observation tuple).
- 2026-12-20, trimming `state.md` and `docs/plan.md` (end of Batch A, 1 fresh `research` subagent):
  `state.md` 222 lines (17,892 bytes) before, 205 lines (15,809 bytes) after (moved Batch A summary to Finished
  batches here, updated "Now" for Batch B Step 59, fixed `SceneDocument` undo and `Inspector+…`
  rule accuracy, removed duplicate pointers); `docs/plan.md` 188 lines (no finished sections left).
- 2026-12-20, test time (end of Batch A, measured): 851 tests (822 active, 29 opt-in skipped) in
  30–41 s including build (up from 811 tests / 23 s at end of Steps 53–55; +40 tests across Batch A
  for camera slots/probes, timeline actions/curve editor, inspector status, Clean Canvas, preview
  controls, and Undo History).
- 2026-12-20, Metal validation run (Pre-Batch B Light Session 3, 864 tests / 835 active): zero Metal
  faults in either run. API validation (`MTL_DEBUG_LAYER=1`, `Metal API Validation Enabled`, 276 s)
  passed all 835 active tests cleanly (including `ThumbnailRendererTests/yieldsWhileViewportIsBusyAndResumesOnceIdle`).
  Shader validation (`MTL_SHADER_VALIDATION=1`, `Metal GPU Validation Enabled`, 593 s) reported zero
  `Invalid Metal usage` faults and passed `ThumbnailRendererTests/yieldsWhileViewportIsBusyAndResumesOnceIdle`;
  `GalleryTests` showed the same known 4-preset FMA rounding diff (`0.15–0.90 / 255`), and the new
  `PresetFolderWatcher` burst test timed out behind `GalleryTests` on the main queue before
  `PresetFolderWatcher` was moved onto a private serial debounce queue.
