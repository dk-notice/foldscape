# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **Bars the range sheets couldn't judge** (step 28b): Aperture, a light's Size, Chromatic
  aberration, Slope angle and Fold detail showed no difference in 240 × 160-pixel tiles, so their bars
  were left as they were. Judge each in the window at full size (or with bigger tiles in
  `RangeSheets`) and change the bar if its useful values are bunched.
- **"Only animated" and an extra light not shown** (step 40b review, 2026-12-05): with the
  filter on, an animated Light 2 while the Sun is shown leaves the Lights section as its heading
  and the light picker with no rows. Say under the picker which lights change
  (`Inspector+Lights.swift`), or show the first animated one while filtering.
- **Sky and Banding swatches hide the row's tooltip** (step 40d's doc read, 2026-12-05): a swatch
  with no `help:` shows just its name ("Sky Horizon"), so the row's explanation shows only over
  the label. Give those swatches the row's text, or make `colourSwatch`'s `help:` required
  (`Inspector+Sky.swift`, `Inspector+Colour.swift`, `ColourSwatch.swift`).
