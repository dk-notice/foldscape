# Step 1a — Orbit camera

## What was built

An orbit camera in the model, mouse and trackpad controls, and a debug sky that shows which way
the camera points. A readout in the top-left corner shows live camera values.

| Input | Does |
|---|---|
| drag | orbit around the target |
| right-drag or Shift-drag | pan (camera and target slide together) |
| scroll, or pinch | dolly closer / further |
| Option-scroll | change the field of view |
| View → Reset Camera (⌘0) | back to the default view |

The formulas (orbit position, camera axes, per-pixel ray, pixel angle) are in `docs/math.md`, "The camera".

## Key decisions

- **`OrbitCamera` stores target, distance, yaw, pitch, field of view; `position` is derived.** The camera
  can't drift off its orbit, and pitch is clamped to ±89° so the view never flips. Angles are degrees
  (readable in saved files). Right-handed, +y up; yaw 0 / pitch 0 sits on +z looking at −z.
- **Model is `nonisolated`.** The project defaults to main-actor isolation; plain data must not be.
- **Dolly and field of view multiply, never add.** `exp(-scroll × speed)` gives a factor, so every tick feels
  the same near or far and scrolling back returns exactly. Minimum distance 1e-6 for close fractal work.
- **Pan is in fractions of the screen height** times the visible height at the target, so the scene tracks
  the cursor at any distance or field of view.
- **Drags are measured from cursor positions, not `NSEvent.deltaX/Y`.** Synthesized events (remote control,
  automated checks) leave the deltas at zero.
- **Renderer pulls a snapshot.** `MetalViewport` gives the renderer a closure returning `state.camera`
  (a struct copy). `CameraUniforms(_:)` converts Double → float at the last moment.
- **Debug sky** (`sky()` in `Render.metal`): blue up, brown down, gold horizon, grid every 15° elevation /
  30° azimuth, sun towards (0.6, 0.45, −0.65). Only the ray direction matters, so dolly and pan don't
  change it; the readout covers those.
- **One window.** File → New Window is removed because every window would share the one `AppState`.
  Closing the window quits the app (`AppDelegate.applicationShouldTerminateAfterLastWindowClosed`).

## Try in the app

- Drag: the horizon and grid turn and tilt; yaw/pitch change in the readout.
- Drag down to look up past the horizon; it stops at ±89°.
- Scroll: distance changes, picture doesn't. Option-scroll: the grid zooms.
- Shift-drag or right-drag: target changes in the readout.
- To find the sun: yaw ≈ −43°, pitch ≈ −27° puts it dead centre (a quick check that ray generation is right).

## Gotchas met

- A model helper extension needs `nonisolated` too, or calling it from the model fails to compile.
- When launched by background computer-use, the window sometimes isn't there on the first
  `open_application`; calling it again brings it up. (An earlier "a `Window` scene opens no window" conclusion
  was probably this, not a real problem.)
