# How it works

How Foldscape is put together: the words it uses, where the code lives, its three layers, and what
happens each time the picture is drawn. The maths of the fractals and the renderer is in
[math.md](math.md); every button and key is in [controls.md](controls.md).

## Terms

- **GPU (graphics chip):** the part of the Mac built for drawing. It runs the same small calculation
  for millions of pixels at once.
- **Metal:** Apple's way of telling the GPU what to do. **Shader:** a small program that runs on the GPU,
  here once per pixel.
- **KIFS (kaleidoscopic iterated function system):** the kind of fractal Foldscape draws. Space is
  folded through a few mirrors, scaled up and shifted, and that is repeated; whatever lands inside a
  simple shape is part of the fractal. Introduced by knighty (Fractal Forums, 2010).
- **Fold:** reflecting a point through a mirror plane when it is on the wrong side of it. A **fold
  plane** is one such mirror. A set of planes with a Platonic solid's **symmetry** (tetrahedral,
  octahedral, icosahedral) gives that solid's look.
- **Iteration:** one round of fold, scale and shift. More iterations, finer detail (up to 20).
- **Base shape:** the simple shape (box, cylinder, ring, …) that the folds copy at every scale.
- **Distance estimate (DE):** a number that says how far a point is from the fractal's surface, at
  least roughly. A ray can step that far without passing through anything. With the sphere fold on the
  estimate can be too high, so only 0.9 of it is used, which covers most cases.
- **Sphere tracing (ray marching):** finding where a ray meets the surface by stepping along it by the
  distance estimate each time, until the distance is tiny. Each step is a **march step**.
- **Bounding ball:** a sphere known to contain the whole fractal. Rays jump straight to it and stop
  marching once they leave it. An endless shape (Space Warp's Mirror Repeat, or a Sphere Inversion
  that no useful ball holds) has none: rays run from 0 to the Max Distance.
- **Path tracing:** drawing a picture by following light backwards from the camera: a ray hits the
  surface, bounces off in a random direction, maybe hits it again, and finally reaches the sky or a
  light. Averaging many such paths gives soft shadows and light bounced between surfaces, as in a
  photograph.
- **Sample:** one path per pixel. The picture **accumulates** samples: each pass adds one more to
  every pixel and the average gets less grainy. "256 samples" means 256 paths averaged per pixel.
- **Bounce:** one change of direction of a path at the surface (up to 8; a mirror bounce off a shiny ground isn't counted).
- **Next event estimation:** aim a **shadow ray** straight at each active light on bounces 0–1 (and
  at one sampled eligible light from bounce 2 onward on multi-light scenes) to see if it is in
  shadow. It finds small lights far sooner than random bounces would.
- **Denoiser:** Apple's MetalFX turns a grainy picture with few samples into a clean one, guided by
  **guide images** (each pixel's depth, movement, surface direction, color and shine). Used only in the window.
- **Preview and refine:** while anything moves, the window draws a quick, smaller, denoised
  **preview**; once still, it **refines** at full size, sample after sample.
- **Post (post-processing):** what happens to the finished light on its way to the screen: exposure,
  tone map (bright light squeezed into what a screen shows), grade, vignette, grain. Changing it
  never restarts the samples.
- **Function constant:** a setting baked into a shader when it is compiled, so the GPU runs a version
  made for it. Faster, but each combination is a separate compiled **pipeline**.
- **Scene:** everything that makes a picture: camera, fractal, placement, lights, ground, material,
  lens, post. It is what a `.foldscape` file holds and what undo works on.
- **Viewing choice:** a setting about how you look at the scene (debug view, sample target, Denoise,
  which inspector tab). Not part of the scene: not saved in scene files, not undone. Remembered between launches: the sample target, preview resolution, Target fps (the preview's frame-rate floor),
  window appearance, inspector tab, panel visibility/widths, which
  sections are open, Auto-Key, the Curve Editor switch, Show Empty Lanes, the strip's layout (its Tracks line, whether the lanes
  are folded away and which lanes are open), and trackpad/mouse navigation preferences (`trackpadScrollZooms`, `invertMouseScrollZoom`).
- **A and B, mix:** the mixer blends the scene being edited (A) towards another (B).
- **Track** and **key:** the timeline has eight tracks (Camera, Placement, Shape, Surface, Lights,
  Sky, Lens, Post); a key holds one track's settings at a time. Between two keys of a track, its
  settings are their blend; a track with no keys shows the live scene's. On screen the tracks are
  grouped into five **lanes** (Camera, Shape, Surface, Light, Look), one row of keys each under an
  All keys row; a lane of two tracks opens into a row per track. Lanes and rows are display only
  (`Lane`, `KeyRow`).

## Folders

```
Foldscape/              the app
  FoldscapeApp.swift    the app: its window and which menus it has
  AppDelegate.swift     quitting, files from Finder, --control start and stop
  Model/                the scene as plain data: no graphics, no windows
  Renderer/             everything that talks to Metal
  Shaders/              the GPU code (Metal Shading Language)
  UI/                   the window: picture, inspector, toolbar, strip, dialogs
  Presets/              the built-in presets, one JSON file each
  Assets.xcassets/      the app icon
FoldscapeTests/         the tests (Swift Testing); ReferenceImages/ holds approved pictures
scripts/                test.sh (build and test), control.sh (--control socket client), approve-references.sh, docs-pictures.sh, check-docs.py
reference/shadertoy/    the GLSL shaders Foldscape started from, kept for comparison
docs/                   this documentation; images/ holds its pictures
```

## Three layers

The code is in three layers that never mix:

| Layer | Folder | Rule |
|---|---|---|
| Model | `Foldscape/Model/` | Plain Swift data that can be saved and compared. Knows nothing about Metal or the window. |
| Renderer | `Foldscape/Renderer/` + `Shaders/` | Owns every Metal object. Each frame it receives a frozen copy (a **snapshot**) of the scene and never changes it; it only reports back: progress, and the scene each frame of the window is drawn from. |
| UI | `Foldscape/UI/` | SwiftUI views that edit the model. Only `MetalViewport` creates renderer objects. |

This keeps the one source of truth (the model) simple: undo, saving, presets, the mixer and the
timeline all work on plain data and can be tested without a GPU.

### Model

`SceneModel` is the scene: `OrbitCamera` + `Fractal` + `Placement` + `Lighting` + `Ground` +
`Material` + `Lens` + `Post`.

| Part | What it holds |
|---|---|
| `AspectLock` | The shape the window's picture is held to, and its fit into the room in whole pixels. A viewing choice kept beside the model's types because it is plain data; not part of `SceneModel`. |
| `LightGuide` | Where the shown Local light's bulb, aim, aim line and beam rim fall in the window's picture, through the camera's projection and Lens Distortion's bend. Worked out from the scene for the window to draw; not stored anywhere. |
| `CompositionGuides` | The guides laid over the window's picture: which are ticked, and each one's lines and covered areas as fractions of the picture. A viewing choice, like `AspectLock`. |
| `ExportSizes` | The sizes the two render dialogs offer under the aspect lock: the window's, the locked shape's, and the destinations (an iPhone wallpaper, Reels, …). |
| `OrbitCamera` | Target, distance, yaw, pitch, field of view; the position is worked out from them (as `Double`). `OrbitCamera+Framing` decides where Frame Shape and Get Out put it. |
| `Fractal` | The fold stack: iterations, scale, center, fold smoothness, fold planes (`FoldPlane`), fold passes, Menger fold and split, interleaved mid-fold transform (repeat all or split planes, rotate + shift between), two-stage hybrid schedule (`IterationSchedule`), pre-iteration space warps & infinite spatial mirroring/tiling (`SpaceWarp`), the box and sphere folds, pre- and post-transforms (`FractalTransform`), the `BaseShape`, a `ShapeMorph` when a blend left one between two shapes, an optional post-iteration `Cutout` (Slice or Sphere cavity), and an optional 4D KIFS extension and 3D slice (`Slice4D`). `Symmetry` fills in planes for a Platonic symmetry (not stored). |
| `Placement` | Where the whole fractal stands: position, turn, size. Angles, matrices and quaternions in `Rotation`. |
| `Lighting` | The sun and up to 3 extra `Light`s (directional, free-standing local sphere/point bulb with an optional beam and its aim, or a headlight with its beam and fall-off), the sky (and its color below the horizon), separate backdrop (a fade or a radial pool), emissive multiplier, sun's halo, `Fog`, bounces. `LightChoice` names one light; `Light+View` places a light in the camera's terms and names it. |
| `Ground` | A level ground, endless or a disc, matte or with a shine (its own Roughness and Metal), flat or with ripples, off by default. |
| `Material` | The Oklab gradient (`GradientSet`, `GradientRamp`, blended in `Oklab`), top color; Roughness, Metal, Glitter smoothing, Coat and Coat roughness; Micro-bump, Sheen, Translucency, dielectric Transmission (IOR, absorption depth), and volumetric Subsurface scattering; decoupled `MaterialDriver` channels (Roughness, Metal, Coat, Emission) and Cutout `CutFace` override. |
| `Lens`, `Post` | Aperture and focus; exposure, tone map, `Grade`, vignette, grain, chromatic aberration, lens distortion, bloom, a tone curve. |

Around the scene: `SceneDocument` (the scene, mixer, timeline and `CameraSlots` as one, with where
an edit goes and what undo puts back), `CameraSlots` (four saved camera viewpoints `[1–4]` carried
in `.foldscape` files), `Mixer` (B, the amount and a weight per track; A is the scene being edited), `Timeline` (tracks of keys with easing; `Track` and
`TrackSetting` say which settings each track holds, `Lane` which tracks each lane shows, `KeyRow` the strip's rows (All keys, a lane, or one track of an opened lane); `CameraPath` is the Camera track's smooth
curve), `Playback` (the playing clock), `Blend` (how every setting blends between two scenes), `ScenePatch` (a partial scene edit as JSON, for the control channel's `patch`), `SceneFile` (the
`.foldscape` JSON and the scene inside PNG and HEIC renders), `PresetLibrary`, `FinalRenderSettings`,
`VideoRenderSettings` and `VideoFolder` (a video's frames and resuming), `RenderFileName`
(a final render's dated name), `Autosave` (the crash backup's files), `Mutation` (deterministic
scoped Shape / Surface / Colors / Finish / Light mutations for visual exploration), `Snapshot` (ephemeral session
bookmarks), `MutationSearch` (which mutation to try next when one isn't usable; the renderer supplies the
probe pictures), `PreviewResolution` and `PreviewFrameRateFloor` (viewing preferences), `Thumbnail`
(a thumbnail request's size, sample counts and priority), `OrbitBenchmarkRequest` (the launch settings
of a frame-rate benchmark and its results file), `Direction` (degrees and the azimuth/elevation convention).

Every part has `clamped()` and decodes missing fields as their defaults (a material driver as its own channel's; drivers saved before the Material Mask open as one where they agree, unless the file's materials wouldn't then blend without a step: `SceneFile.contents(from:)`), so older
files open. The exception is a fold plane with no `normal`: it doesn't decode. In the scene that
refuses the file; in a timeline key or the mixer, that key or the mixer is left out.

### Renderer

| File | Job |
|---|---|
| `Renderer` | Builds the pipelines; `encodeSample` (one sample for every pixel) and `encodePresent` (to the screen); offscreen renders for tests. |
| `PipelineKey`, `PipelineCache` | Which compiled kernel draws a shape (its function constants), for the renderer and the GPU test kernels that call `distanceEstimate()`, plus the disk-backed `MTLBinaryArchive` cache under `~/Library/Caches/` keyed to the build's shader library. |
| `ViewportRenderer`, `ViewportOptions` | The window's drawing: when to restart, preview or refine, the denoiser, HDR; the viewing choices it reads each frame, as one value. It tells the window the scene each frame is drawn from (`onSceneDrawn`), which the Light Guide follows. |
| `PreviewSize` | The moving preview's size: Auto (half, or down to a third when frames take too long), Full, or a fixed height. |
| `Denoiser`, `GuideImages` | MetalFX and the guide images it needs. |
| `DriverImage`, `DriverHistogram`, `MaskHistogram`, `DriverReadout`, `BandHighlight` | The gradient driver image (each pixel's driver value and the Material Mask pattern's value, written by the window's first sample) and what reads it: for the gradient ramp the histogram, the eyedropper and the band highlight in the present pass; for the Material Mask's band bar its histogram and eyedropper. |
| `FinalRender`, `FinalImage` | Final renders, tile by tile, and their file formats. |
| `ThumbnailRenderer` | Background 224 × 168 (progressive 4 → 16-sample, Retina `detailHeight`, draft-first) thumbnails for the Studio Drawer (Presets, Forms, 3×3 Vary grid) and bottom Pins strip; yields while the viewport orbits or plays. |
| `Renderer+SurfaceProbe` | The 5 × 5 cursor ray-grid surface probe (exact center first, lacy-gap neighborhood fallback for focus, ⌘-double-click, and zoom) plus the aspect-matched forward-clearance zoom probe (`probeZoom`, 7 rows tall), and the spot a light's In picture tools click on, a point with the way the surface faces there (`probeSpot`). |
| `Renderer+CameraProbes` | Small pictures of the shape alone: how big it looks from a direction and how far it reaches (Frame Shape, Get Out), its lowest point (the ground), and whether the camera starts inside the fractal. |
| `Renderer+SafeMutation` | The probe pictures for a Studio mutation (camera not inside, shape still in view, picture not black). The rules for re-rolling, gentler tries and reframing are `Model/MutationSearch.swift`. |
| `XUniforms+X` | Turn model parts into the structs the GPU reads. |
| `MTLDevice+Texture2D`, `RenderProgress`, `OrbitBenchmark` | Textures; the progress it reports; a frame-rate benchmark, which only measures ([howto.md](howto.md)). |

### UI

| Files | Job |
|---|---|
| `AppState` and `AppState+*` | The app's state: the scene document (live scene, mixer, timeline and camera slots; its edit rules are `Model/SceneDocument.swift`) and the timeline's cursor, the scene the inspector edits (`scene`) and the one the picture shows (`shownScene`), viewing choices, the current file, undo, renders under way. Four areas of viewing choices are objects of their own, each held by `AppState` and none pointing back at it: the window's layout (workspace mode, panels and their widths, the inspector's tab, Clean Canvas) is `WorkspaceState` (`AppState.workspace`); the preset lists, the pinned snapshots and the Variations grid's choices are `StudioState` (`AppState.studio`); how the picture is shown (debug view, samples, Denoise, HDR, preview size, the aspect lock, scroll preferences, the Move picker, the picked light, the HUD notice, the renderer's progress) is `ViewportState` (`AppState.viewport`); and how the timeline strip is laid out (lanes, the Curve Editor, the hover preview over a key) is `TimelineViewState` (`AppState.timelineView`). What decides which scene is edited and shown stays in `AppState` beside the edit and undo rules: the cursor, the selected row, playback, Auto-Key, the unkeyed preview, the Custom Camera, and a camera, light or placement while a drag moves it. Each `+` file is one job: launch, files, autosave, timeline, single keys, lights, ground, fog, framing, final render, video, and the camera, light or fractal while a drag moves it. |
| `ContentView`, `ViewportView`, `ViewportHUD`, `MetalViewport`, `PictureFrame`, `CompositionGuidesOverlay` | The window: picture (laid out at the aspect lock's shape inside a matte by `PictureFrame`, with the composition guides drawn over it by `CompositionGuidesOverlay`), strip, inspector, toolbar; floating canvas HUD (`MoveTargetPill`, `CameraSlotsPill`, `ViewportModeBorder`, `ViewportNoticeBanner`, `PinSnapshotPill`); mouse/trackpad gestures, the `CALayer` pivot reticle and the Light Guide's layers; the bridge to the renderer. |
| `Inspector`, `InspectorTabBar`, `InspectorRows`, `Inspector+*`, `InspectorSection`, `InspectorTab`, `SliderRow`, `SliderBar`, `ScrubField`, `SliderTravel`, `InspectorBars`, `NumberField`, `ColourSwatch`, `LightBall` | The inspector: the panel, its tab bar, the row functions, one file per section, and its controls. |
| `EditDrag`, `TypingHandoff`, `PanelResizeHandle`, `PillSegment` | Shared pieces: one value drag as one undo step; waiting for a typed number before a drag; a side panel's resize handle; a pill tab's label. |
| `MixerStrip`, `TimelineRow`, `TimelineRuler`, `RulerKeysView`, `RulerKeys`, `TimelineCurveEditor`, `CurveKeysView`, `CurveKeys`, `TimeScale`, `KeyMark`, `ClockLayerView`, `MixLabel` | The strip under the picture, and the note over the picture while it shows a mix. |
| `StudioBrowser`, `StudioVaryView`, `PinsStrip`, `SceneThumbnail`, `ShortcutsPopover` | The resizable 3-tab Studio Drawer (Presets, Forms, docked 3×3 Vary grid), collapsible bottom Pins filmstrip, and `?` shortcuts popover. |
| `FileMenu`, `PresetsMenu`, `StudioMenu`, `MixerMenu`, `TimelineMenu`, `ViewMenu` (Undo History and Help are in `FoldscapeApp`) | Menus. |
| `FinalRender*`, `VideoRender*`, `RenderStrip`, `RenderText`, `MovieWriter` | Render dialogs and progress strips; joining frames into a movie with AVFoundation. |
| `ControlChannel`, `ControlCommand`, `AppState+Control`, `ControlRegister`, `RegisteredControls`, `AppState+ControlRegister` | Optional `--control` local UNIX socket server, command dispatch onto `AppState`, the register of inspector controls and the controls that enter themselves in it, which its `controls`, `press`, `set` and `choose` work ([Control channel](features/control-channel.md)). |

`MetalViewport` feeds the window's renderer a snapshot each frame and hands out closures for one-off
jobs: a final render (to `AppState`), background thumbnails (to `AppState`), the Frame Shape, Get Out, lowest-point, and camera-safe shape mutation probes and the Meter's reading of the picture (to
`AppState`), on-demand viewport capture and sample-wait hooks (to `AppState`), and the surface probe (to `ViewportView`). Nothing else touches the renderer. A paused, converged view is
woken by the same closures the renderer pulls each frame: `updateNSView` calls them, so SwiftUI watches
exactly what the renderer reads (a drag SwiftUI doesn't observe wakes it through `onViewportNeedsRedraw`).

### Viewing choices

Viewing choices (debug view, samples, preview size, the aspect lock, the composition guides, the Light Guide's switch, Denoise, HDR, panel and timeline layout,
navigation preferences, HUD notices, pins, Undo History) live
in `AppState` and the area objects it holds: not saved in files, not undone (ruler zoom and live
panel-resize drags are each view's own state). The window's layout is `AppState.workspace`
(`WorkspaceState`), presets, pins and Variations choices `AppState.studio` (`StudioState`), the saved palettes
`AppState.palettes` (`SavedPalettesState`), how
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

## Shaders

Every struct shared by Swift and Metal is defined once, in `SharedTypes.h`; Swift reads it through the
bridging header.

**The fractal formula's maths is only in `DistanceEstimate.h`.** It gives `distanceEstimate()`, the color
sources (`colourSources()`: the orbit, cavity and crease values), the base shape's
distance and the bounding radius, all in the fractal's own space. `Placement.h` converts between world
space and that space, including the bounding radius (`placedBoundingRadius()`) and the Space
Warp's max march distance (`placedMaxMarchDistance()`). The rest (marching, lighting, lens, post) goes
through these; the marcher also reads the placement's position, to center the bounding ball.

| File | Holds |
|---|---|
| `Render.metal` | The main kernel `renderSample` (camera ray → march → shade or debug view → accumulate; guide images and surface probe) and `beamPrepass` (8 × 8 conservative coarse pinhole prepass). |
| `AdaptiveExport.metal` | Adaptive export helpers (`clearAdaptiveBlocks`, `evaluateAdaptiveBlocks`, `normalizeAdaptiveAccumulation`) for Final Render and Video. |
| `CameraRay.h` | Pinhole and thin-lens rays, with random offsets inside each pixel and across the lens. |
| `Placement.h` | The placed fractal: world point → fractal space; distances, the bounding radius and the max march distance scaled back; color sources and the Cutout's face at a placed point. |
| `Marcher.h` | The bounding ball, sphere tracing, surface directions. |
| `PathTracer.h` | The ground or the shape, whichever is nearer; sky, halo, fog; the sun and extra lights (next event estimation, with stochastic indirect light selection from bounce 2 onward); bounces with unbiased Russian Roulette from bounce 3 onward; surface color. |
| `Gloss.h` | A surface with a shine (Roughness below 1 or Metal above 0), the fractal's or the ground's: mirror facets, highlights, where a bounce goes; and the fractal's clear coat. Matte surfaces without a coat don't use it. |
| `Ground.h` | The ground: a level plane met exactly by one division per ray, not marched. Its ripples: wave patterns that tilt the way it faces. |
| `Fog.h` | Height fog: how much of a surface shows through along a camera ray. |
| `Guides.h`, `DebugViews.h`, `Random.h`, `SRGB.h` | Denoiser guides; the debug views; Owen-scrambled Sobol-Burley low-discrepancy sampler and PCG hash from pixel and sample number only; the sRGB curve. |
| `Present.metal` | Sum ÷ samples, the denoised blend, the post stack, HDR, the output format. |

### Function constants

Ten settings are function constants, because each was measured to make the shader faster when
compiled in: plane count, folds repeat, the extended stack (any base shape but the
plain box, a rotation step, Mid-fold (Repeat all), or a shape morph), the box and sphere folds (either on, main or detail),
smooth folding (`foldSmoothness > 0`), the post-iteration cutout (`cutout.kind != .off`), 4D Slice (`slice4D.isEnabled`),
Menger fold (main or detail), Detail Iterations / interleaved mid-fold split or rotation (`usesSchedule`), and Space Warp (`warp.isActive`). One
pipeline per combination: the 6 plain plane-count kernels (plus the launch scene's key when it uses options) are built in the background at launch, any other
combination builds on first use (at most 3,072 in all), and compiled pipelines persist across launches in an on-disk `MTLBinaryArchive` (`PipelineCache`). Iteration count and everything else (plane directions, transforms, placement, bounces,
lights, …) are ordinary uniforms read each frame. A new function constant needs a measured speed
gain ([howto.md](howto.md#adding-a-function-constant)).

## One frame

Up to 120 times a second, with one frame on the GPU at a time:

1. **Snapshot.** `ViewportRenderer` takes the scene the picture shows and the viewing choices
   (`ViewportOptions`), and compares them with last frame's.
   - Only the look changed (post, HDR): no restart. The samples already
     gathered are shown again with the new settings.
   - Anything else changed: restart in **preview**, denoised when Denoise is on. Its size is set by
     the preview resolution: **Auto** (the default) is half size, down to a third when frames exceed
     the budget that follows Target fps (30 ms for 30, 15 ms for 60, 7.5 ms for 120); **Full** draws
     at 100 % with no upscaling; or a fixed height from 720p to 180p. A debug view restarts at full
     size instead.
   - Nothing has changed for 0.15 s: restart in **refine**: full size, adding samples up to the
     target.
2. **Sample.** For shaded pinhole views where it is safe (`canUseBeamPrepass`), `Renderer.encodeBeamPrepass`
   first runs `beamPrepass` once per preview frame, still refine, or final render to fill a coarse
   8 × 8 starting-distance texture (reused across all samples). `Renderer.encodeSample` picks the pipeline for the scene's function constants, fills
   the uniforms, and runs `renderSample` with one GPU thread per pixel (in groups 8 pixels wide, so each 32-thread SIMD group is an 8 × 4 block). Each
   thread makes a camera ray (through the lens, if any), marches it inside the bounding ball, follows
   its bounces and adds the light it found to the pixel's running sum; the first hit's depth rides in the sum's
   alpha. This is committed to the GPU at once, so the GPU starts while the CPU prepares the rest.
3. **Denoise** (Shaded view, Denoise on): in preview, MetalFX cleans up and scales the smaller
   picture up (at most 3×); in refine it works at full size and fades out by 128 samples.
4. **Present.** `Renderer.encodePresent` divides the sum by the number of samples, blends in the
   denoised picture, applies the post stack and draws to the window (16-bit float, linear light).

Random numbers come from the pixel and the sample number only, never the clock, so the same scene
always refines to exactly the same picture (only the denoised preview changes its numbers each
frame; a video's frame `n` starts at sample `n × 65536`).

**What makes it fast enough:** the preview is smaller while moving; SwiftUI never sees anything that
changes every frame (the moving camera and playback's clock are kept out of its observation); the
sample pass starts on the GPU before the denoiser is even set up. Orbiting a full-size window runs at
about 60 frames a second on the default scene.

## Debug views

View → ⌘2–⌘8 show what the renderer sees instead of the shaded picture. A key at the bottom left of the
picture explains the colors. Here is the default scene in each (made by `scripts/docs-pictures.sh`):

| | | |
|---|---|---|
| ![](images/default.jpg) **Shaded** (⌘1): the path-traced picture | ![](images/debug-normals.jpg) **Normals** (⌘2): which way the surface faces, red = +x, green = +y, blue = +z | ![](images/debug-steps.jpg) **Steps** (⌘3): march effort, purple 1 step → yellow 256, bright green where it ran out; the disc is the bounding ball |
| ![](images/debug-depth.jpg) **Depth** (⌘4): white near (0.7 × the target distance) → black far (1.4 ×) | ![](images/debug-distance-estimate.jpg) **Distance Estimate** (⌘5): a slice through the target, orange outside, blue inside, white at the surface; the rings are equal distances | ![](images/debug-albedo.jpg) **Albedo** (⌘6): the surface color without light (the albedo guide, before a metal's color is moved to the specular guide) |

**Motion** (⌘7) shows how far each pixel moved since the last frame (red right, green down); it is
gray while nothing moves (one more frame is drawn 0.15 s after the camera stops), so it has no
picture here. Dark red means the camera is inside
the shape (not in the Distance Estimate view, which shows inside as blue, or in Motion).

**Material Mask** (⌘8, and Surface → Material Mask's **Show mask**) shows where the
[Material Mask](features/surface.md) lands: the base finish black, the accent white, the
feather gray, and what isn't the fractal dark blue. Without a mask the fractal is all black,
so it has no picture here either.

Why they are built this way (step 1c):

- **The view is a plain uniform (`FrameUniforms.debugView`), not a function constant.** It only picks
  the colour written after marching, and every pixel takes the same branch, so it costs nothing
  measurable.
- **The view lives in `AppState`, not the model.** It is a viewing choice: not saved, not undone.
- **`DebugView` is a C enum in `SharedTypes.h`** (`enum_extensibility(closed)`), so there is one
  definition. Swift can't make `CaseIterable` for an imported enum, so `allCases` is written out in
  `UI/DebugView+Names.swift`: a new view must be added there too.
- **Normals, Steps and Depth only see what `march()` returns, the normal and (Normals and Depth)
  the ground,** so they work for any formula; the distance view evaluates the distance estimate itself (`placedDistance()`), and
  Albedo, Motion and Material Mask read the path tracer's first hit and exit before shadow rays or bounces (`firstHitOnly` in `PathTracer.h`).
- **Inside is dark red (`MarchEnd::startedInside`).** Before, a camera inside the shape "hit" at
  distance 0 and shaded flat grey, which looked like a bug.
- **Depth runs from 0.7 × to 1.4 × the target distance** because 0.5 × to 2 × left a sphere one flat
  grey. Steps are on a log scale, so 1 step stands out and 10 to 30 steps aren't all dark.

## Mixer and timeline

The renderer never sees the mixer or the timeline. `AppState.shownScene` blends them on the CPU into
one ordinary scene, and the window (with one light alone while a Solo is on), final renders and the surface probe all
draw that (a video reads the timeline directly):

- no keys: the scene blended towards B (`Mixer`); at A, the scene itself;
- on a key: the scene there blended towards B;
- between keys: the timeline's blend at the cursor (`Timeline.scene(at:over:)`, each track's
  settings over the live scene), no mixer;
- playing: the timeline at the clock's time, worked out when the renderer asks each frame, so
  playback keeps to real time and nothing else redraws.

With Custom Camera on, paused or playing, its camera replaces the picture's (a video reads the
timeline, so it keeps the animated camera).

The rules for blending each setting are in `Model/Blend.swift`: most numbers straight, angles the short way round (the placement's turn by
quaternion; the 4D Slice angles, the rotation step, which is a rate, and Space Warp Twist and Bend
blend straight), sizes and distances on a log scale (among them placement size, camera distance, Space Warp max march distance, fog distance, the ground's ripple size: ½ to 2 passes 1 halfway), and fog or ground
shown at one end only fades in or out with the blend. Two different base
shapes become a `Fractal` carrying a `ShapeMorph`; the shader blends the two shapes' distances.

## Final renders and video

A **final render** runs the same kernel on a frozen copy of the scene, in tiles: each GPU job is
short, so macOS never cancels one as stuck and the window's own frames slot in between. The kernels it
needs are compiled in the background before its first job. With **Adaptive sampling** (on by
default), 8 × 8 blocks that have settled stop early, from 16 samples on, and finished tiles are
skipped, so sample counts differ across the picture. Without it every tile gets sample 1, then every
tile sample 2, so the picture is even whenever it is stopped. Either way the result is what an untiled
render would give. It is never denoised. PNG and HEIC files carry the
scene in their metadata (XMP), so File → Open on the picture brings the scene back; an OpenEXR gets
it beside the file as `name.exr.json`.

A **video** runs one final render per frame on the timeline at time `n ÷ frame rate` (never the
playback clock). Frame `n` starts its random numbers at `n × 65536`, so the grain changes from frame to
frame and still repeats exactly. Each frame is saved as a PNG in a folder; frames already there are
skipped, so a stopped video resumes. A movie format then hands the frames to `MovieWriter`
(AVFoundation; tagged sRGB curve and Rec. 709 colors so QuickTime matches the PNGs), checks the movie
reads back whole, moves it into place and only then removes the frames (unless Keep frames).

## Files, presets, undo

- **Scene files** (`.foldscape`): JSON with a format name, a version (2 with timeline keys, else 1),
  the scene, and the mixer, timeline and camera slots when they're in use. Everything read is clamped; missing fields take their defaults (or, for material, lighting and post, the look older files had), so a
  new setting needs no new version and old files always open. A damaged timeline key, or a mixer,
  timeline or `cameraSlots` block that won't decode, is left out rather than refusing the file; the window says so and
  opens as Untitled (`SceneFile.LeftOut`). Older `.json` scenes open too.
- **Presets** are single scenes: built-in ones in `Foldscape/Presets/`, saved ones in
  `~/Library/Application Support/Foldscape/Presets/`. A saved preset stores its whole look, so changing a
  default never changes it. The built-in files store every setting too
  (`BuiltInPresetTests`), so a later change of default doesn't change them.
- **Undo** (the window's `UndoManager`) covers the scene, mixer, timeline and saved camera slots, but
  not cameras, the live one or those in existing Camera keys (a camera change that adds a Camera key,
  or a camera moved by a shape mutation, is undone). Edits go through `AppState.set` (a value complete
  in itself) or `AppState.change` (changes part of a value, and pauses playback before reading it),
  which write into the live scene, the key at the cursor, or a new key there. With Auto-Key off, an
  edit between keys to a track that has keys goes only into a temporary preview: no document change
  and no undo step. It is dropped when the cursor moves, playback starts, an undo runs, or Length is
  shortened past the cursor. One drag, typed value, click, Reset, preset or Open is one step.
- **Unsaved changes** (scene, camera included, mixer, timeline or camera slots differ from the file; the cursor never
  counts) drive the window's dot, the "Save changes?" question, and the **crash backup**: while there
  are any, they are written to `~/Library/Application Support/Foldscape/Autosave/` every 15 seconds.
  Saving or a clean quit deletes the backup, so one found at launch is offered back. A second running
  copy of the app backs up to `Autosave 2` (and so on, up to 9) and leaves alone a backup whose owner
  (Owner.json: process number and start time) is still running. A backup that can't be read is
  moved to `Autosave/Unreadable <date> at <time>/` (the newest two are kept) and an alert says where.
- **One window:** closing it quits, through the same questions as Quit. The close button and ⌘W are
  disabled while a final render or video runs. Files opened from Finder load into that window.

## Where next

- [math.md](math.md): the folds, the distance estimate, the camera, lens, color and post, with the
  formulas.
- [howto.md](howto.md): building, testing, timing a change, checking on screen, and checklists for
  adding a scene part or a function constant.
