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
- **"Only animated" and a light added between keys** (light step review, 2026-12-05): a light that
  only some keys have is marked by the list's length (`lights`), not by its own values, so while
  filtering the Lights heading shows but none of that light's rows do. Mark such a light's rows as
  animated too (`KeyChanges.swift`, `Inspector+Lights.swift`).
