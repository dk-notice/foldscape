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
  - [Step 67c] Shaders: `foldOnce` and `foldThroughPlanes` are the range versions with fixed bounds (about 28
    lines; needs a timing run, `docs/howto.md`); the smooth-fold fillet (4 copies) and the light
    fall-off (3 copies) could each be one inline function (check the reference pictures).
  - [Polish audit] `Fractal`'s bounding radius repeats its main-stage sums for the detail stage (about 20
    lines); left alone because the number goes to the GPU and the order of additions is its last digit.
  - [Step 67c] Tests: one "run a test kernel" helper would replace about ten copies of the compute
    boilerplate (about 110 lines); three offscreen-viewport harnesses could be one; five suites
    make their own `Renderer()` where `ReferenceImageTests.renderer` could be shared (faster
    runs); `megastructureFixture` reads the source folder where the bundle has the file.

- **The docs pictures are out of date** (seen 2026-12-24, checking the housekeeping's shader
  fixes): `scripts/docs-pictures.sh` on `main` writes 72 of the 91 pictures differently from the
  committed ones, last rendered 2026-12-21, before steps 66b to 67b. How big the differences
  are wasn't looked at. Run the script, look at what changed with the owner, and commit. Step 67c-1
  moved a few of East Gate's pixels as well (the compiler's rounding;
  `docs/features/rendering.md`, "Fewer copies of the distance function").
- **`normalAtEnd()` in `DebugViews.h` is never called** (seen 2026-12-24: the Metal compiler
  warns "unused function" when the shaders are compiled by hand). Delete it, or find what
  stopped calling it.
