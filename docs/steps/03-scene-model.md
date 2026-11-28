# Step 3 — Scene model and inspector

## What was built

- **3a, the scene model.** `SceneModel` (camera + fractal) is the one struct the UI edits and the
  renderer copies each frame. `Fractal` gained scale, centre and two rotations, which were constants in
  `DistanceEstimate.h`. They reach the GPU as `FractalUniforms`; the iteration count stays a function
  constant. Defaults are step 2's values, and the reference images pass unchanged.
- **3b, the inspector.** A panel on the right (toolbar button, View → Show/Hide Inspector), open at
  launch. Camera: target boxes, distance (log slider 0.01–20), yaw, pitch, field of view, read-only
  position. Fractal: iterations (stepper + slider), scale, centre x/y/z, two rotations. Each section has
  a Reset. Fractal edits can be undone (Edit → Undo / Redo).
- The corner camera readout and the temporary Fractal menu (⌘[ ⌘]) are gone; the panel shows the same.
- All 21 iteration-count pipelines are built in the background at launch, so the iterations slider
  doesn't stutter.

## Value ranges

| Value | Slider | Box |
|---|---|---|
| Distance | 0.01–20, logarithmic | 0.000001–10 000 |
| Yaw / Pitch / Field of view | −180…180 / −89…89 / 5…120° | same |
| Iterations | 0–20 | stepper |
| Scale | 1.1–3 (≤ 1 isn't a fractal) | same |
| Centre x, y, z | −2…2 | same |
| Rotations | −45…45° (where useful shapes are) | −180…180° |

## Key decisions

- **Undo covers the fractal only.** Orbiting shouldn't bury a shape change under dozens of steps, and
  undoing one camera field after moving around lands on a view you never had.
- **One undo step** = one whole slider drag, one typed value, one stepper click, one Reset.
- **The bounding ball follows the centre:** `max(1.8, 1.03·|centre|)`. Undoing an iteration never takes a
  point beyond max(√3, |centre|) (proof in `DistanceEstimate.h`), so the shape is never clipped; at the
  defaults it's exactly step 2's 1.8.
- **Two-line slider rows.** Beside its label a slider was ~55 points long and a few pixels swept the
  whole range.

## Gotchas found while testing (keep these)

- **`TextField(value:format:)` is unusable for the inspector.** It sends every keystroke (typing "0.6"
  drew the shape at 0 and left three undo steps), and while focused it stops showing outside changes,
  then writes the stale number back when focus leaves. `NumberField` edits plain text and parses only
  what the user typed, on Return or focus loss.
- **Undo groups.** A slider reports the end of its drag after the mouse event has finished, and
  accessibility presses aren't events at all. The automatic per-event undo group then stays open and the
  next edit joins it. `AppState.registerUndo` makes its own group when none is open.
- **Folder-access prompts.** Each build is signed afresh, so macOS treats it as a new app. Anything run
  from the app (including tests) touching ~/Documents asks again every build. The tests now read
  reference images from the test bundle and write to the temp folder.
- **Testing undo in Swift Testing:** turn `groupsByEvent` off and open/close groups yourself; closing the
  automatic group by hand crashes the test host later.
- **Driving the app from Claude's tools:** launch with `open -g` (background), give boxes focus with
  `app_focus`, then type with `target: focused`.

## Try in the app

- Drag Scale or a rotation slider and watch the shape change live; ⌘Z puts the whole drag back.
- Type a value into Centre x and press Return; ⌘Z undoes it in one step.
- Change the shape, orbit somewhere else, ⌘Z: the shape goes back, the view stays.
- Iterations from 0 up with the stepper: detail appears level by level, with no pause.
- Hide the panel with the toolbar button for the full-window view.
