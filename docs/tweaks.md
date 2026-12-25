# Tweaks

<!-- template:start intro -->
Tiny changes noticed while using or reading the project: a default, a label, a range, a stale
comment. They are done together in a `/light-step` session. An entry says what was seen, where and when, and what to do. A finished tweak is deleted from here in the
commit that makes it. Bugs are in [bugs.md](bugs.md); bigger ideas in [ideas.md](ideas.md).
<!-- template:end intro -->

- **Simplify candidates left over** (whole-project simplify, 2026-12-22; found by six read-only
  reviewers, not applied because each needs a look on screen, a timing run, or touches many docs).
  Each rides with a step in [plan.md](plan.md), named in brackets:
  - [Step 73] Timeline: the Curve Editor's `TimeScale`, `Follow`, snapping, tick loop and zoom buttons copy
    `TimelineRuler`'s (already drifted: minor-tick opacity 0.4 against 0.35); one shared scale
    type would save about 65 lines. Its handle geometry is also worked out twice (stems and knobs).
  - [Step 68a] The "pill" segment label is written five times (inspector tabs, Studio tabs, Vary, Front/Rim);
    the panel resize handle twice (Inspector, Studio Drawer); `SliderBar` repeats its
    gesture-ended and begin-drag blocks.
  - [Step 68a] `AppState.swift` (about 1,500 lines) splits cleanly by concept into Launch, Presets,
    Workspace and Keys extensions; `FoldscapeApp.swift` holds the app, four menus and the
    `AppDelegate`; `ControlRegister.swift` holds the register and the registering controls. Each
    move means updating the docs and `InspectorCheckboxTests` that name those files.
  - [Polish audit] `Fractal`'s bounding radius repeats its main-stage sums for the detail stage (about 20
    lines); left alone because the number goes to the GPU and the order of additions is its last digit.

- **Tests-still-lean pass, step 67c-3** (2026-12-25; six read-only helpers, one per group of test
  files; findings not marked "checked" were not checked against the code, and every saving is an
  estimate). Warm, no suite's longest test is over `3.5 s`, so little time is to be had here: the
  worth is in the flaky test, the cold run and less to read. Which of these are done is the
  owner's choice ([plan.md](plan.md), Step 67c-4); each sped-up test is proven as
  `docs/howto.md`, "Tests still lean", says.
  - Same protection, cheaper or steadier:
    - `FinalRenderTests/stopWhilePausedEndsTheRender` waits a fixed 10 s ([bugs.md](bugs.md)):
      let `shouldPause` count its calls and give up after about 200, await the task, and expect at
      most one more call after `stop()` (checked: the wait is as described).
    - `InspectorMarkTests` (`3.2 s`, the second-slowest test alone): `tag(_:covers:)` builds a
      regex for every tag and path pair and `tags()` reads the source again in each test (checked).
      `InspectorCheckboxTests` (`1.0 s`): skip lines without `state.` before matching, read the
      files once.
    - Compile before rendering, off the main thread (`docs/howto.md`, "Writing a test"):
      `Slice4DTests` at the test that turns smooth folds and the cutout off, and
      `SpaceWarpGPUTests`' 4D, Menger, cutout and warp render. `PipelineKeyTests`' sweep could
      collect its kernels and compile them side by side.
    - Fewer or smaller renders: `GlossRenderTests`' three 1,024-sample "settled" renders (try
      256); `ThumbnailRendererTests`' queue tests at 32 × 24 and one sample, and its 896 × 672
      references at half the samples; `MutationTests` with fewer variations where every slot fails
      by design (`count: 8` → 2, 25 chained steps → 8); `GroundTests` and `GlossTests` measure a
      shared scene or list once; `FogClearanceTests` one `TestGPU` for its 22 cases;
      `CameraMoveTests`' real 500 ms wait → 50 ms; `CutoutTests` renders its sliced geode twice.
  - Cold compile, each giving up a little: `BoundingBallTests`' sweeps draw a random plane count
    and option mix per trial (about 525 small test kernels): draw from a few fixed mixes.
    `MengerAndScheduleTests`' 4D crease test copies the mid-fold, a 4D kernel of its own.
    `ThumbnailRendererTests`' shared-kernel test uses Fossil Reliquary where a one-option shape
    would do. `CutoutTests`' obsidian geode may be a kernel no other test compiles.
  - Removals, each needing the owner's OK (no time to speak of): duplicates
    `MutationTests/safeLookMutationReturnsNilWhenNoCandidateMeetsBrightnessFloor` and
    `isCameraInsideDetectsDepthOfFieldLensOverlap`, `SceneModelTests/codableRoundTrip`,
    `RenderFileNameTests/aSecondLaterIsAnotherName`, `TimelineTests/easingShapes`, three of
    `UndoTests`' one-drag-is-one-step tests, `ExtraLightTests`' bulb-grows-with-size test,
    `ViewportRendererControlTests/captureViewportWritesPNGWithExactSizeAndEmbeddedScene` (its two
    extra checks moved); low value `TimelineTests/emptyTimelineHasNoPicture` (it tests a test
    helper; checked), `TimelineActionsTests/goToEndJumpsToTimelineLength`, `FogModelTests`'
    uniforms wiring, `WorkspaceModeTests`' label strings, `SampleSettingsTests`' menu arrays, and
    `SmoothFoldingTests`' second render of the same scene; `GradientAgreementTests`' `source`
    arguments all compute the same thing.

- **`normalAtEnd()` in `DebugViews.h` is never called** (seen 2026-12-24: the Metal compiler
  warns "unused function" when the shaders are compiled by hand). Delete it, or find what
  stopped calling it.
