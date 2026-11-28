# Glossary

Terms in the order they appear in the build. One or two lines each.

- **KIFS** — kaleidoscopic iterated function system. A fractal made by repeatedly folding (mirroring),
  rotating and scaling a point. See `math.md`.
- **Fold** — mirroring a point across a plane if it is on the wrong side. `abs(p.x)` is a fold.
- **Metal** — Apple's API for programming the GPU.
- **Shader** — a small program that runs on the GPU, written in the Metal Shading Language (a dialect of C++).
- **Compute kernel** — a shader that runs once per item of a grid (here, once per pixel) and writes
  results wherever it likes. Our whole renderer is compute kernels.
- **MTKView** — AppKit's ready-made view that Metal draws into. It runs the render loop and calls the
  renderer once per frame.
- **Drawable** — the texture MTKView hands out each frame. Whatever is written into it appears in the window.
- **Pixels vs points** — macOS lays windows out in points; a Retina screen has 2 pixels per point.
  The renderer always works in pixels.
- **Command queue / command buffer** — how the CPU sends work to the GPU: fill a command buffer,
  commit it to the queue, and the GPU runs it soon after.
- **Pipeline (state)** — a compiled shader ready to run. Built once at start-up, because it is expensive.
- **Uniforms** — values that are the same for every pixel in a frame, such as resolution and time.
- **Bridging header** — a C header that makes C declarations visible to Swift. Ours only includes `SharedTypes.h`.
- **Synchronized folder** — an Xcode project folder that mirrors the disk: files added on disk are built
  automatically.
- **Function constant** — a value fixed when a Metal pipeline is built, so the compiler can optimise it
  away. Used from step 3 for things like the iteration count.
