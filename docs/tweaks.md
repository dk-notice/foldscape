# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **`Blend.swift` helper deduplication & hidden-value symmetry** (Batch B focused review, 2026-12-20; `Foldscape/Model/Blend.swift`): extract shared `Blend.gated(...)` (repeated in `Fractal`, `Slice4D`, `IterationSchedule`) and `Blend.activeSide(...)` (repeated in `Fractal`, `SpaceWarp`, `Ground`) helpers plus a private resampled-gradient array helper in `Material.blend`; also make `Blend.fading`'s `case (false, false)` blend stored fields (instead of returning `a` unchanged) and align `BaseShape.blend`'s `cutAxis` when both ends have `cutRadius == 0` so Swap A↔B stays symmetric everywhere.
- **`DistanceEstimate.h` readability & 4D split-crease parity** (Batch B focused review, 2026-12-20; `Foldscape/Shaders/DistanceEstimate.h`): extract `evaluateDistance(p, fractal)` and `warpPoint(p, fractal)` helpers to remove the 3× repeated `hasSlice4D` dispatch and duplicated warp chain between `distanceEstimate()` and `colourSources()`, clarify `hasSchedule` comments/naming (it also gates `midFoldSplit` and `midFoldRotation`), and align `iterate4D()`'s `midFoldSplit` crease tracking with `iterate()`.
- **Expand `InspectorCheckboxTests` action coverage** (Batch B unsteered fresh-eyes review, 2026-12-20; `FoldscapeTests/InspectorCheckboxTests.swift`): extend the source check beyond the original 10 `AppState` methods so `MixerStrip.sourceMenu`, Toolbar `Render…`, and future document-mutating or export-launching UI actions are verified to go through `FileMenu.afterEditing`.
