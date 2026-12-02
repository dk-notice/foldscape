# Bugs

Known faults that are not fixed yet. Each gets a short session of its own: reproduce it first, with
a failing test if at all possible, then fix it; the test stays (`docs/plan.md`, Part 2). An entry
says what was seen, where and when, whether it has been reproduced, and a first guess at the cause.
A fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in [features/](features/).

- **Timeline row clipped in a narrow window** (seen in 27c's screenshot, window about 1000 points
  wide): the row's left end is cut off and Add Key / Delete Key show as "Ad…" / "Del…". The mixer
  line above fits. → housekeeping, or with step 28's compact rows.
- **The inspector's content changes width between the sun and an extra light** (owner, 2026-12-02,
  Light tab; not reproduced by Claude): choosing light 1–3 instead of Sun shifts the rows. First
  guess: the Light row gains a − button beside the picker, + and flashlight, and the row then
  wants more than the panel's width (`Inspector+Lights.swift`, `lightPicker`). → reproduce with a
  screenshot of each; may go away with step 29's headlight toggle (one button fewer).
- **A light dragged to the ball's rim from behind may come back in front** (seen while reading
  `LightBall.swift`, 2026-12-02; not reproduced): the side is re-read from the last position's z on
  each move, and at the rim z is ±0. → reproduce first, with a test.
