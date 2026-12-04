# Tweaks

Tiny changes noticed while using or reading the app: a default, a label, a slider range, a stale
comment. They are done together in one housekeeping session (`docs/plan.md`, Part 2). An entry says
what was seen, where and when, and what to do. A finished tweak is deleted from here in the commit
that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).

- **"More sets" tooltip miscounts** (seen in 27c-2): the Surface tab's More sets menu says "Twelve more
  gradient sets" but holds thirteen (`Inspector+Colour.swift`). Say "More gradient sets" instead, so it
  can't drift again.
- **Built-in presets lack the newer settings** (seen in 27c-4b): the 13 files in `Foldscape/Presets/`
  hold no Follows camera, placement, ground, fog, halo, extra lights or glow, so those follow today's defaults, and a
  changed default would change every preset. `SceneFileTests.presetsStoreTheirWholeLook` checks only
  six part names. Write the files out again with every field and make the test compare field by field.
- **Bars the range sheets couldn't judge** (step 28b): Aperture, a light's Size, Chromatic
  aberration, Slope angle and Fold detail showed no difference in 240 × 160-pixel tiles, so their bars
  were left as they were. Judge each in the window at full size (or with bigger tiles in
  `RangeSheets`) and change the bar if its useful values are bunched.
