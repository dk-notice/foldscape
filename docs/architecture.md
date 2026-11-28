# Architecture

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain data: `SceneModel` = `OrbitCamera` + `Fractal` (iterations, `FoldPlane`s, pre/post `FractalTransform`, scale, centre, shape size). Each part has a `clamped()` and tolerant decoding. Also the file format (`SceneFile`, versioned JSON) and `PresetLibrary` (built-in and user preset folders; Foundation file I/O only). Later: materials, lights, lens, post. | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` turns one `SceneModel` snapshot into one image (into the window, or offscreen); it caches one pipeline per (iteration count, plane count), 126 in all, and builds them in the background at launch, starting with the current plane count. `ViewportRenderer` is the window's `MTKViewDelegate`. | Reads a scene snapshot each frame. Never writes back. |
| UI | `Foldscape/UI/` | `AppState` (the live scene, the debug view, the current file, the preset lists, fractal undo), the viewport and its mouse controls (`ViewportView`), the `Inspector` panel (`Inspector+FoldPlanes`, `Inspector+Transforms`, `SliderRow`, `NumberField`), the debug key overlay, the View, File (`FileMenu`) and Presets (`PresetsMenu`) menus. | Only `MetalViewport` touches the renderer. |

Shaders live in `Foldscape/Shaders/`. Every struct shared by Swift and Metal is defined once in
`SharedTypes.h`. Swift sees it through `Foldscape-Bridging-Header.h`, and Metal `#include`s it directly.
`DistanceEstimate.h` holds the formula and nothing else: `distanceEstimate()`, `orbitTrap()` (for colour),
`boundingRadius()`, and the `iterations` and `foldPlaneCount` function constants. Every other shader function only passes the
`FractalUniforms` struct through. `Render.metal` holds the kernel and every formula-independent stage.

**Function constants** (values baked in when a pipeline compiles) have their indices in `SharedTypes.h`
(`FunctionConstant`). There are two: the iteration count and the fold-plane count. Fractal values that
don't change a loop (plane normals, transforms as matrices, scale, centre, shape size) are plain uniforms
(`FractalUniforms`), so editing them is instant. Adding a third constant multiplies the pipelines, so it
needs a measured speed reason (rule in `CLAUDE.md`).

## Files and presets

- File → Open… / Save / Save As… (`FileMenu`) read and write `SceneFile` JSON: format name, version, scene.
  Everything read is clamped. Missing fields keep defaults, so later steps can add settings without a
  version bump.
- Presets are scene files: built-in in `Foldscape/Presets/*.preset.json` (shipped in the app), the
  user's in `~/Library/Application Support/Foldscape/Presets/`.
- Loading a file or preset goes through `AppState.load`: one undo step that restores the shape and the
  current file (the camera isn't undone).

## Undo

- Covers the fractal only. The camera is where you look, not part of the shape; Reset Camera (⌘0) is
  the way home.
- Lives in `AppState`, on the window's `UndoManager`. All fractal edits go through `setFractal`.
- One step = one slider drag (`beginFractalDrag`/`endFractalDrag`), one typed value (on Return or when
  the box loses focus), one stepper click, one Reset, one Add/Remove Plane, one Open or preset.

## Data flow

```
mouse/trackpad → ViewportView ─────────────┐ edits AppState.scene.camera (Double)
Inspector camera rows ─────────────────────┤
Inspector fractal rows → AppState.setFractal ┤ edits AppState.scene.fractal, registers undo
File / Presets menu → AppState.load ────────┤ replaces camera + fractal (clamped), sets the file
                                           │
SwiftUI views (Inspector, DebugViewKey) ◄──┤ observe and redraw
                                           │
ViewportRenderer.draw ── sceneSnapshot() ──┘ copies once per frame, never writes back
                       └─ debugViewSnapshot()  (View menu ⌘1–⌘5 sets AppState.debugView)
```

## One frame

```
MTKView (about 60 times a second)
  └─ ViewportRenderer.draw(in:)
       1. take the window's next drawable (a texture, sized in pixels)
       2. Renderer.encodeFrame: pick the pipeline for the iteration and plane counts, fill
          FrameUniforms (resolution, time, debug view), CameraUniforms (float copy of the camera)
          and FractalUniforms (plane normals, transforms as matrices, scale, centre, shape size),
          encode renderFrame:
          one GPU thread per pixel
       3. present the drawable, commit
Tests use Renderer.renderOffscreen instead: the same encodeFrame into a texture in memory.
GPU (Render.metal)
  └─ renderFrame:
       generateRay        camera position + direction through this pixel
       (distance-estimate view: distanceView on a plane through the target, no march)
       march              clip to the bounding ball, then sphere-trace distanceEstimate();
                          returns t, steps and why it stopped (MarchEnd)
       colour, by FrameUniforms.debugView:
         shaded           shadeOrSky: soft sky on a miss; on a hit, sandstone colour from orbitTrap,
                          sun with soft shadows (sunVisibility), sky fill and ground bounce dimmed by
                          ambientOcclusion; both tone mapped (fixed ACES); dark red if inside
         normals / steps / depth   normalsView, stepsView, depthView
       write the pixel    drawable is sRGB, so the GPU encodes linear → screen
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
