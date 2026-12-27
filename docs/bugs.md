# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

## Inspector

- **Option-click on Center X/Y/Z can reset to an older symmetry's center.** The tile takes its
  default (`Fractal.defaultCentre`) when it is drawn, not when the reset runs. So an Option-click
  while a clip that animates the mirrors is playing, or straight after typing a plane's angle
  without pressing Return, puts back the center of the mirrors as they were. Found by reading
  the code (Batch E foundation review, 2026-12-26), not reproduced in the app. A fix: the reset
  reads the default inside `AppState.change`, after the pause and the typed number.

- **A number typed just before dragging the tone curve or the color wheel may share the
  drag's undo step.** `ToneCurveGraph` and `ColourWheel` open their undo step in the same turn
  as they end the typing, without the wait the bars and tiles have (`EditDrag`,
  `TypingHandoff`). So after typing a number in a Post box (or H, S or B in a color popover)
  and dragging the curve (or the wheel) without leaving the box, one Undo may take back both.
  The curve also has no cancel hook: a drag cut short by switching apps may keep its undo step
  open until the view goes. Found by reading the code (cleanup, 2026-12-27), not reproduced in
  the app.

## Surface

- **An old clip can step where one key's drivers became a mask and the next key's didn't.**
  A scene saved before the Material Mask (step 70e-1) is converted one material at a time:
  a timeline key or Mixer B whose Roughness, Metal and Coat drivers share a pattern and range
  opens as a mask, one whose drivers differ keeps them as own patterns. Between two such
  keys the own pattern takes the value over from the base finish, so the accent's finish
  drops out in one frame where it used to move smoothly. Found by the step's code review
  (2026-12-26), from reading the code, not reproduced with a real clip. A fix: decide per
  file, converting only when every key and Mixer B convert the same values.
