# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Palette Library: the arrow keys don't step from a clicked palette** (seen 2026-12-28 by an
  agent through computer use on `main`, full-screen control with real clicks and keys; not yet
  confirmed by a person). In **Inspector → Color → Palette Library**, a click on `Graphite`
  applied it (checkmark, undo named "Graphite Gradient"), but **→**, **↓**, **←** and **↑**
  after it changed nothing, with or without a pause between click and key; the same on a saved
  palette's tile. Arrow keys in a number tile's box worked in the same session. First guess,
  not tried: the grid is `.focusable()` with `.onKeyPress` (`Inspector+PaletteLibrary.swift`),
  and a view that is only focusable for activation takes the keyboard focus on macOS only
  while Full Keyboard Access is on. Steps 70-1 and 70d's hand checks ask a person to confirm.
