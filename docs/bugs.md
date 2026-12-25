# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Two tests failed once each in a full run while kernels were compiling** (2026-12-23, test
  warm-up; neither reproduced, each passed in every other run, about ten of them):
  `ControlRegisterViewTests/inspectorPopoversRegisterUnderOwnSectionsAndRunActions`
  (`set Color/Gradient Color 1 = …` didn't answer `ok`; that run had no warm-up) and
  `ViewportRendererControlTests/waitForSamplesWaitsForNewSceneWhenSceneChangesMidWait`
  (`harness.view.isPaused` still true after one `Task.yield()`). Guess: both count on another
  task or a view update having run after a single yield, which a busy main thread doesn't promise.
- **`ViewportRendererTests/aFailedFrameIsNotReportedAsDrawn` failed once in a full run**
  (2026-12-24, step 65g: "no frame was drawn in 30 s"; passed alone and in the next full run,
  with no change to the viewport's code in between). Another copy of Foldscape was rendering
  on the same Mac at the time. Guess: the offscreen view's frames were starved while the GPU
  and the main thread were busy.
- **Stop is ignored while a final render is paused** (found reading the code in the whole-project
  simplify, 2026-12-22; not reproduced): `FinalRender`'s wait loop (`waitWhilePaused`) sleeps while
  the window follows the mouse and doesn't look at `isStopping`, so Stop pressed then only acts
  once the pause ends.
- **`docs/how-it-works.md` names shader things that no longer exist** (simplify review,
  2026-12-22): `placedStepLength()`, `placedClipToCopies()`, a Space Warp "Tile" mode, a `Glow`
  in Post and a glow "in the sum's alpha" are in its shader sections but not in
  `Foldscape/Shaders` or the model. `scripts/check-docs.py` doesn't catch them.
- **`docs/features/surface.md` still describes plane colors and `Material.forOlderFiles`**
  (simplify, 2026-12-22): its decisions list ("Always seven plane colors…", "A field missing from
  a file means its old value…") and `docs/features/files-and-presets.md` (a `planeColours`
  example) describe fields that were removed; `docs/howto.md` ("Adding a scene part") also still
  mentions "the three `forOlderFiles`". Check each against `SceneFile` and rewrite.
- **`scripts/benchmark.sh` carries on after Ctrl-C** (simplify review, 2026-12-22; read, not
  run): its `trap cleanup INT TERM` quits the app but doesn't exit, so the script ends with a
  misleading "No benchmark result appended". `window-picture.sh` adds `trap 'exit 1' INT TERM HUP`.
- **`KeyChanges.changeSummary(limit: 1)` would read `lines[-1]`** on a row with several tracks
  (simplify review, 2026-12-22; latent: no caller passes a limit below the default 8).
- **Translucency's backlight disappears when the scene has an extra light** (Batch D end review,
  2026-12-24; read in the code, not rendered): with one or more extra lights, `radiance()` drops
  every light behind the surface before `evaluateLight()` runs (`directionalLightWeight()` and
  `extraLightWeight()` return 0), and translucency is light from exactly those. With the sun
  alone the backlight is added. So adding even a very dim light can darken a translucent shape.
  The only translucency render test uses the sun alone. Fix: a non-zero weight for a light behind
  a translucent surface, and a test that a sun-only scene matches the same scene with a
  near-black extra light.
- **Glass uses the Roughness slider inside, not the roughness at the hit** (Batch D end review,
  2026-12-24; read, not rendered): the exit surface in the glass interior march reads
  `material.roughness` (`PathTracer.h`, `glassAlpha`), while the entry uses the value
  `surfaceColour()` resolved from the Roughness driver or Cut Face. With the driver on and the
  slider at 1 (which the inspector then disables), a polished front has fully frosted exits.
  Breaks the rule in `state.md` ("Roughness, Metal and Coat at a hit…"). Fix: carry the entry's
  alpha with the path, as `volumeTint` is.
- **Translucency glows from a light the ground or thick solid hides** (Batch D end review,
  2026-12-24; read, not rendered): `evaluateLight()` adds `translucencyLight()` before the
  shadow test, and only the wall's own thickness is probed. A sun below an opaque ground still
  lights thin edges. At least `groundBlocks()` could be asked first; the rest may be a known
  limit for `docs/features/surface.md`.
- **A short re-render to the same movie replaces the whole movie and removes kept frames**
  (Batch D end review, 2026-12-24; read, not run): the video record doesn't hold the stretch, so
  `video start out.mp4 from=2 to=4 on-existing=resume` after a full render with `keep-frames=on`
  counts as the same video: the 2-second movie replaces `out.mp4`, and with `keep-frames` off the
  stretch's frames are deleted from the kept set. The `same-video` refusal doesn't say a movie
  will be replaced. The dialog's Make Movie path does the same.
- **An urgent kernel request that joins a queued compile waits its turn** (Batch D end review,
  2026-12-24; read, delay not measured): `Renderer.sharedBuild` returns the task already under
  way, queued at normal priority, so the window's `urgent` is lost when a thumbnail asked for
  the same kernel first. Fix: keep the operation beside its task and raise its priority.
- **Quit right after a cold launch may wait for queued cache additions** (Batch D end review,
  2026-12-24; suspected, not measured): on termination `PipelineCache.flushNow()` waits on the
  main thread behind every queued `addComputePipelineFunctions`. Measure a Quit just after a
  launch that compiled dozens of kernels before changing anything.
- **A kernel the system can't compile quits the app** (Batch D end checks, 2026-12-24; seen only
  under Metal shader validation): when Apple's compiler process (`MTLCompilerService`) dies
  mid-compile, `Renderer.makePipeline` stops the app with a `fatalError`. Under validation the
  compiler ran out of memory 15 times in one run; never seen in a plain run. A gentler end
  (retry once, then a notice) would need a decision on what the viewport shows meanwhile.
