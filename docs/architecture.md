# Architecture

One page: the layers, the shader files, what happens in one frame. Per-feature detail is in
`docs/steps/` (named below), maths in `docs/math.md`.

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain `Codable` data: `SceneModel` = `OrbitCamera` + `Fractal` (fold stack, `BaseShape`, and a `ShapeMorph` when Keep Mix left one) + `Placement` (where the whole fractal stands: position, turn, size; step 23c; angles ↔ matrices ↔ quaternions in `Rotation`) + `Lighting` (sun, sky with the sun's halo, distance `Fog` (step 25a), and up to 3 extra `Light`s: directional or headlight, step 23a; `LightChoice` names one of them and `Light+View` places a light in the camera's terms, names it, swings it; step 23b) + `Ground` (a matte level ground, endless or a disc under the placement, off by default; step 24b) + `Material` + `Lens` + `Post` (with its `Glow`, step 25b: strength and colour in the present pass, size gathered by the samples, `Post.forSamples`). Each part has `clamped()` and tolerant decoding. Also `Mixer` (the A↔B crossfader, step 12a), `Timeline` (keys of whole scenes with easing, step 12d; `CameraPath` its smooth camera curve) and `Blend` (blending two settings into one), `Symmetry` (plane lists, not stored), `SceneFile` (versioned JSON: scene + mixer + timeline; PNG/HEIC XMP holds just the scene), `PresetLibrary`, `FinalRenderSettings` + `RenderFileName` (the dated name a final render suggests, step 27a), `VideoRenderSettings` + `VideoFrames` (which frames, when) + `VideoFolder` (the frames' folder, its record, resume; step 14), `Autosave` (the crash backup's two files in Application Support, step 27b), `GradientSet` + `GradientRamp` + `Oklab` (the gradient colouring, step 13b), `Direction` (degrees and the azimuth/elevation → direction convention), `OrbitCamera+Framing` (where Frame Shape and Get Out put the camera, step 22b). | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` (pipelines, `encodeSample`, `encodePresent`, offscreen helpers for tests), `ViewportRenderer` (the window's delegate: restart, preview vs refine, denoisers, HDR), `Denoiser` + `GuideImages` (MetalFX, step 6), `FinalRender` + `FinalImage` (tiled renders and file formats, step 10), `Renderer+SurfaceProbe` (the surface's point under the cursor: double-click focus, step 8; ⌘-double-click and scrolling towards the pointer, step 22a), `Renderer+CameraProbes` (small probe pictures of the shape alone, ground off: View → Frame Shape and Get Out, what the shape looks like from a direction, how far it reaches, step 22b; its lowest point for the ground, step 24b), `XUniforms+X` (model → GPU structs), `MTLDevice+Texture2D` (every renderer texture), `PreviewSize` (the moving preview's size: ½, or smaller down to ⅓ when frames miss 60 fps; step 18b), `OrbitBenchmark` (on-screen frame-rate benchmark, `FOLDSCAPE_ORBIT_BENCHMARK`; `docs/howto.md`). | Reads a scene snapshot each frame; never writes the scene. Writes only `RenderProgress` and a final render's progress. |
| UI | `Foldscape/UI/` | `AppState` (the timeline and the cursor; `scene` = what the inspector edits: the live scene, the key at the cursor, or between keys their blend; the mixer; `shownScene` = the picture; viewing choices, current file, presets, undo, the final render under way), `AppState+Timeline` (cursor moves, playback), `AppState+CameraMove` (the camera while the mouse moves it, kept out of SwiftUI's observation until the move ends: step 18a), `AppState+Framing` (View → Frame Shape ⌘9 and Get Out ⇧⌘0: measure, then move the camera; step 22b), `AppState+LightMove` (the same for a light while a drag in the picture or on the light ball moves it, one undo step at the end: steps 21a, 21b, 23b), `AppState+PlacementMove` (the same for the fractal while Move: Fractal turns or slides it; step 23c), `AppState+Fog` + `Inspector+Fog` (the Light tab's Fog section, step 25a), `Inspector+Glow` (the Camera tab's Glow section, step 25b), `AppState+Ground` + `Inspector+Ground` (the Light tab's Ground section: Show Ground and Touch Shape measure the shape's lowest point first; step 24b), `LightBall` (Light tab: every light as a dot on a ball seen from the camera, steps 21b, 23b), `AppState+Lights` (picking, adding, removing lights; the picked light, `selectedLight`, is a viewing choice; steps 23a, 23b) + `Inspector+Lights` (the Lights section: Sun / 1 / 2 / 3, the ball, the shown light's rows) + `Inspector+Sky`, `SoloButton` (hold to see the shown light alone: `AppState.pictureScene`, the window's picture only; step 23b), `AppState+Files` (open, save, Open Recent, unsaved changes and "Save changes?"), `AppState+Autosave` (the crash backup every 15 s, the Restore question at launch; step 27b), `ContentView` (picture, mixer strip, inspector, toolbar of viewing choices), `ViewportView` (mouse), `Inspector` (tabs Shape / Surface / Light / Camera, `InspectorTab`; step 22c) + `Inspector+*` (one file per section, each an `InspectorSection`, built only while open; rows are `SliderRow`s made by `numberRow` / `xyzRows`, styled by `InspectorRow`), `MixerStrip` (mixer line) + `TimelineRow` / `TimelineRuler` / `KeyMark` (timeline line) under the picture, `ClockLayerView` (playback's cursor and time: layers moved with the screen's refresh, never SwiftUI per frame; step 18b), `MixLabel` (the note on the picture while mixing or off a key), `DocumentWindow` (the window's unsaved dot and file icon; `CloseGuard` turns a close into Quit), menus (`FileMenu`, `PresetsMenu`, Mixer and View in `FoldscapeApp`), `DebugViewKey`, final-render dialog and strip, `RenderText` (times and sizes in both render dialogs and strips), `RenderStrip` (both strips' frame, Show in Finder, close button), `VideoRender` (the frame loop: timeline → one `FinalRender` per frame, then the movie; it reports how it ended) + `MovieWriter` (PNG frames → H.264 / HEVC 10-bit / ProRes with AVFoundation, off the main thread) + `AppState+VideoRender` + video dialog and strip (step 14). | Only `MetalViewport` creates renderer objects: it feeds `ViewportRenderer` snapshots each frame (`pictureScene`: `shownScene`, soloed while Solo is held) and hands out closures: one that makes a `FinalRender` (to `AppState`, which then holds and drives it), the Frame Shape, Get Out and lowest-point measurements (to `AppState`), and the surface probe (to `ViewportView`). |

Viewing choices (final-render and video settings, the Move picker, debug view, sample target, Denoise, HDR highlights, inspector tab, strip shown, the timeline's cursor, playing, Loop) live in
`AppState`: not saved, not undone. The tab, the strip and which inspector sections are open are remembered
across launches in UserDefaults.

**One window** (`WindowGroup`, no New Window). Closing it quits; quitting asks first when work would be lost
(`AppDelegate.applicationShouldTerminate`). Files opened from Finder reach `AppDelegate.application(_:open:)`
and load into that window (step 12c explains the `handlesExternalEvents` setting that keeps it to one).

**The renderer never sees the mixer or the timeline.** `AppState.shownScene` is one ordinary `SceneModel`
made on the CPU; the window, final renders and the surface probe get that:
- no keys: the live scene blended towards B (`Mixer.applied`, rules in `Model/Blend.swift`); with the mixer
  at A (or B empty) the scene itself, untouched;
- on a key: that key's scene blended towards B;
- between keys: the timeline's blend at the cursor (`Timeline.scene(at:)`), no mixer;
- playing: the timeline at the clock's time (`AppState.time(at:)`), worked out when the renderer asks each
  frame, so playback keeps to real time and nothing else redraws. Different base shapes come out as
a `Fractal` carrying a `ShapeMorph` (step 12b): the renderer just draws it, two shapes' distances blended.

## Shaders (`Foldscape/Shaders/`)

Every struct shared by Swift and Metal is defined once in `SharedTypes.h` (Swift sees it through the
bridging header). **Only `DistanceEstimate.h` knows the formula**, in the fractal's own space; `Placement.h` takes world points there (step 23c), and everything that measures the shape calls it: `distanceEstimate()`, `colourSources()`
(trap value, palette weights and the orbit value for the gradient), `baseShapeDistance()`, `boundingRadius()`. Everything else
passes `FractalUniforms` through unopened.

| File | Holds |
|---|---|
| `Render.metal` | main kernel `renderSample`: camera ray → path tracer or debug view → accumulate (+ guide images, surface probe) |
| `CameraRay.h` | pinhole / thin-lens rays, subpixel and lens offsets |
| `Placement.h` | the placed fractal: world point → fractal space, distance × size, the moved bounding ball, colours read on the shape (step 23c) |
| `Ground.h` | the ground (step 24): a level plane met by one division per ray, seen from above only; matte, endless or a disc; while it dissolves in during a blend each ray passes with chance 1 − amount. Normals and Depth views and the focus probe see it too |
| `Fog.h` | distance fog (step 25a): how much of a surface shows through along a camera ray, an exponential height fog's closed-form integral; what it hides becomes the sky in that direction |
| `Marcher.h` | bounding ball, sphere tracing, normals (camera, bounce and shadow rays); camera rays also add up the glow (`glowAlong`, step 25b) |
| `PathTracer.h` | the ground or the shape, whichever is nearer; sky (with the sun's halo for camera rays), fog on the camera ray, sun cone and each extra light (next event estimation: one shadow ray per light per bounce; a headlight is a point at the camera, inverse square), cosine bounces, surface colour (fold colours or gradient) |
| `Guides.h`, `DebugViews.h`, `Random.h`, `SRGB.h` | denoiser guides; Normals/Steps/Depth/Distance/Motion views; PCG random numbers (no clock); the sRGB curve both ways |
| `Present.metal` | sum ÷ samples, denoised blend, post stack (Shaded only: exposure, glow from the accumulation's alpha, vignette, tone curve, grade, grain), HDR stretch, output format |

**Function constants** (baked in at compile time, indices in `SharedTypes.h`): iteration count, plane
count, folds repeat (step 11a) and extended stack (base shapes other than the plain box, rotation step,
Fold twice, a shape morph; step 11b). Each needed a measured speed reason (rule in `CLAUDE.md`). One pipeline per
combination: launch builds the 126 plain ones in the background; any other combination builds its 21
iteration counts on first use. Everything else (planes, transforms, base shape, placement, bounces, the extra lights, …) is a uniform.

## One frame

```
ViewportRenderer.draw (up to 120 times a second, one frame on the GPU at a time)
  1. snapshot the shown scene (A towards B, or the timeline's picture) + viewing choices; compare with last frame
       only the look (post but the glow's size, HDR headroom) changed → no restart: the next frame (steps 9, 25b)
                                                    uses it, or presentAgain once finished
       anything else changed → restart in preview: ½ size, or down to ⅓        (steps 5, 6, 18b)
                               when frames miss 60 fps (PreviewSize), denoised
       still for 0.15 s → restart in refine: full resolution, accumulate to the sample target
  2. Renderer.encodeSample: pick the pipeline, fill Frame/Camera/Fractal/Lighting/Material uniforms,
     one GPU thread per pixel in 8×4 blocks; its own command buffer, committed at once so the GPU
     starts while the CPU encodes the rest:
       renderSample: ray (lens if any) → march inside the (placed) bounding ball → radiance() or debug view
                     → add to the float accumulation, glow in its alpha (guide images when the denoiser needs them)
  3. Denoiser (Shaded, Denoise on): preview 2–3× upscale; refine 1×, faded out by 128 samples
  4. Renderer.encodePresent: sum ÷ samples → blend → post stack → drawable (16-bit float, linear)
```

Tests use the same encode calls offscreen (`renderAccumulation`, `renderOffscreen`), a fixed sample
count, no denoiser. A final render (File → Render Final Image…) runs the same kernel tile by tile on a
frozen scene, pausing while the window previews (step 10). A video (File → Render Video…, step 14)
runs one final render per frame on `Timeline.scene(at: n ÷ rate)` of a frozen copy of the timeline (never
the playback clock), each with its own random offset (`n × 65536`, so noise changes per frame and still
repeats exactly), and writes each frame as a PNG into a folder; frames already there are skipped (resume). A movie format
(14b) then hands the finished frames to `MovieWriter` (frame `i` at `i ÷ rate`, tagged sRGB curve +
Rec.709 primaries so QuickTime matches the PNGs), checks the movie reads back whole, moves it into place
and only then removes the frames (unless Keep frames). The frames folder sits beside the movie
("clip.mp4" → "clip frames").

## Files, presets, undo

- `SceneFile` JSON in a `.foldscape` file (type `local.foldscape.scene`, declared in `Foldscape-Info.plist`;
  older `.json` scenes still open): format, version (1), scene, and `mixer` and `timeline` beside it when in
  use (not written when empty; with keys, `scene` is the picture at the cursor). Everything read is clamped
  (keys pushed apart to 0.02 s); missing fields keep their defaults (pre-13a values where 13a changed a default: `forOlderFiles`), so new settings need no version bump; a
  damaged mixer or timeline is dropped. Open also reads Foldscape PNG/HEIC (one scene: it replaces A and keeps B).
- Presets are single scenes: built-in `Foldscape/Presets/*.preset.json`, the user's in
  `~/Library/Application Support/Foldscape/Presets/`. Loading one replaces end A (the key at the cursor, or
  a new key between keys) and keeps B, as one undo step (`AppState.load`); Save as Preset saves the picture
  on screen.
- Undo (`AppState`, the window's `UndoManager`) covers everything but the camera, mixer and timeline
  included. Scene edits go through `set(\.part.value, to:, actionName:)` (via `edit`, which
  writes into the live scene, the key at the cursor, or a new key; the inspector's rows use it through
  `Inspector.sceneValue` / `numberRow`) / `setMixer` (and `keepMix`, `swapMixerEnds`) and the key edits (`addKey`, `deleteKey`, `retimeKey`, `setEasing`, `setTimelineLength`,
  `setCameraPath`); one step = one drag, typed value, click, Reset, preset or Open. Keys hold cameras, but a
  key that stays keeps the camera it has now (`Timeline.keepCameras`); only a key that comes back brings its own.
- Unsaved changes (`AppState+Files.hasUnsavedChanges`): the live scene (camera included), mixer or timeline
  differs from what was last opened or saved (the cursor never counts). It drives the window's dot and "Save changes?" before Open, close and Quit, and the crash backup:
  while it's true the changes are written to `~/Library/Application Support/Foldscape/Autosave/` every 15 s;
  saving or a clean quit deletes them, so a backup found at launch is offered back (step 27b).

Checklists for adding a scene part or a function constant, and how to test, time and check on
screen: `docs/howto.md`. Project setup and the test command: `CLAUDE.md`.
