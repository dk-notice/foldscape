# Step 26 — Cleanup

Tidying only, after Batch 2 (steps 21–25): no change on screen, in files or in pictures. Then tag `v1.2`.

## How it was done

Four agents worked at once, each in its own git worktree and branch, each owning one set of files
so no two could touch the same file: **Model** (`Foldscape/Model/`), **Shaders + Renderer**,
**UI** (`Foldscape/UI/`), **Tests** (`FoldscapeTests/`). Each ran `/simplify`'s four lenses (reuse,
simplification, efficiency, altitude) on the code changed since `v1.1`; Renderer also ran
`swift-concurrency-pro`, UI `swiftui-pro`, Tests `swift-testing-pro`. A change that needed another
area's files was reported instead of made, and applied after the merge. Test runs were serialised
with one lock (`lockf <lock> scripts/test.sh`), since two runs at once share the temporary folder
and the test host app.

## How it was checked

- All tests pass: 365 (361 passed, 4 skipped); 364 before, the extra one is a check split out of
  `GradientTests.oklabRoundTrip`.
- The gallery contact sheet is **byte-identical** to the one rendered at `98bb12e` before the
  cleanup, checked by each agent and again after merging (recipe in `20-cleanup.md`).
- Orbit benchmark, alternating builds, window in front: `main` 60.0 / 60.0 fps, cleanup 60.0 / 60.0
  fps, 95th-percentile frame gap 16.7 ms for all four runs.
- On screen: Show ground, Show fog, Follows camera and Show glow each switch on and undo back off;
  the light ball dots look as before.
- `/code-review` of the whole change: no findings.

## Changed

Model:
- `Blend.logScale` (sizes and distances on a log scale, equal ends exact) replaces three copies
  (placement size, fog distance, glow size). `Blend.fading` (shown at one end only: that end's
  amount or strength fades) replaces the same four-case switch in `Fog`, `Ground` and `Glow`.
- `SIMD3<Double>.azimuth` / `.elevation` (`Direction.swift`), the way back from a direction to its
  angles, used by fold planes, `OrbitCamera.look(at:)`, `Light.setInView` and the reference sun.
- `Lighting.clamped()` clamps the sun through `Light.clamped()` (same ranges);
  `Lighting.referenceSunSize` replaces two copies; `Light.brightnessRange` is the sun's range.
- Removed `Lighting.worldSunAzimuth` (unused) and the sun wrappers only the tests called
  (`withSunFollowingCamera`, `swingSun`, `sunIsBehindScene`, `sunInView`, `setSunInView`): tests
  call `lighting.sun.<method>` instead.

Renderer and shaders (no shader code changed):
- The camera probes' private `probe` takes one camera (the list was left from an early Get Out).
- `LightingUniforms(scene)` fills the ground and fog too (was patched in `encodeSample`).
- `PlacementUniforms+Placement.swift` (moved out of `FractalUniforms+Fractal.swift`). Comments brought
  up to date (`SharedTypes.h`'s focus probe note, `ViewportRenderer.draw`).

UI:
- `Inspector.toggleRow`: a checkbox in the right column that waits for a half-typed number
  (`FileMenu.afterEditing`); Show ground, Show fog, Show glow and Follows camera use it.
- `Inspector+Lights.lightNumberRow` names its undo step once; `lightValue` takes a range.
- Light ball dots: one shape with fill and stroke chained. `resetPost()` in its own function.

Tests:
- Shared helpers: `TestAppState.swift` (`PresetLibrary.noPresets`, `UndoManager.groupedByHand()`,
  `asOneEvent`), `IsClose.swift` (`isClose(_:_:within:)`, default 1e-9), `AccumulationValues.swift`
  (reading an accumulation texture back, average brightness). They replace 12, 6, 5 and 9 copies.
- Swift Testing style: `#expect(x == false)` instead of `#expect(!x)` (clearer failure messages),
  `try #require` instead of force unwraps in checks, five looping tests parameterised, the furnace
  checks as `FurnaceTests.expectNoLightCreated` / `expectDisappears` (failures point at the caller).
- `CameraMoveTests/aMouseWheelSpinIsWrittenOnceItStops` awaits the commit tasks
  (`AppState.stillWheelCommit`) instead of sleeping fixed times, so a busy Mac no longer fails it.
- `scripts/test.sh` reports a build error inside a macro expansion (`#require`) as a build failure.

## Looked at and left (and why)

- Anything that might change a float's last bit: `OrbitCamera.blend`'s distance (no equal-ends
  check today), `referenceSunElevation`, `Light.inView`'s `(a * b).sum()`, shader hoists (20a).
- Two-copy duplicates (third-copy rule): `reachesSky` vs `reachesPoint`, the probes' readbacks, the
  measure-in-a-Task pattern in `AppState+Framing` and `+Ground`, `Light.dimmed` vs `Blend.fading`.
- Batching Get Out's 26 directions into one GPU job: each backs off on its own; a one-off action.
- Renaming `DebugViewFocusProbe`, `ExtraLightUniforms.direction` (holds a headlight's position):
  churn in a CPU/GPU struct for no gain; both are explained in comments.
- Resets that keep "is shown" in the UI: part of the parked "Model rules living in the UI".
- Found, but visible changes, so parked in `docs/ideas.md`: the Fold twice checkbox doesn't send a
  half-typed number first (Bugs); the tab tooltips are out of date and VoiceOver calls a headlight
  "Light 1" on the ball (Small tweaks).

## Try in the app

Nothing should look or behave differently. Worth a glance: the Light tab's checkboxes and sliders
with undo, the light ball's dots (solid, hollow, a headlight's diamond), Post's Reset (keeps the glow).
