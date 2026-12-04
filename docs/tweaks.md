# Tweaks

Tiny changes noticed while using or reading the app: a default, a label, a slider range, a stale
comment. They are done together in one housekeeping session (`docs/plan.md`, Part 2). An entry says
what was seen, where and when, and what to do. A finished tweak is deleted from here in the commit
that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).

- **Clicking into a number box should select its value** (owner, 2026-12-04): today a click puts
  the cursor in the box (the camera's Distance, any inspector number), so typing a new value means
  deleting the old one first. Select the whole value when the box gains focus by a click, as Tab
  already does (`NumberField.swift`).
- **"Focus distance" overflows the label column** (seen in 34c): on the Camera tab's Lens section the
  label is wider than the 92-point column and pokes out to the left instead of wrapping, unlike every
  other label (`Inspector+Lens.swift`, `InspectorRow`). Wrap it, or call it "Focus at".
- **Built-in presets lack the newer settings** (seen in 27c-4b): the 13 files in `Foldscape/Presets/`
  hold no Follows camera, placement, ground, fog, halo, extra lights or glow, so those follow today's defaults, and a
  changed default would change every preset. `SceneFileTests.presetsStoreTheirWholeLook` checks only
  six part names. Write the files out again with every field and make the test compare field by field.
- **Bars the range sheets couldn't judge** (step 28b): Aperture, a light's Size, Chromatic
  aberration, Slope angle and Fold detail showed no difference in 240 × 160-pixel tiles, so their bars
  were left as they were. Judge each in the window at full size (or with bigger tiles in
  `RangeSheets`) and change the bar if its useful values are bunched.
- **No app icon** (seen in release 1.3's on-screen check): About Foldscape and the Dock show the
  blank placeholder. Make one (an `AppIcon` in an asset catalog, or an Icon Composer file), ideally
  from a render of the default shape.
- **Two build warnings** (seen in release 1.3's Release build log): `encodeSRGB` (`static` in
  `Foldscape/Shaders/SRGB.h`, used by `Present.metal`) warns as unused where SRGB.h is included
  without calling it (through `DebugViews.h`): mark it `inline` instead of `static`, or include
  SRGB.h only where it's used. `Inspector.swift:184` passes the non-Sendable `isOn` to a
  `@Sendable` closure: make the closure capture a copy.
