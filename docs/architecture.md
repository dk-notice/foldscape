# Architecture

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain data. Now: `OrbitCamera`. Later: fractal, materials, lights, lens, post. | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object: device, command queue, pipelines, textures. | Reads a model snapshot each frame. Never writes back. |
| UI | `Foldscape/UI/` | `AppState` (the live model plus the chosen debug view), the viewport and its mouse controls (`ViewportView`), overlays (`CameraReadout`, `DebugViewKey`), menus. | Only `MetalViewport` touches the renderer. |

Shaders live in `Foldscape/Shaders/`. Every struct shared by Swift and Metal is defined once in
`SharedTypes.h`. Swift sees it through `Foldscape-Bridging-Header.h`, and Metal `#include`s it directly.
`DistanceEstimate.h` holds the formula (`distanceEstimate()` and `boundingRadius`) and nothing else;
`Render.metal` holds the kernel and every formula-independent stage.

## Data flow

```
mouse/trackpad → ViewportView → edits AppState.camera (an OrbitCamera, Double)
                                       │
SwiftUI overlays (CameraReadout) ◄─────┤ observe and redraw
                                       │
Renderer.draw ── cameraSnapshot() ─────┘ copies it once per frame, never writes back
               └─ debugViewSnapshot()     (View menu ⌘1–⌘5 sets AppState.debugView)
```

## One frame

```
MTKView (about 60 times a second)
  └─ Renderer.draw(in:)
       1. take the window's next drawable (a texture, sized in pixels)
       2. fill FrameUniforms (resolution, time, debug view) and CameraUniforms (float copy of the camera)
       3. encode renderFrame: one GPU thread per pixel
       4. present the drawable, commit
GPU (Render.metal)
  └─ renderFrame:
       generateRay        camera position + direction through this pixel
       (distance-estimate view: distanceView on a plane through the target, no march)
       march              clip to the bounding ball, then sphere-trace distanceEstimate();
                          returns t, steps and why it stopped (MarchEnd)
       colour, by FrameUniforms.debugView:
         shaded           shadeOrSky: sky on a miss, sun + sky fill on a hit, dark red if inside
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
