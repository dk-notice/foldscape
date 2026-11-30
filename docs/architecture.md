# Architecture

One page: the layers, the shader files, what happens in one frame. Per-feature detail is in
`docs/steps/` (named below), maths in `docs/math.md`.

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain `Codable` data: `SceneModel` = `OrbitCamera` + `Fractal` (fold stack and `BaseShape`) + `Lighting` + `Material` + `Lens` + `Post`. Each part has `clamped()` and tolerant decoding. Also `Symmetry` (plane lists, not stored), `SceneFile` (versioned JSON, also in PNG/HEIC XMP), `PresetLibrary`, `FinalRenderSettings`. | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` (pipelines, `encodeSample`, `encodePresent`, offscreen helpers for tests), `ViewportRenderer` (the window's delegate: restart, preview vs refine, denoisers, HDR), `Denoiser` + `GuideImages` (MetalFX, step 6), `FinalRender` + `FinalImage` (tiled renders and file formats, step 10), `Renderer+FocusProbe` (double-click focus, step 8), `XUniforms+X` (model → GPU structs). | Reads a scene snapshot each frame; never writes the scene. Writes only `RenderProgress` and a final render's progress. |
| UI | `Foldscape/UI/` | `AppState` (live scene, viewing choices, current file, presets, undo, the final render under way), `ViewportView` (mouse), `Inspector` + `Inspector+*` (one file per section), menus (`FileMenu`, `PresetsMenu`), `DebugViewKey`, final-render dialog and strip. | Only `MetalViewport` touches the renderer (it hands `AppState` a closure that makes a `FinalRender`). |

Viewing choices (debug view, sample target, Denoise, HDR highlights) live in `AppState`: not saved, not undone.

## Shaders (`Foldscape/Shaders/`)

Every struct shared by Swift and Metal is defined once in `SharedTypes.h` (Swift sees it through the
bridging header). **Only `DistanceEstimate.h` knows the formula**: `distanceEstimate()`, `colourSources()`
(trap value and palette weights for colour), `baseShapeDistance()`, `boundingRadius()`. Everything else
passes `FractalUniforms` through unopened.

| File | Holds |
|---|---|
| `Render.metal` | main kernel `renderSample`: camera ray → path tracer or debug view → accumulate (+ guide images, focus probe) |
| `CameraRay.h` | pinhole / thin-lens rays, subpixel and lens offsets |
| `Marcher.h` | bounding ball, sphere tracing, normals (camera, bounce and shadow rays) |
| `PathTracer.h` | sky, sun cone (next event estimation), cosine bounces, surface colour |
| `Guides.h`, `DebugViews.h`, `Random.h` | denoiser guides; Normals/Steps/Depth/Distance views; PCG random numbers (no clock) |
| `Present.metal` | sum ÷ samples, denoised blend, post stack (Shaded only), HDR stretch, output format |

**Function constants** (baked in at compile time, indices in `SharedTypes.h`): iteration count, plane
count, folds repeat (step 11a) and extended stack (base shapes other than the plain box, rotation step,
Fold twice; step 11b). Each needed a measured speed reason (rule in `CLAUDE.md`). One pipeline per
combination: launch builds the 126 plain ones in the background; any other combination builds its 21
iteration counts on first use. Everything else (planes, transforms, base shape, bounces, …) is a uniform.

## One frame

```
ViewportRenderer.draw (about 60 times a second)
  1. snapshot scene + viewing choices; compare with last frame
       only the look (post, HDR headroom) changed → re-present, no restart       (step 9)
       anything else changed → restart in preview: ½ resolution, denoised       (steps 5, 6)
       still for 0.15 s → restart in refine: full resolution, accumulate to the sample target
  2. Renderer.encodeSample: pick the pipeline, fill Frame/Camera/Fractal/Lighting/Material uniforms,
     one GPU thread per pixel:
       renderSample: ray (lens if any) → march inside the bounding ball → radiance() or debug view
                     → add to the float accumulation (guide images when the denoiser needs them)
  3. Denoiser (Shaded, Denoise on): preview 2× upscale; refine 1×, faded out by 128 samples
  4. Renderer.encodePresent: sum ÷ samples → blend → post stack → drawable (16-bit float, linear)
```

Tests use the same encode calls offscreen (`renderAccumulation`, `renderOffscreen`), a fixed sample
count, no denoiser. A final render (File → Render Final Image…) runs the same kernel tile by tile on a
frozen scene, pausing while the window previews (step 10).

## Files, presets, undo

- `SceneFile` JSON: format, version (1), scene. Everything read is clamped; missing fields keep their
  defaults, so new settings need no version bump. Open also reads Foldscape PNG/HEIC.
- Presets are scene files: built-in `Foldscape/Presets/*.preset.json`, the user's in
  `~/Library/Application Support/Foldscape/Presets/`. Loading one is one undo step (`AppState.load`).
- Undo (`AppState`, the window's `UndoManager`) covers everything but the camera. Edits go through
  `setFractal` / `setLighting` / `setMaterial` / `setLens` / `setPost`; one step = one drag, typed value,
  click, Reset, preset or Open.

## Project setup

- `Foldscape.xcodeproj` uses synchronized folders: files under `Foldscape/` or `FoldscapeTests/` build
  automatically. Targets: the app (macOS 26+) and `FoldscapeTests` (Swift Testing, hosted in the app for the GPU).
- Tests never touch the source folder (macOS guards ~/Documents); output goes to the temp folder.
- `xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`
