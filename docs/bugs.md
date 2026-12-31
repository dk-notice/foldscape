# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **The gradient ramp's histogram may still fail to follow a drag** (owner, 2026-12-30, during
  the hand checks of Steps 70-1 and 70b-2; not reproduced). The owner saw the histogram in
  **Inspector → Color** not update properly at times and couldn't say what set it off. One
  cause was found and fixed the same day: opened a fifth of a second after a change, it kept
  a wrong count
  (`GradientDriverViewportTests/aHistogramAskedForMidFrameIsCountedWhenTheFrameIsDone`). Whether that was all of it isn't
  known: with the tab open, edits sent through the control channel were followed every time,
  but a real mouse scrub of Repeat, Offset, Min or Max was not tried. Delete this entry if the
  owner doesn't see it again.
- **A palette from a photo lands on whatever scene is open when the photo has been read**
  (batch-end review, 2026-12-30; read in the code, not reproduced). **Color → Palette Library
  → From Photo…** and a photo dropped on the ramp read the image in the background
  (`Inspector+Colour.swift`, `extractAndApplyPhotoPalette` and the two drop handlers) and
  then recolor the current scene, with no check that it is still the scene the photo was
  chosen for. With a slow image (a network folder, a photo not yet downloaded from iCloud),
  opening another scene or moving to another key meanwhile recolors that one, and Auto-Key
  may add a key. A fix: keep the task on `AppState`, cancel it in `cancelTransientWork()` and
  when the cursor leaves the moment, as Mutate and the ground probe are.

## From the outside review of 2026-12-30

An outside review (Gemini, at commit `ca8f8e89`) reported 55 points. Each was checked against the
code on 2026-12-31 by reading; none has been reproduced in the app, so a fix starts by
reproducing it (a failing test where one is possible). The numbers are the review's (`T2` is its
second tier). Where its suggested fix was found wrong or incomplete, the entry says what to do
instead. The owner chose to fix all of these before Batch F (owner, 2026-12-31), grouped into
the sessions below, one after another. Points found wrong or left on purpose are in
[ideas.md](ideas.md), "Not taken".

### Session A: playback and the timeline

- **#19 Undo while playing leaves Play dead.** Quick Loops → Turntable 360°, Space, ⌘Z: the
  timeline is empty but playback is still on, so Space and Timeline → Pause do nothing, the key
  commands are greyed and the picture stays in preview until another edit. `registerUndo`'s
  closure runs `discardWorkInFlight()` and `set`, and neither pauses (only `jumpToUndoHistory`
  does). Fix: `pause()` in `discardWorkInFlight()`, together with #25, or a pending wheel move
  could be written inside the undo.
- **#25 Space within 250 ms of a mouse-wheel scroll stops playback again** and the scroll is
  lost: `play()` doesn't commit moves, and the wheel's commit timer then writes the scene, which
  pauses. Fix: `commitMoves()` at the start of `play()`.
- **#20 Zoom in, double-click focus and ⌘-double-click do nothing while a clip plays** that
  animates the camera, shape or placement (a Turntable, a 4D clip); zooming out and orbiting
  pause it. `focus(at:)`, `orbitAround(_:)` and `zoom(by:at:)` in `ViewportView.swift` start a
  probe without pausing, and its answer is dropped by `pictureStillShows`. Fix: pause first, as
  Frame Shape and Get Out do.
- **#21 A lane or track key sticks to its own position while dragged** (not on All keys): the
  ruler's `drag` re-reads the snap targets from the live timeline on each event, so the key's
  last position is one. Fix: the Curve Editor's rule (`TimelineCurveEditor.swift`: other tracks'
  moments, plus this row's keys except the dragged one), taken once when the drag begins.
- **#32 Ruler labels are wrong past one minute:** `TimelineRuler.label` rounds to whole seconds
  from 60 s up while the label step goes down to 0.02 s, so 65.5 and 66 both read "1:06"; key
  tooltips and Curve Editor readouts are off by up to half a second. Fix: keep hundredths,
  carrying the rounding (119.999 reads "2:00"); `label` has no test.
- **#11 Moving one track's key off a shared moment can leave keys closer than the minimum gap:**
  `Timeline.retimeMoment` drops the old moment from the times to keep clear of even when other
  tracks stay there (`KeyEdit`'s `timeNotes` has the same filter). Fix: take the other times
  from the tracks that aren't moving. The review's "breaks video resume" is wrong.
- **#17 The Curve Editor's Animated list** leaves out a sun, sky, glow or light that fades by
  its On switch, and lists flat settings of a light that one key alone has:
  `CurveParameter.animated(in:)` compares raw values where the plotted curve uses
  `unrolledValues`. Fix: compare those; keep the turns check.
- **#27 The gradient eyedropper, clicked during playback,** maps the playing frame's value
  through the ramp of the moment before Play (`AppState+Eyedropper.swift`). Fix: `pause()`
  first in `pickGradientStop` and `centerMaskBand`. Not the review's `shownScene.material`:
  paused, that holds the Mixer's blend, which the ramp doesn't edit.
- **#33 A pinch that macOS cancels leaves the timeline's zoom anchor stale** until the next
  pinch (`TimeScroll` in `TimeScale.swift`). Fix: a `@GestureState` guard, as
  `TimelineCurveEditor.swift` has.
- **#34 A curve handle dragged across an Undo can edit another key's handle:** `HandlePlace` is
  identified by segment number. Fix: identify by key; also end the handle drag when the edit
  drag is discarded, or each later movement records an undo step.
- **T2 #7 A Hold key inserted before a key leaves that key's in-handle,** which comes back if
  the Hold is changed in the same session (`Track.insert`). Fix: clear it. The review's
  endpoint half isn't needed.
- **T2 #9 `Track`'s `splitTurns` can give 21 turns** (range ±20) until the file is reopened.
  Fix: clamp.
- **T2 #13 The ruler's rows are identified by position** (`id: \.offset`); no symptom found.
  Fix: `id: \.element`.

### Session B: typed numbers and drags in the inspector

- **#24 Switching inspector tab loses a half-typed number,** by the tab bar or by View →
  Inspector Tab (⌥⌘1–8): the tab changes at once and the old tab's fields go before they
  commit. Fix: `FileMenu.afterEditing` in both places, as the Only Animated footer does. Try it
  once in the app first.
- **#29 In a gradient stop's popover, Move Left, Move Right and Duplicate lose a number typed
  without Return:** the popover closes in the same turn as the action that waits for typing
  (`ColourSwatch.swift`). Fix: close inside `FileMenu.afterEditing`.
- **#23 A gradient pin or midpoint dragged right after typing uses the old value for its first
  event** (`GradientRampEditor.swift` captures the target before `prepare()`); a quick flick
  can leave it. Fix: read the running value inside `apply`.
- **#22 The Light Ball hidden mid-drag** (⌥⌘1–8 with the button held) strands the light being
  moved: later light edits look dead and are overwritten at the next click in the picture.
  Fix: `.onDisappear` that ends the drag, the rule in `EditDrag.swift`.
- **#31 After a gradient pin is dragged past its neighbor, the neighbor is lit** until the
  mouse next moves. Fix: at release set the hovered stop to the dragged pin's new index when
  released on it, else none (always clearing it, as the review suggests, unlights a pin the
  pointer rests on).
- **#28 Studio → Vary's center tile freezes on a drag's first tick** instead of the scene
  before the drag. Fix: read `dragStartScene`, as `StudioBrowser` does, with the mixer
  captured beside it.
- **#30 Only Animated on the Light tab:** the Light Stack keeps its unanimated rows and its
  + and − while their On boxes vanish, and an animated Size on a light that isn't a headlight
  leaves an empty row. The second is one line (`Inspector+Lights.swift`). The first is a layout
  choice: ask the owner in the session's proposal, with the open Light-tab question under
  Step 78 in [plan.md](plan.md).
- **T2 #14 Under Only Animated, Grade and Tone Curve keep rows with no tiles**
  (`Inspector+Post.swift` marks whole rows `post.grade` and `post.curve`). Fix: the selected
  channel's tile marks.
- **T2 #12 A deleted or renamed palette's name stays in the Palette Library's name strip**
  until another tile is hovered. Fix: clear `hovered` when the saved palettes change; clear the
  last-clicked index only when names change.
- **T2 #10 Quit during a retried final-render save** shows the old "couldn't be written" alert
  and can end mid-write. Fix: wait for the retry, and don't quit if it fails.

### Session C: the renderer and the tests' own guards

- **#6 Scrolling in or double-clicking while the corner says "preparing shader…" freezes the
  app** until that kernel is compiled (seconds): `runProbe` in `Renderer+SurfaceProbe.swift`
  encodes without checking the kernel is ready, against "The window never compiles a kernel
  itself" ([rendering.md](features/rendering.md)). Fix: for zoom, an empty answer; for a
  double-click, wait for the kernel or say so, since an empty answer shows "No surface under
  pointer".
- **#9 `OrbitBenchmark`'s clock runs while the kernel compiles,** so a run after a shader
  change can report a short run or 0 fps. Fix: check the kernel is ready before the benchmark
  advances.
- **#8 If the bloom textures can't be made, the picture adds a texture that was never
  written** (`Renderer.encodePresent`). Fix: bloom 0 for that frame. The shared cache is left.
- **#7 `ViewportRenderer.commit` shadows `failure`,** so the histogram is still reported after
  a failure simulated by the tests' hook. One combined value. The rest of the review's #7 is in
  "Not taken".
- **T2 #3 `capture` can show the stop highlight of the frame before** (`captureViewport`
  passes the presented highlight with the fresh Post). Fix: `bandHighlight(of:stop:)` again.
- **#35 `scripts/test.sh` doesn't check xcodebuild's exit code or the result's `Passed`.**
  Every crash seen so far was counted as failed tests, so no false pass is known; a host that
  dies between tests could still be recorded. Fix: require exit code 0 and `Passed` before
  `scripts/record-pass.py`. Not the review's `passed + skipped == total`.
- **#36 `FogClearanceTests.sampleDistanceInvertsOpticalDepth` would pass a zero distance** in
  fog past the cap. Fix: decide the underflow exception from the test's inputs.
- **T2 #17 `PostTests.depthAberrationShiftsRedAndBlueOnly` never varies the focus ratio,** so
  aberration that ignored depth would pass. Fix: present at two ratios.

### Session D: distances inside the solid, and two color faults

Shader changes: each needs the picture check and the timing run
([howto.md](howto.md), "Timing a shader change"), and lands before Step 77, whose rule is that
no picture changes.

- **#4 Micro-bump shifts the Orbit, Cavity and Creases colors:** `radiance()` passes the
  bumped normal to `surfaceColour()`, which uses it for `onSurface()`; the tilt reaches about
  55° at Micro-bump 2. Fix: the geometric normal for `onSurface()`, the bumped one only for
  Rim and Upward Tint. A bumped case in `GradientSizeTests` would hold it.
- **#5 Tinted glass shows unabsorbed sky** where an inside ray reaches Max Distance (Mirror
  Repeat or Sphere Inversion with solid running that far). Fix: apply the absorption before
  adding the sky; not the review's "end dark", which blackens clear glass.
- **#1 Sphere Inversion's distance is unsafe from inside the solid** (`distanceEstimateCore`
  uses the linear form for a negative distance; 15,534 of 20,000 random cases overshot, the
  review's formula none). Nothing shows at the usual detail; it needs inversion with Glass,
  Subsurface or Backlight at few iterations. Fix: the review's
  `(r2 * dRaw) / (invR2 - r * dRaw)`, and an inside case in `SafeDistanceTests`.
- **#2 Twist and Bend likewise:** the stretch is widened along the step only for a positive
  distance. Fix: the same widening with the distance's size. `docs/math.md` covers the
  positive case only, for both.

### Session E: blends, files and the control channel

With the photo-palette bug above and the four entries in [tweaks.md](tweaks.md). It touches
places under `AGENTS.md`'s "Exposure".

- **#13 A sun halo appears mid-blend when one end has the sun off** (`Lighting.blend` blends
  the halo straight). Fix: `Blend.activeSide` on the sun's switch for strength and size; not
  the review's gate to 0, which fades it twice.
- **T2 #6 Slope color and angle, bloom threshold and radius, and bokeh blades drift from an
  end where the effect is off.** Fix: `Blend.activeSide`, as ripples and fog shafts blend.
- **#18 `VideoFolder.finishedFrameCount()` is case-sensitive** where its other readers are
  not, so frames renamed to capitals could let a resume replace a longer movie unwarned. Fix:
  lowercase the count and clamp the difference at 0; leave `prepare`'s cleanup alone.
- **#15 User presets are read with no size or type check** (`PresetLibrary.loadPresets`): a
  pipe or a huge `.json` in the Presets folder freezes the window. Fix: a size cap and no
  pipes or devices, resolving links first so a linked preset still works.
- **#10 `PhotoPaletteExtractor` skips its size check when an image has no size.** No harmful
  input was found (the image is refused anyway). Fix: refuse it there.
- **T2 #4 A file named just `.json` makes a blank entry** that can't be renamed or deleted,
  in presets and palettes. Fix: skip an empty name.
- **T2 #5 Drivers saved before the Material Mask are converted before clamping.** Fix: clamp
  first.
- **#16 `patch` doesn't check unknown keys inside a list** (a light, a plane): a known limit
  in [control-channel.md](features/control-channel.md), fixed here so an agent's misspelt key
  is refused; change that page with it.
- **T2 #16 `choose` doesn't match `...` to `…`** as `menu` and `answer` do. Fix:
  `ControlAlert.matchItem`.
- **T2 #15 Controls and dialog answers run inside the control channel's run-loop block;**
  nothing hangs today, but a future button that opens an alert directly would. Fix: run them
  later, as `menu` does, or a test that holds the rule.

### Sessions of their own

- **#14 Color bands jump at the first instant of a blend between ramps with different color
  counts:** `Material.expandedGradientStops(to:)` sets both halves' midpoints to 0.5. Smooth
  ramps shift a little, Step ramps visibly. The review's fix is incomplete (a Step at 0.5
  still moves): the rule is chosen on pictures.
- **#3 4D Slice changes a shape that uses Split planes, even at zero:** `iterate4D` folds
  through every plane again after the split fold; 3D doesn't. A fix changes every saved scene
  with both and needs the Unfold solidity check. The owner chooses in the proposal between
  that and a line in [shape.md](features/shape.md)'s Known limits.
- **T2 #1 Subsurface is weaker than set on a part-metal surface** (about a quarter scatters
  at Metal 0.5 where half should). The review's fix needs the leftover matte branch
  re-weighted; `FurnaceTests` and the picture check.
- **T2 #2 A headlight carried ahead darkens surfaces nearer than its bulb's radius** (the
  whole ball is sampled). The fix changes every such headlight's soft shadows, so it comes
  after Step 77 as a change of its own, not inside it.
