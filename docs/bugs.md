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
