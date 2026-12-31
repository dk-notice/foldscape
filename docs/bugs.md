# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **The gradient ramp's histogram sometimes doesn't update** (owner, 2026-12-30, during the
  hand checks of Steps 70-1 and 70b-2; not reproduced). Seen in **Inspector → Color**, over
  the ramp in Palette: at times it doesn't follow the picture as it should; the owner couldn't
  say what sets it off. It was noticed while going through the Color tab's check (applying a
  palette, editing a swatch, scrubbing Repeat, Offset, Min, Max and the Slope tiles), so try
  those edits first, then orbiting. No cause known; a guess is that an edit that changes where
  the colors land, with the camera still, doesn't ask for a new histogram (`DriverHistogram`,
  `GradientHistogramView`).
