# Step 8 — Lens

## What was built

- **8a, thin-lens depth of field.** `Lens` in the model (aperture, focus), saved and undoable.
  Camera rays moved to `Shaders/CameraRay.h`; with a lens each ray starts at a random point on
  the lens and aims at where the pinhole ray meets the focus plane (`docs/math.md`, "Depth of
  field"). Inspector Lens section: Aperture (%), Focus (×), Focus distance readout, Reset.
- **8b, double-click to focus.** The second press of a double-click measures the surface under the
  cursor and sets Focus (one undo step, "Focus"). Sky or camera inside: nothing happens.
- **8c, review fixes and docs.**

## Key decisions

- **Relative settings** (owner agreed): focus is a multiple of the camera's distance to the orbit
  target, aperture a fraction of the focus distance. The same settings give the same blur at any
  zoom; focus 1 keeps the target sharp while orbiting, panning and dollying. Trade-off: after
  double-clicking a detail in front of the target, dollying moves the focus plane off it.
- **Lens is in the scene, the camera isn't undoable.** The lens stores no position, so they don't
  tangle: undo restores the lens and leaves the camera where it is.
- **Aperture 0 is exactly the old picture**: no lens random numbers are drawn, so the path tracer's
  stream is unchanged. Reference images untouched.
- **The shaded view takes a lens sample from sample 0** (debug views never do). First tried
  centre-first, like the pixel: the still denoiser's guide images (written by sample 0) were then
  sharp where the colour was blurred, and it re-sharpened the picture until the raw average took
  over at ~100 samples. With lens-sampled guides the blur holds from the first frame (grainy at 1
  sample, close to clean at 8). The preview already wrote guides per frame from its own lens ray
  and kept the blur while orbiting.
- **Focus probe reuses the main kernel**: one pixel of an internal `DebugViewFocusProbe` mode,
  through a camera turned onto the clicked ray, whose one pixel spans the window's pixel angle.
  No extra pipelines (still 126), same marcher, 32-bit result, asynchronous. Not in the View menu.
  The distance is converted to "ahead along forward", since the focus plane is perpendicular to it.
- **No function constant.** Per full-size sample (2304×1800, default scene): pinhole 44 ms (step 7:
  44.6), aperture 3 % 50 ms. The extra is incoherent rays through the blur, not the lens maths.
- **Slider 0–2 %**: 2 % already turns most of the default view into soft patches. The box takes
  up to 50 %.

## Tests

- `LensTests`: lens rays of a pixel meet on the focus plane (GPU kernel `CameraRayCheck.metal`);
  aperture 0 ignores focus bit-for-bit; a wide aperture repeats exactly; debug views ignore the
  lens; the first shaded sample uses it.
- `SurfaceProbeTests` (`FocusProbeTests` until step 22a): clicks on a plain box face measure the known depth; sky gives nothing; the
  lens doesn't change the measurement.
- Lens in `SceneModelTests.edited`, file defaults and clamping in `SceneFileTests`, lens undo in
  `UndoTests`, `CameraUniforms` layout (96 bytes) in `SharedTypesTests`.

## Gotchas

- Claude couldn't screenshot the app this step (permission declined); the look and the denoiser
  were checked with offscreen renders through the same renderer and `Denoiser`, and the owner
  checked double-click focus in the app.
- The denoised still with a wide aperture keeps some grain for the first samples: the guides are
  one lens sample. Averaging them is parked in `docs/ideas.md`.
- Loading a preset or older file resets the lens to a pinhole (it's part of the scene).

## Try in the app

- Lens → Aperture 1 %, drag Focus from 0.3 to 1.5: the sharp band moves through the shape.
- Double-click a near bump, then a far one; Edit → Undo steps back one focus at a time.
- Orbit with Denoise on: the blur holds while moving.
- Aperture 0: the picture is exactly step 7's.
