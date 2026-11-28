# Architecture

## Three layers

| Layer | Folder | Owns | Talks to |
|---|---|---|---|
| Model | `Foldscape/Model/` | The scene as plain data: camera, fractal, materials, lights, lens, post. *Empty until step 1.* | Nothing. No Metal, no SwiftUI. |
| Renderer | `Foldscape/Renderer/` | Every Metal object: device, command queue, pipelines, textures. | Reads a model snapshot each frame. Never writes back. |
| UI | `Foldscape/UI/` | SwiftUI views that edit the model. | Only `MetalViewport` touches the renderer. |

Shaders live in `Foldscape/Shaders/`. Every struct shared by Swift and Metal is defined once in
`SharedTypes.h`. Swift sees it through `Foldscape-Bridging-Header.h`, and Metal `#include`s it directly.

## One frame

```
MTKView (about 60 times a second)
  └─ Renderer.draw(in:)
       1. take the window's next drawable (a texture, sized in pixels)
       2. fill FrameUniforms: resolution, time
       3. encode the compute kernel: one GPU thread per pixel
       4. present the drawable, commit
GPU
  └─ drawGradient: pixel → uv (0…1) → colour → write into the drawable
```

Step 1 swaps `drawGradient` for the ray-marcher and adds the camera to `FrameUniforms`, but the
shape of the frame stays the same.

## Project setup

- `Foldscape.xcodeproj` uses *synchronized folders*: any file inside `Foldscape/` or `FoldscapeTests/`
  is in the build automatically. Adding a file never changes the project file.
- Targets: `Foldscape` (the app, macOS 26+) and `FoldscapeTests` (Swift Testing, hosted in the app so
  tests can use the GPU).
- Build and test from the terminal:
  `xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`
