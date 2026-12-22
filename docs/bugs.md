# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **A typed sun brightness can be undone by a press on the light ball** (seen by reading
  `LightBall.dragChanged`, 2026-12-22; not reproduced). Type a sun brightness without Return, then
  press the light ball away from any dot: the old brightness may come back at mouse-up. First guess:
  `placeLight` copies the lighting in the same turn as the press, before the typed number commits.
