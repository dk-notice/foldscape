# Step 24b — Ground in the scene

The second half of step 24. 24a put a ground into the shader (`docs/steps/24a-ground-renderer.md`);
24b makes it a scene part the owner edits in the Light tab, saved, undone and blended.

## What was built

- `Model/Ground.swift`: `isShown` (off by default), `height` (world y, ±20), `colour` (linear
  reflectance, clamped 0–1, mid grey 0.25 by default: the sheet's "Matte grey"), `shape`
  (endless or disc), `radius` (0.1–50, default 3), and a hidden `amount` (below). In `SceneModel`,
  saved; older files have no ground. In `AppState.Undoable` and `Mixer.Channel` (with the light).
- `Renderer/GroundUniforms+Ground.swift`: the GPU copy, built in `Renderer.encodeSample` from the
  scene. A disc is centred under `placement.position`, so it moves with the fractal. The test-only
  `ground:` parameter of 24a is gone; tests and the sheet set `scene.ground`.
- Light tab, **Ground** section under Sky (`UI/Inspector+Ground.swift`): Show ground; then Height
  with a **Touch Shape** button, Color, Endless / Disc, Radius (disc only). Reset puts color,
  shape and radius back and keeps whether it shows and its height.
- **Show ground and Touch Shape** (`UI/AppState+Ground.swift`) measure the shape's lowest point
  (`Renderer.lowestPoint`, in `Renderer+CameraProbes`) on the picture shown and set the height
  there, one undo step when the answer arrives (a few ms). Three probe pictures looking straight up:
  12° from 60 × size below (backing off if the shape fills it), then 30° from 2 × size and 12° from
  0.25 × size under the lowest point so far. Each pass's march stops up to half a pixel short of
  the surface, so the first alone left a gap of ~0.09 under a size-2 box; the last is good to ~0.001 × size.
  If the shape changes while measuring it measures again.
- **Blends** (`Ground.blend` in `Model/Blend.swift`): both ends shown, height, colour, radius
  straight, endless ↔ disc at halfway. One end only: that end's ground with `amount` = its share of
  the way. The shader (`Ground.h`, `groundDistance`) lets each ray pass with probability 1 − amount,
  camera, bounce and shadow rays alike, so the average shows it partly there, shadows included.
  The random number is drawn only when a ray meets a ground below 1, so every other picture keeps its
  random numbers and renders still repeat exactly.
- **Probes and debug views**: the focus probe (`Render.metal`) returns the ground when it is nearer
  than the shape, so double-click focus, ⌘-double-click and scrolling towards the pointer see it.
  Frame Shape, Get Out and the lowest point use `Renderer+CameraProbes.probe`, which switches the
  ground off: they measure the shape alone. Normals (green, facing up) and Depth views show it
  (`DebugViews.h`, `groundBeforeShape`); a dissolving ground counts there once half in. The Albedo
  view and the denoiser's guides already saw it through `radiance()`.

## Decisions and why

- **Telling the probes apart:** not a shader flag but the scene: the camera probes send a copy
  with `ground.isShown = false`. Nothing else changes, and the pointer probe needs no extra path.
- **`amount` is saved**, like a shape morph: Keep Mix part-way through a dissolve keeps the picture.
  Show ground (off, then on) makes it whole again.
- **Mixer B carries a ground**: the ground goes with the light (the Light tab), and the mixer's B
  holds shape, material and light. A preset or B without a ground dissolves A's out as the mix moves.
- The measured lowest point uses the picture shown (mixed or not), like Frame Shape, and sets the
  edited scene's height.

## Tests

- `GroundModelTests`: round trip, older files (ground off), clamping on load, blends (both, one
  end, neither), mixer and timeline carry it, uniforms (off when hidden or fully dissolved, disc
  centre under the placement).
- `GroundUndoTests`: Show ground measures and sets the height in one undo step; Touch Shape moves only
  the height (and keeps it when nothing is measured); showing again makes a half-dissolved ground whole.
- `GroundRenderTests`: lowest point of a lifted, enlarged box (−1.5) and of a box tilted 20° on an
  edge (−(cos 20° + sin 20°)), both within 0.003; the surface probe finds the ground, Frame Shape
  gives the same camera with or without it; Normals and Depth views show it; the furnace with a white
  box on a white ground (nothing brighter than the sky; mean ≥ 0.999, at most 0.1 % of pixels
  low: measured, ~10 of 19 200 lose one sample of 16 to the bounce limit in the corner between box
  and ground) and a white ground far below the box (exact: every pixel 0.999–1.0001); a half-dissolved ground
  averages 0.75 between its 0.5 and the sky's 1 and repeats exactly.
- `GroundTests` (24a) and the opt-in `GroundSheets` now set the ground through the model.
- Gallery and reference images unchanged (ground off changes no float).
- On screen: computer use was not available this session; the sheet was re-rendered through the
  model path (`TEST_RUNNER_GROUND_SHEETS=1 scripts/test.sh GroundSheets`) and matched 24a's. The
  Ground section's controls are left for the owner to check in the app.

## What to try in the app

Light tab → Ground → Show ground: the ground appears touching the fractal's lowest point and catches
its shadow. Change Height, Color, Disc and Radius; move the fractal (Move: Fractal, or Placement) and
press Touch Shape. Double-click the ground to focus on it. Put a preset in B and mix: the ground
dissolves out.

## Known limits

- A hidden half-dissolved ground (Keep Mix mid-dissolve) shows as ticked with no amount control;
  untick and tick Show ground to make it whole.
- ⌘-double-clicking the endless ground near the horizon makes a point far away the orbit centre
  (up to the target limit, 1e4); ⌘0 resets.
- Show ground and Touch Shape measure the picture shown; while mixing towards a different shape that
  is the mixed shape's lowest point, set into end A's ground.
- From 24a, still open: a bounce ray marches the fractal to its bounding ball even when the ground is
  nearer (a possible speed-up); the horizon is a hard line (step 25); a disc has a hard edge.
