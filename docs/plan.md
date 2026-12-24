# Build plan

The work ahead, in order. Each step ends with something visible on screen (or a measured result),
committed. What is already built, batch by batch and step by step, is in
[finished.md](finished.md); how each feature works now and why it is built that way (its
"Decisions") is on its page in `docs/features/`; the detail of a step is in its commits
(`git log --grep "Step 22d"`). Until 2026-12-02 each step also had a note in `docs/steps/`; the
last commit that has them is tagged `step-notes-archive`.

# Part 2 — improving a working app

How it works (revised with the owner, 2026-12-15):
- **Steps & cadence:** work one focused step per branch and per fresh session, stopping to confirm
  the plan before changing code. Completed batches 1–4 are summarized in the `Finished steps` table
  of `docs/finished.md` and documented in `docs/features/` (their old outline prose was trimmed on 2026-12-15).
- **Cleanup & review:** run `scripts/test.sh`, `scripts/check-tests.py`, and `scripts/check-docs.py`,
  plus a fresh-eyes code review on the branch diff before merging. Keep Metal validation at batch
  ends; drop the heavy 7-agent code-only doc-polish ceremony (owner, 2026-12-15).
- **Versions:** skip per-batch version bumps and GitHub Releases while only the owner uses the app
  (owner, 2026-12-19); keep batch-end checks, and tag/notarize a release (`docs/features/releases.md`)
  only when ready for a public milestone. `v2.0` was the creative arc of Steps 48–51, replacing the
  old Batch 8 deep-zoom gate (owner, 2026-12-15).

## Visual target (owner, 2026-12-15)

Matte mineral, coral, bone, and carved-stone KIFS macro photography plus smooth, hypnotic
shape-morph loops (inspired by Tamas Melykuti's Kaleo gallery at
https://blood2oo1.github.io/fractals/gallery/index.html):
- Two main framings: museum specimens floating on pure black or soft cyclorama vignettes, and
  wall-to-wall macro close-ups with deep shadow in crevices.
- Color that follows structure (symmetry veins, cavity-to-tip gradients, restrained mineral tones)
  plus glowing emissive pockets inside dark cavities.
- Visual discovery by eye—no fractal math required to find interesting shapes and build morph loops.

---

## Upcoming steps (recommended, owner OK'd, 2026-12-24)

Batches A, B, C and D are built ([finished.md](finished.md)). What is left before the Polish
batch, in order: close Batch D, make the tools faster, then redesign the inspector. No new
rendering or shape feature is scheduled before the release; the parked candidates are in
[ideas.md](ideas.md).

### Closing Batch D

- **Batch D end checks** (`docs/howto.md`, "Batch-end checks"): the Metal validation run, a
  fresh-eyes review, trimming `state.md`, and the tests-still-lean check.
- **Housekeeping** (a `/light-step` session): every entry in [bugs.md](bugs.md), and from
  [tweaks.md](tweaks.md) the Antigravity sandbox line and the `scripts/docs-pictures.sh` time.
  Three of the bugs are tests that failed once and were never reproduced: remove the likely
  cause, run the full suite several times, and report it as that, not as a confirmed fix.

### Step 67c: Faster shader compiles and test runs

Nothing changes on screen. Done when the measured compile times are lower and no picture
changes (the reference images and the docs pictures). It comes first because every later step
runs the tests many times.

- **Slim the kernels.** Measured 2026-12-24 (baseline and what was tried and dropped:
  `docs/features/rendering.md`, "The window never compiles a kernel itself"): `1.4 s` plain,
  `3.7`–`7.1 s` for Menger fold with mid-fold split planes, `72.5 s` for the slowest 4D
  combination timed. The window no longer hangs meanwhile, but the old picture stays that long,
  and it sets the length of a cold test run. The cause: the distance function and the marcher
  are copied into every place the path tracer uses them. Tried on scratch copies, compile time
  only (render speed and bit-identical pictures not checked):
  - 4D kernels carry the 3D loop too: `evaluateDistance()` and `colourSources()` test
    `hasSlice4D && fractal.sliceParams4D.w != 0.0`, and both come from the same Boolean. Testing
    the function constant alone: `72.5 → 40.0 s`.
  - `noinline` on four functions that run at most once per hit (`subsurfaceRandomWalk`,
    `volumetricFogLight`, `surfaceCurvature`, `microBumpNormal`): plain `1.4 → 1.0 s`, Menger
    with split planes `3.7 → 1.9 s`, with fold repeats `7.1 → 2.8 s`.
  - Both together: the slowest 4D kernel `72.5 → 7.9 s`.

  Not tried: `noinline` on `iterate4D()` alone and on the other once-per-hit code (the glass
  interior march, the debug views, `translucencyLight`), and not unrolling the fold-pass loop
  (`MaxFoldPasses`), which may be why fold repeats double the compile. Each needs a timing run
  (`docs/howto.md`, "Timing a shader change") and the check that no picture changes. Smaller
  kernels would also shrink the binary archive.
- **Only some pictures from `scripts/docs-pictures.sh`:** an option naming the pictures to
  render, for a step that only adds some (the script renders every preset at 512 samples each
  time; about 3.5 minutes reported after Step 65b). A step that changes the path tracer still
  needs the full run: that run is the check that no existing picture changed.
- **Riders from [tweaks.md](tweaks.md)**, "Simplify candidates left over": the Shaders entry
  (it needs the same timing run and picture check) and the Tests entry (shared test-kernel
  helper, harness and renderer).
- **Open, after the slimming is measured:** whether `Slice4DTests`' unfold loop over every
  built-in preset is still worth its compile time ([ideas.md](ideas.md), "Profiling and code
  cleanup"). Re-measure, then ask the owner; cutting its coverage is the owner's call.

### Batch E — Inspector redesign

Read the [inspector review](research/inspector-review.md) before proposing Batch E work. It
holds the owner's choices (**Chosen**) and what each step's proposal still has to settle
(**Open**).

- **Scrubbable number fields** (drag to change, click to type) wherever a single number is
  edited, in place of the tactile instruments first planned (owner, 2026-12-24; the list is
  under "Dropped from the plan"). The light balls, color swatches and gradient ramp stay.
- One row of six named tabs (Shape, Surface, Light, World, Camera, Post) and the nine Shape
  sections in UI-012 (recommended, owner OK'd, 2026-12-23).
- Every step keeps precise entry, live preview, Undo and Timeline marks, and leaves document
  keys and animation tracks independent of where a control appears.
- **Only Shape has been reviewed.** Each other tab's step starts with a walkthrough with the
  owner, recorded in the review, just before the step, so it is judged on the real number field
  and tabs and not on sketches (recommended, owner OK'd, 2026-12-24).

The steps, each building on the one before:

- **Step 68a: UI structure cleanup** *(recommended, owner OK'd, 2026-12-20)*
  Behavior-neutral: the app looks and works exactly the same, and the full test suite and docs
  pictures don't change. A separate step so a problem in Step 68b can't come from the
  reorganizing. Starting point (exact scope is the proposal's call): the `AppState` split
  sketch in [finished.md](finished.md), Batch B end checks.
  - Split `AppState` by area (`WorkspaceState`, `TimelineViewState`, `ViewportState`,
    `StudioState`), with `AppState` kept as the document, undo, file and export coordinator and
    one `cancelTransientWork()` in place of the cleanup now repeated in `load`, `loadSnapshot` and
    `sendSnapshotsToMixer`.
  - Extract a small drag-and-undo modifier (`@GestureState` cancel, `FileMenu.endTyping`,
    `beginEditDrag`/`endEditDrag`) for Step 68b's number field to build on.
  - Split the Inspector view files along the lines the later steps replace them.
  - Riders from [tweaks.md](tweaks.md), "Simplify candidates left over": the file splits
    (`AppState.swift`, `FoldscapeApp.swift`, `ControlRegister.swift`) and the repeated pill
    label, panel resize handle and `SliderBar` blocks.
  - **Cross-layer types between `Renderer/` and `UI/`** (Batch C fresh-eyes review, 2026-12-21;
    `PreviewSize.swift`, `OrbitBenchmark.swift`, `Renderer+CameraProbes.swift`,
    `UI/VideoRender.swift`): move plain preference and value types (`PreviewResolution`,
    `PreviewFrameRateFloor`, thumbnail constants) into `Model/`, keep `OrbitBenchmark`'s
    env/file/quit orchestration and `Mutation`'s retry policy out of `Renderer/`, and route
    `VideoRender`'s frame encoding through `FinalRender` or a `MetalViewport` closure.
  - **`MetalViewport.updateNSView` keeps a hand-maintained tuple of observed render inputs**
    (Batch A fresh-eyes review, 2026-12-20): a new observed viewing property on `AppState` that
    isn't added to it fails to wake a converged, paused `MTKView`. A grouped viewing-options
    snapshot (keeping `OrbitBenchmark` flat) would end the manual list.
- **Step 68b: The scrubbable number field and the Reset rule**
  The one control every later step is built from, tried on the Fractal section at the narrowest
  inspector width (280 pt). Settles the review's shared number gesture (drag anywhere relative
  to the starting value, subtle background range-fill bar inside each tile, Option for ten
  times finer, Option-click per-field reset, click to type, whole steps and arrow keys for
  Iterations) and Reset behavior (`Fractal → Reset` restores `Center` to the active symmetry's
  default form; UI-009, recommended, owner OK'd, 2026-12-24).
  - Open: scroll to nudge while hovering. It must not fight scrolling the inspector (a modifier
    key, or only after resting on the field); SwiftUI's scroll events are limited on the Mac, so
    it may need a small AppKit piece, as the viewport has. Technique: CompactSlider's
    `+ScrollWheel.swift` (https://github.com/buh/CompactSlider, MIT).
  - Open: keyboard focus and arrow keys on every field.
  - **Measure dragging and scrubbing on a keyed scene** (Time Profiler while scrubbing between
    keys and while dragging a field on a key), since scrubbable fields make it matter more, and
    fix only what shows. Read from the code in steps 20c and 40c-2, not profiled:
    1. `AppState.scene` is worked out again by every inspector row's getter, about 50–100 times
       per redraw, and between keys each is a full blend: cache it, cleared when the timeline or
       cursor changes.
    2. The Mixer and Timeline menus read `timeline` and `mixer` in the App body, so every menu
       rebuilds per mouse event while scrubbing: move them into `Commands` structs reading a few
       stored facts (has keys, key at cursor, can keep mix …) that change only when a fact flips.
    3. The ruler redraws all key marks and ticks on every inspector edit.
    4. Each mark's hover text (`changeSummary`) is rebuilt on every ruler redraw, and the
       inspector's marks (`animatedPaths`, then `SettingMarks.covers` per row) on every inspector
       redraw: keep both per timeline.
    5. The strip and the inspector each keep a `KeyChangeCache`, and an edit on a key misses
       both, so the JSON comparison runs about 8 times per mouse event: share one cache and keep
       each key's saved values.
    6. `Timeline.moments(in:)` is built about 40 times per scrub event.
    7. Between keys each track blends the whole scene and copies only its part, and the lights'
       camera yaws are worked out even when no light follows the camera (an `@autoclosure` in
       `Blend.swift` would skip them).
- **Step 68c: The six tabs**
  The existing sections moved under Shape, Surface, Light, World, Camera and Post (UI-010,
  UI-011), none redesigned yet, so control channel names change once. Settles the review's
  integration check (shortcuts, Mutate, Mixer, Timeline marks, the animated filter and the
  [control channel](features/control-channel.md)) and its open points (animation dots, Only
  Animated in a footer, widths of 280, 300, 310 and 420 pt, and whether minimum width should
  move from 280 to 300 pt).
- **Step 69a: Shape — Fractal and Base Shape** (UI-013 to UI-017, UI-005 to UI-009, UI-015)
  Symmetry and Form menus above two rows of scrubbable numbers; the layout omits Reach. A new
  **Sphere** primitive, with each primitive showing only its own numbers. Rounding scrubs
  within its effective range. The range trials in the review.
  - Open: a Morph slider to fine-tune or remove a morph that Keep Mix left
    ([ideas.md](ideas.md), "Exploring").
- **Step 69b: Shape — Folds, Fold Transforms and Detail Iterations** (UI-018 to UI-022)
  Drag reordering of mirror planes, one undo step per move. Independent Menger, Box and Sphere
  switches (dropping the combined Box & Sphere master switch); Menger reveals Split, and a
  value two active features share shows in both places as one stored value (UI-022). X/Y/Z rows
  for Fold Transforms ordered After and Rotation Step first, then Between, then Before
  (recommended, owner OK'd, 2026-12-24). Open in the review: the Detail Iterations layout.
  - **Blend policy for the switches** (Batch B focused review, 2026-12-20; `Blend.swift`):
    decide whether discrete toggles with no neutral value (`boxFold`, `mengerFold`,
    `midFoldSplit > 0`, a one-sided non-`.same` `IterationSchedule`) should switch once at 50 %
    through `Blend.choice`, as `SpaceWarp` and a both-enabled `IterationSchedule` do, instead of
    popping on at 0.1 % and off at 99.9 %; and check `Cutout.blend`'s retraction radius under
    unbounded `SpaceWarp` repetition.
- **Step 69c: Shape — Space Warp, 4D Slice, Cutout and Placement** (UI-023 to UI-026)
  Mirror Repeat toggled directly by independent X, Y and Z axis buttons (no separate Off /
  Mirror row; all three off = Repeat off), each keeping its spacing across off and on; one
  shared Max Distance. Two rows of numbers for the 4D Slice. Face Camera, Flip Side and an
  **Edit Cut Face Material →** jump link kept visible in Cutout (recommended, owner OK'd,
  2026-12-24). Three rows for Placement, with Size as a multiplier.
- **Step 70: Surface**
  Starts with the walkthrough (UI-027's proposed order, UI-001 and UI-028's color placement),
  which is where the colors are reworked. It may split in two if that turns out large. Ideas to
  weigh there, none agreed ([ideas.md](ideas.md)): draggable gradient stops and a histogram of
  surface values (in the review), soft fold-color edges, color by face, finer gradient bands,
  surface weathering.
  - Owner asked (2026-12-24), not yet agreed: replace the passive Gradient strip and `Colors`
    swatch row/stepper with a direct-manipulation ramp (click bar to add, drag pin off to remove,
    movable stop positions, midpoint diamonds for band width, `Smooth`/`Linear`/`Step` curve,
    surface-value histogram above the bar, viewport hover/click probe to drop or select a stop at
    a clicked fractal spot, and stop-hover band highlight in post without restarting accumulation;
    Photo Palette Drop and swatch color/emission popovers kept). Still to settle: max stop count
    (e.g. 8), Mixer/Timeline blend rule for stops at different positions, whether viewport probing
    uses a modifier key or eyedropper toggle, and whether the step splits into 70a (ramp/shader)
    and 70b (histogram/probe/highlight).
- **Step 71: Light and World**
  Starts with the walkthrough. The Sun Size range trial (UI-002) and the review's Match Sky
  note. Ideas to weigh there, none agreed: click to light a spot, a headlight off to one side,
  a procedural studio dome, studio flags and black cards.
  - Owner asked (2026-12-24), not yet agreed: give the Sun an explicit On/Off toggle (preserving
    its brightness/angles and muting the sun disc/halo when off), treat the Headlight/Lantern as
    its own dedicated toggleable light, and make **Local** the default when adding extra lights
    while keeping Directional available as a secondary option (plus per-light mute toggles). Still
    to settle in the Step 71 walkthrough: whether the Headlight stays one of the 3 extra-light
    slots or gets its own dedicated slot, how old files/moods map, and whether Directional is a
    compact `Parallel` toggle or a `Local | Directional` choice.
- **Step 72: Camera and Post**
  Starts with the walkthrough. The Aperture, Bokeh and Chromatic Aberration range trials
  (UI-003, UI-004). Ideas to weigh there, none agreed: an aspect ratio lock, roll, lens shift,
  orthographic projection, tilted focus and focus stacking ("Photographic framing and focus").
- **Step 73: The rest of the window**
  Starts with the walkthrough of the Studio, Mixer, Timeline, menus, dialogs and export, which
  the review hasn't covered. Rider from [tweaks.md](tweaks.md): the Curve Editor and
  `TimelineRuler` sharing one scale. Ideas to weigh there, none agreed: a one-line description
  under each section heading, and the timeline extras ("Timeline lanes, later").

### Polish batch (placeholder; recommended, owner OK'd, 2026-12-20)

Starts when the owner says building is done. Steps are written then, from the audit's findings.

- **Feature freeze:** recorded in `state.md` as the owner's decision, so no session (Claude Code
  or Antigravity) builds a new feature until the batch is done.
- **Audit (read-only):** one reviewer per factor below, given the code and the factor only, each
  reporting ranked findings with a concrete failure case; a second, independent audit from the
  other agent (Claude Code or Antigravity). Nothing is fixed during the audit.
- **Known inputs to the audit:** the parked guards and cleanups in [ideas.md](ideas.md),
  "Profiling and code cleanup", and what is left of "Simplify candidates left over" in
  [tweaks.md](tweaks.md).
- **Triage:** findings go to `docs/bugs.md`, `docs/tweaks.md` and `docs/ideas.md`; the owner
  picks fix / keep / drop with `/triage`.
- **Fix in priority order** (factors 1–3 first), each fix a normal step or light session with a
  test written first; then hand-check sittings through `docs/hand-checks.md`.
- **Re-score** with a fresh reviewer that isn't shown earlier scores, then a public release.

Factors, with scores from a Claude review on 2026-12-20 and the targets (done when every factor
meets its target):

| # | Factor | 2026-12-20 | Target |
|---|---|---|---|
| 1 | Correctness and silent failure modes | 6 | 8 |
| 2 | Security, trust boundaries and data integrity | 8 | 9 |
| 3 | State ownership, concurrency and lifecycle | 6 | 8 |
| 4 | Architecture, layer boundaries, single source of truth | 7 | 9 |
| 5 | Failure handling, recovery and debuggability | 7 | 8 |
| 6 | Test signal and blind spots | 7 | 8 |
| 7 | Structural performance and resource ceilings | 6 | 8 |
| 8 | Changeability and future-edit safety | 7 | 8 |
| 9 | Simplicity vs. premature abstraction | 8 | 9 |
| 10 | Readability, naming and doc truthfulness | 7 | 9 |
| | Overall | about 7 | about 8.5 |

---

## Optional / lower-priority backlog (only if missed later)
- **Fly camera (WASD):** only if deep interior presets like `Bioluminescent Cavern` feel cramped with orbit, Shift-pan, scroll-toward-pointer, and `Get Out`.
- **Double-float deep zoom (~10⁻¹²):** only if the ~10⁻⁵ float zoom wall gets in the way of making pictures (research stays in `docs/research/deep-zoom-precision.md`).

## Dropped from the plan (owner, 2026-12-15)
- **Mandelbulb** (second formula family — narrow visual fit for the target aesthetic).
- **True Mandelbox mode (`+ p₀` per iteration and negative scale, optional 47b)** — evaluated side-by-side on a render sheet in Step 49 and skipped; leans cubic/mechanical with floating edge dust and adds a second formula mode, whereas per-plane offsets already unlock rich organic craters, hollow cages, and webs inside KIFS.
- **Batch 8 ("Zoom forever" / unpublished 3D perturbation to 10⁻⁵⁰)** — research-grade complexity
  that doesn't work with sphere folds or organic shapes and isn't needed for macro stills/clips.
- **Batch 9 (KIFS buildings / architectural-only shape editor)** — shifted away from architectural-only
  focus.

Dropped on 2026-12-24 (owner):
- **The tactile instruments** first planned for Batch E, in favor of scrubbable number fields:
  the Symmetry Triangle, the 4D Unfold rotary dial and Tilt Pad, the Cutout Orientation Sphere,
  the on-canvas ghost Cutout plane and ViewCube, the Neutral Material Pad, the Interactive
  Gradient Strip, the Kelvin Temperature Strip, the Focus & Depth-of-Field Scale and the 3-Zone
  Color Grading Wheel. The exposure histogram and focus peaking that came with them are not
  built either: they are readouts, so they can come back as ideas if missed.
- **Exploration sandbox & physical play** (old Step 70): the Latch & Experiment sandbox,
  Hold-to-Bypass, the Darkroom Light Table and USB MIDI / gamepad control.
