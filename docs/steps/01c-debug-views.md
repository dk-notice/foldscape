# Step 1c — Debug views

## What was built

Five views, switched from the View menu, with a key in the bottom-left corner saying how to read the colours.

| Shortcut | View | Shows |
|---|---|---|
| ⌘1 | Shaded | the lit image (default) |
| ⌘2 | Normals | surface direction: red +x, green +y, blue +z |
| ⌘3 | Steps | distance estimates per ray, log scale: purple 1 → yellow 256; green = ran out of steps |
| ⌘4 | Depth | hit distance: white at 0.7× the target distance, black at 1.4× |
| ⌘5 | Distance Estimate | `distanceEstimate()` on a plane through the target facing the camera: orange outside, blue inside, white surface line, contour lines |

In normals, steps and depth a miss is dark grey. **Camera inside the shape is dark red in every view**
(Shaded included), and the slice shows it as blue around the centre.

## Key decisions

- **Menu items with ⌘1–⌘5, no picker in the window.** Fast to flip between, standard on the Mac, no
  window space. The step 3 inspector can add a picker if wanted.
- **The view is a plain uniform (`FrameUniforms.debugView`), not a function constant.** It only picks the
  colour written after marching and every pixel takes the same branch, so it changes no loop and costs nothing
  measurable. Revisit if the path tracer (step 5) shares this kernel and the debug code costs registers.
- **`DebugView` is a C enum in `SharedTypes.h`** with `enum_extensibility(closed)`, so Swift imports a real
  enum (`.shaded`, `.normals`, …) and there's one definition. Swift can't synthesise `CaseIterable` for an
  imported enum, so `allCases` is written out in `UI/DebugView+Names.swift`.
- **The debug view lives in `AppState`, not the model.** It's a viewing choice: not saved with a scene, not undone.
- **Debug views only see what `march()` returns** (t, steps, `MarchEnd`) and the normal, so they work for
  any formula. The distance view calls `distanceEstimate()` directly, which is the point of it.
- **`MarchEnd::startedInside`:** a negative first distance means the camera is inside. Before, this "hit" at
  t = 0 and shaded as flat grey, which looked like a bug.
- **Colour scales.** Steps use matplotlib's "inferno" (polynomial fit by Matt Zucker), starting at 0.1 so
  even 1 step stands out from the background, on a log scale so a sphere's 10–30 steps aren't all dark.
  Depth follows the camera's target distance, so it keeps contrast at any zoom. A ½×–2× range left the
  sphere one flat grey; 0.7×–1.4× reads well. Contour spacing in the distance view is a round number
  (1, 0.1, 0.01…) giving 10–100 lines across the screen.
- **New GPU field `CameraUniforms.targetDistance`** for depth and the slice. Layout tests cover both new fields.

## Try in the app

- ⌘3 (Steps): rings of equal step count and a bright rim where rays graze the ball. The faint outer
  disc is the bounding ball: rays that entered it and missed.
- ⌘5 (Distance Estimate): a circle of radius 1 with evenly spaced rings, the sign the formula is a true distance.
- Scroll in past the surface: everything turns dark red (in ⌘5, all blue with finer contours).
- ⌘4 (Depth) and orbit: the nearest point of the ball is the brightest.

## Gotchas met

- In a `.commands` menu, reading app state only inside a `Binding`'s `get` closure isn't tracked by
  Observation, so the checkmark can go stale. Read the value in the commands body.
- Claude can't read menu checkmarks or press ⌘-shortcuts in the background (System Events has no
  accessibility access); the menu items were driven via `app_menu`, and the owner checks shortcuts and checkmarks.
