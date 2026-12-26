# Batch E Foundation Review (Steps 68a–70a)

Date: 2026-12-26  
Reviewed commit: `9f2c8a5` (`main`, through Step 70a — Eight tabs)  
Scope: Read-only code and UX review of the Batch E foundation (Steps 68a–70a) ahead of Steps 70–73.

## Bottom-line assessment

The Batch E foundation is structurally clean: `Model/`, `Renderer/`, and `UI/` layer boundaries hold with zero import leakage, `BaseShape.Kind.sphere` is mathematically exact in both 3D and 4D with proper `extendedStack`, clamping, `Blend.swift`, and file round-trip coverage, and Exposure boundaries (`AGENTS.md`) have no regressions.

Before copying these patterns into Steps 70–73, **three `ScrubField` interaction bugs**, **two `Only Animated` / conditional-dimming patterns**, **an unfrozen drag-rate hotspot in `TimelineRuler`/`Inspector`**, and **the leftover `@AppStorage` split in `Inspector`** should be fixed—several of them will multiply across Color, Surface, Light, World, Camera, and Post if carried forward as-is.

---

## High severity

### 1. `ScrubField` app deactivation leaves `EditDrag` / `AppState.beforeDrag` open, and `Press` has no `deinit`
- **Where:** `Foldscape/UI/ScrubField.swift` ([L60–L97](../../Foldscape/UI/ScrubField.swift#L60-L97), [L166–L168](../../Foldscape/UI/ScrubField.swift#L166-L168))
- **Failure mode:** When another app activates mid-scrub (`⌘Tab`, Spotlight, notification, Mission Control), `didResignActiveNotification` only calls `press.letGo()`. That removes the local `NSEvent` monitor and unhides the cursor, so `.leftMouseUp` in the other app is never seen—yet `press.phase`, `isScrubbing`, and `press.edit` are not ended. If SwiftUI on macOS does not cancel `DragGesture` on deactivation, `AppState.beforeDrag` and `isEditingDrag` stay stuck open: subsequent edits via menus/shortcuts record **zero undo steps** (`AppState.swift:415` skips `registerUndo` while `beforeDrag != nil`), and Inspector timeline marks plus Studio Browser thumbnails stay frozen. Separately, `Press` has no `deinit`, so any teardown bypassing `onDisappear` leaks the local `NSEvent` monitor and leaves `CGAssociateMouseAndMouseCursorPosition(0)` / `NSCursor.hide()` stuck.
- **Fix:** In `didResignActiveNotification`, call `press.phase = .idle; endScrub()` (matching `onDisappear`), and add `isolated deinit { letGo() }` on `Press`.

### 2. `ScrubField.watchMouse()` can slam values to their limit on the first drag event
- **Where:** `Foldscape/UI/ScrubField.swift` ([L205](../../Foldscape/UI/ScrubField.swift#L205), [L233–L234](../../Foldscape/UI/ScrubField.swift#L233-L234))
- **Failure mode:** `press.lastX` initializes to `Double(NSApp.currentEvent?.locationInWindow.x ?? 0)`, and the monitor computes `let moved = x != press.lastX ? x - press.lastX : Double(event.deltaX)`. If `NSApp.currentEvent` is `nil` during SwiftUI's `DragGesture.onChanged` or belongs to a different window (likely once Steps 70–72 place `ScrubField` inside popovers such as `GradientTunePopover` or swatch editors), `lastX` starts at `0` (or the wrong window's `x`). The first `.leftMouseDragged` event sees `x != press.lastX` and injects `moved ≈ +1200 pt`, immediately entering `.scrubbing` and pegging the value to its upper bound.
- **Fix:** When `press.holdsPointer` is `true`, read `Double(event.deltaX)` directly rather than checking `x != press.lastX`. Store `lastX` as `Double?` (seeded from `NSApp.currentEvent` only when its window matches `event.window`, otherwise initialized on the first drag event without computing a delta).

### 3. `ScrubField` typing-to-scrub handoff captures stale `press.fraction` before the focused box commits
- **Where:** `Foldscape/UI/ScrubField.swift` ([L250–L284](../../Foldscape/UI/ScrubField.swift#L250-L284)); compare with `Foldscape/UI/SliderBar.swift` ([L213–L221](../../Foldscape/UI/SliderBar.swift#L213-L221))
- **Failure mode:** Unlike `SliderBar.beginDrag(fineKey:)`, which re-reads `drag.fraction = travel.fraction(of: value)` *after* `FileMenu.afterEditing` commits the focused `NumberField`, `ScrubField.scrubMoved(by:)` snapshots `press.fraction` *before* typing lands and never refreshes it in `beginScrub()`. Concrete failures today (and more coming in Steps 70–72 with coupled `Min`/`Max` pairs):
  - Type `0.2` in `Folds → Split` (uncommitted), then immediately scrub `Detail Iterations → Split` (both bind `fractal.mengerOffset`): the scrub starts from the pre-commit value (`0.5`) and overwrites `0.2`.
  - Type `0.4` in `Sphere → Outer` (`1.0`, `Inner = 0.5`) and immediately scrub `Sphere → Inner`: committing `0.4` clamps `Inner` to `0.4`, but `Inner`'s scrub starts from stale `0.5`.
- **Fix:** Accumulate pending delta points during `.waitForTyping`, then initialize `press.fraction = travel.fraction(of: value)` inside `beginScrub()` after `FileMenu.afterEditing` has committed the typed value.

### 4. `Only Animated` drops group headings over identically-named tiles and leaves stacked blank gaps
- **Where:** `Foldscape/UI/Inspector+FoldTransforms.swift` ([L23–L55](../../Foldscape/UI/Inspector+FoldTransforms.swift#L23-L55), [L83–L115](../../Foldscape/UI/Inspector+FoldTransforms.swift#L83-L115)), `Foldscape/UI/Inspector+SpaceWarp.swift` ([L63](../../Foldscape/UI/Inspector+SpaceWarp.swift#L63)), `Foldscape/UI/Inspector+Folds.swift` ([L183–L195](../../Foldscape/UI/Inspector+Folds.swift#L183-L195))
- **Failure mode:** `groupHeading("After")` and `groupHeading("Before")` are skipped whenever `state.filtersInspector` is true, and `groupHeading("Between")` is only marked with `fractal.foldsTwice`/`fractal.midFoldSplit` (so it also disappears if only `rotateBetweenFolds` or `shiftBetweenFolds` is animated). All three groups name their tiles `"Rotation X/Y/Z"` and `"Shift X/Y/Z"`. Animating `After → Rotation X` and `Before → Rotation X` with `Only Animated` on yields two identical `"Rotation X"` tiles with no way to tell which stage is which—plus empty `ScrubFieldRow` containers stacking ~36–44 pt of blank void above `Before`. Copying this pattern into Step 70's four `MaterialDriver` groups (`Min`/`Max`/`Low`/`High`) or Step 71's light groups will produce the same unlabeled duplicate tiles. (Also, `planeRows` leaves `Move Up`/`Down`/`Remove` buttons visible under `Only Animated` while `Add Plane` and `Cutout`'s action buttons hide.)
- **Fix:** Give `groupHeading` (or a `groupSection(title:marks:)` wrapper) a `marks:` list matching `InspectorSection` so headings stay visible iff any setting in their group is animated, and wrap `ScrubFieldRow` / `groupRows` so rows with zero animated paths emit no empty `HStack` spacing.

---

## Medium severity

### 5. Conditional `.disabled(...)` at `Scale == 1` locks out animated and mixed keyframes
- **Where:** `Foldscape/UI/Inspector+Fractal.swift` ([L37](../../Foldscape/UI/Inspector+Fractal.swift#L37)), `Foldscape/UI/Inspector+DetailIterations.swift` ([L55](../../Foldscape/UI/Inspector+DetailIterations.swift#L55)), `Foldscape/UI/Inspector+Slice4D.swift` ([L38](../../Foldscape/UI/Inspector+Slice4D.swift#L38)), `Foldscape/UI/Inspector+BaseShape.swift` ([L42](../../Foldscape/UI/Inspector+BaseShape.swift#L42))
- **Failure mode:** Step 69a-2 fixed `scaleDoesNothing` (`Inspector+Fractal.swift:45–47`) so `Scale` stays editable at 0 iterations when a timeline or Mixer B exists, and `Inspector+SpaceWarp.swift:73` kept `Spacing` enabled under `Only Animated`. However, `Center X/Y/Z`, `Detail Iterations → Center`, and `4D Slice → Center W` still disable unconditionally at `scale == 1`. On a clip or mix transitioning from `scale = 1` to `scale = 2.5`, the user cannot edit Key 1's center even though it shapes every interpolated frame—and even under `Only Animated` with red dots on those tiles. Similarly, `BaseShape`'s `Rounding` tile clamps its bar to `0...0.01` when `shape.kind` is `.sphere`/`.ring` under `Only Animated`, making scrubbing useless across a box→sphere key.
- **Fix:** Gate conditional disabling on a shared `Inspector` helper (`state.timeline.isEmpty && state.mixer.b == nil && !state.filtersInspector`) and use `BaseShape.roundingRange` when `!shape.kind.usesRounding` under `Only Animated`. Apply the same rule to Steps 70–72's conditional dimming (e.g., Transmission/Subsurface on full metal, Halo/Slope/Ripples).

### 6. Live drag ticks on keyed scenes still redo full-track key comparisons in `TimelineRuler` and `Inspector`
- **Where:** `Foldscape/UI/TimelineRuler.swift` ([L150–L155](../../Foldscape/UI/TimelineRuler.swift#L150-L155)), `Foldscape/UI/Inspector.swift` ([L150](../../Foldscape/UI/Inspector.swift#L150)), `Foldscape/UI/AppState+Timeline.swift` ([L114](../../Foldscape/UI/AppState+Timeline.swift#L114)), `scripts/scrub-benchmark.py` ([L104](../../scripts/scrub-benchmark.py#L104))
- **Failure mode:** While dragging a `ScrubField` on a keyed scene (`state.isEditingDrag == true`), every tick mutates `state.timeline`, rebuilding `TimelineRuler` and `Inspector`. Even though `Inspector.marks` and `TimelineRuler.tooltip` freeze during `isEditingDrag`, `TimelineRuler.body` still runs `rows.map { timeline.moments(in: $0.tracks) }` with `comparingKeys: true` (`Timeline.swift:156–160`), calling `track.moves(into:)` redundantly across `All keys`, every lane, and every open track (2–3× per key per tick). `Inspector.body` also re-evaluates `state.timeline.animatesAnything` (uncached, unfrozen) twice per tick when `showsOnlyAnimated` is on. `scripts/scrub-benchmark.py` didn't expose the `isEditingDrag` miss because `--control` `set Scale` toggles `onDrag(true/false)` per event.
- **Fix:** Compute per-key `moves(into:)` once per redraw in `TimelineRuler` (or freeze `Moment.changes` while `state.isEditingDrag`), and cache `animatesAnything` on `AppState` (invalidated in `timeline.didSet` alongside `keptKeyIndexAtCursor`).

### 7. Leftover `@AppStorage` section flags in `Inspector` create a `--control` isolation trap for Steps 70–73
- **Where:** `Foldscape/UI/Inspector.swift` ([L43–L67](../../Foldscape/UI/Inspector.swift#L43-L67)), `Foldscape/UI/ContentView.swift` ([L85–L89](../../Foldscape/UI/ContentView.swift#L85-L89)), `Foldscape/UI/Inspector+Cutout.swift` ([L81–L86](../../Foldscape/UI/Inspector+Cutout.swift#L81-L86))
- **Failure mode:** Every other preference was moved onto `WorkspaceState`/`ViewportState`/`TimelineViewState` with injected `UserDefaults`, but the 25 `section.*` flags remain SwiftUI `@AppStorage` on `Inspector`, isolated only by `.defaultAppStorage(state.userDefaults)` on `Inspector` itself (moving it to the window broke `--control` window opening). Any `@AppStorage` added outside `Inspector` in Steps 70c/70d/73 (e.g., `Colors Only` in a palette view, popover state, or Studio/Timeline preferences) will silently pollute real macOS `UserDefaults.standard` during `--control` runs and tests. It also prevents `WorkspaceState`, timeline key clicks, or unit tests from reading/opening sections programmatically.
- **Fix:** Move section expansion persistence into `WorkspaceState` (using its injected `userDefaults`)—or at minimum add a source test forbidding `@AppStorage` outside `Inspector.swift` and put all new Step 70–73 preferences on `WorkspaceState`/`StudioState`.

### 8. Unchecked `SliderTravel.scrubDistance(perPoint:)` and pre-pause `centreField` reset
- **Where:** `Foldscape/UI/SliderTravel.swift` ([L128–L130](../../Foldscape/UI/SliderTravel.swift#L128-L130)), `Foldscape/UI/Inspector+Fractal.swift` ([L147–L156](../../Foldscape/UI/Inspector+Fractal.swift#L147-L156)), `Foldscape/UI/InspectorRows.swift` ([L75](../../Foldscape/UI/InspectorRows.swift#L75))
- **Failure mode:**
  - `scrubDistance(perPoint:)` has no `precondition(scale == .linear)` or `perPoint > 0` check (unlike `SliderTravel.init` lines 25–26). In Steps 70–72, where `.logarithmic` (`Fog Distance`, `Bump Size`) and `.curved` (`Brightness`, `Emission`, `Bloom`) bars are common, passing `scrubPerPoint` with a non-linear bar silently computes a broken speed in normalized fraction space.
  - `centreField` passes `defaultValue: state.scene.fractal.defaultCentre[keyPath: axis]` into `scrubField`, which captures it in `onReset: { state.set(keyPath, to: defaultValue, ...) }`. Option-clicking `Center X/Y/Z` during timeline playback pauses at the shown frame and writes the *pre-play* symmetry's `defaultCentre` onto it (escaping `InspectorCheckboxTests.noViewSetsAPartItReadBeforePausing`), and Option-clicking right after typing a plane edit resets against the pre-commit symmetry.
- **Fix:** Add `precondition(scale == .linear)` and `precondition(perPoint > 0)` to `scrubDistance(perPoint:)`. Give `centreField` a dynamic `onReset` closure via `state.change(\.fractal, ...)` that reads `$0.defaultCentre[keyPath: axis]` post-pause/post-commit.

---

## Low severity

### 9. Narrow-width (`280 pt`, `241 pt` with always-on scroll bars) header & tile crowding
- **Where:** `Foldscape/UI/InspectorSection.swift` ([L66–L113](../../Foldscape/UI/InspectorSection.swift#L66-L113)), `Foldscape/UI/Inspector+DetailIterations.swift` ([L12–L26](../../Foldscape/UI/Inspector+DetailIterations.swift#L12-L26), [L97–L106](../../Foldscape/UI/Inspector+DetailIterations.swift#L97-L106)), `Foldscape/UI/Inspector+Cutout.swift` ([L48–L56](../../Foldscape/UI/Inspector+Cutout.swift#L48-L56))
- **Impact:** The 2×4 `InspectorTabBar` itself fits cleanly at 280 pt (~63 pt/tab outside the `ScrollView`), but inside the `ScrollView`:
  - An open `Detail Iterations` heading on a keyed Shape track puts chevron + title + `SectionKeys` (`52 pt`) + `Reset` + `SectionSwitch` (`24 pt`) on one row (~266 pt needed vs `256 pt` / `241 pt` available), truncating the heading. Avoid combining long section titles with `SectionSwitch` + `Reset` + `SectionKeys` in Steps 70–72.
  - When all three detail folds are enabled, the 4-up `ScrubFieldRow` shrinks each tile's text box to ~45 pt with always-on scroll bars (4-digit numbers clip), and `Cutout`'s 3-column `"Face Camera"` / `"Scoop Front"` bordered buttons sit right on the truncation edge.
- **Fix:** Wrap `Detail Iterations`' shared fold tiles onto two 2-up rows (or max 3 per row) when 3+ folds are active, compact `SectionKeys` spacing in `InspectorSection`, and keep `tileButton` labels short (or use a borderless tile-styled button matching `controlTile`) in Steps 70–72.

### 10. `ControlRegisterViewTests` blind spots on conditional modes
- **Where:** `FoldscapeTests/ControlRegisterTests.swift` ([L208–L246](../../FoldscapeTests/ControlRegisterTests.swift#L208-L246))
- **Impact:** `everyControlOnATabHasANameOfItsOwn` only mounts `EverySettingTests.changed` (`cutout.kind == .slice`, `shape.kind == .slab`, `gradientClamp == true`), so alternate-mode branches (`Cutout.sphere`, `BaseShape.sphere`/`.ring`, `gradientClamp == false`) are not verified for `ControlRegister` name collisions. As Steps 70–72 add more mode-dependent sections (ramp stops, light types, backdrops), collisions in non-`changed` modes can slip past this guard.
- **Fix:** Add a second pass (or targeted mode switches inside the test) covering alternate modes (`cutout.kind = .sphere`, `gradientClamp = false`, and in Step 71 each light kind).

---

## Checked and clean

- **State ownership & layer boundaries:** `WorkspaceState`, `StudioState`, `ViewportState`, and `TimelineViewState` hold zero back-references to `AppState`; `Model/` has zero Metal/SwiftUI/AppKit imports; `Renderer/` has zero SwiftUI/AppKit imports; `MetalViewport` remains the sole renderer-owning UI bridge (`ViewportOptions` + `readRenderInputs` wake-up stays automatically in sync).
- **`Sphere` primitive & Shape model:** `BaseShapeUniforms` (`kind = .box`, `rounding = size`) produces exact `length(p) - a` in `roundedBoxDistance()` for both 3D and 4D, `Fractal.usesExtendedStack` activates for `.sphere`, `unwarpedEstimatedBoundingRadius` uses `1.04 * a`, `Blend.swift` blends Sphere↔Sphere and morphs Sphere↔other kinds symmetrically, and `SceneFileTests` + `ExtendedStackTests.aSphereIsMeasuredAsATrueBall` verify round-trip and GPU accuracy.
- **Exposure boundaries (`AGENTS.md`):** No new external parsers, network listeners, secrets, or unapproved file I/O paths were introduced; `OrbitBenchmarkRequest` writes only under per-user `NSTemporaryDirectory()`, and `inspector-width` is clamped to `280...420` over the existing `0600` local socket.
- **Test speed & redundancy:** No redundant or slow tests were added in Batch E (`EditDragTests`, `SceneAtCursorTests`, `InspectorTabTests`, `SliderTravelTests` are all fast `.model` suites). `BoundingBallTests.morphStaysInsideTheBoundingBall` expanded from 75 to 108 GPU dispatches (`5²×3` → `6²×3`) automatically for `.sphere`, which adds real coverage and complies with the standing rule not to shrink GPU tests.

---

## Checked against the code (2026-12-26)

Each finding was read against the code by a second reader, and the result put to a fresh
reviewer, who agreed but for the weight of findings 4 and 5. Nothing blocks Step 70.

| # | Verdict | What was done |
|---|---|---|
| 1 | Unproven. `ScrubField` already ends the press when SwiftUI cancels the gesture (`gestureIsLive`), which the finding leaves out. The proposed `deinit` can't run (the event monitor holds the object), and ending the scrub at deactivation would start a new one at the gesture's next change. | The app-switch item in [hand-checks.md](../hand-checks.md) settles it. |
| 2 | Wrong. The first movement only counts towards the click's 3 points, and the scrub then starts with a movement of 0: the jump never reaches the value. | Nothing. |
| 3 | Real, narrow: only when the typed number moves the scrubbed tile's own value. | Fixed (`SliderTravel.fraction(_:startedAt:landedAt:)`). |
| 4 | Real, and Step 70's driver groups would repeat it. | In [Step 70's plan](../plan.md). |
| 5 | Real. Rare at Scale 1; Surface's dimmed rows are the likelier case. | In [Step 70's plan](../plan.md). |
| 6 | Measured before and left on purpose (step 68b-2: [timeline-and-video.md](../features/timeline-and-video.md), Decisions). `animatesAnything` stops at the first moving key, and `scripts/scrub-benchmark.py` times the slower redraw, not a faster one. | Nothing. |
| 7 | A trap, not a fault today. | A test: `ControlDispatchTests.onlyTheInspectorKeepsValuesInAppStorage`. |
| 8 | The guard is cheap; the Center reset needs animated mirrors or a half-typed plane. | The guard is in; the reset is in [bugs.md](../bugs.md). |
| 9 | The four-tile row is in the code; not looked at on screen. | In [Step 70's plan](../plan.md). |
| 10 | Real. | A test: `ControlRegisterViewTests.everyControlHasANameOfItsOwnInTheOtherModes`. |
