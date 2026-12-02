# Step 23c — Fractal placement (2026-12-01)

The finished fractal can be placed in the world as a whole: moved, turned about its middle and
resized, under a fixed sun and camera. Separate from the Fractal section's Center and the
transforms, which change the shape itself. Comes before the ground (24), so a shape can be tilted
and lifted onto it.

## What was built

- **Model:** `Placement` (`position`, `rotation` in degrees, `size`) in `SceneModel.placement`. Not
  inside `Fractal`, so the Fractal section's Reset and the shape edits leave it alone. Ranges:
  position ±5, turn ±180°, size ¼–4. Saved, clamped on load; a file without it stands at the origin,
  unturned, size 1 (exactly the old picture). Undo covers it (`AppState.Undoable`).
- **Rotation maths in the model:** `Rotation` (angles ↔ matrix ↔ quaternion; z, then y, then x, the
  transforms' convention). The renderer's own `rotationMatrix` moved there.
- **Blending:** position straight; the turn as one rotation the shortest way (`simd_slerp` on
  quaternions), not angle by angle, which could tumble through turns neither end has; size on a
  log scale (½ to 2 passes 1 halfway). Equal ends stay exactly as they are.
- **Renderer:** `Shaders/Placement.h` takes a world point into the fractal's own space,
  q = Rᵀ(p − position) / size, and multiplies the distance found there by size (a turn and a shift
  keep distances; a size stretches them). The marcher, normals, `onSurface`, the distance view and the
  colours all go through it; `DistanceEstimate.h` is untouched (the formula boundary holds). The
  bounding ball moves to the position with size × its radius. Colours are read in the fractal's own
  space, so they stay on the shape as it turns. `PlacementUniforms` sits at the end of
  `FractalUniforms` (1248; the struct grew to 1328 bytes). A uniform, not a function constant:
  unplaced, the identity matrix, origin and size 1 change no float, so every reference and gallery
  image is bit for bit as before.
- **Inspector:** Shape tab, a **Placement** section at the top (starts closed): Position x/y/z,
  Turn about x/y/z, Size (log slider), its own Reset.
- **Move: Fractal** (toolbar picker, after Camera and Light): a drag turns the fractal about its middle
  along the picture's directions (the near side follows the pointer); Shift-drag slides it across the
  picture at its own depth. Scrolling still moves the camera (moving the shape nearer looks the same as
  zooming), Option-drag still moves the picked light, right-drag still pans. One undo step per drag,
  "Move Fractal" (`AppState+PlacementMove`, unobserved while moving like the camera and lights).
- **Frame Shape (⌘9) and Get Out (⇧⌘0)** orbit the placed fractal's middle and scale their probe
  distances by its size (`Renderer+CameraProbes`, `OrbitCamera.backedOut(…around:)`); a placement
  change during their measuring drops the answer.
- Rides along: the Fractal section's "Centre" label is now "Center" (US spelling on screen).

## Cost

Offscreen, 1600×1000, 64 samples, best of 5, three alternating runs against `main` (M4 Max):
default scene 8.93 → 8.97 ms per sample (+0.5%, within noise); Megastructure 5.82 → 6.07 ms (+4%:
its distance estimate is cheaper, so the extra matrix multiply per estimate shows more). Not worth a
function constant, which would double the pipelines.

## Tests

- `PlacementTests` (12): angles survive the matrix (5 cases), straight up keeps the turn; a file
  without placement stands at the origin; bad values clamped; blending the short way round, one turn
  between two turns (70.5°, not the 62.8° angle-by-angle gives), size on a log scale, equal ends
  exact, the scene blend carries it; turning and sliding follow the pointer; a Fractal drag is one
  undo step.
- `PlacementPictureTests`: the depth view of a placed shape (shifted, turned about y, sized 1.6 and
  0.6) matches the unplaced shape seen from the camera taken back into the fractal's space (checked
  to fail with a wrong sign: mean difference 21.5 instead of under 0.5); unplaced uniforms are
  exactly the identity; the uniforms take world points into the fractal.
- `CameraProbeTests`: Frame Shape fits a moved, turned, doubled box and orbits its middle; Get Out
  backs out of it. `SharedTypesTests`: the new layout. All reference and gallery images unchanged.

Checked offscreen (a throwaway sheet: unplaced, turned, slid, size 0.6; the shape turns and moves
under the same sun with its colors on it). Checked on screen (background control): Move: Fractal and a
drag right turned the shape with the sun's numbers unchanged (Turn 20.6°, 60.7°, 5.1°: one turn about
the camera's tilted up); one Undo set Placement back to zeros; typed Position x 3 and Size 0.5 moved
it aside at half size; Frame Shape found it, and a camera drag then orbited its middle. Checked by the
owner by hand: Shift-drag sliding (background control can't hold a modifier).

## Known limits

- The Turn boxes show one of the equivalent sets of angles: after a drag or a blend, y is kept within
  ±90°, so a typed y of 120 can come back as x 180, y 60, z 180 (the same turn).
- While mixing, a Fractal drag edits end A's placement through end A's camera (as light drags and
  inspector edits do).
- Far from the origin float precision drops a little (position is kept to ±5 for that).

## Try in the app

- Toolbar Move → Fractal, drag in the picture: the fractal turns, the shadows sweep across it, the
  sun stays put. Shift-drag slides it. ⌘Z puts it back in one step.
- Shape tab → Placement: type a Size of 0.5, or Turn about x 90.
- Move it off to one side, then View → Frame Shape (⌘9): the camera finds it and orbits its middle.
