# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Variations can leave the camera inside the mutated fractal (solid red tile).** Seen in `v2.0`
  (owner, 2026-12-16) while browsing the 3×3 Variations grid (`⌥⌘V`). Shape mutations can expand
  scale, negative plane offsets, or base-shape size past `camera.position`, so the tile starts
  inside the surface and renders red. Likely fix: probe `startedInside` / `Renderer.getOut(scene:)`
  (or re-roll / back the tile's camera out) before presenting a shape variation.
