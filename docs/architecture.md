# Architecture

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain data: `SceneModel` = `OrbitCamera` + `Fractal` (iterations, `FoldPlane`s, pre/post `FractalTransform`, scale, centre, shape size) + `Lighting` (sun, sky, bounces) + `Material` (sandstone colours, no UI yet). Each part has a `clamped()` and tolerant decoding. Also the file format (`SceneFile`, versioned JSON) and `PresetLibrary` (built-in and user preset folders; Foundation file I/O only). Later: lens, post. | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` adds one sample of a `SceneModel` snapshot to an accumulation image (`encodeSample`) and turns the sum into a picture (`encodePresent`), into the window or offscreen. It caches one pipeline per (iteration count, plane count), 126 in all, built in the background at launch, starting with the current plane count; the present pass has one. `ViewportRenderer` is the window's `MTKViewDelegate`: restarts, preview vs refine, the sample target. It reports progress to `RenderProgress`. | Reads a scene snapshot each frame. Never writes the scene; only writes `RenderProgress`. |
| UI | `Foldscape/UI/` | `AppState` (the live scene, the viewing choices: debug view and sample target, the current file, the preset lists, undo, `renderProgress`), the viewport and its mouse controls (`ViewportView`), the `Inspector` panel (Render, Light, Camera, Fractal, Fold Planes, transforms: `Inspector+Lighting`, `Inspector+FoldPlanes`, `Inspector+Transforms`, `SliderRow`, `NumberField`), the debug key overlay (with the sample count), the View, File (`FileMenu`) and Presets (`PresetsMenu`) menus. | Only `MetalViewport` touches the renderer. |

Shaders live in `Foldscape/Shaders/`. Every struct shared by Swift and Metal is defined once in
`SharedTypes.h`. Swift sees it through `Foldscape-Bridging-Header.h`, and Metal `#include`s it directly.
`DistanceEstimate.h` holds the formula and nothing else: `distanceEstimate()`, `orbitTrap()` (for colour),
`boundingRadius()`, and the `iterations` and `foldPlaneCount` function constants. Every other shader function only passes the
`FractalUniforms` struct through. The formula-independent stages:

| File | Holds |
|---|---|
| `Render.metal` | the main kernel `renderSample`: camera ray, then path tracer or debug view, then accumulate |
| `Marcher.h` | rays, the bounding ball, sphere tracing (`march`), normals; shared by camera, bounce and shadow rays |
| `PathTracer.h` | sky, sun cone sampling, cosine bounces, surface colour, `radiance()` |
| `DebugViews.h` | Normals, Steps, Depth, Distance Estimate |
| `Random.h` | per-pixel, per-sample random numbers (PCG hash); no clock, so renders repeat exactly |
| `Present.metal` | `presentImage`: sum ÷ samples, stretch if smaller, tone map (Shaded only) |

**Function constants** (values baked in when a pipeline compiles) have their indices in `SharedTypes.h`
(`FunctionConstant`). There are two: the iteration count and the fold-plane count. Fractal values that
don't change a loop (plane normals, transforms as matrices, scale, centre, shape size) are plain uniforms
(`FractalUniforms`), so editing them is instant. Adding a third constant multiplies the pipelines, so it
needs a measured speed reason (rule in `CLAUDE.md`). Bounces didn't have one (about 1%): they're a uniform
in `LightingUniforms`, with the loop fixed at `MaxBounces` (8).

## Files and presets

- File → Open… / Save / Save As… (`FileMenu`) read and write `SceneFile` JSON: format name, version, scene.
  Everything read is clamped. Missing fields keep defaults, so later steps can add settings without a
  version bump.
- Presets are scene files: built-in in `Foldscape/Presets/*.preset.json` (shipped in the app), the
  user's in `~/Library/Application Support/Foldscape/Presets/`.
- Loading a file or preset goes through `AppState.load`: one undo step that restores the shape and the
  current file (the camera isn't undone).

## Undo

- Covers fractal, lighting and material: everything but the camera. The camera is where you look;
  Reset Camera (⌘0) is the way home. Viewing choices (debug view, sample target) aren't undone either.
- Lives in `AppState`, on the window's `UndoManager`. Edits go through `setFractal` / `setLighting`.
- One step = one slider drag (`beginEditDrag`/`endEditDrag`), one typed value (on Return or when
  the box loses focus), one stepper click, one Reset, one Add/Remove Plane, one Open or preset.

## Data flow

```
mouse/trackpad → ViewportView ─────────────┐ edits AppState.scene.camera (Double)
Inspector camera rows ─────────────────────┤
Inspector fractal / light rows → setFractal / setLighting ┤ registers undo
File / Presets menu → AppState.load ────────┤ replaces the scene (clamped), sets the file
Inspector Render row, View menu ⌘1–⌘5 ──────┤ sampleTarget, debugView (viewing choices)
                                           │
SwiftUI views (Inspector, DebugViewKey) ◄──┤ observe and redraw
                                           │
ViewportRenderer.draw ── snapshots ─────────┘ copies once per frame, never writes back
        └─► RenderProgress (samples, preview, ms) ─► DebugViewKey
```

## One frame

```
MTKView (about 60 times a second)
  └─ ViewportRenderer.draw(in:)
       1. snapshot scene + debug view + drawable size; compare with last frame
            changed       → restart: Shaded starts in preview (½ resolution each axis), debug views at full
            still 0.15 s  → restart in refine (full resolution)
            target reached (or a frame still on the GPU) → draw nothing; the window keeps the last picture
       2. Renderer.encodeSample: pick the pipeline for the iteration and plane counts, fill
          FrameUniforms (resolution, sample index, debug view), CameraUniforms, FractalUniforms,
          LightingUniforms, MaterialUniforms; one GPU thread per accumulation pixel
       3. Renderer.encodePresent: accumulation → drawable
       4. present, commit; the completion handler records GPU time and frees the next frame
Tests use Renderer.renderAccumulation (raw sums, for the furnace test) and renderOffscreen
(presented 8-bit image, for reference images): the same encode calls, a fixed sample count.
GPU
  └─ renderSample (Render.metal):
       random stream     from pixel + sample index
       generateRay       through the pixel centre for sample 0, a random point in it after
       (distance-estimate view: distanceView on a plane through the target, no march)
       march             clip to the bounding ball, sphere-trace distanceEstimate()
       colour, by FrameUniforms.debugView:
         shaded          radiance(): per surface, a shadow ray to a random point on the sun's
                         disc (next event estimation) plus a cosine-weighted bounce; escaping
                         rays pick up the sky; up to `bounces` surfaces; dark red if inside
         normals / steps / depth   DebugViews.h
       accumulate        add to the pixel's float sum (sample 0 overwrites)
  └─ presentImage (Present.metal):
       sum ÷ samples (bilinear stretch when the preview is smaller), ACES tone map for
       Shaded, write to the sRGB drawable (the GPU encodes linear → screen)
```

## Project setup

- `Foldscape.xcodeproj` uses *synchronized folders*: any file inside `Foldscape/` or `FoldscapeTests/`
  is in the build automatically. Adding a file never changes the project file.
- Targets: `Foldscape` (the app, macOS 26+) and `FoldscapeTests` (Swift Testing, hosted in the app so
  tests can use the GPU).
- Tests never read or write the source folder (it's in ~/Documents, which macOS guards and would ask
  about after every build). Reference images come from the test bundle; output goes to the temp folder.
- Build and test from the terminal:
  `xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`
