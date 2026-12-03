# Tweaks

Tiny changes noticed while using or reading the app: a default, a label, a slider range, a stale
comment. They are done together in one housekeeping session (`docs/plan.md`, Part 2). An entry says
what was seen, where and when, and what to do. A finished tweak is deleted from here in the commit
that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).

- **"More sets" tooltip miscounts** (seen in 27c-2): the Surface tab's More sets menu says "Twelve more
  gradient sets" but holds thirteen (`Inspector+Material.swift`). Say "More gradient sets" instead, so it
  can't drift again.
- **Built-in presets lack the newer settings** (seen in 27c-4b): the 13 files in `Foldscape/Presets/`
  hold no Follows camera, placement, ground, fog, halo, extra lights or glow, so those follow today's defaults, and a
  changed default would change every preset. `SceneFileTests.presetsStoreTheirWholeLook` checks only
  six part names. Write the files out again with every field and make the test compare field by field.
- **Comments the code has outgrown** (seen in 27c-4b): `SharedTypes.h` and `FinalRenderSettings.swift`
  say the OpenEXR light is "exposure, vignette and chromatic aberration only" (the glow is in it too);
  `Lighting.swift` and `PathTracer.h` say the horizon color holds "at and below the horizon" (it is
  halfway there, full from about 56° down); `GradientSet.swift`'s header says the recipe is on `more`
  (it is on `aurora`); `ExtraLightTests.swift` says "0.5 grey × 1.5 ×" for a headlight of 0.5;
  `DocsPictures.swift` says the sun is behind the shape in the default view (it is off to the side);
  a comment in `DistanceEstimate.h` calls the old six-plane shape "the default settings".
- **Final render estimate comment** (seen in 27c-3): the comment on `estimate` in
  `FinalRenderDialog.swift` gives "5760 × 3600 · … · 1.7 GB of memory" as an example; the code makes
  0.5 GB for a PNG at that size (1.0 GB for HEIC).
- **Blend rules comment points at a removed section** (seen in 27c-4a): the doc comment at the top of
  `Blend.swift` says the rules are in `docs/plan.md`, step 12; they moved to
  `docs/features/mixer.md`.
- **Warnings from the Metal validation run** (2026-12-02, `docs/howto.md`): harmless, but cheap to
  look at once. "endEncoding without encoding GPU work" 12 times in a test run (an encoder opened
  and closed empty, on a background thread just after launch); "redundant setComputePipelineState"
  116 times and redundant buffer and texture settings; "unused binding" for buffers 0, 1 and 27
  on most dispatches. Find where each comes from and drop the calls that do nothing.
- **Toolbar pop-ups scroll** (owner, 2026-12-02): the View and Samples pop-ups in the toolbar open
  with the current choice over the button, so at the top of the screen the choices above it are cut
  off and the short list has to be scrolled. Make both pull-down menus that open downwards (a `Menu`
  holding an inline `Picker`, the current choice checked). Whether they belong in the toolbar at all
  (Samples beside the sample readout on the picture; the debug views are already in the View menu
  with ⌘1–⌘7) is a layout question for step 34.
- **Bars the range sheets couldn't judge** (step 28b): Aperture, a light's Size, Chromatic
  aberration, Slope angle and Fold detail showed no difference in 240 × 160-pixel tiles, so their bars
  were left as they were. Judge each in the window at full size (or with bigger tiles in
  `RangeSheets`) and change the bar if its useful values are bunched.
- **A bar on the range sheets is typed twice** (2026-12-02): `RangeSheets.rows` holds a hand-typed
  copy of the range and curve of each bar it renders, beside the inspector's rows
  (`Inspector*.swift`), so a new row is typed in both and the two can disagree unseen. Define
  each such bar once, in `Foldscape/UI/` (where `SliderTravel` lives), and have the row and the
  sheet both read it. A code change; best done before or with step 29, whose new rows get their
  bars from a sheet. While there: `SampleSheets.swift`'s header still gives an `xcodebuild test`
  command instead of `scripts/test.sh`.
