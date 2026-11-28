# Step 0 — Skeleton

## What was built

A macOS window that a Metal compute kernel fills with a gradient: red increases left to right, green
increases top to bottom, and blue pulses slowly. Resizing keeps the gradient filling the window exactly.
Plus the Xcode project, a test target, and the folder layout for the three layers.

## Key decisions

- **macOS 26 minimum.** Every Apple Silicon Mac can run it. Classic Metal API, not Metal 4.
- **Hand-made Xcode project with synchronized folders.** Adding a file never touches the project file, and
  no generator tool is needed.
- **Swift Testing, hosted in the app,** so later tests (reference images, furnace) can use the GPU.
- **Compute kernel writing straight into the drawable** (`framebufferOnly = false`). Every later renderer
  stage follows this pattern; there is no vertex/fragment pipeline.
- **The renderer works in pixels, not points,** reading the drawable's size each frame. That's what keeps it
  sharp on Retina and correct after a resize.
- **First shared struct:** `FrameUniforms` in `SharedTypes.h`, with a test that pins its memory layout so
  Swift and Metal can't drift apart.

## Try in the app

Run it (open `Foldscape.xcodeproj`, press ⌘R) and resize the window. The gradient should always fill it
with no stretching or black bars.

## Gotchas met

- Xcode 26 and later need the Metal compiler downloaded separately:
  `xcodebuild -downloadComponent MetalToolchain`.
- `xcode-select` must point at Xcode, not the standalone Command Line Tools.
