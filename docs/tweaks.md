# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **An agent's test run may leave the owner's preferences changed** (2026-12-30, a guess at
  the cause): the owner's app had **Trackpad Scroll Zooms** and **Invert Mouse Scroll Zoom**
  both on in its saved preferences, so a two-finger drag zoomed during the hand checks;
  who ticked them is not known. A `--control` launch uses temporary preferences and the art copy its own bundle ID, so
  the suspect is an agent opening the app without `--control`. To do: see whether a recipe in
  `docs/howto.md` has an agent do that; if one does, have it put a remembered preference back.
- **`inspector.md` says three dropped instruments "can come back as ideas"; they are planned
  steps now** (2026-12-30, seen while tidying the plan). Its Decision on the tactile
  instruments lists the Kelvin Temperature Strip as dropped and says the exposure histogram
  and focus peaking "can come back as ideas if missed"; `docs/plan.md` has them as Steps 84,
  109 and 102. To do: say so in that Decision, naming the steps.
- **The inspector's old number row is unused code** (2026-12-30, Batch E's batch-end
  checks): since Step 72-2 every tab's numbers are on tiles and nothing calls `numberRow`
  (three functions in `InspectorRows.swift`); `SliderRow` itself is still used by a gradient
  stop's popover (Position, Emission). To do: delete the three functions, and the mentions
  of `numberRow` in that file's heading comment, `InspectorHelpTests`' comment and
  `inspector.md`.
- **`patch` copies back a hand-kept list of the scene's parts** (batch-end review,
  2026-12-30): `ScenePatch` ends with one `if patch["…"]` line per part (`camera`, `fractal`,
  `placement`, `lighting`, `ground`, `material`, `lens`, `post`). A ninth part added to
  `SceneModel` would pass the unknown-key check and then be dropped, with the reply "ok patch
  (no change)"; the control channel's `key set` and `key add` go through the same function.
  To do: a test that patches one value in every top-level part of a saved scene and sees it
  change.
- **Match Sky copies the sky's stored brightness when the sky is switched off** (batch-end
  review, 2026-12-30): with **Sky** off in the Light Stack (the sky shows black) and a
  separate backdrop on, **World → Backdrop → Match Sky** sets the backdrop to the brightness
  the sky would have if on (`Lighting.withBackdropMatchingSky()` reads `skyBrightness`, where
  a blend reads `effectiveSkyBrightness`). The code's comment says "as the sky looks now";
  the docs say "the sky's brightness". For the owner to choose: black, as the sky looks, or
  the stored brightness, as now. Then a test with the sky off.
