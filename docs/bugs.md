# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **The gradient ramp's histogram may still fail to follow a drag** (owner, 2026-12-30, during
  the hand checks of Steps 70-1 and 70b-2; not reproduced). The owner saw the histogram in
  **Inspector → Color** not update properly at times and couldn't say what set it off. One
  cause was found and fixed the same day: opened a fifth of a second after a change, it kept
  a wrong count
  (`GradientDriverViewportTests/aHistogramAskedForMidFrameIsCountedWhenTheFrameIsDone`). Whether that was all of it isn't
  known: with the tab open, edits sent through the control channel were followed every time,
  but a real mouse scrub of Repeat, Offset, Min or Max was not tried. Delete this entry if the
  owner doesn't see it again.
- **An Undo while a key, a curve handle or a slider is being dragged leaves the rest of that
  drag recording a step per movement** (seen in the code while fixing the review's #34,
  2026-12-31; not reproduced). The undo discards the open drag (`discardActiveEditDrag`), but
  the view's own drag state lives on, so each later movement is an edit of its own and clears
  Redo. The Light Ball already guards against it (`pictureDragDiscards`); the ruler, the Curve
  Editor and the sliders don't.
- **Scrolling in right after the shape changes can head for the old shape's surface** (seen in
  the code during review session C's code review, 2026-12-31; not reproduced). `ViewportView.zoom`
  reuses the surface found for the scroll (`zoomAnchor`) while the camera is unchanged and the
  pointer within 3 points, without checking that the shape is still the one measured. It needs
  the shape changed with the pointer and camera still (a key, the control channel). A fix:
  keep the fractal and placement with the anchor and drop it when they differ, as
  `AppState.pictureStillShows` compares them.
- **A frame the GPU failed to draw leaves its image as the one the histogram and the
  eyedropper read** (same review, 2026-12-31; not reproduced). `ViewportRenderer.encodePresent`
  sets `shownDriver` before the frame's outcome is known, and `frameFailed` doesn't put the
  earlier one back. It shows only when a picture is given up after its retries, which no
  plain run has been seen to do: opening the Color tab then counts the failed frame's image.
- **A test failed once in a full run:**
  `ControlRegisterViewTests/aStopEditorKeepsItsControlsWhenItsStopChangesNumber` (2026-12-31,
  the first full run of review session C; it passed alone and in the next full run). The
  stop's editor, a real popover on a window brought to the front, had not registered its
  controls within the 10 s the test waits. Another copy of Foldscape (the art copy) was
  running, and the run before it had driven the app through background control; whether
  either matters isn't known. If it comes back, look at whether a popover can be refused
  while another app's window is being driven.
- **Glass on a part-metal surface leaves a matte non-metal part that should be glass** (seen
  in the code while fixing the review's T2 #1, 2026-12-31; not reproduced). Glass takes
  `transmission × (1 − metal)` of a sample's light and the rest goes to the whole surface,
  half-metal and half-non-metal again (`transShare` in `radiance()` and `evaluateLight()`). At
  Metal 0.5 and Glass 1 that would be half glass, about a quarter metal and about a quarter
  matte, where half glass and half metal is meant. A cousin of T2 #1, which Subsurface had
  inside the matte share; a fix would give the rest to the metal alone.

- **The control channel's replies round a deep zoom's camera away** (reported by an agent
  making pictures with the art copy, 2026-12-31; its numbers not re-run, the formatting
  confirmed in the code). `formatCamera` (`AppState+Control.swift`) prints the distance and the
  target with three decimals and `probe-center` prints the surface distance with four, so a
  camera 0.000145 or 0.000027 from its target both read `dist=0.000`, two targets that differ
  in the fifth decimal read the same, and a hit that close reads `distance=0.0000`. The scene,
  the render and `eval` keep the full values; only the replies lose them. The reply can't be
  sent back: the command that sets a camera needs a positive distance, so copying `0.000`
  loses the shot. A fix: print these values so they read back exactly (Swift's shortest
  round-trip text for a `Double`, or enough significant digits), in `camera`, `state` and
  `probe-center`, with a test that reads a very small distance and a target from the reply,
  sets them again and finds the camera unchanged. Check what reads these replies
  (`scripts/`, the tests, `docs/features/control-channel.md`) before changing their shape.

## From the outside review of 2026-12-30

An outside review (Gemini, at commit `ca8f8e89`) reported 55 points. Each was checked against the
code on 2026-12-31 by reading; none has been reproduced in the app, so a fix starts by
reproducing it (a failing test where one is possible). The numbers are the review's (`T2` is its
second tier). Where its suggested fix was found wrong or incomplete, the entry says what to do
instead. The owner chose to fix all of these before Batch F (owner, 2026-12-31), grouped into
sessions, one after another. Sessions A (playback and the timeline), B (typed numbers and drags in the inspector), C (the renderer and the tests' own guards), D (distances inside the solid, and two color faults), E-1 (blends and files) and E-2 (the control channel) are done, and of the sessions of their own, #14 (padding a ramp for a blend), #3 (4D Slice on a Split-planes shape: the fix was tried and undone, and it is now a known limit in [shape.md](features/shape.md)) and T2 #1 (Subsurface on a part-metal surface); one is left. Points found wrong or left on purpose are in
[ideas.md](ideas.md), "Not taken".

### Sessions of their own

- **T2 #2 A headlight carried ahead darkens surfaces nearer than its bulb's radius** (the
  whole ball is sampled). The fix changes every such headlight's soft shadows, so it comes
  after Step 77 as a change of its own, not inside it.
