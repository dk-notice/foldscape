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
