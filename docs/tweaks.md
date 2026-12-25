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
  - [Step 68a-1b] `PresetsMenu` saves a preset with `state.studio.presetLibrary.saveUserPreset(…)`
    and then `reloadUserPresets()`, twice, while rename and delete are single `StudioState`
    methods that reload themselves: a `StudioState.saveUserPreset` that reloads only after a
    save that worked (as now) would say it once (step 68a-1a's review, 2026-12-25).
  - [Step 68a-1b] `AppState.swift` (about 1,200 lines since step 68a-1a) splits by concept into Launch and Keys extensions
    (its workspace and preset code left for `WorkspaceState` and `StudioState`); `FoldscapeApp.swift` holds the app, four menus and the
    `AppDelegate`; `ControlRegister.swift` holds the register and the registering controls. Each
    move means updating the docs and `InspectorCheckboxTests` that name those files.
  - [Polish audit] `Fractal`'s bounding radius repeats its main-stage sums for the detail stage (about 20
    lines); left alone because the number goes to the GPU and the order of additions is its last digit.

- **Left from the tests-still-lean pass** (step 67c-3, 2026-12-25; found by read-only helpers,
  not checked against the code, every saving an estimate). The owner took the changes that keep
  the same protection (step 67c-4a) and not these (2026-12-25): they run on kernels that are
  already compiled, where no test takes over `3.5 s`, and each gives something up. The pass's
  list of tests to remove was dropped (owner, 2026-12-25).
  - Smaller renders, against the rule that no GPU test is shrunk to save time (`state.md`):
    `GlossRenderTests`' three 1,024-sample "settled" renders (try 256);
    `ThumbnailRendererTests`' queue tests at 32 × 24 and one sample, and its 896 × 672
    references at half the samples; `MutationTests` with fewer variations where every slot fails
    by design (`count: 8` → 2, 25 chained steps → 8); `CutoutTests` renders its sliced geode
    twice.
  - Fewer kernels to compile after a shader edit, each giving up a little: `BoundingBallTests`'
    sweeps draw a random plane count and option mix per trial (about 525 small test kernels):
    draw from a few fixed mixes. `MengerAndScheduleTests`' 4D crease test copies the mid-fold, a
    4D kernel of its own. `ThumbnailRendererTests`' shared-kernel test uses Fossil Reliquary
    where a one-option shape would do. `CutoutTests`' obsidian geode may be a kernel no other
    test compiles.

- **`normalAtEnd()` in `DebugViews.h` is never called** (seen 2026-12-24: the Metal compiler
  warns "unused function" when the shaders are compiled by hand). Delete it, or find what
  stopped calling it.
