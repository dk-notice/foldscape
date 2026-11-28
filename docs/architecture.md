# Architecture

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain data. Now: `OrbitCamera`, `Fractal` (iteration count). Later: materials, lights, lens, post. | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object. `Renderer` turns one snapshot into one image (into the window, or offscreen); it caches one pipeline per iteration count. `ViewportRenderer` is the window's `MTKViewDelegate`. | Reads a model snapshot each frame. Never writes back. |
| UI | `Foldscape/UI/` | `AppState` (the live model plus the chosen debug view), the viewport and its mouse controls (`ViewportView`), overlays (`CameraReadout`, `DebugViewKey`), menus (View, Fractal). | Only `MetalViewport` touches the renderer. |

Shaders live in `Foldscape/Shaders/`. Every struct shared by Swift and Metal is defined once in
`SharedTypes.h`. Swift sees it through `Foldscape-Bridging-Header.h`, and Metal `#include`s it directly.
`DistanceEstimate.h` holds the formula and nothing else: `distanceEstimate()`, `orbitTrap()` (for colour),
`boundingRadius`, and the `iterations` function constant. `Render.metal` holds the kernel and every
formula-independent stage.

**Function constants** (values baked in when a pipeline compiles) have their indices in `SharedTypes.h`
(`FunctionConstant`). Today there is one: the iteration count. `Renderer` builds a pipeline the first
time a count is drawn and keeps it.

## Data flow

```
mouse/trackpad → ViewportView → edits AppState.camera (an OrbitCamera, Double)
                                       │
SwiftUI overlays (CameraReadout) ◄─────┤ observe and redraw
                                       │
ViewportRenderer.draw ── cameraSnapshot() ──┘ copies once per frame, never writes back
                       ├─ fractalSnapshot()     (Fractal menu ⌘[ ⌘] sets AppState.fractal.iterations)
                       └─ debugViewSnapshot()   (View menu ⌘1–⌘5 sets AppState.debugView)
```

## One frame

```
MTKView (about 60 times a second)
  └─ ViewportRenderer.draw(in:)
       1. take the window's next drawable (a texture, sized in pixels)
       2. Renderer.encodeFrame: pick the pipeline for the iteration count, fill FrameUniforms
          (resolution, time, debug view) and CameraUniforms (float copy of the camera),
          encode renderFrame: one GPU thread per pixel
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
- Build and test from the terminal:
  `xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`
