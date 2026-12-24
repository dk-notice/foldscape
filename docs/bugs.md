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
