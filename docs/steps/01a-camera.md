# Step 1a — Orbit camera

Since then: the readout was replaced by the inspector (step 3), the grid sky by the soft sky (step 2).
The controls below are unchanged.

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
- **Renderer pulls a snapshot.** `MetalViewport` gives the renderer a closure returning a copy of the
  state (now the whole `state.scene`). `CameraUniforms(_:lens:aspect:)` converts Double → float at the last moment.
- **One window.** File → New Window is removed because every window would share the one `AppState`.
  Closing the window quits the app (`AppDelegate.applicationShouldTerminateAfterLastWindowClosed`).

## Try in the app

- Drag: yaw and pitch change in the inspector's Camera section; pitch stops at ±89°.
- Shift-drag or right-drag: the target changes. Option-scroll: the field of view.
- ⌘0: back to the default view.

## Gotchas met

- A model helper extension needs `nonisolated` too, or calling it from the model fails to compile.
- When launched by background computer-use, the window sometimes isn't there on the first
  `open_application`; calling it again brings it up. (An earlier "a `Window` scene opens no window" conclusion
  was probably this, not a real problem.)
