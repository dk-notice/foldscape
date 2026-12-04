# Tweaks

Tiny changes noticed while using or reading the app: a default, a label, a slider range, a stale
comment. They are done together in one housekeeping session (`docs/plan.md`, Part 2). An entry says
what was seen, where and when, and what to do. A finished tweak is deleted from here in the commit
that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).

- **Bars the range sheets couldn't judge** (step 28b): Aperture, a light's Size, Chromatic
  aberration, Slope angle and Fold detail showed no difference in 240 × 160-pixel tiles, so their bars
  were left as they were. Judge each in the window at full size (or with bigger tiles in
  `RangeSheets`) and change the bar if its useful values are bunched.
- **A source check for inspector buttons** (outside code review, 2026-12-02; lost from this list
  when the buttons were fixed in `8af14a2`): extend `InspectorCheckboxTests`' source check so a
  button that changes the scene must go through `FileMenu.afterEditing`, as checkboxes must.
