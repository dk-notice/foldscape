# Placement

## What it does

Placement moves, turns and resizes the finished fractal as a whole, without changing its shape.
The camera and the sun stay where they are, so turning the shape sweeps the light and shadows across
it. Use it to tilt a shape, stand it beside the middle of the picture, or lift it onto the ground.

| Unplaced (the default) | Position (0.6, 0.3, 0), turned 30° about x and 40° about y, size 0.6 |
|---|---|
| ![The default shape](../images/feature-placement-unplaced.jpg) | ![The same shape placed](../images/feature-placement-placed.jpg) |

This is different from the Shape tab's Center and transforms, which change the shape itself
([Shape](shape.md)).

## How to use it

- **By dragging:** switch the floating **Move** pill at the top center of the picture to **Fractal**, then drag in the picture: the fractal turns about its
  middle, the near side following the pointer. **Shift-drag** slides it across the picture at its
  own depth. Scrolling still moves the camera, Option-drag the picked light (with a headlight picked it orbits the camera) and right-drag pans. Each drag is one undo step ("Move Fractal").
- **By typing:** Shape tab → **Placement** section (it starts closed): Position x, y, z (±5),
  Turn about x, y, z (±180°), Size (¼–4, a log slider). Its Reset puts the fractal back at the
  origin, unturned, size 1.
- **Finding it again:** View → Frame Shape (⌘9) keeps the camera's direction, fits the placed
  fractal in the picture and orbits its middle.

Rows and gestures: [controls.md, Shape tab](../controls.md#shape-tab) and
[The Move picker](../controls.md#the-move-picker).

Placement is saved with the scene and undone like any other edit. A Reset of the Fractal section
or a symmetry pick leaves it alone. The timeline blends it between keys; the mixer does not (like the
camera, it stays end A's, so mixing never moves the view).

## How it works

Placement is three settings kept apart from the fractal's own settings: the middle's position, a turn
(three angles, applied about z, then y, then x) and a size.

The renderer never moves the fractal. Instead every point it measures is taken into the fractal's own
space, `q = Rᵀ(p − position) / size`, the distance is found there as usual, and multiplied by the
size to get back to world units (a turn and a shift keep distances; a size scales them). The marcher,
the surface normals, the colors and the distance view all go through this one step, so the colors
stay painted on the shape as it turns. The bounding ball moves to the position and grows with the
size.

A drag turns the shape about the camera's own up and right directions, so it turns the way it is
seen whatever its angles already are. A Shift-drag moves it by the pointer's movement, measured at
the depth of the shape's middle, so the shape follows the pointer.

When the timeline blends two keys, the position blends in a straight line, the turn as one rotation
the short way round (quaternion slerp, so it never tumbles through turns neither key has), and the
size on a log scale (½ to 2 passes 1 halfway). A key can add whole turns about the up axis on the
way to the next ([Timeline and video](timeline-and-video.md), full turns).

It is a uniform, not a function constant: unplaced, the numbers are exactly the identity, so every
reference picture stayed the same. Cost: about 0.5% on the default scene, 4% on the Megastructure
(its distance estimate is cheap, so the extra matrix shows more).

## Files

- Model: `Foldscape/Model/Placement.swift` (settings, ranges, the drag maths), `Rotation.swift`
  (angles ↔ matrix ↔ quaternion), blending in `Blend.swift`.
- Renderer: `PlacementUniforms+Placement.swift`; the framing probes in `Renderer+CameraProbes.swift`.
- Shader: `Foldscape/Shaders/Placement.h` (`toFractalSpace()`, `placedDistance()`,
  `placedBoundingRadius()`, `placedColourSources()`).
- Interface: `Foldscape/UI/Inspector+Placement.swift`, `AppState+PlacementMove.swift` (the drag),
  `MoveTarget.swift` (the Move picker).

## How it was checked

- `PlacementTests`: angles survive the round trip to a matrix; a file without placement stands at the
  origin; bad values are clamped; blends turn the short way round (one turn between two turns is
  70.5°, not the 62.8° that blending angle by angle gives), size on a log scale, equal ends stay
  exact; turning and sliding follow the pointer; a Fractal drag is one undo step.
- `PlacementPictureTests`: a placed shape's depth picture matches the unplaced shape seen from the
  camera taken into the fractal's space (with a sign flipped the mean difference is 21.5, against
  a limit of 0.5); unplaced uniforms are exactly the identity.
- `CameraProbeTests`: Frame Shape fits a moved, turned, doubled box and orbits its middle; Get Out
  backs out of it.
- All reference and gallery pictures unchanged.
- On screen: Move → Fractal and a drag turned the shape while the sun's numbers stayed the same; one
  Undo put it back; typed Position and Size moved it aside at half size; Frame Shape found it.
  Shift-drag was checked by hand.

## Not checked

- Sizes and positions at the ends of their ranges together (for example size 4 at position 5) were
  not looked at on screen.

## Known limits

- The Turn boxes show one of the equivalent sets of angles: after a drag or a blend y is kept within
  ±90°, so a typed y of 120 can come back as x 180, y 60, z 180 (the same turn).
- While mixing, a Fractal drag edits end A's placement through end A's camera.
- Float precision drops a little far from the origin; that is why position stops at ±5.

## Decisions

- **Placement is its own part of the scene (`SceneModel.placement`), not inside `Fractal`.** That is
  why the Fractal section's Reset, a symmetry pick and every shape edit leave it alone (step 23c).
- **The formula doesn't know about it.** `Placement.h` wraps the distance estimate and the colour
  sources; `DistanceEstimate.h` was not touched, so the formula boundary holds (step 23c).
- **A uniform, not a function constant.** Measured once (M4 Max, 1600 × 1000, 64 samples, best of 5,
  three alternating runs): default scene 8.93 → 8.97 ms per sample, Megastructure 5.82 → 6.07. A
  constant would double the number of pipelines to win back 4% at most (step 23c).
- **With Move on Fractal, scrolling still moves the camera.** Moving the shape nearer would look the
  same as zooming (step 23c).
- **A drag is kept out of the scene until it ends**, like a camera move: the placement being dragged
  lives in `AppState.movingPlacement`, which SwiftUI doesn't watch, and is written once, as one undo
  step. Writing the scene on every mouse event makes the whole window lay out again
  ([Camera](camera.md), "Smooth while moving") (step 23c).
- **Frame Shape and Get Out drop their answer if the placement changed while they measured**, as
  they do for the camera, so a slow measurement can't frame where the shape used to be (step 23c).
