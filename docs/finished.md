# Finished work

What has been built, batch by batch and step by step. The docs and code comments say "step N";
this is where N is looked up. The detail of a step is in its merge commit
(`git log --grep "Step 7"`) and on its feature page in `docs/features/`. The work still ahead is
in `docs/plan.md`. Until 2026-12-02 each step also had a note in `docs/steps/`; the last commit
that has them is tagged `step-notes-archive`.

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
| Batch B (Expanded Fractal Geometry) | none (no release) | 59–60 | Menger fold, split mid-fold transforms, two-stage Hybrid Schedule, pre-iteration Space Warp (sphere inversion, Twist & Bend, Mirror/Tile repetition) |
| Batch C (Renderer Performance & Sampling Efficiency) | none (no release) | 61a–62 | Conservative 8 × 8 beam prepass, capped bounce cones, Space Warp `Tile` seam fix, Owen-scrambled Sobol-Burley sampling, unbiased Russian Roulette, stochastic indirect light selection, uniform iterations (21× fewer pipelines), disk-backed `MTLBinaryArchive` cache, adaptive export sampling |
| Batch D (3D Color, Materials, Studio Lighting & Optics) | none at its end (`v2.2` mid-batch, after 66b) | 63–67b | 21 3D-native palettes and seven new coloring drivers, a true geode cut face, a separate background and local lights, bloom and lens optics, micro-bump and water motion, light shafts in fog, glass and subsurface scattering; a control channel that works the whole app (controls, menus, alerts, exact-size renders, timeline keys, video to a path) |
| Batch E (Inspector redesign) | none (no release) | 68a–73-4 | An inspector of eight tabs with every number on a tile that is dragged, typed into or reset; a gradient ramp edited by hand with a histogram, an eyedropper and a band highlight; saved palettes; a Material Mask with a band bar; a Light Stack with On and Solo for every light, the sky and glowing surfaces; a Sphere base shape, mirror planes that can be reordered, and Colors and Finish scopes for Mutate and Variations; the Mixer, menus and timeline ruler brought into line |
| Batch F (Framing and the macro light) | none (no release) | 74–90 | A picture locked to a shape, with export sizes and composition guides that follow it; a Local light that travels with the camera, with a beam and an aim, set by a click in the picture and drawn by the Light Guide; the Meter; Kelvin for a light's color; a lower sky color and a radial backdrop; ground recipes; fog with a tint, a start and a scale that holds in close-ups; subsurface light that keeps its direction; the Macro Softbox and Backlit Coral moods |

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
| 48 | Cleanup, bug fixes & licence hygiene: third-party Shadertoy files removed; overflow, NaN and half-float guards in the renderer; autosave, video-writer and number-field races fixed; test isolation; a portable `pre-push` hook |
| 49 | Per-plane fold offsets, and shape morphs that stay solid halfway ([Shape](features/shape.md), [Mixer](features/mixer.md)) |
| 50 | Structural coloring (Orbit, Cavity and Creases gradient sources, Plane blend) and emissive surfaces that light the scene ([Surface](features/surface.md)) |
| 51a | Visual hunting studio: background thumbnails, preset and symmetry browser, Variations grid, scoped Mutate, pins, Shuffle B, shortcuts popover ([Visual hunting studio](features/studio.md)) |
| 51b | Curated preset overhaul (now 14 built-in presets, six of them matched museum specimens) and the `v2.0` batch-end checks ([Files and presets](features/files-and-presets.md)) |
| Bug | Shape Variations and Mutate Shape re-roll shapes that would put the camera inside or show an empty frame ([Visual hunting studio](features/studio.md)) |
| Control channel | Optional `--control` local socket and `scripts/control.sh`, so an agent can drive and capture the app ([Control channel](features/control-channel.md)) |
| 52a | Darkroom window: workspace modes, Viewport Quality popover, floating HUD, separate Mixer and Timeline bars ([Inspector](features/inspector.md)) |
| 52b | Resizable tabbed Studio Drawer; Rename and Delete for your own presets ([Visual hunting studio](features/studio.md), [Files and presets](features/files-and-presets.md)) |
| 52c | Live-lit light ball, Front/Rim switch, Material and Lighting Mood quick chips, Inspector polish ([Lights](features/lights.md), [Inspector](features/inspector.md)) |
| Studio thumbnails | Thumbnails that match the Retina viewport, drawn in two passes (4 then 16 samples) ([Visual hunting studio](features/studio.md)) |
| Sample defaults | Viewport 32 samples (remembered), final image 128, video 32 ([Rendering](features/rendering.md)) |
| Bug | Your presets follow changes made in Finder; Delete and Rename recover from a missing file ([Files and presets](features/files-and-presets.md)) |
| Bug & polish | Independent toolbar toggles and Pins strip, File → New Scene, black/red screen guards in Mutate and Vary, Inspector width jump fixed ([Inspector](features/inspector.md)) |
| Release 2.1 | Notarized GitHub Release `v2.1` (`8dfa4b3`) ([Releases](features/releases.md)) |
| 53 | Smooth folding: a Smoothness slider that rounds the fold creases ([Shape](features/shape.md)) |
| 54 | Geode cutout: a flat Slice or a Sphere cavity cut into the shape ([Shape](features/shape.md)) |
| 55 | 4D slice: fold in four dimensions and view a moving 3D cut ([Shape](features/shape.md)) |
| 56 | Viewport navigation (surface-aware zoom, trackpad and mouse split), straighter timeline camera paths, Camera Memory Slots 1–4 ([Camera](features/camera.md)) |
| 57a | Timeline overhaul: transport and key bars, Quick Loops, Auto-Key, Custom Camera, key preview thumbnails ([Timeline and video](features/timeline-and-video.md)) |
| 57b | Spline curve editor with Bézier timing handles ([Timeline and video](features/timeline-and-video.md)) |
| 58a | Calmer Inspector: neutral sliders, double-click reset, section on/off switches, unused rows hidden ([Inspector](features/inspector.md)) |
| 58b | Clean Canvas (`Tab`), preview resolution and target fps, Undo History popover, hover-only tile badges ([Inspector](features/inspector.md), [Rendering](features/rendering.md)) |
| 59 | Menger fold, split mid-fold transforms and the two-stage Hybrid Schedule ([Shape](features/shape.md)) |
| 60 | Space Warp: sphere inversion, twist and bend, and endless Mirror/Tile repetition ([Shape](features/shape.md)) |
| 61a | Marcher efficiency, Space Warp `Tile` seam fix & shader cleanups: CPU-precomputed bounding ball/`isUnbounded`, shared 4-tap gradient for Glitter smoothing (−15.5 %), `onSurface()` early exit, `reachesPoint()` `tMax`, cell-boundary step clamping for `SpaceWarpRepeatTile`, 8 × 8 conservative coarse beam prepass, and capped diffuse-bounce cone-widening ([Rendering](features/rendering.md), [Shape](features/shape.md)) |
| 61b | Low-discrepancy sampling, Russian Roulette & stochastic indirect lights: hash-based Owen-scrambled Sobol-Burley (`Random.h`) with fixed per-bounce dimension slots and Shirley–Chiu concentric disc mapping, unbiased Russian Roulette from 3 completed non-mirror-ground bounces onward (`p = clamp(max3(throughput), 0.05, 1.0)`), and SIMD-uniform switch to stochastic indirect light selection from bounce 2 onward with back-face/beam culling and an 80/20 defensive power PDF (22–33 % lower 32-spp RMSE on Default/DOF/multi-light/deep scenes, 12–34 % faster GPU time on 3–4 light and 5–6 bounce presets, 21 reference/gallery PNGs re-approved with owner; `SamplingTests`) ([Rendering](features/rendering.md), [Lights](features/lights.md)) |
| 62 | Adaptive export sampling & shader cache (`MTLBinaryArchive`): dropped `FunctionConstantIterations` in favor of uniform `FractalUniforms.iterations` (within −2.4 % to +2.4 % across 6 scenes, cutting pipeline ceiling 21× from 64,512 → 3,072 and launch builds 147 → 7); added disk-backed `PipelineCache` (`MTLBinaryArchive` keyed to `default.metallib` SHA-256 + GPU + macOS version; 2,860 ms cold → 81 ms warm = 35.3×; `PipelineCacheTests`); added online Welford RGB(+glow) variance + 8 × 8 block-RMS adaptive export sampling (`AdaptiveExport.metal`, `FinalRender`, default-on **Adaptive sampling** checkbox in Final Render and Video dialogs, `VideoFolder.Record` compatibility; 1.12–1.82× faster at 128s and 1.40–3.51× at 256s on Default/Megastructure/Gold/DOF with matched noisy-crevice RMSE) ([Rendering](features/rendering.md), [Final render](features/final-render.md), [Timeline and video](features/timeline-and-video.md)) |
| 63 | 3D-native palettes & gradient tools: replaced the 2D FractalSet ramps in `GradientSet` with 21 curated 3D-native Oklab palettes across 5 moods (*Mineral & Stone*, *Ceramic & Patina*, *Organic & Reef*, *Luminous / Emissive*, *Vivid*, keeping `Deep Pastels` exact for the default look) in a stay-open `Palettes…` popover with live mini ramps and 1-click **Harmonize**; added **Reverse**, **Tune…** (Oklab LCH Hue/Saturation/Lightness nudge), **Photo Palette Drop** (ImageIO 64 px thumbnail + deterministic Oklab k-means, documented in `CLAUDE.md` Exposure), and individual gradient stop **Move Left / Move Right / Remove** in the swatch popover and right-click context menu keeping paired `Finish` and `Emission` attached as one undo step ([Surface](features/surface.md)) |
| 64a | Expanded 3D coloring drivers & clamped gradient range: added 7 new `GradientSource` drivers (**Curvature** via resolution-independent 4-tap tetrahedron SDF Laplacian, **Rim** Fresnel `1 − \|N·V\|`, **Strata** 3D height + noise warp, **Radial**, **Plane Trap**, **Iteration**, and **Veining** 3D domain-warped FBM) in a menu picker alongside Orbit/Cavity/Creases; added **Wrap / Clamp** range windowing (`gradientClamp`, `gradientMin`, `gradientMax`) with non-looping preview strip and CPU/GPU agreement; upgraded `MaterialUniforms` to two-driver crossfading (`gradientSourceA`/`B`/`Mix`) in the same 496-byte stride while keeping existing renders bit-identical ([Surface](features/surface.md)) |
| 64b | True Geode Cutout & decoupled material drivers: added `CutFace` override on `Material` (Surface tab **Cut Face** section with inline switch, **Color**, **Color mix** `0` banded agate → `1` solid core, **Roughness**, **Metal**, **Coat**, **Emission**, and early-reject `isCutoutFace()` in `DistanceEstimate.h`) and four decoupled `MaterialDriver` channels (**Roughness**, **Metal**, **Coat**, **Emission** + **Glow color**) under **Finish → Material drivers** reusing Step 64a's 10 drivers and invertible `Min…Max` windowing with shared `onSurface()`/`ColourSources` evaluation and smooth On↔Off blending (`GeodeAndMaterialDriverTests`) ([Surface](features/surface.md)) |
| 65a | Decoupled background & Emissive Multiplier: added `separateBackground`, `backgroundBrightness`, `backgroundHorizon`, `backgroundZenith`, and `emissiveMultiplier` to `Lighting` (`LightingUniforms`, `PathTracer.h`, `Inspector+Sky.swift`, `CurveParameter.swift`, built-in presets); camera rays and fog see the independent backdrop while bounced rays and reflections still use the illumination sky, one-sided blends interpolate smoothly from the sky end's visible sky, `LightingMood` clears `separateBackground`, Solo mutes backdrop and emission, and `emissiveMultiplier` scales all self-emitting surfaces linearly (`DecoupledBackdropTests`) ([Sky and fog](features/sky-and-fog.md)) |
| 65a-2 | Control channel `probe-center` and `patch` (promoted from `docs/ideas.md`; owner, 2026-12-22): `probe-center` replies with the distance to the surface at the middle of the picture, sky, or camera inside the shape (`Renderer.probeCenter`, one ray in the surface probe's mode); `patch <json>` merges a partial scene edit onto the live scene as one undo step, clamped like a loaded file, refusing the camera and unknown keys (`ScenePatch`, `ScenePatchTests`) ([Control channel](features/control-channel.md)) |
| 65b | Free-standing local lights: added `Light.Kind.local` (3D sphere/point bulb placed spherically around `placement.position` via `azimuth`, `elevation`, `localDistance`, `localRadius`, `falloff`, and `followsCamera`, with fixed `localReferenceDistance = 2.0` world units independent of camera zoom); added `LightKindLocal` to `SharedTypes.h` (zero extra bytes in `ExtraLightUniforms`), facing-disc `concentricDisc()` bulb sampling and conservative bounce-2+ culling in `PathTracer.h`; added **Directional · Local** Kind picker, **Distance**, **Place at Camera** (turns `Follows camera` off), **Radius**, and shared **Fall-off** rows in `Inspector+Lights.swift`, subtle halo marker and drag/flip support in `LightBall` and `Move: Light`, `RangeSheets` entries, built-in presets refresh, and GPU/transport tests in `ExtraLightTests` and `SamplingTests`; local softboxes and procedural studio dome deferred (owner, 2026-12-22) ([Lights](features/lights.md)) |
| 65c-1 | Control channel lists and works the inspector's controls: `controls` (name, kind, value, enabled, in screen order), `press`, `set <control> = …` (on/off, a number, a color) and `choose <control> = <item>`, each running the control's own click action (a scene edit is one undo step) and refusing a disabled control; every inspector control registers in `ControlRegister` while on screen, only under `--control` (`InspectorControlTests` keeps new ones in); in-app accessibility was tried first and doesn't expose SwiftUI controls ([Control channel](features/control-channel.md)) |
| Pruning (2026-12-22) | Legacy feature pruning, outside the step sequence: removed `finishPerColour`, Planes coloring mode, `BaseShape.cutRadius`/`cutAxis`, `Post.glow`, `SpaceWarp.RepeatMode.tile`, `Post.ToneMap.reinhard`/`.none`, `Material.GradientSource.planeTrap`/`.iteration`, and legacy save fallbacks (`forOlderFiles`, `Fractal.LegacyKeys`, `Timeline+OldFiles`); converted `Fossil Reliquary` and `Kintsugi Basalt` to `MaterialDriver`, dropped obsolete legacy Gallery fixtures (`Old step 4 file`, `Old v1.0 default`), and re-approved the 6 affected reference PNGs. |
| Presets (2026-12-22) | Preset & baseline refresh, outside the step sequence: refreshed the built-in library to 20 presets (6 Museum Specimens: `Fractal Dodecahedron`, `Gossamer Cage`, `Shakudo Carapace`, `Sierpinski Octahedron`, `Undertow`, `Verdigris`; 14 Macros & Environments: `Bioluminescent Cavern`, `Brain Coral`, `East Gate`, `Fossil Reliquary`, `House of Windows`, `Night Lantern`, `Porcelain 4D`, `Salt Garden`, `Sleeping Quarter`, `Spiral Oculus`, `The Bellows`, `The Inner Sun`, `The Stepwell`, `Zenith`), retired 9 older presets (`Cathedral Vault`, `Glazed Celadon`, `Ivory Radiolarian`, `Kintsugi Basalt`, `Mossy Tangle`, `Obsidian Geode`, `Redrock Strata`, `Tidal Monolith`, `Travertine`), added 4 frozen modern-feature fixtures to `FoldscapeTests/Gallery/` (`Cutout and 4D slice`, `Hybrid and box fold`, `Rippled water and grade`, `Space warp and drivers`), approved the 19 new reference PNGs (owner, 2026-12-22), regenerated `docs/images/preset-*.jpg`, and verified the Studio Presets drawer live via `--control` (`capture-window`). Candidate tooling parked in `docs/ideas.md`, "Working on Foldscape". |
| 65c-2 | Control channel reaches the menu bar, alerts, sheet dialogs, notices, and inspector popovers: added `menus` / `menu` (`ControlMenuBar` over `NSApp.mainMenu` calling `menuNeedsUpdate:` + `update()`, refusing disabled items and submenus), `alert` / `answer` / `window-id alert` (`ControlAlert.run(_:)` tracking every `NSAlert` + `ControlAlert.Dialog` for `FinalRenderDialog` and `VideoRenderDialog`, dispatched via `CFRunLoopPerformBlock` in `.commonModes` so modal loops never deadlock `DispatchQueue.main`), `notice [clear]` (`AppState.lastViewportNotice`), and `ControlRegister` support for `PaletteBrowserPopover`, `GradientTunePopover`, and `ColourSwatch` editors (toolbar and Studio drawer kept out; recommended, owner OK'd, 2026-12-22); updated `AGENTS.md` Exposure, verified `capture-window ... sheet` and `capture-window ... alert` live, and cleared all control-reachable queued items in `docs/hand-checks.md` (`agent via --control`) ([Control channel](features/control-channel.md)) |
| 65d | Control channel renders at an exact size: added `render <path.png> <width> <height> <samples> [adaptive\|uniform]` (`ControlCommand`, `scripts/control.sh` resolving `$2`, `FinalRenderSettings.sampleRange = 1...2048`) backed by `AppState.renderFinalFromControl`, reusing `MetalViewport`'s `makeFinalRender` and `FinalRender.run`/`save` to write a raw 8-bit sRGB PNG with frozen `shownScene` embedded independent of the window or display; validates path/dimensions/samples/busy state up front, populates `finalRender`/`isSavingFinalRender` without notifications or sticky banners, cancels active renders on `quit`, and was verified with unit/GPU tests and live `--control` portrait parity across two window sizes ([Control channel](features/control-channel.md)) |
| 65e | Control channel reads and directs the timeline: `timeline info`, `keys`, `key show` and `eval` reply with JSON (each key's id, time, easing, turns and handles; a key's own settings; the scene a video shows at a time, without moving the cursor), a key is named `shape@3`, `lane:light@3`, `all@3` or `id:…` (`KeyReference`, `TimelineReadback`), and `length`, `time`, `play`, `pause`, `loop`, `camera-path`, `go`, `key select`, `lane`, `zoom` and `preview commit\|discard` call what the strip's controls call (`AppState+ControlTimeline`); first of three steps toward directing a whole animation through the channel ([Control channel](features/control-channel.md#the-timeline)) |
| 65f | Control channel edits keys at an exact time: `key add\|set\|move\|copy\|delete\|clear\|ease\|turns\|handle`, each naming its key (`shape@3`, `all@3`, `id:…`) and none moving the paused cursor. A partial edit is a `patch`-style JSON of the key's own values (`camera` included); an edit is one undo step or refused whole (a time past the clip's end, a move at or past a neighbour of the same track), and the JSON reply gives the keys as stored and a note for each adjustment (spacing, a joined moment, turns shared inside a spin, handles cleared) (`KeyEdit`; [Control channel](features/control-channel.md#editing-keys)) |
| 65g | Control channel renders a video to a path: `video check\|start <path> [name=value …]` (every format, size, half size, frame rate, samples, adaptive, time range, Keep frames), `video status`, `video wait`, `video stop [now]`. The Render Video dialog's questions (resume, replace, low disk) moved into `VideoRenderPlan`, which the dialog and the channel share; the channel answers them with `on-existing=resume\|restart\|replace` and `low-disk=allow` or is refused. The report is read back from the movie or frames. Ends the three steps toward directing an animation by commands alone, with the command sequence for a six-second loop rendered, stopped and resumed to a 144-frame H.264 movie ([Control channel](features/control-channel.md#rendering-a-video)) |
| 66a | Optical post, lens optics & tone mapping: added 5-level Karis mip-pyramid **Optical Bloom** (`bloom`, `bloomThreshold`, `bloomRadius` in `Present.metal` / `Renderer.swift`, zero extra path-tracing samples), multi-tap spectral & **Depth-Coupled Chromatic Aberration** (`depthAberration` reading primary hit depth from `accumulation.a`), **Lens Distortion** (`−0.5…+0.5` with auto edge-fit scaling), **Polygonal Bokeh** (`bokehBlades` 5–9 + `bokehRotation` in `CameraRay.h`), **Uchimura** tone map, and a 5-point Fritsch–Carlson monotone cubic **Tone Curve** (`ToneCurveSpline`, `ToneCurveGraph`) for Luma and R/G/B in Post — all Post controls updating without restarting samples, verified by `PostTests`, `LensTests`, `CurveEditorTests`, and live `--control` + `capture-window` on *Bioluminescent Cavern* ([Lens and post](features/lens-and-post.md)) |
| 66b | Physical surface realism & water motion: added procedural **Micro-bump** (`Grain`, `Pores`, `Strata`, `Grooves` shading-normal perturbation in `PathTracer.h` & `DebugViews.h` with pixel-footprint anti-aliasing and geometric-normal lift-off, zero ray-marching overshoot), energy-conserving **Velvet / Mineral Sheen** (Charlie direct-light lobe + analytical grazing energy split in `Gloss.h`, exact in `FurnaceTests`), fast 2-probe DE **Thin-Edge Translucency** (`translucencyLight()` on direct lights for coral, jade, and wax), and **Ground Wind direction & Water drift** (`rippleAngle` and keyframeable `ripplePhase` in `Ground.h` with deep-water dispersion for Waves, outward Rings, and downwind Choppy), keeping default renders bit-identical and verified live via `--control` + `capture-window` ([Surface](features/surface.md), [Ground](features/ground.md)) |
| Release 2.2 | Notarized GitHub Release `v2.2`, made mid-Batch D (after Step 66b) so the app could be shared ([Releases](features/releases.md)) |
| Test warm-up (2026-12-23) | Cold full-test time, outside the step sequence: a full `scripts/test.sh` run after a shader edit compiled its kernels one at a time on the main thread (`321 s`, 33 slow compiles for `273 s`). The test host now keeps a learned list of the kernels its runs ask for (`KernelList`) and compiles them side by side at launch; a caller that wants a kernel being compiled waits for that compile; the 4D-slice loop test compiles its kernels without holding the main thread. Cold runs after: `76`–`93 s`; warm `36 s` (was `44 s`) ([Rendering](features/rendering.md), "Warming the tests' kernels") |
| 67a | Volumetric atmosphere (fog scattering & light shafts): added `scatter` (**Light shafts**, `0…1`, default `0`) and `anisotropy` (**Directionality**, `−0.8…0.95`, default `0.6`, progressive disclosure) to `Fog` and `FogUniforms` (`Inspector+Fog.swift`, `InspectorBars.swift`, `Blend.swift` with `activeSide` for anisotropy, `CurveParameter.swift`, `SettingName.swift`, built-in presets); implemented closed-form optical-depth importance sampling (`sampleFogDistance()`), Henyey–Greenstein phase (`henyeyGreenstein()`), and camera-ray single-scattering (`volumetricFogLight()`) in `Fog.h` / `PathTracer.h` for the sun and all extra lights (directional, local, headlight) across surface hits and sky misses while keeping `scatter == 0` bit-identical (`FogClearanceTests`, `FogRenderTests`, `RangeSheets`, verified live via `--control` + `capture-window` on *Gossamer Cage* and *East Gate*) ([Sky and fog](features/sky-and-fog.md)) |
| 67b | Refractive glass / crystal & volumetric SSS: added `transmission`, `ior`, `absorptionDepth` (**Glass depth**), `subsurface`, `subsurfaceDepth` (**Scatter depth**), and `subsurfaceColour` (**Scatter color**) to `Material`, `MaterialUniforms`, `Blend.swift`, `CurveParameter.swift`, `SettingName.swift`, `Inspector+Finish.swift`, `InspectorBars.swift`, `InspectorStatus.swift`, and built-in presets; unified outside/inside SDF marching in `Marcher.h` (`sign = ±1`), added exact dielectric Fresnel / GGX refraction / Chiang multi-scatter albedo helpers in `Gloss.h`, and implemented Snell/Fresnel internal glass marching (with Beer–Lambert absorption and TIR) plus multi-bounce volumetric random-walk SSS (`subsurfaceRandomWalk()` / `sssExitDirectLight()`) in `PathTracer.h` while keeping `transmission == 0 && subsurface == 0` bit-identical; added **Glass**, **Frosted Glass**, and **Wax** to `MaterialPreset.finishes`, verified by `RefractionAndSSSTests`, `FurnaceTests`, and live `--control` renders ([Surface](features/surface.md)) |
| 67c-1 | Faster shader compiles: `surfaceCurvature()` samples the distance in a loop and `distanceEstimateCore()` calls `evaluateDistance()` once under space warp, so a kernel holds fewer copies of the formula. Cold compile of the two slowest kernels timed, `109 → 17.5 s` and `189 → 30 s`; a cold full test run about `90 s` against `155`–`182 s`; every built-in preset rendered `2`–`9 %` faster. One docs picture (East Gate) differs by the compiler's rounding; `noinline`, two more loops, curvature worked out once per hit and not unrolling the fold-pass loops were tried and dropped; the 4D constant alone waited for step 67c-4b ([Rendering](features/rendering.md)) |
| 67c-2 | `scripts/docs-pictures.sh` takes picture names and renders only those (seven pictures in `9 s` against the full run's three minutes); a fresh set of all 91 docs pictures, out of date since 2026-12-21 (72 differed, none visibly). Three shader tidy-ups that only remove repeated code: `foldThroughPlanes()` calls `foldThroughPlaneRange()`, the smooth fold's formula is in `smoothFoldShift()` (it was written four times), the extra lights' fall-off in `lightNearness()` (seven times). The gallery sheet and all 91 docs pictures stayed byte-identical; compile time and render speed unchanged within run-to-run noise ([Shape](features/shape.md), [Lights](features/lights.md)) |
| 67c-3 | The tests' tidy-up and the tests-still-lean pass. One helper runs a test kernel (`TestGPU`, in place of twelve copies of the Metal setup), one offscreen viewport serves the three suites that draw the window's frames, six suites render on the shared renderer, and the megastructure fixture is read from the test bundle: about 290 fewer lines of test code, the same 1,027 tests, the gallery sheet byte-identical. The viewport tests compile their kernel before drawing by hand (three of eight full runs after a shader edit had timed out there; none of the next four). Measured for the owner's choices in Step 67c-4: 4D kernels without the 3D loop (made in 67c-4b), and the unfold loop over fewer presets ([ideas](ideas.md), "Profiling and code cleanup"); the lean pass's findings went to [tweaks](tweaks.md) |
| 67c-4a | The lean pass's changes that keep the same protection (the owner's choice, 2026-12-25). Not made: its proposed test removals (the owner dropped the list; no test was removed), its smaller renders and fewer-kernels findings (since 2026-12-26 in [ideas](ideas.md), "Profiling and code cleanup"), and sharing a measurement in `GroundTests`, `GlossTests` and `FogClearanceTests` (those three suites finish together in under `0.8 s`, so there was nothing to gain). `FinalRenderTests/stopWhilePausedEndsTheRender`, which had failed in 11 of 24 full runs, counts how often the render asks whether to pause instead of giving it 10 s. The inspector's source checks read each file once and build each pattern once (`InspectorMarkTests` and `InspectorCheckboxTests` together `3.8 → 0.9 s`). `Slice4DTests` and `SpaceWarpGPUTests` compile their kernels before rendering (`ReferenceImageTests.compileKernels`), and `PipelineKeyTests`' sweep compiles its kernels side by side (`TestGPU.kernels`; `4.9 → 2.1 s` with none cached). `CameraMoveTests`' wheel test waits 50 ms of stillness, not 500 (the suite `1.3 → 0.35 s`). Each changed test was shown to fail on a planted fault |
| 67c-4b | 4D kernels drop the 3D loop: `evaluateDistance()` and `colourSources()` pick the 4D loop on the function constant alone, where they also read the model's switch and so kept both loops in every 4D kernel. Cold compile of two 4D kernels `16.3 → 9.4 s` and `136 → 58 s`; in the app the first picture after turning a 4D slice on in a combination no build had compiled came in `10 s` against `18 s`; a full test run after a shader edit `92`–`94 s` against `97`–`99 s`. Every built-in preset renders as fast as before; three docs pictures, all 4D, differ by the compiler's rounding. The 4D slice left the options `PipelineKeyTests` forces on ([Rendering](features/rendering.md)) |
| 68a-1a | First half of the `AppState` split, with no change on screen: the window's layout (workspace mode, panels and widths, the inspector's tab, popovers, Clean Canvas) is `WorkspaceState`, held as `AppState.workspace`, and the preset lists, pinned snapshots and Variations choices are `StudioState`, held as `AppState.studio`. Neither points back at `AppState`: the workspace gets the two things it needs (the Clean Canvas notice, whether pins exist) as closures. `load`, `loadSnapshot` and `sendSnapshotsToMixer` share one `cancelTransientWork()`. A view binds through the area object (`Bindable(state.workspace).showsMixer`). A fixed run of workspace and studio actions (71 recorded states) gave byte-identical state and saved preferences before and after, and the gallery sheet and every docs picture stayed byte-identical ([How it works](how-it-works.md)) |
| 68a-1b | Second half of the `AppState` split, with no change on screen: how the picture is shown (debug view, samples, Denoise, HDR, preview size and frame-rate floor, scroll preferences, the Move picker, the picked light, Solo, the remembered headlight, the HUD notice, the renderer's progress) is `ViewportState`, held as `AppState.viewport`, and how the timeline strip is laid out (lanes shown, empty lanes, opened lanes, the Curve Editor and its plotted setting, the hover preview over a key) is `TimelineViewState`, held as `AppState.timelineView`. Neither points back at `AppState`; the strip's layout tells it through two closures when the selected row may have been hidden. Unlike the sketch below, the cursor, the selected row, playback, Loop, Auto-Key, the unkeyed preview, the Custom Camera, the camera, light and placement while a drag moves them, and the renderer's hand-out closures stay in `AppState`: they decide which scene is edited and shown, and the edit and undo rules read and write them (recommended, owner OK'd, 2026-12-25). `AppState.swift` gave its launch code and its single-key edits files of their own (`AppState+Launch`, `AppState+Keys`), and `StudioState.saveUserPreset` says the Presets menu's save-then-reload once. A fixed run of viewport, light, notice and timeline-strip actions (89 recorded states) gave byte-identical state and saved preferences before and after, and the gallery sheet and every docs picture stayed byte-identical ([How it works](how-it-works.md)) |
| 68a-2 | Inspector files, layer boundaries and the viewport's wake-up list, with no change on screen. The rule that one drag is one undo step is `EditDrag`, which `SliderBar` is built on. `Inspector.swift` kept the panel and gave its tab bar and row functions files of their own (`InspectorTabBar`, `InspectorRows`); `FoldscapeApp.swift` kept the app and gave the Studio, Mixer, Timeline and View menus and the `AppDelegate` theirs; `ControlRegister.swift` kept the register and the registering controls are `RegisteredControls.swift`. The pill segment label and the panel resize handle are written once. The preview preferences, a thumbnail request's values, the benchmark's launch settings and results file (`OrbitBenchmarkRequest`) and the mutation retry rules (`MutationSearch`) moved to `Model/`, and video frames are written through `FinalRender`. `ViewportRenderer` reads the viewing choices as one `ViewportOptions`, and `MetalViewport.updateNSView` calls the renderer's own closures instead of a hand-kept list of observed properties ([How it works](how-it-works.md)). The Inspector and Studio Drawer on every tab, every menu item and every control name were the same before and after, as were the safe-mutation results for a fixed set of scenes and seeds, the gallery sheet and every docs picture |
| 68b | The scrubbable number field: a number tile (`ScrubField`) with the name, the number and a faint range-fill bar. Drag sideways to move the value from where it is (200 points for the whole range, Option ten times finer), click to type, Up and Down to nudge while typing, Escape to cancel, Option-click to reset one number; each is one undo step. The Fractal section is two rows of three tiles and fits the 280-point inspector; every other section keeps its number rows until its tab's step. Fractal's Reset puts Center on the Vertex form of the symmetry the mirrors have instead of always the dodecahedron's, and leaves it alone under mirrors edited by hand. Scroll to nudge was left out ([Inspector](features/inspector.md)) |
| 68b-2 | Dragging and scrubbing speed on a keyed scene, with no change on screen. Measured first (`scripts/scrub-benchmark.py`, new: the main thread's time per event while the cursor is moved between keys and a number on a key is changed, from Time Profiler), then fixed what showed: finding a moment by time or id no longer compares every key's scene; `AppState` keeps the scene and the key at the cursor until what they are made from changes; the strip makes a key menu's facts once per redraw. Debug build, 10 keys with every track keyed, 2 events a second: `253` → `71 ms` of main-thread time per cursor move, `251` → `98 ms` per change on a key. The plan's other suspects, and what is still above 5 %, are in [timeline-and-video.md](features/timeline-and-video.md), Decisions. |
| 68c | The six tabs: one row of Shape, Surface, Light, World, Camera and Post, each a symbol above its name (⌥⌘1–6), with existing sections moved whole and none redesigned. Fog and Ground are on World, Post on its own tab, and the Sky section stays whole on Light until the Light and World step. Shape's sections are in the redesign's order. A tab's red dot and the tab a timeline key opens go by setting, not track, since the Sky track is on two tabs. Only Animated is a footer shown while the clip animates something. The minimum width stays 280 pt (owner, from pictures at four widths). Control channel: `tab world`, `tab post`, and `inspector-width`, added to check a layout at a set width. [Inspector](features/inspector.md), Decisions. |
| 69a-1 | The Fractal and Base Shape layout. Symmetry moved from Fold Planes into Fractal as two menus side by side: Symmetry (the mirrors) and Form (where the center sits: Vertex, Edge, Face or Truncated, or Custom once moved by hand), each pick one undo step. Base Shape shows one row of number tiles with only the chosen shape's numbers, under that shape's names (Radius, Height, Tube Radius). Rounding and Bevel scrub up to the shape's smallest half-size (1 at most), where the shader caps them, and a larger stored value is kept until edited. A morph left by Keep Mix has a Morph % tile that ends it at either end. "Bevelled box" is spelled "Beveled box" on screen. Saved files, tracks and Resets are unchanged; the control channel's `Fold Planes/Symmetry` is now `Fractal/Symmetry` and `Fractal/Form`. The range trials are Step 69a-2. |
| 69a-2 | The Fractal range trials, each chosen by the owner on render sheets of the default shape and Brain Coral. Smoothness is named Softness on screen (the saved key stays `foldSmoothness`; the control channel's `Fractal/Smoothness` is now `Fractal/Softness`) and its tile scrubs straight over 0 to 0.3 where it was curved to 0.6. Center's tiles scrub 0.005 a point, a quarter of before, and an arrow key moves them 0.025. At 0 iterations the Iterations tile reads "Base shape" and Scale and Center dim. Scale keeps its speed and its tooltip gains "At 2, each copy is half the size." ([Inspector](features/inspector.md)) |
| 69b-1 | The Folds, Fold Transforms and Detail Iterations layout: five Shape sections became three, all on number tiles. Folds holds Menger, Box and Sphere as three independent switches with their numbers beside them (the combined Box & Sphere heading switch is gone) and the mirror planes with Passes in a disclosure. Fold Transforms holds After, Rotation Step, Between (the Mid-fold menu and its rows) and Before as rows of X, Y, Z tiles. Detail Iterations (was Hybrid Schedule) says how the iterations divide ("3 main · 9 detail") and shows a detail fold's number under its switch: the Menger Split, the box Limit and the sphere radii are one value each, shown in Folds, in Detail Iterations or in both with a line saying so. Each section's Reset puts back what it shows (the shared fold numbers are Folds'). An angle's tile shows °. Saved files and tracks are unchanged; the timeline's names for the renamed groups and the control channel's (`Folds/…`, `Fold Transforms/After/…`, `Detail Iterations/…`) follow the new words. ([Inspector](features/inspector.md)) |
| 69b-2 | Moving a mirror plane, and how a blend treats what has no in-between. Each plane in Folds' Mirror Planes has ↑ and ↓ arrows that move it one place, one undo step a move (arrows in place of the drag first agreed: the tiles take every press for scrubbing). Split After keeps its number; a built-in symmetry in another order reads Custom; a move changes the scene at the cursor only. The owner chose the blend rules from render sheets of each beside a flip at 50 %: the fold switches stay as they were (on as the mix leaves the end without them), Split planes against Repeat all keeps the split end's number instead of stepping plane by plane, and two ends with as many planes each give the blend the nearer end's order. A Slice cutout leaving for an endless shape now parks past the blend's own reach. ([Shape](features/shape.md), [Mixer](features/mixer.md), [Inspector](features/inspector.md)) |
| 69c | The last four Shape sections on number tiles. Space Warp: Twist, Bend and Warp Axis in one row; Sphere Inversion with Radius beside it and Center below; Mirror Repeat as three axis buttons over their Spacing tiles (no Off / Mirror row; the file keeps its mode and flags), and one Max Distance. 4D Slice: two rows of three. Cutout: three mode buttons across the section, Flip Side and To Origin for Flip and Center, and a link to Surface → Cut Face. Placement: Position on the first tiles without a bar (owner: Position only), Rotation for Turn about, Size as a multiplier. The timeline says "Rotation" and "Center W". ([Inspector](features/inspector.md)) |
| 69d | The Sphere primitive: a sixth Base Shape with one number, Radius. The renderer draws it as a box rounded all the way, which is exactly a sphere, so no shader code changed (the plan had a shader case of its own; recommended, owner OK'd). ([Shape](features/shape.md)) |
| 70a | Eight tabs: the inspector's tabs are two rows of four, Fractal, Transform, Color, Surface over Light, World, Camera, Post. Shape's sections split between Fractal and Transform, and Color left Surface; whole sections moved, no control changed. Dots, Only Animated and key clicks follow the split, Mutate keeps its three scopes on both halves, ⌥⌘1–8 choose a tab, and `shape` (remembered, or sent as `tab shape`) is Fractal. ([Inspector](features/inspector.md)) |
| 70-1 | Color tab, inline Palette Library, and shared Batch E foundation rules: four full-width sections fitting `265 pt` (**Palette**, collapsible 3 × 8 **Palette Library** replacing the `Palettes…` popover with 24 palettes adding the **Essentials** row — `Graphite`, `Blue Hour`, `Carmine` — active checkmark/outline, top-left glow/driver marks, arrow-key stepping, fixed-height hover name strip, Harmonize and From Photo…; **Color Mapping** with Source + Wrap/Clamp and paired number tiles; collapsible **Upward Tint** with active status pill), separate section Resets for Palette, Color Mapping, and Upward Tint, and default `Slope amount` lowered from `0.45` to `0` (`Fly-around clip` reference re-approved after owner saw before/after renders). Shared rules first: `Only Animated` keeps group headings visible while anything in the group changes and collapses empty tile rows, unified `dimsInertControls` dimming rule keeps inert controls live when keys, Mixer B, or Only Animated are active, and Detail Iterations wraps its four fold tiles into two 2-up rows. ([Surface](features/surface.md), [Inspector](features/inspector.md)) |
| 70b-1 | Gradient ramp format, shader, direct-manipulation editor, and inline Tune (first half of Step 70b; histogram, viewport eyedropper probe, and post-pass band highlight split into Step 70b-2): raised stop limit from 5 to 8 (`2–8`), added per-stop positions, per-segment midpoint bias (`0.05–0.95`), and `Smooth` / `Linear` / `Step` transition curve across `Material`, `GradientRamp`, `GradientTools.swift`, `Blend` (pairing stops in sorted order and subdividing the shorter ramp's widest segments on its own curve when counts differ, keeping Swap A ↔ B symmetric), `MaterialUniforms` (592 bytes), and `PathTracer.h` (with an exact `gradientIsUniform` fast path keeping existing scenes and all 20 built-in presets bit-identical); replaced the passive gradient strip and swatch row/stepper with `GradientRampEditor` (bar click to insert up to 8 stops, draggable pins crossing neighbors cleanly, downward tear-off removal down to 2, midpoint diamonds above the bar with double-click reset, stop popover with exact Position % and Emission, Photo Palette Drop, right-click menus) and folded Oklab LCH `Tune` inline as `GradientTuneView` (`Hue` / `Sat` / `Light` tiles fitting 3-across at `265 pt`). ([Surface](features/surface.md), [Inspector](features/inspector.md), [Mixer](features/mixer.md)) |
| 70b-2 | Gradient ramp histogram, viewport eyedropper and band highlight (second half of Step 70b): a per-pixel driver image written by the window's first sample of each picture (`DriverImage`: the gradient driver's raw value and the gradient's share of the color, out of `surfaceColour()`), read by a histogram over the ramp on the ramp's own axis with Clamp end caps (`DriverHistogram`, `GradientHistogramView`), by the eyedropper (a tick on the ramp follows the pointer over the picture; click adds a stop or finds the one there, Shift-click always adds; `AppState+Eyedropper`), and by the present pass, which dims everything but the part a hovered stop colors without restarting the picture (`BandHighlight`); control-channel `eyedropper at`, `pick`, `highlight` and `histogram`. ([Surface](features/surface.md), [Rendering](features/rendering.md), [Control channel](features/control-channel.md)) |
| 70-2a | Surface sections on number tiles (first half of Step 70-2): one Finish section became Material, Finish, Texture, Light Through, Material Drivers and Emission, each but Material with its own Reset (`Material.withDefaultTexture()` and the rest, each setting in exactly one) and a summary in its collapsed heading (`InspectorStatus`), Material and Finish open at first; the presets cut from fourteen to seven materials as text buttons (Chalk, Glazed Ceramic, Velvet, Metal, Coated Metal, Wax, Glass as Clear or Frosted; Velvet new, by the owner's recipe) with Gold, Copper and Brushed Steel in a Metal Colors menu, every material writing Sheen and clearing Backlight; rows relabelled over the same saved keys (Sheen width, Backlight, Glass, Depth, Color), Emission's numbers grouped as Where and Brightness, a muted-glow note, and Glass and Subsurface tooltips for full metal; the control channel finds a relabelled or moved control by its older name (`ControlRegister.olderNames`). ([Surface](features/surface.md), [Inspector](features/inspector.md), [Control channel](features/control-channel.md)) |
| 70-2b | Cut Face and the Surface ranges (second half of Step 70-2): Cut Face on tiles in three rows (Color and Color mix; Roughness, Metal, Coat; Emission), one row with **Set Up Cutout** while Cutout is off, and links both ways (**Edit Cutout in Transform**, **Edit Cut Face in Surface**); Micro-bump's Amount up to 2 and Size up to 2.0, each pattern with a starting Size that Size follows until changed (`Material.withBumpPattern(_:)`, nothing new saved); Grooves' depth no longer multiplied by Size, so saved Grooves scenes at a small Size show deeper grooves (owner's choice); the Emission driver's High starting at 0.025; curved bars for Backlight and Glitter smoothing, and steeper glow bars for the Emission driver (fourth power) and Cut Face Emission (cube), chosen on `RangeSheets`. ([Surface](features/surface.md), [Inspector](features/inspector.md)) |
| 70c | Colors Only and Finish Only: a remembered **Colors only** checkbox in the Palette Library (a tile, Harmonize or a photo then replaces the colors alone and keeps stop glow, the color Source and the Roughness and Metal drivers; the tiles lose their marks); two new Mutate and Variations scopes, **Colors** and **Finish**, the two halves of Surface, chosen from a menu in the Mutate bar of Color and Surface, in the Variations grid, the Studio menu and the control channel (`mutate colors`, `mutate finish`); Finish also varies sheen, texture and the light-through effects that are already on. No switch on the material buttons: the seven keep the colors already. ([Surface](features/surface.md), [Visual hunting studio](features/studio.md), [Inspector](features/inspector.md)) |
| 70d | Custom palettes: **My Palettes** in the Palette Library. **My Palettes → Save Current Gradient…** saves the gradient (colors, stop places, midpoints, Curve and stop glow; not the color Source or the drivers) as a small file in `~/Library/Application Support/Foldscape/Palettes/`. Saved palettes show in rows above the built-in grid in every scene, with Rename, Replace and Move to Trash in the menu and on a right-click, and are shared by copying their files (new exposure, owner OK'd, listed in `AGENTS.md`). The control channel's `choose` replies at once when a menu item opens an alert. ([Surface](features/surface.md), [Control channel](features/control-channel.md)) |
| 70e-1 | Material Mask: a base finish everywhere and an accent finish inside a band of a pattern (Surface → **Material Mask**, replacing Material Drivers). **Source**, **Position**, **Band width**, **Feather**; the accent's **Roughness**, **Metal**, **Coat**, **Micro-bump** amount and **Tint**; **Show mask** (a view: base black, accent white). Roughness, Metal and Coat can each keep a pattern of its own (**Own Pattern**, the old drivers). A scene saved with drivers opens looking as it did, as a mask where they shared a pattern and range. The vein palettes set a mask. ([Surface](features/surface.md)) |
| 70e-2 | The Material Mask's band bar (second half of Step 70e): a histogram of the mask pattern's values in view with the band drawn on it (drag the band to slide it, an edge to move that edge alone, press off the band to bring it over; one drag is one undo step), and an eyedropper whose click on the fractal centers the band on the value there. The driver image also holds the mask pattern's value per pixel, in the Shaded and Material Mask views, so the bar works with Show mask on. The bar spans `0…1` for patterns that stay inside it and the values in view for the others. The control channel reads and clicks the same way (`eyedropper mask`). ([Surface](features/surface.md)) |
| 71-1 | The Light tab on number tiles, in five sections (from the Light walkthrough): **Mood** (the mood and Warm / Neutral / Cool chips, above Lights), **Lights** (Brightness, Size or Fall-off and Color, then what the light's kind adds, then Azimuth and Elevation tiles in place of the Angles group), **Sky Light** (brightness, colors, halo), **Backdrop** (its switch in the heading) and **Global** (Bounces, Emissive multiplier). Each Reset covers what its section shows. Saved files, timeline tracks and the Mixer are unchanged, and the control channel still takes the Sky rows' older names. ([Inspector](features/inspector.md), [Lights](features/lights.md), [Sky and fog](features/sky-and-fog.md)) |
| 71-2 | The World tab on number tiles, in three sections (from the World walkthrough): **Backdrop**, moved whole from Light, with **Match Sky** (copies the sky's brightness and colors into the backdrop), **Keep when applying a Mood** (a remembered choice; without it a mood switches the backdrop off and now says so) and a link to Light's Sky Light; **Fog** (Distance on a tile without a bar; Directionality dims while Light shafts is 0); **Ground** (Height on a tile without a bar beside Touch Shape, then Shape and Radius, Color and finish, Ripples). A mood's chip stays lit with a separate backdrop on. Saved files, timeline tracks and the Mixer are unchanged; a key that changes only the backdrop opens World. ([Inspector](features/inspector.md), [Sky and fog](features/sky-and-fog.md), [Ground](features/ground.md), [Lights](features/lights.md)) |
| 71-3 | The Light and World range trials, chosen on render sheets: the sun's and a directional light's **Size** reach 90° (the limit was 45°, the bar 15°) on a cubed bar that keeps 0–15° at 55 % of its travel, a headlight's bulb keeping 45°; fog's **Distance** goes down to 0.01 (from 0.1) and its tile scrubs by a share of the value, 1 % a point, in place of 0.5 a point. Saved files are unchanged. ([Inspector](features/inspector.md), [Lights](features/lights.md), [Sky and fog](features/sky-and-fog.md)) |
| 71b-1 | Every light has an **On** switch that keeps its settings and is saved (the sun's also puts its halo out); a light off at one end of a blend fades by its brightness. The headlight has the picker's last segment, a torch, and switched off it stays in the scene (off used to remove it); a mood leaves it alone. **+** adds a local bulb as far out as the camera with Fall-off 0 (it added a directional fill light), and Kind reads Local · Directional. No shader change; older files open with every light on. ([Lights](features/lights.md), [Mixer](features/mixer.md)) |
| 71b-2a | The **Light Stack** heads Lights in place of the light picker: a row for the sun, each extra light, the headlight, the sky and glowing surfaces, with On (lights), Solo, a color dot, the name and the brightness. Solo is a switch that stays on (one row at a time, a notice on the picture with End; a button held down until then), shows a light that is switched off, and works for Sky and Emissive. Brightness also reads in stops, with ½ and ×2, for a light, the sky and the Emissive multiplier. Nothing new is saved. ([Lights](features/lights.md), [Inspector](features/inspector.md)) |
| 71b-2b | The Light Stack's **Sky** and **Emissive** rows have an **On** box like a light's: two saved settings (`skyIsOn`, `emissiveIsOn`). Off keeps the brightness and is the picture at brightness 0 (a backdrop that is the sky goes black; a separate one stays); in a blend it fades; a mood switches the sky on; older files open with both on; the built-in presets were written out again. ([Lights](features/lights.md)) |
| 72-1 | The Camera tab on number tiles (from the Camera walkthrough). **Camera**: Field of view and Distance, Yaw and Pitch, Target X, Y, Z (Distance and Target without a bar: a drag moves Distance by a share of its value and Target by a share of the camera's distance), all always visible, over a read-only Position line; the collapsed Coordinates group is gone. **Lens**: Aperture and Focus, Focus at as a line, Bokeh and Bokeh angle kept in place and dimmed while they do nothing, and a link that opens Post for the lens effects there. Saved files, timeline tracks and the control channel's names are unchanged. ([Inspector](features/inspector.md), [Camera](features/camera.md), [Lens and post](features/lens-and-post.md)) |
| 72-2 | The Post tab on number tiles, in six sections with a Reset each (from the Post walkthrough), the color work first: **Tone** (Exposure, Tone map), **Grade** (a channel switch over Lift, Gamma, Gain), **Tone Curve** (a section now, closed at first: the graph over a tile for each point), **Bloom** (Threshold and Radius kept in place and dimmed at Bloom 0), **Optics** (Lens distortion, Vignette, Chromatic and Depth aberration) and **Grain**. The Camera tab's Lens link opens Optics. Saved files, the Post track and the control channel's older names are unchanged; the one Reset for all of Post is gone. ([Lens and post](features/lens-and-post.md), [Inspector](features/inspector.md)) |
| 72-3 | The Camera and Post range trials, chosen on render sheets: **Aperture**'s bar reaches 8 % (it was 2 %) and **Chromatic aberration**'s 2.5 % (it was 0.5 %), both on a squared curve that keeps the low values easy to hold; the typing limits (50 % and 5 %) and saved files are unchanged. The cubed, stop-like Aperture bar first planned was tried and not taken. Circle against five blades showed no difference on any built-in scene; nothing was changed there. ([Lens and post](features/lens-and-post.md), [Inspector](features/inspector.md)) |
| 73-1 | The walkthrough of the rest of the window, with nothing built: the Studio Drawer, Pins strip, Mixer, Timeline and Curve Editor, menus, render dialogs and popovers, read from window pictures taken through the control channel and its list of the menus. Chosen (recommended, owner OK'd): the Mixer's A–B amount moves onto the app's own bar and its Tracks weights onto tiles; the panels' show/hide items go together in View and the tab items into a submenu; two popover wordings are fixed; the ruler and the Curve Editor get one time scale. Left alone: the Studio Drawer, the Pins strip, the Timeline's typed boxes and the render dialogs. Not built: a description under each section heading, and the timeline extras. The record: [research/inspector-review.md](research/inspector-review.md), "Settled in Step 73-1"; Step 73 is split into 73-2 to 73-4 in [plan.md](plan.md). Not pictured: open menus, tooltips, right-click menus and the Mixer's Tracks line. |
| 73-2 | The Mixer's **Mix** amount is on the app's own bar (click to jump, Option-drag for fine, double-click for A) with its number beside it, in place of the system slider; the Tracks line's four weights are number tiles in one row, in place of full-width bars; the color swatch popover's **Brightness** is the same bar, so no system slider is left in the window. The control channel's `mixer-tracks` shows or hides the Tracks line and sets weights, and `state` reports both. Saved files and the window's undo names are unchanged. ([Mixer](features/mixer.md), [Control channel](features/control-channel.md)) |
| 73-3 | The menus and two popover wordings, from the 73-1 walkthrough. **View** holds the show/hide items of all five panels (Studio Drawer, Mixer, Inspector, Timeline, Pins Strip; the Studio Drawer's and the Pins Strip's were in **Studio**), and the eight tab items are in **View → Inspector Tab**; every shortcut is unchanged. **Shortcuts & Gestures** describes the number tile (drag, Option-drag, click to type, Up/Down while typing, Option-click to reset) and the bars left (Mix and a color swatch's) instead of the old slider rows. **Viewport Quality** says "Not saved with the scene", on a line of its own under the heading ([Inspector](features/inspector.md), Decisions). |
| 73-4 | A cleanup: the Timeline's ruler and the Curve Editor draw on one shared time scale (`TimeScale`, `TimeScroll`, `RulerZoomButtons`) where each had its own copy of the scale, the tick loop, snapping, the zoomed scroll view and the zoom buttons, and the Curve Editor places its handles once for stems and knobs. Nothing changes on screen but the Curve Editor's minor ticks, now at the ruler's 40 % opacity (they were at 35 %; recommended, owner OK'd, 2026-12-28) ([Timeline and video](features/timeline-and-video.md), Decisions). |
| Housekeeping | Batch D's housekeeping, which emptied [bugs](bugs.md) and [tweaks](tweaks.md) (2026-12-26). The Inspector and the Studio browser keep their left margin when macOS always shows scroll bars. A stretch rendered to the path of a movie whose frames were kept no longer quietly replaces the longer movie or removes the stretch's frames ([Timeline and video](features/timeline-and-video.md), Decisions). A kernel compile that fails is tried once more before the app stops ([Rendering](features/rendering.md), Decisions). Fractal's Reset leaves a Center already at its default alone, so it adds no empty undo step on the Fractal Dodecahedron preset. The unused `normalAtEnd()` is gone from the debug views. The tweaks set aside for later moved to [the plan](plan.md), Step 73 and the Polish batch's known inputs, and what the tests-still-lean pass left to [ideas](ideas.md) |
| Bug (2026-12-27) | An old clip no longer steps where its keys convert differently, outside the step sequence: a file saved before the Material Mask is now decided as a whole. Its scene, Mixer B and timeline keys become masks only if those blend into each other without a step the drivers didn't have; otherwise the whole file keeps its drivers as own patterns. Covers a mask at one key beside an own pattern at the next, and two keys whose masks are on different patterns. ([Surface](features/surface.md)) |
| Bug (2026-12-31) | The shader-validation run of the tests completes again: launched with Metal shader validation, Foldscape compiles one kernel at a time, where 16 side by side ended Apple's compiler on a failed memory allocation; a plain run still compiles a lane per core ([Rendering](features/rendering.md)) |
| 74 | The aspect lock: the picture held to a shape (`Free`, `1:1`, `5:4`, `4:3`, `3:2`, `16:10`, `16:9`, `2.39:1`, iPhone, Custom) with Portrait and a dark matte, in View → Aspect Ratio and the Viewport Quality popover. A viewing choice, remembered across launches. The picture's own view is made smaller, so clicks, zoom, eyedroppers, probes and Final Render's Window size follow with no change of their own (recommended, owner OK'd, 2026-12-31) ([Aspect lock](features/aspect-lock.md)). |
| 75 | Export follows the lock: the Size menus of Render Final Image and Render Video list sizes of the locked shape (one rule: a short side of 1080, 2160 or 4320 pixels, a video's 720 to 2160) and six destinations by pixel size (iPhone Wallpaper, Instagram Portrait and Grid, Reels, MacBook, Ultrawide), each under its own shape and otherwise below the line. A remembered size the menu no longer has goes back to Window size, and the video dialog now says when its size is another shape than the window's (recommended, owner OK'd, 2026-12-31) ([Final render](features/final-render.md), "Sizes that follow the aspect lock"). |
| 76 | Composition guides over the window's picture: Thirds, Golden Ratio (the grid), Diagonals and a Center Cross in any frame, the Lock Screen's clock and buttons in the upright iPhone frame and the bands the Reels app covers in an upright `9:16` one, several at once, with Show Guides (`⌥⌘G`), in View → Guides and the Viewport Quality popover. A viewing choice drawn by the window, so no saved image or video has them; the two phones' numbers are approximate (recommended, owner OK'd, 2026-12-31; the Reels area: owner) ([Composition guides](features/composition-guides.md)). |
| 77 | Light sampling in one place, a cleanup with nothing new on screen: `extraLightReach()` in `PathTracer.h` works out where an extra light (Directional, Local, Headlight) is for a sample, how far its shadow ray goes and how much of its brightness arrives, and the surface (`evaluateLight()`), a subsurface walk's exit (`sssExitDirectLight()`) and the fog (`volumetricFogLight()`) call it where each had its own copy. `extraLightWeight()` stays an estimate of its own. No picture changed and render speed is the same ([lights.md](features/lights.md), Decisions). |
| 78-1 | A Local light that travels with the camera: a third **Placement** beside Fixed and Turns. The bulb orbits the point the camera looks at, follows its turn and tilt, and counts Distance, Radius and the new **Full at** (the distance where its Brightness arrives, now saved with every local light) in camera distances, so it keeps its place in the picture, its size and its fall-off through orbit, tilt, pan and zoom. Switching Placement never moves the light; older files open unchanged. No kernel changed: the uniforms turn the relative numbers into world units. Two travelling ends blend; a travelling and a fixed end step at halfway until Step 79 ([lights.md](features/lights.md)). |
| 78-2 | A Local light's close-up limit: its inverse square now holds down to the bulb's surface (a tenth of **Full at** away until then, whatever the bulb's size), and a point bulb's down to a hundredth of Full at. The headlight takes the same limit, and a carried headlight's bulb is sampled as a local bulb's is, which ends the darkening of surfaces nearer than its radius (the outside review's T2 #2). One doc picture changed, the carried headlight's ([lights.md](features/lights.md)). |
| 79 | A travelling light in the Timeline and Mixer, and **Leave It Here**. A local light that travels with the camera at one end of a blend and is Fixed or Turns at the other now moves without a jump (it stepped at halfway): the end that doesn't travel is read as a travelling light for its own end's camera, the two blend in the camera's terms, and Placement flips at halfway in place, so a lamp left behind at a key rides with the camera up to that key and stays. The blend takes each end's whole view (`Light.Frames`), which the Timeline reads from the Camera and Placement tracks at each Lights key's time. **Leave It Here**, beside Place at Camera while Placement is Turns or Travels, makes the bulb Fixed where it is as one undo step ([Lights](features/lights.md)) |
| 80 | **Meter**: one press (Post → Tone, or View → Meter Exposure, ⌘E; `meter` on the control channel) sets Exposure so the bright end of the picture on screen lands just under white, as one undo step, with no new saved setting. It reads linear light before the tone curve from the samples already gathered (the present pass's scene-light output at half size), takes the 99th percentile of each pixel's brightest channel, and lands it at 90 % of screen white through the scene's own tone curve; both numbers were chosen on the kept `MeterSheets` sheet ([lens-and-post.md](features/lens-and-post.md), "The Meter"). |
| 81-1 | A Local light's beam and aim: a local bulb takes the headlight's **Beam width** and **Soft edge**, about the way from the bulb to an aim point, so Local is both a point light and a spotlight. The aim starts at the middle of what the bulb stands around (the shape's center, or the point the camera looks at for a travelling bulb); **Aim Here** points it at the point the camera orbits, **Aim at Center** puts it back, and Place at Camera points it where the camera looks. Placement switches, Leave It Here and blends keep the beam on its spot. A light from an older file stays all round. The shader applies the one beam to both kinds; no stored picture changed. |
| 81-2 | Leave It Here for a Headlight: the button on the headlight's tiles turns it into a Fixed Local light where it is, with the same bulb, fall-off, color and beam, shining the way the camera looked, so the picture doesn't change; the Headlight row is free again and brings back a headlight with the same settings. A headlight and a local light in one place now blend as one lamp (the headlight read as the travelling local light it is) instead of dimming out and swapping, so a keyed Leave It Here doesn't blink. No new setting and no shader change. |
| 82 | Click to light a spot: three switches in a light's rows, **Aim**, **Place** and **Highlight**, make a click on the surface in the picture point a local light's beam at the spot, stand its bulb off the surface there (Fixed, aimed at the spot), or move any light but a headlight so its reflection toward the camera lands there; drags still do what Move says. A new **Distance to Aim** tile slides a local bulb along the line to its aim, which is how far off the surface a placed bulb stands; it is worked out from the saved aim, so no new setting. The surface probe also returns the way the surface faces (`probeSpot`), read from the Normals debug view, so no shader changed. The control channel clicks the same way (`light-click`). Counting a local light's Distance and angles around its aim was left as Step 82-2 ([Lights](features/lights.md)) |
| 82-2 | A Local light orbits its aim: its Distance, Azimuth and Elevation are counted from the spot it aims at (the shape's center, or the point the camera looks at, until it is aimed), so the light ball, a drag in the picture, Front \| Rim and the angle tiles swing the bulb round the lit spot at a constant distance with the beam left on it. Distance is the distance to the aim, with no bar and a scrub by a share of its value, and the Distance to Aim tile is gone. Aim Here, Aim at Center and the In picture Aim leave the bulb where it is and rewrite its numbers. A scene saved in steps 81-1 to 82 with a moved aim opens with that bulb in another place (not converted) ([Lights](features/lights.md)) |
| 83 | Light Guide: the shown Local light drawn over the window's picture while lights are worked on (the Light tab, Move: Light or an In picture tool): a circle at the bulb as big as its Radius looks, a line to its aim, a cross on the aim and a dashed ring for a narrowed beam's rim; kept sensible with the bulb behind the camera, bent with Lens Distortion, and right in a portrait frame. **View → Light Guide** (`⌥⌘L`) switches it, on at first. Core Animation layers fed from the frame loop, so nothing SwiftUI watches changes; never in a saved picture; drawn through walls (Step 118 dims it there). The control channel's `state` reports it (`light-guide=`) ([Light Guide](features/light-guide.md)) |
| 84 | Kelvin: a **Temperature** strip (2000–10000 K) in the color editor of the sun, an extra light and the headlight, as a second way to set the light's color: a black body's color, white at about 6500 K. It keeps the color's brightness, is one undo step a drag, and is never stored: the strip reads the nearest temperature back from the color, with `≈` for a color that isn't a lamp's. The strip is even in 1 / temperature. The control channel sets it as a number (`Sun Color/Temperature`) ([Lights](features/lights.md), "Color by temperature") |
| 85 | A lower sky color and a radial backdrop: **Below amount** and **Below** on Light → Sky Light take the sky under the horizon to a color of its own (black by default), so a floating shape's underside falls into shadow; at 0 the sky is as it was. World → Backdrop's **Shape** picker makes the separate backdrop **Radial**: a soft pool of its Center color behind the shape, falling off to its Edge color, with **Pool size** as a share of the picture's height. Four saved settings, each blended and on the Sky track; the fade under the horizon and the pool's default size chosen on sheets ([Sky and fog](features/sky-and-fog.md)) |
| 86 | Ground recipes and a soft-edged disc: six chips at the top of World → Ground (**Matte Stone**, **Obsidian**, **Still Water**, **Rippled Water**, **Mirror**, **Dark Mirror**) set what the ground is made of in one undo step and keep where it is. **Edge fade** beside Radius fades a disc's rim into the backdrop over a share of its radius, shadows and reflections with it; one saved setting, blended and on the Sky track. The camera's ray mixes a partly-there ground with the sky behind it, so a faded rim is smooth at a video's 32 samples; the recipes and the fade's curve chosen on sheets ([Ground](features/ground.md)) |
| 87 | Fog tint and start distance: on World → Fog, **Tint amount**, **Tint** and **Tint brightness** give the fog a color of its own in place of the background's, so haze shows in front of a black backdrop (the backdrop itself stays as it is), and **Start** makes the fog begin some way in front of the camera, in camera distances (1 is the orbit target), light shafts with it. Four saved settings, each blended and on the Sky track; at their defaults every earlier picture is unchanged. Start's bar and what the tint covers chosen on sheets ([Sky and fog](features/sky-and-fog.md)) |
| 88 | Fog at macro scale: on World → Fog, **Scale with camera** counts Distance and Hug ground in camera distances instead of world units, so haze and light shafts set on the whole shape hold in a close-up. Off by default, so every earlier picture is unchanged; switching rewrites the two numbers so the picture stays. One saved setting, on the Sky track; a blend between a scaled and a world fog moves the thickness steadily. The shader is untouched ([Sky and fog](features/sky-and-fog.md)) |
| 89 | Forward-scattering subsurface light: **Directionality** (`0–0.9`, default `0`, so every earlier picture is unchanged) under Surface → Light Through → Subsurface. Light inside the solid keeps its direction, in, through and out, so a thin part with a light behind it glows towards the camera while thick parts stay as they were; in cloudy glass the haze scatters forward. Built wider than the plan's line after measuring: a direction kept only inside the walk changed nothing visible. Saved, clamped, blended, on the Surface track with a curve ([Surface](features/surface.md)) |
| 90 | The Macro Softbox and Backlit Coral moods: two more chips in Light → Mood, for close-ups and floating specimens on black. Each holds its main light on a Local bulb that travels with the camera and uses the sun as its second light: a big near soft bulb from the upper right with a faint cool rim, and a molten backlight behind the shape with a low warm key. Backlit Coral glows through thin parts with Subsurface on, and says where to switch it on when the shape has none. A mood's chip now goes out when its Local light's place, size, fall-off or beam changes. Values chosen by the owner on the new `MoodSheets`, on ten scenes from the Lumen gallery ([Lights](features/lights.md)) |
| Bug (2027-01-01) | The Timeline with many keys, first of two sessions, with no change on screen: on a clip of 973 key times a cursor move with the Timeline showing takes `128 ms` where it took `618` (Release build; `4.1 s` to `0.22 s` on Debug), and nothing measurable with it hidden. A key's tooltip text is worked out for the key under the pointer only, the lists that depend on the keys alone are kept until the timeline changes, the cache of what each key changes has no limit of 500, and keys are found by halving. VoiceOver's help text for a key is left to the key under the pointer until the second session, which draws the keys as one picture ([Timeline and video](features/timeline-and-video.md), [the measurements](research/timeline-dense-keys.md)) |
| Bug (2027-01-01) | The Timeline with many keys, second session, with no change meant on screen: the ruler's keys are one AppKit view (`RulerKeysView`) that draws the keys in view, takes the pointer for the whole ruler and lists every key to accessibility clients when asked, each with its help text again. On a clip of 973 key times a cursor move with the Timeline showing is under `30 ms` where it was `122` (Release build; no longer more than on a 20-key clip), a key selected `41 ms` from `135`, a key edited `39 ms` from `132`, and a zoomed ruler costs no more. Those two now cost what they do on a small clip; an edited key does not (`75 ms` at 1,000 key times with every track keyed), and the target of one screen frame is shown for none. Also left: the Curve Editor, measured and left as it was (the next row). Numbers: [the measurements](research/timeline-dense-keys.md); how it works: [Timeline and video](features/timeline-and-video.md). |
| Bug (2027-01-01) | The Curve Editor with many keys, with no change meant on screen. Profiled first: the time was each dot's right-click menu, built at every redraw, and the curve sampled afresh (36 scene blends between each pair of keys) at every edit. The key dots and handle knobs are now one AppKit view (`CurveKeysView`) that draws the ones in view, takes the pointer for the whole graph, builds a key's menu when asked and lists the dots and knobs to accessibility clients when asked; the plot is kept until the timeline, the live scene or the setting changes, and sampled about every three points of the graph. On a clip of 973 key times (Release build) opening the Curve Editor takes `56 ms` where it took `1.1 s`, a cursor move onto a key under `30 ms` from `213`, an edited key `35 ms` from `385`, and a zoomed graph costs no more. Left: at the deepest zoom on a 1,000-key clip an edit still samples the whole curve (`0.16 s`, from `0.7 s`), a known limit. `scripts/scrub-benchmark.py --curves` measures it. Numbers: [the measurements](research/timeline-dense-keys.md), "Session 3"; how it works: [Timeline and video](features/timeline-and-video.md). |
| Bug (2026-12-31) | The control channel's camera replies read back exactly: `camera`, `state`, `reset-camera`, `frame` and `get-out` print yaw, pitch, distance, target and field of view the shortest way that gives the same value again, and `probe-center` its distance with up to seven significant digits, where fixed decimals read a deep zoom as `dist=0.000` ([Control channel](features/control-channel.md)) |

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
- 2026-12-20, "Is the part done?" check (end of Batch B, Steps 59–60): Step 59 Menger fold,
  interleaved mid-fold transforms, and two-stage Hybrid Schedule (`MengerAndScheduleTests`,
  `SafeDistanceTests`, `BoundingBallTests`) and Step 60 pre-iteration Space Warp — off-center sphere
  inversion, Twist & Bend, infinite Mirror/Tile repetition, and bounded central-tile camera probes
  (`SpaceWarpModelTests`, `SpaceWarpGPUTests`, `SafeDistanceTests`, `BoundingBallTests`) — all
  green across normal and Metal validation runs. Live `--control` pass (`agent via --control`,
  1440 × 930 screenshots inspected) exercised Step 58b (active preset highlight, Clean Canvas
  hide/restore, Viewport Quality `360p` / `120 fps` popover, Undo History jump `1/4 → 3/4`), Steps
  57a–57b (`Quick Loops → 4D Unfold`, Curve Editor `Smooth Tangents`, `Init Keys [0,1]` on
  `camera.distance`, `Auto-Key OFF`, `Custom Camera` banner), and Step 60 (Space Warp Mirror XZ +
  Twist/Bend + Fog rendered cleanly; `Frame Shape` bounded at `dist=5.185` and `Get Out` exited
  `0.010 → 1.962`); manual interactive items stay in `docs/hand-checks.md`.
- 2026-12-20, Metal validation run (end of Batch B, covering Menger fold, schedules, and Space Warp
  across 888 tests / 859 active, plus 24 geometry tests re-validated after the 2-line
  `DistanceEstimate.h` bailout fix): zero Metal faults in either run. API validation
  (`MTL_DEBUG_LAYER=1`, `Metal API Validation Enabled`, 169 s) passed all 859 active tests cleanly
  (known SwiftUI/MetalFX redundant-setting/unused-binding/launch-empty-encoder warnings only).
  Shader validation (`MTL_SHADER_VALIDATION=1`, `Metal GPU Validation Enabled`, 899 s full run)
  reported zero `Invalid Metal usage` faults; `GalleryTests` showed the same known 4-preset FMA
  rounding diff (`0.15–0.90 / 255`), and 3 `VideoRenderTests` cut off at the 15 min full-run limit
  passed 15/15 in 7 s when run alone under shader validation; `SpaceWarpGPUTests`,
  `MengerAndScheduleTests`, and `SafeDistanceTests` also passed 24/24 (224 s) under shader
  validation after the `DistanceEstimate.h` bailout edit.
- 2026-12-20, fresh-eyes code reviews (end of Batch B, three read-only `research` subagents):
  1. *Unsteered whole-codebase review* (code, `README.md`, `CLAUDE.md` only, per `docs/howto.md`):
     9 points (3 fixed in full, 1 split across a fix + `docs/bugs.md` + `docs/tweaks.md`, 1 logged
     in `docs/bugs.md`, 2 in `docs/ideas.md`, and 2 already parked in `docs/ideas.md`). Fixed now:
     Custom Camera consistency across `Inspector+Camera`, `LightBall`, `Inspector+Lights`,
     `Inspector+Cutout`, and `loadSnapshot`/`sendSnapshotsToMixer`; `@GestureState`
     drag-cancellation safety in `SliderBar`, `TimelineRuler`, and `TimelineCurveEditor`; "Only
     Animated Settings" filter visibility in `Inspector+Colour`, `Inspector+BaseShape`, and
     `Inspector+Lights`; `FileMenu.afterEditing` on `MixerStrip.sourceMenu` and Toolbar `Render…`.
     Logged in `docs/bugs.md`: absent extra-light `brightness = 1.0` in Curve Editor; ruler/curve
     drag `endTyping`+`beginEditDrag` race. Logged in `docs/tweaks.md`: expand
     `InspectorCheckboxTests`. Logged in `docs/ideas.md`: CPU-precomputed bounding
     radius/`isUnbounded`; compile-time unified `iterate<bool is4D, bool trackCrease>`. Already
     parked in `docs/ideas.md`: `SettingReachesGPUTests.sent`; `VideoRender` / `MovieWriter` in
     `UI/`.
  2. *Initial geometry/whole-repo pass*: 10 points. 8 fixed now: smooth Camera (`cameraPath ==
     .smooth`, 3+ keys) C¹ continuity in `Timeline.smoothTangents` + test; `ThumbnailRenderer`
     `isolated deinit`; unknown-enum fallback decoding in `SpaceWarp` & `IterationSchedule` + tests;
     `ViewportView` `zoomProbeGeneration` guard; finite guard before `remainder` in `OrbitCamera` &
     `Light` `clamped()` + tests; `t <= 0`/`t >= 1` guards on `Fractal.blend` &
     `Mixer.Channel.blended` + tests; "Only Animated Settings" filter visibility in
     `Inspector+Slice4D`/`Cutout`/`Ground`/`Fog`/`Glow`; randomized 40-fractal CPU↔GPU
     `boundingRadius`/`isUnbounded` parity test (`SpaceWarpGPUTests`) + Menger/Hybrid 3D↔4D-at-zero
     parity checks (`Slice4DTests`). 1 logged in `docs/bugs.md` (`SpaceWarp` `Tile` seam overshoot
     on asymmetric fractals); 1 already parked (`SettingReachesGPUTests.sent`).
  3. *Focused growth & pattern pass* (`AppState.swift`, `DistanceEstimate.h`, `Blend.swift`,
     `LightBall.swift`): small fixes applied now (`resetToNewScene` `clearViewportNotice()`;
     `commitMovingLight`/`commitMovingPlacement` before save/prompt; `AppState+Framing` reusing
     `viewportAspect`; `Blend.swift` `logScale`/`targetProgress` positivity guards, `Blend.fading` +
     sub-type endpoint guards, `IterationSchedule.sphereFold` smooth ramp, `SpaceWarp.isTiled`, flat
     `Ground.blend` Swap symmetry; `DistanceEstimate.h` `(boxAndSphereFolds || hasSpaceWarp)`
     overflow bailout). Remaining cleanups queued in `docs/tweaks.md` (`Blend.swift` `gated` /
     `activeSide` helpers; `DistanceEstimate.h` `evaluateDistance` / `warpPoint` helpers and 4D
     split-crease parity) and `docs/ideas.md` (Batch C shader/pipeline notes: CPU bounding ball,
     `iterate<bool is4D, bool trackCrease>`, re-measuring `FunctionConstantIterations` ahead of Step
     62 `MTLBinaryArchive`, `renderSample` register pressure and 4 KB `setBytes` headroom;
     consistent discrete-feature blend policy; Batch E `LightBall`/tactile-instrument building
     blocks).
  4. *`AppState.swift` split sketch (for future Step 68a, before Batch E tactile instruments)*: keep
     core `AppState` as the document/undo/file/autosave/export coordinator holding four immutable
     `let` `@Observable` area sub-states (no back-pointers, nothing SwiftUI observes changing at
     frame/mouse rate) plus a single `cancelTransientWork()` funnel replacing duplicated cleanup in
     `load`/`loadSnapshot`/`sendSnapshotsToMixer`:
     - **`WorkspaceState`:** `workspaceMode`, `windowAppearance`, `isCompactWindow`,
       `isCleanCanvas`, panel flags (`showsInspector`, `showsStudioBrowser`, `studioBrowserTab`,
       `showsMixer`, `showsMixerWeights`, `showsTimeline`, `showsPinsStrip`), persisted widths
       (`studioDrawerWidth`, `inspectorWidth`), `inspectorTab`, popovers (`showsShortcuts`,
       `showsViewportQuality`, `showsUndoHistory`, `showsOnlyAnimated`), and `@ObservationIgnored`
       restore/re-entrancy flags (`prefersInspectorWhenCompact`, `cleanCanvasRestore`,
       `isUpdatingCleanCanvas`, `preVariationsDrawerState`); notifies viewport HUD via a closure
       instead of string-matching `viewportNotice`. Never read by `MetalViewport.updateNSView`.
     - **`TimelineViewState`:** `cursorTime` (private, with side-effect-free clamp for undo while
       `AppState.setCurrentTime` commits moving buffers & cancels probes), `selectedRow`,
       `playback`, `loops`, `autoKey`, `unkeyedPreview`, `hoveredTimelineKey`, `showsLanes`,
       `showsEmptyLanes`, `openLanes`, `showsCurveEditor`, `selectedCurveParameterID`.
       `MetalViewport.updateNSView` reads only `cursorTime`, `playback`, and `unkeyedPreview`.
     - **`ViewportState`:** discrete viewing/HUD state (`debugView`, `sampleTarget`, `denoise`,
       `hdr`, `previewResolution`, `previewFrameRateFloor`, navigation prefs, `moveTarget`,
       `selectedLight`, `lastHeadlight`, `solosLight`, `usesCustomCamera`, `customCamera`,
       `viewportNotice`, `isThumbnailRendererReady`, `renderProgress`) plus `@ObservationIgnored`
       hot-path drag buffers (`movingCamera`, `stillWheelCommit`, `movingLighting`,
       `movingPlacement`), async probe tasks, and all 13 `MetalViewport`-wired renderer closures,
       exposing one `touchRenderDependencies()` helper so `MetalViewport.updateNSView` can't drift.
     - **`StudioState`:** `builtInPresets`, `userPresets`, `snapshots`, `variationsScope`,
       `mutationStrength`, `variationsSeed`, plus `@ObservationIgnored` `presetLibrary`,
       `presetFolderWatcher`, retry/mutation tasks, and counters; scene-mutating studio actions stay
       short coordinators on `AppState` calling `cancelTransientWork()`.
  5. *`LightBall` pattern note (for Batch E Steps 68–69)*: `LightBall` composes an `Equatable` live
     canvas + `@GestureState` drag-cancel ritual + already-shared `InspectorDisclosure`
     (`InspectorSection.swift`, used in 4 places, preserving `.marked(...)` and "Only Animated
     Settings"). Don't wrap all Batch E instruments in one monolithic container; reuse
     `InspectorDisclosure` directly, extract a small `TactileDrag` / `DragUndoModifier` (using
     `beginEditDrag`/`endEditDrag` for inspector-only instruments rather than new unobserved
     `AppState` drag buffers), and share `DirectionBall.Drag` between `LightBall` and Step 68's
     Cutout Orientation Sphere.
- 2026-12-20, test time (end of Batch B, measured): 888 tests (859 active, 29 opt-in skipped) in
  39 s incl. build before fixes (889 tests / 860 active after adding the 40-trial randomized
  CPU↔GPU `boundingRadius`/`isUnbounded` parity test); slowest suites in parallel:
  `VideoRenderTests` (25.3 s), `MutationTests` (19.8 s), `CameraProbeTests` (19.4 s),
  `SpaceWarpGPUTests` (18.9 s).
- 2026-12-20, trimming `state.md` and `docs/plan.md` (end of Batch B, 1 fresh `research` subagent):
  `state.md` 213 lines (15,503 bytes) before, 210 lines (15,413 bytes) after (moved Batch B to
  Finished batches here, switched "Now" to Batch C Step 61, updated 3 stale rule facts on persisted
  panel widths, Mutate/Vary camera-fallback undo, and `iterate4D()`/pre-iteration warp stretch; kept
  all rules intact per `state-rules`); `docs/plan.md` 174 lines (12,718 bytes) before, 164 lines
  (12,355 bytes) after (removed the finished Batch B stub only; Step 68a left for a follow-up edit).
- 2026-12-21, Metal validation run (end of Batch C, whole suite, 908 tests / 879 active): API
  validation clean (`77 s`, zero errors; warnings only of the known MetalFX/SwiftUI kinds in
  `docs/howto.md`). Shader validation (`401 s`, `Metal GPU Validation Enabled`) reported zero
  `Invalid Metal usage` GPU memory/bounds faults across all 908 tests (4 tests differed only under
  shader instrumentation: `PipelineCacheTests`'s two hit assertions because `MTL_SHADER_VALIDATION=1`
  forces re-instrumentation past `failOnBinaryArchiveMiss`, plus slight fast-math FMA rounding shifts
  on 4 emissive presets in `GalleryTests` and `0.00014` mean diff in
  `Slice4DTests/threeDAndZeroedFourDMatchOnDefaultScene`).
- 2026-12-21, fresh-eyes code review (end of Batch C, 1 fresh `research` subagent, code + `README.md`
  + `CLAUDE.md` only): 10 points returned. Seven small fixes applied directly: (1) reset
  `sampleCount` / `lastPresented` in `ViewportRenderer.texture` on reallocation so preview scale or
  preset changes with Denoise off never read uninitialized VRAM; (2) split `PipelineCache` into an
  immutable lock-free `loadedArchive` plus an `ioQueue`-owned `mutableArchive` to eliminate
  `.utility`-QoS contention with `@MainActor` archive hits; (3) scale adaptive export glow variance
  and `exposedMean` consistently with `Present.metal`'s post-exposure glow addition; (4) add missing
  `updatePlaneCreaseRange` calls to `iterate4D`'s `useSplitMidFold` branch; (5) warm `beamPipelines`
  alongside `pipelines` in `Renderer.buildInBackground`; (6) short-circuit `finishedLight` in
  `Present.metal` when `denoisedWeight >= 1.0`, clamp `average` before `mix`, and assert pixel
  `(0, 0)` directly in `DenoiserTests.brightHighlightsStayFiniteInDenoiserAndEXR`; (7) derive
  `Random.h`'s per-bounce Sobol offsets (`DimDiffuseDir`…`DimPerBounce`) from `MaxExtraLights`.
  One point (`SettingReachesGPUTests.sent`) was already parked in `docs/ideas.md`; two larger points
  (CPU/GPU bounding-formula duplication & echo tests; cross-layer `Renderer`/`UI` types) were parked
  in `docs/ideas.md` (the `iterate`/`iterate4D` template unification was already parked there).
- 2026-12-21, test time (end of Batch C, measured): 908 tests (879 active, 29 opt-in skipped) in
  35–36 s incl. build (up from 903 tests / 32 s before Step 62).
- 2026-12-21, trimming `state.md` and `docs/plan.md` (end of Batch C, 1 fresh `research` subagent):
  `state.md` 221 lines (16,429 bytes) before, 198 lines (14,419 bytes) after (rolled "Now" over to
  Batch D Step 63, added Batch C to Finished batches here, pointed to `docs/bugs.md` and trimmed
  duplicated plan/hand-checks lists, and removed 6 rules already carried verbatim with dates in
  `CLAUDE.md`); `docs/plan.md` 195 lines before, 180 lines (12,911 bytes) after (Batch C section
  deleted).
- 2026-12-21, fresh-eyes code review, out of cycle (owner, 2026-12-21): nine Opus helpers, one per
  area (scene data and blending; timeline, document, undo; files and outside input; shaders;
  renderer; app state and render jobs; inspector and strip; the CPU-to-GPU seam; one setting end
  to end). 40 points came back (5, 4, 5, 3, 5, 5, 5, 3, 5), 36 distinct (four were found by two
  helpers), all 36 confirmed against the code; none was in `docs/bugs.md` or under "Not taken".
  The owner chose to fix all 36 (2026-12-21), done on the branch `review-fixes` by six Opus
  helpers in worktrees. Fixed in code with a test each, 34: video Replace keeping old frames;
  edits while playing keying stale settings; a half-typed number landing on another light, grade
  channel or camera; ground-hugging fog vanishing from high up; Tile rays running out of steps
  over open space; plane colors shuffling in a blend (`FoldPlane.colourSlot`); a driver fading in
  over per-color finishes (`MaterialDriver.amount`); a pending unkeyed tweak written into a key
  after Length shrank; undo during a picture drag; duplicate key ids in a file; an unreadable
  crash backup deleted unasked; a kept unsaved final render dropped unasked (owner: ask first,
  2026-12-21); Quit while typing in the background; a camera value typed while playing; renders
  and probes compiling shaders on the main thread; and the 19 smaller ones (their tests are in
  `docs/testing.md`). Pinned by a test and written into `features/mixer.md` as rules, 2: a driver's
  source switching at 50 %, and the sphere fold's shared radii between main-only and detail-only
  use (`docs/ideas.md`, "Not taken"). The 25 reported disagreements with `how-it-works.md` (13
  distinct) were fixed in the docs. A further Opus helper reviewed the merged fixes: seven
  findings, all fixed (Keep Mix no longer rewrites the per-plane lists; a kept driver fade ended
  by choosing the driver or a preset; the docs). One fault noticed and not fixed is in
  `docs/bugs.md` (the light ball and a half-typed brightness). Shader cost: the four-scene orbit
  benchmark at Full/Raw, 3566×2248, `main` against the branch, two runs each: GPU per frame
  50.1–50.7 against 49.5–50.0 ms (Default), 63.0–63.1 against 63.2–63.4 (Obsidian Geode),
  222.0–222.7 against 223.2 (Bioluminescent Cavern), 312.5–314.2 against 310.6–311.4 (Fossil
  Reliquary): no difference beyond run-to-run. No Tile scene was timed.
- 2026-12-22, whole-project simplify (after Step 65c-1; six read-only reviewers, one each for
  Model, Renderer + Shaders, UI state, UI views, Tests, and cross-cutting + scripts; findings
  checked and applied by the session): 72 files, about 570 lines fewer, no behavior change meant.
  Largest: `ControlCommand.parse` takes 30 simple verbs from two tables; the control channel
  uses the UI's own tab and move enums; `MTLCommandBuffer.commitAndWait` replaces six
  continuations; one pipeline builder for both kernels; the mutation safety search moved to
  `Renderer+SafeMutation.swift`; `Track.canArrive`/`canLeave` hold the handle rule;
  `GradientRamp.segment` is the one resampler; test suites share `AppState.forTestsWithUndo`.
  Removed as unused: `Renderer.waitForBackgroundPipelines`, `SettingName.Style.named`,
  `Material.earthTones`, `UndoHistory.redoCount`, `VideoRender.currentFrame`. Shader code was
  left alone apart from comments. 960 tests before and after (935 passed, 25 opt-in skipped).
  What was found and not applied was listed in `docs/tweaks.md` (since 2026-12-26 in `docs/plan.md`: Step 73's rider and the Polish batch's known inputs); the
  faults noticed on the way are in `docs/bugs.md`. Most of `scripts/` belongs to the template and
  can't be simplified here.
- 2026-12-24, Metal validation run (end of Batch D, whole suite, 1020 tests / 995 active): API
  validation clean (`285 s`, `Metal API Validation Enabled`, zero errors, all 995 active tests
  passed; warnings only of the known kinds in `docs/howto.md`). Shader validation (`4644 s`,
  `Metal GPU Validation Enabled`) reported zero `Invalid Metal usage` faults; 986 passed and 9
  failed, none judged a shader fault. Five are the known instrumentation-only differences
  (`PipelineCacheTests`'s three hit assertions, one emissive preset in `GalleryTests`, the
  `0.00014` in `Slice4DTests/threeDAndZeroedFourDMatchOnDefaultScene`). Three
  `ViewportRendererTests` ran out of their 30 s under the instrumented shaders. One,
  `Slice4DTests/unfoldLoopClosesBitIdenticallyAndStaysSolidAtEveryAngle`, stopped the test host:
  Apple's `MTLCompilerService` ran out of memory instrumenting a kernel (15 such crashes in the
  run) and the app stops on a kernel that can't be compiled (since 2026-12-26 after a second try: [Rendering](features/rendering.md), Known limits). The run took 11
  times the last batch's `401 s`; not looked into.
- 2026-12-24, "Is the part done?" check (end of Batch D, Steps 63–67b with the Pruning, Presets
  and Test warm-up work): every step's named suites passed in the plain and the API-validation
  runs (among them `GradientTests`, `GradientAgreementTests`, `GeodeAndMaterialDriverTests`,
  `ControlDispatchTests`, `ControlMenuBarTests`, `ControlTimelineTests`, `ControlKeyEditTests`,
  `ControlVideoTests`, `KernelListTests`, `MaterialPresetTests`, `EverySettingTests`); 131 suites,
  none failing.
- 2026-12-24, fresh-eyes code review (end of Batch D, one Opus helper reading only code; it
  covered video and the control channel, the path tracer, the shader cache and the viewport, and
  did not reach Blend, Mixer, Mutation, the Timeline's internals, the Curve Editor, most
  inspector and Studio views, the denoiser or the scripts): ten points, nine confirmed by reading
  and one suspected. Fixed with a test, 1: a frames folder holding only a `video.foldscape` was
  taken for empty and the file overwritten (`VideoRenderTests/aSceneFileWithoutARecordIsAnotherVideo`).
  To `docs/bugs.md`, 6: the translucency backlight lost beside an extra light; translucency
  ignoring the ground and thick solids; glass leaving with the slider's roughness; a short
  re-render replacing the whole movie; an urgent kernel request waiting behind a queued compile;
  Quit just after a cold launch (suspected). To `docs/ideas.md`, 2: a video record that names
  the build that rendered it; one function for placing an extra light instead of three copies.
  Not taken, 1: `video wait` erroring on a stopped video. Found by the checks themselves and
  fixed with a test: a full run crashed the test host (111 tests lost) when a cache folder was
  deleted while Metal wrote the shader cache into it; a flush now writes outside that folder
  (`PipelineCacheTests/aCacheFolderDeletedDuringAFlushDoesNotCrash`). A fresh helper then
  read both fixes: four points, three fixed (the folder check ignores case, as the disk does; the
  flush's scratch folder sits on the cache's own disk; the Replace wording no longer promises
  frames), one not taken (asserting the deleted folder stays gone would race the delete).
- 2026-12-24, trimming `state.md` and `docs/plan.md` (end of Batch D, one Sonnet helper's list):
  `state.md` 211 lines before, 214 after ("Now" rewritten for the end of Batch D, three stale
  facts corrected, the float-precision limit cut to a pointer; its rule sections were left, since
  tests enforce them); `docs/plan.md` 315 lines before, about the same after (the end-checks line
  out, the pruning pass written under Step 67c). Two finished tweaks left `docs/tweaks.md`.
- 2026-12-24, test time (end of Batch D, measured only; the pruning pass is part of Step 67c):
  1021 tests (996 active, 25 opt-in skipped) in 39 s including the build, 103 s on the day's
  first run with nothing built (908 tests in 35–36 s at the end of Batch C).
- 2026-12-25, tests still lean (step 67c-3; six Sonnet helpers, read-only, one per group of
  test files): 1,027 tests (1,002 active, 25 opt-in skipped) in `42 s` before the step's tidy-up
  and `37 s` after, with nothing to compile; `96`–`105 s` after a shader edit (one run `164 s`). Each of
  the 140 suites was timed alone: the slowest single test `3.4 s`. 39 findings, none applied:
  they waited in `docs/tweaks.md` for the owner's choice (Step 67c-4). One test failed in 11 of
  24 full runs.
- 2026-12-25, after the lean pass's agreed changes (step 67c-4a): the same 1,027 tests (1,002
  active, 25 opt-in skipped) in `34`–`35 s` with nothing to compile, against `37 s` before;
  five full runs in a row passed, the test that had failed in 11 of 24 among them.
- 2026-12-27, simplify of what changed since the 2026-12-22 whole-project simplify (after Step 70e-2; six helpers, one
  each for Model, Renderer + Shaders, the inspector, the control channel, the rest of the
  window and app state, and test support, each in a worktree of its own; the Light, World,
  Camera and Post sections left for Steps 71 and 72): 68 files, about 250 lines fewer, no
  behavior change meant. Largest: one `scrubField(owner:)` and `colourTile` where Material
  Mask had tile wrappers of its own and Cut Face and Light Through spelled out each tile's
  undo names and color tile; a gradient stop's
  actions and its drag's undo step written once in `GradientRampEditor`; one `foldSwitch` for
  seven switches; the control channel's six rest-of-line verbs parsed from a table and its
  read-back, notice and quit replies written once; preset, variation and pin tiles sharing
  each action between button and menu; `GradientRamp.segment(at:)`'s search written once.
  Shaders lost only unused default arguments and stale comments. Checked: the gallery sheet
  byte-identical, and `scripts/docs-pictures.sh` changing none of its 91 pictures; every tab's
  registered controls on four scenes identical through `--control`; the model's numbers
  (4,847 results over the default scene, `EverySettingTests`' two and the 20 presets)
  byte-identical as JSON; two fresh reviewers reading each change against `main` for a
  difference, finding none. The orbit benchmark, run after the merge with no other copy of the app open
  (`scripts/benchmark.sh --preview full --denoise off`, the build before against the build
  after, in turn, twice, 2366×1680): GPU time per frame 30.3 and 30.6 ms before, 29.9 and
  30.7 after on Default; 73.1 and 73.1 against 75.4 and 73.3 on Gossamer Cage; 108.1 and
  107.6 against 109.0 and 108.4 on Bioluminescent Cavern; 164.3 and 163.6 against 163.7 and
  163.7 on Fossil Reliquary: no difference beyond the spread between two runs of one build. Four test set-ups that built an `AppState` by
  hand now use `AppState.forTests`, so they no longer read the user's Palettes folder. What
  was found and left is in [ideas.md](ideas.md), "Profiling and code cleanup"; one fault
  noticed and not fixed is in `docs/bugs.md` (a typed number and a curve or wheel drag).
- 2026-12-30, "Is the part done?" check (end of Batch E, Steps 68a to 73-4), by its "Done
  when": every tab's numbers are on tiles (read in the code: no inspector section calls the
  old number row, whose three functions are left unused, `docs/tweaks.md`; the slider row
  remains only in a gradient stop's popover); each tab's walkthrough is in
  [research/inspector-review.md](research/inspector-review.md) ("Settled in Step …", Shape's
  sections under their own headings, Surface's in the Surface walkthrough notes); the owner
  went through the batch's items in `docs/hand-checks.md` on 2026-12-30 and none is left.
  The full test run passed (below).
- 2026-12-30, fresh-eyes code review (end of Batch E, one Opus helper reading only the code,
  the README and `AGENTS.md`): 9 points, all confirmed in the code, the first also on the
  built app. Fixed, three. Two have a test that failed before the fix: a stop the
  eyedropper adds stays lit with the ramp on screen (the ramp cleared every highlight when
  the number of stops changed; `EyedropperTests` had no ramp mounted), and a pin ends a Solo
  as opening a scene does (two pins sent to the Mixer do too, by the same call). The third
  has none (`docs/testing.md`, "Not tested"): a final render cancelled during its last GPU
  job is no longer written to the file. One test added for a fourth
  (`SavedPaletteTests/aPaletteFileHoldsEverythingTakePaletteMoves`: a palette file's keys
  were kept in step with `Material.takePalette` by hand). To `docs/bugs.md`, one (a palette
  from a slow photo lands on the scene open by then). To `docs/tweaks.md`, one (a test over
  every part `patch` copies back). Not taken, one (Match Sky with the sky switched off
  copies the stored brightness: a recorded choice of step 71b-2b; `docs/ideas.md`, "Not
  taken"). Parked in `docs/ideas.md`, two ("Checks between the model and the GPU": lens distortion
  and the Tone Curve are each written in Swift and in the shader).
- 2026-12-30, Metal validation run, API validation (end of Batch E, whole suite, 1,145 tests
  / 1,119 active, before the review's fixes): clean (`202 s`, `Metal API Validation
  Enabled`, all passed; warnings only of the known kinds in `docs/howto.md`).
- 2026-12-30, trimming `state.md` and `docs/plan.md` (end of Batch E, one Sonnet helper's
  list of 45 lines): `state.md` 241 lines before, 236 after ("Now" rewritten for Batch F; two
  lines no longer true reworded: the default look and presets no longer say "Gradient
  coloring", the only coloring since 2026-12-22, and "the feature pages don't say whose
  choice it was"). Its other 28 "repeats another doc" and 5 "a test enforces it" findings were
  left: most are in the rule sections, which are not cut to save space. `docs/plan.md` 595
  lines before, 581 after (Batch E's section deleted; Step 91 now says its test scene
  *Scarab* is not a built-in preset).
- 2026-12-30, test time (end of Batch E, measured only; the lean pass ran on 2026-12-25):
  1,145 tests (1,119 active, 26 opt-in skipped) in `46 s` including the build, against
  1,027 in `34`–`35 s` on 2026-12-25. The slowest groups alone: `MutationTests` `7 s`,
  `ControlRegisterViewTests` `5 s`, `CameraProbeTests` and `ExtraLightTests` `3 s` each.
  No test failed.
- 2026-12-30, Metal validation run, shader validation (end of Batch E): **not completed**, so
  the batch has no shader-validation result. Two tries, both stopped by Apple's shader
  compiler (`MTLCompilerService`) crashing while it compiled the instrumented kernels, the
  fault that stopped one test at the end of Batch D (`docs/features/rendering.md`, Known
  limits). The full run (`343 s`) never started a test: the kernels warmed side by side at
  launch all failed and the test host did not connect. Every suite named, which skips the
  warm-up (`296 s`): 5 tests passed, then the app stopped on a kernel that failed to
  compile twice, and the other 1,116 are reported as crashed. No `Invalid Metal usage`
  report in either log, which says little with so few tests run. Fixed the next day (below).
- 2026-12-31, Metal validation run, shader validation (end of Batch E, after the fix: kernels
  compile one at a time in that mode, `docs/features/rendering.md`, "One compile at a time
  under shader validation"): the whole suite ran to its end in `1588 s` (`Metal GPU Validation
  Enabled`), 1,150 tests / 1,124 active, with zero `Invalid Metal usage` faults, no failed
  compile and no crash of Apple's compiler. 1,118 passed and 6 failed, none a shader fault and
  all of kinds seen at the end of Batch D: `PipelineCacheTests`'s three hit assertions
  (validation compiles past the binary archive), `GalleryTests` on the emissive `Bioluminescent
  Cavern` (`0.97` of 255) and the `0.00014` in
  `Slice4DTests/threeDAndZeroedFourDMatchOnDefaultScene` (the instrumented shaders round
  differently), and `ViewportRendererTests/aShapeThatNeedsANewKernelNeverCompilesOnTheMainThread`,
  which ran out of its 30 s in the full run and passed alone under validation (`18 s`). The
  time is not a cold one: `Slice4DTests` and `PipelineKeyTests` had run under validation just
  before (the two together for `1271 s`, then `Slice4DTests` alone in `135 s`), and macOS's
  shader cache kept their kernels. API validation
  was not run again (clean on 2026-12-30, before the fix).
- 2027-01-01, "Is the part done?" check (end of Batch F, Steps 74 to 90). The batch has no
  "done when" list, so its paragraph in `docs/plan.md` was gone through step by step: each of
  its 19 steps and sub-steps has its row above, with the tests and the run in the app its
  merge commit names, and the full test run passed (below). Still open, for the owner: 14
  of the batch's checks in `docs/hand-checks.md` (dragging the new tiles, the moods and the
  guides by eye, the Meter's shortcut and an HDR screen, the Lock Screen guide against a
  real one).
- 2027-01-01, fresh-eyes code review (end of Batch F, one Opus helper reading only the code,
  the README and `AGENTS.md`): 6 points, all checked against the code. Fixed, one, already
  in `docs/bugs.md`: a click with a light's Aim, Place or Highlight tool ignored Lens
  distortion (`LightSpotTests/aClickIsMeasuredWhereTheBentPictureIsRead`, seen to fail with
  the mapping switched off); the double-click and scroll probes, not tried, stay in
  `docs/bugs.md`. To `docs/bugs.md`, one: the Meter reads the dark end of a bright shape
  that covers just over 1 % of a black picture (the fix moves what the owner chose on
  sheets). One test added for a point already parked in `docs/ideas.md` ("Profiling and code
  cleanup": the surface's answer to a light is written twice in `PathTracer.h`):
  `ExtraLightTests/directionalLightMatchesTheSunOnEverySurfaceLayer`, seen to fail with the
  coat left out of one copy. Not taken, three (`docs/ideas.md`, "Not taken", two lines):
  the sky behind a tinted fog is not tinted (the owner's choice on sheets, step 87), and a
  Placement switch, fog's Scale with camera and a key added mid-blend are held to the
  tiles' ranges in a very deep zoom (both Known limits on their pages).
- 2027-01-01, Metal validation run, API validation (end of Batch F, whole suite, 1,342 tests
  / 1,310 active, before the review's fixes): clean (`95 s`, `Metal API Validation
  Enabled`, all passed; warnings only of the known kinds in `docs/howto.md`).
- 2027-01-01, Metal validation run, shader validation (end of Batch F, same tests, before
  the review's fixes): the whole suite ran to its end in `2076 s` (`Metal GPU Validation
  Enabled`) with zero `Invalid Metal usage` faults, no failed compile and no crash of
  Apple's compiler. 1,303 passed and 7 failed, none a shader fault. Six are the kinds seen
  at the end of Batch E: `PipelineCacheTests`'s three hit assertions, `GalleryTests` on
  `Bioluminescent Cavern` (`0.97` of 255), the `0.00014` in
  `Slice4DTests/threeDAndZeroedFourDMatchOnDefaultScene`, and
  `ViewportRendererTests/aShapeThatNeedsANewKernelNeverCompilesOnTheMainThread` out of its
  30 s. The seventh is new and of that last kind:
  `ControlVideoTests/onlyTheNewestWaitGoesOnWaiting` was still waiting after its 60 s. Both
  passed together alone under validation (`30 s`). Another copy of Foldscape (an art copy)
  was open throughout.
- 2027-01-01, dependency audit (end of Batch F): not run; the project has no outside
  packages.
- 2027-01-01, trimming `state.md` and `docs/plan.md` (end of Batch F, one Sonnet helper's
  list): `state.md` 247 lines and 17,999 bytes before (its limit is 18,000), 236 lines and
  about 17,100 bytes after. "Now" rewritten for Batch G. Deleted as written in full
  elsewhere: "Left open" (the same pointers are under "Where things are"), "Batches F to M"
  (`docs/plan.md`, "Rules for Batches F to M"), the float-precision limit
  (`docs/features/shape.md`, Known limits) and the git hooks line (`AGENTS.md`). Two rules
  a test enforces moved to `docs/features/files-and-presets.md`, Decisions: a new document
  part (`EveryDocumentPartTests`) and the built-in presets storing every setting
  (`BuiltInPresetTests`). Left: the helper's other 12 "repeats another doc" findings and
  three more test-enforced rules, all in the rule sections (about 3,500 bytes if a later
  trim needs them; the new-setting rules would first need writing on `mixer.md`,
  `timeline-and-video.md` and `rendering.md`). No line was found untrue. `docs/plan.md`
  468 lines before, 462 after (Batch F's section deleted; its opening now says A to F are
  built).
- 2027-01-01, test time (end of Batch F, measured only; the lean pass ran on 2026-12-25):
  1,342 tests (1,310 active, 32 opt-in skipped) in `40 s` including the build, against
  1,145 in `46 s` on 2026-12-30. The slowest groups alone: `ControlRegisterViewTests` `4 s`,
  `MutationTests` `3 s`, `ControlDispatchTests` and `VideoRenderTests` `2 s` each. No test
  failed in the plain run or under API validation. The two that failed once in Step 90's
  first full run beside another copy of the app were looked at.
  `ViewportRendererControlTests/waitForSamplesTimesOutWhenTargetNotReached` asked for 16
  samples of a target of 32 and drove no frames, but waiting wakes the view, which then
  draws by itself (4 samples inside the 40 ms, seen here): it now asks for a target no run
  reaches, and still failed on a planted fault (the timeout's message changed). That 16
  frames were drawn before a late timeout is the likely cause, not confirmed.
  `ExposureMeterTests/theWindowsPictureIsMeteredAsShown` was read and no cause found; it
  passed in every run here, with the other copy open.
