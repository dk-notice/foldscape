# Architecture

One page: the layers, the shader files, what happens in one frame. Per-feature detail is in
`docs/steps/` (named below), maths in `docs/math.md`.

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain `Codable` data: `SceneModel` = `OrbitCamera` + `Fractal` (fold stack, `BaseShape`, and a `ShapeMorph` when Keep Mix left one) + `Lighting` + `Material` + `Lens` + `Post`. Each part has `clamped()` and tolerant decoding. Also `Mixer` (the A↔B crossfader, step 12a) and `Blend` (blending two settings into one), `Symmetry` (plane lists, not stored), `SceneFile` (versioned JSON: scene + mixer; PNG/HEIC XMP holds just the scene), `PresetLibrary`, `FinalRenderSettings`. | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` (pipelines, `encodeSample`, `encodePresent`, offscreen helpers for tests), `ViewportRenderer` (the window's delegate: restart, preview vs refine, denoisers, HDR), `Denoiser` + `GuideImages` (MetalFX, step 6), `FinalRender` + `FinalImage` (tiled renders and file formats, step 10), `Renderer+FocusProbe` (double-click focus, step 8), `XUniforms+X` (model → GPU structs). | Reads a scene snapshot each frame; never writes the scene. Writes only `RenderProgress` and a final render's progress. |
| UI | `Foldscape/UI/` | `AppState` (live scene = mixer end A, the mixer, `shownScene` = A blended towards B, viewing choices, current file, presets, undo, the final render under way), `AppState+Files` (open, save, Open Recent, unsaved changes and "Save changes?"), `ContentView` (picture, mixer strip, inspector, toolbar of viewing choices), `ViewportView` (mouse), `Inspector` (tabs Shape / Look / Camera, `InspectorTab`) + `Inspector+*` (one file per section, each an `InspectorSection`, rows styled by `InspectorRow`), `MixerStrip` + `MixLabel` (the mixer under the picture), `DocumentWindow` (the window's unsaved dot and file icon; `CloseGuard` turns a close into Quit), menus (`FileMenu`, `PresetsMenu`, Mixer and View in `FoldscapeApp`), `DebugViewKey`, final-render dialog and strip. | Only `MetalViewport` creates renderer objects: it feeds `ViewportRenderer` snapshots each frame and hands out two closures, one that makes a `FinalRender` (to `AppState`, which then holds and drives it) and the focus probe (to `ViewportView`). |

Viewing choices (debug view, sample target, Denoise, HDR highlights, inspector tab, mixer strip shown) live in
`AppState`: not saved, not undone. The tab, the strip and which inspector sections are open are remembered
across launches in UserDefaults.

**One window** (`WindowGroup`, no New Window). Closing it quits; quitting asks first when work would be lost
(`AppDelegate.applicationShouldTerminate`). Files opened from Finder reach `AppDelegate.application(_:open:)`
and load into that window (step 12c explains the `handlesExternalEvents` setting that keeps it to one).

**The renderer never sees the mixer.** `AppState.shownScene` blends end A with B on the CPU (`Mixer.applied`,
rules in `Model/Blend.swift`) into one ordinary `SceneModel`; the window, final renders and the focus probe
get that. With the mixer at A (or B empty) it is A itself, untouched. Different base shapes come out as
a `Fractal` carrying a `ShapeMorph` (step 12b): the renderer just draws it, two shapes' distances blended.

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
Fold twice, a shape morph; step 11b). Each needed a measured speed reason (rule in `CLAUDE.md`). One pipeline per
combination: launch builds the 126 plain ones in the background; any other combination builds its 21
iteration counts on first use. Everything else (planes, transforms, base shape, bounces, …) is a uniform.

## One frame

```
ViewportRenderer.draw (about 60 times a second)
  1. snapshot the shown scene (A blended towards B) + viewing choices; compare with last frame
       only the look (post, HDR headroom) changed → no restart: the next frame     (step 9)
                                                    uses it, or presentAgain once finished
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

- `SceneFile` JSON in a `.foldscape` file (type `local.foldscape.scene`, declared in `Foldscape-Info.plist`;
  older `.json` scenes still open): format, version (1), scene, and `mixer` beside it when in use (not written when empty).
  Everything read is clamped; missing fields keep their defaults, so new settings need no version bump; a
  damaged mixer is dropped. Open also reads Foldscape PNG/HEIC (one scene: it replaces A and keeps B).
- Presets are single scenes: built-in `Foldscape/Presets/*.preset.json`, the user's in
  `~/Library/Application Support/Foldscape/Presets/`. Loading one replaces end A and keeps B, as one undo
  step (`AppState.load`); Save as Preset saves the picture on screen.
- Undo (`AppState`, the window's `UndoManager`) covers everything but the camera, mixer included. Edits go
  through `setFractal` / `setLighting` / `setMaterial` / `setLens` / `setPost` / `setMixer` (and `keepMix`,
  `swapMixerEnds`); one step = one drag, typed value, click, Reset, preset or Open.
- Unsaved changes (`AppState+Files.hasUnsavedChanges`): the scene (camera included) or mixer differs from
  what was last opened or saved. It drives the window's dot and "Save changes?" before Open, close and Quit.

Checklists for adding a scene part or a function constant, and how to test, time and check on
screen: `docs/howto.md`. Project setup and the test command: `CLAUDE.md`.
