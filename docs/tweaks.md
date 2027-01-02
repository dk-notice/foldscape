# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **The Light tab's ball doesn't show the sky's Below color** (2027-01-01, Step 85).
  `LightBall.Shading` tints the ball from `skyHorizon` and `skyZenith` only, so with **Below
  amount** up its lower half stays lit. Give it `skyBelow` and `skyBelowAmount` and darken the
  lower half the way `sky()` does.
- **The travelling light's bar ranges are unconfirmed** (2027-01-01, Step 78-1). The bars were
  built as Radius 0 to 1 and Full at 0 to 4 for a Travels bulb, and Full at
  0 to 15 for a Fixed or Turns one (`InspectorBars`; Distance's bar, 0 to 4, went in Step 82-2:
  the tile has none). Range sheets were shown with the advice to
  keep them; the owner has not answered. Ask; if one should change, change the bar and render
  its sheet again (`TEST_RUNNER_RANGE_ROWS="Travelling,full at"`, `RangeSheets`).
