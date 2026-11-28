# Step 0 — Skeleton

## What was built

A macOS window that a Metal compute kernel fills with a gradient: red increases left to right, green
increases top to bottom, and blue pulses slowly. Resizing the window keeps the gradient filling it exactly.

## How it works

SwiftUI can't host Metal directly, so `MetalViewport` wraps an `MTKView`. The view calls
`Renderer.draw(in:)` every frame. The renderer fills `FrameUniforms` with the drawable's size in pixels
and the elapsed time, then runs `drawGradient` with one GPU thread per pixel. Each thread turns its
pixel position into `uv` (0 to 1 across the image), so the gradient fits any window size.

## Read in this order

1. `Foldscape/Shaders/SharedTypes.h` — the one struct both sides share.
2. `Foldscape/Shaders/Gradient.metal` — what each pixel computes.
3. `Foldscape/Renderer/Renderer.swift` — start-up in `init`, then the per-frame `draw(in:)`.
4. `Foldscape/UI/MetalViewport.swift` — how the renderer is attached to the window.
5. `Foldscape/FoldscapeApp.swift`, `Foldscape/UI/ContentView.swift` — the window itself.
6. `FoldscapeTests/SharedTypesTests.swift` — why the struct layout is tested.

## Try changing

- In `Gradient.metal`, swap `uv.x` and `uv.y`. The gradient rotates.
- Change `sin(frame.time)` to `sin(frame.time * 5.0)`. It pulses faster.
- Make the colour `float4(uv.x, uv.x, uv.x, 1.0)` for a grey ramp. Resize the window and notice it stays smooth.
- Add a field to `FrameUniforms` before `time` and run the tests. The layout test fails, which is its job.

## Gotchas met

- Xcode 26 and later need the Metal compiler downloaded separately:
  `xcodebuild -downloadComponent MetalToolchain`.
- `framebufferOnly = false` is required, otherwise a compute kernel can't write to the drawable.
