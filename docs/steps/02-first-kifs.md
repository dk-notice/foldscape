# Step 2 — First KIFS

## What was built

- **2a, the formula.** `distanceEstimate()` is the Menger-style KIFS from
  `reference/shadertoy/kifs_preview.glsl` (abs + 3 diagonal folds, two small rotations, scale 2 about
  (1, 1.08, 0.94), box at the end), without the reference's drift over time. Iteration count is a
  Metal function constant; `Renderer` caches one pipeline per count. A temporary **Fractal** menu steps
  it (⌘[ / ⌘], 0–20, default 11) until the step 3 inspector; the readout shows it. Default camera
  (and ⌘0) is the reference's opening view: distance 2.3, yaw −126°, pitch 24°, 42° field of view.
- **2b, the look (Shaded view).** The reference's lighting, ported: low warm sun, cool sky fill, warm
  ground bounce, soft gradient sky (replacing the 1a grid sky), soft shadows, ambient occlusion,
  sandstone colour varied by the orbit trap, fixed ACES tone map. Not ported yet: haze, warm grade,
  vignette, grain (step 9, post stack).
- **2c, reference images.** `Renderer.renderOffscreen` draws into a texture in memory.
  `FoldscapeTests/ReferenceImageTests.swift` renders Normals and Shaded at 400×300 with a fixed camera
  and compares them with `FoldscapeTests/ReferenceImages/kifs-normals.png` and `kifs-shaded.png`.

## Key decisions

- **Menger sponge first, as a known answer.** 2a first rendered the textbook sponge (Knighty's folding
  version), which has a known correct look: at 1 iteration a cube with a square tunnel through each
  face. It passed in every debug view, even from inside its central hole, then the formula was swapped.
  If a formula ever looks wrong, temporarily swapping the sponge back in separates formula bugs from
  marcher bugs.
- **Marcher unchanged.** ⌘3 never showed "ran out of steps" (green) for either shape, far out or against
  the surface, so the reference's 0.9 step factor wasn't needed.
- **Bounding radius 1.8, measured.** Sampling showed the shape reaches ~1.74 at any iteration count, and
  the estimate on the 1.8 ball is at least 0.057, so no ray starts inside.
- **`orbitTrap()` beside `distanceEstimate()`.** Both call one `iterate()` loop; `distanceEstimate()`
  discards the trap and the compiler drops its arithmetic. The trap is evaluated once per hit pixel.
- **AO and trap colour were added after a look without them.** A flat colour without occlusion looked
  washed out front-lit and dull grey backlit, nothing like the target.
- **Scale-free shading.** The shadow ray's start and minimum step are a pixel's width at the hit, and the
  AO sample spacing is proportional to the camera's distance (the reference's spacing at distance 2.3),
  so shadows and crevices look the same at any zoom.
- **Renderer split.** `Renderer` turns a snapshot into an image anywhere; `ViewportRenderer` is the
  window's delegate. The tests use the same `encodeFrame`, so they test what the window shows.
- **Two reference images.** Normals depends only on formula + marcher, so it should rarely change until
  step 4. Shaded will need re-approving when the look changes (steps 5, 7, 9).
- **Tolerance:** mean pixel difference ≤ 0.25 of 255 and ≤ 0.1% of pixels differing by more than 8.
  A repeat render on the same Mac is identical. Going from 11 to 10 iterations gave 0.6–0.8 and
  0.3–1% and fails clearly.

## Reference-image tests

- On failure the render and a difference image (8× amplified) go to `FoldscapeReferenceImages/` in
  the system temp folder (`$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages`).
- To approve a new look: look at `<name>-actual.png` there, copy it over
  `FoldscapeTests/ReferenceImages/<name>.png`, run the tests again, and commit the PNG.
- The tests read the copies Xcode puts in the test bundle and never touch the source folder:
  it is in ~/Documents, and macOS asks for folder access again after every build (each build
  is signed afresh). Changed in step 3.

## Try in the app

- ⌘[ repeatedly down to 0 (a plain box), then ⌘] back up: detail appears level by level.
- Orbit with the sun behind you (yaw about 126°): bright, front-lit sandstone. The default view is
  side-backlit, so much of it is in shade.
- ⌘5 (Distance Estimate): evenly spaced contours outside. Inside reads solid white: this formula only
  knows the inside depth to within its finest detail, so everything inside is "practically on the surface".

## Known limits

- The default view is quite dark: the sun is low (19°) and the surface is bumpy at every scale, so much of
  it shades itself. Same algorithm and sun as the reference.
- The first visit to a new iteration count pauses briefly while its pipeline compiles.
- Never compared side by side with the Shadertoy output; the lighting code is a direct port.
