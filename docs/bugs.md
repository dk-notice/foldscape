# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Space Warp `Tile` mode overshoots across cell seams on asymmetric fractals** (Batch B fresh-eyes review, 2026-12-20; `Foldscape/Shaders/DistanceEstimate.h`, `Foldscape/Shaders/Marcher.h`, `FoldscapeTests/SafeDistanceCheck.metal`): `repeatCoordinate` in `SpaceWarpRepeatTile` uses periodic modulo with no ray-directed cell-boundary step clamp. Even when tiles do not overlap, an asymmetric shape (non-zero `preTransform.translation`, plane offsets, `Bend`, or off-center `Sphere Inversion` + `Tile`) sitting near one side of its cell can give a large distance estimate near the opposite seam and march straight through the adjacent tile's surface. `SafeDistanceTests` misses it because `SafeDistanceCheck.metal` samples only inside `[-boundingRadius, +boundingRadius]³` (which never crosses the `"tile repeat"` seam) and `randomSpaceWarpsNeverOvershoot()` tests `.mirror` only. Candidate fix: clamp each march step to the active tile cell boundary along the fractal-space ray direction (keeping `glowAlong` integration and the formula boundary clean), and add a multi-cell ray-marching safety test (good fit alongside Batch C Step 61's `Marcher.h` work or a `/light-step`).
- **`TimelineRuler` and `TimelineCurveEditor` key/handle drags swallow a pending `NumberField` edit into the drag's undo step** (Batch B unsteered fresh-eyes review, 2026-12-20; `Foldscape/UI/TimelineRuler.swift`, `Foldscape/UI/TimelineCurveEditor.swift`): starting a drag while typing in an inspector `NumberField` calls `FileMenu.endTyping()` and then synchronously calls `state.beginEditDrag()`, snapshotting the pre-edit scene in `beforeDrag` so the delayed SwiftUI text commit lands inside the drag's undo step instead of its own. Fix: defer `beginEditDrag()` via `FileMenu.afterEditing` when `FileMenu.isTyping` (matching `SliderBar.swift`'s `waitingForTyping` handshake).
