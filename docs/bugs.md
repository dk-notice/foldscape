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
- **The shader-validation run of the tests no longer completes** (Batch E's batch-end checks,
  2026-12-30; seen twice, in two ways). Under `TEST_RUNNER_MTL_SHADER_VALIDATION=1`
  (`docs/howto.md`, "Metal validation run") Apple's `MTLCompilerService` crashes while
  compiling the instrumented kernels (15 crash reports that evening). A full run fails at
  launch, where the test host compiles its learned kernels side by side ("The test runner
  hung before establishing connection"); a run of every suite by name, which skips that
  warm-up, stops after a few tests because the app stops on a kernel that fails to compile
  twice. At the end of Batch D the same crash stopped one test and the run took 77 minutes.
  What the 15 crash reports say (`~/Library/Logs/DiagnosticReports/MTLCompilerService-2026-12-30-22*.ips`,
  all read): every one is the compiler ending itself on a failed memory allocation
  (`operator new` or `llvm::report_bad_alloc_error`) in the code-generation stage of a
  compute kernel (`AGCLLVMUserObject::compile` → `llvm::MachineFunctionPass::runOnFunction`);
  each compiler process had 14 to 16 compiles running at once, had 10.2 to 11.2 GB of malloc
  address space when it stopped, and lived 33 to 50 s before the next one started and failed
  the same way. The Mac had 64 GB with most of it free, so the likely cause (not proven: the
  reports don't name a limit) is a ceiling of about 11 GB on the one compiler process that
  all of an app's compiles share, reached because instrumented kernels are far bigger and
  some 15 compile together. Ruled out by timing: another copy of Foldscape open at the time
  (an art copy started after 13 of the 15 crashes). API validation is not affected.
  Others report the same crash (looked up 2026-12-30; no fix or statement from Apple found):
  `report_bad_alloc_error` aborts of `MTLCompilerService` on very large Metal functions
  (github.com/bendlang/bend/issues/1979, fixed there by splitting the function), on parallel
  pipeline compiles (github.com/fxgl/steamac/issues/50), and under validation
  (github.com/Legoless/GodotNext/issues/383); one report warns that a crash report's malloc
  total is address space, not memory used (github.com/Lulzx/cuda-metal/issues/124).
  **To be fixed before Batch F** (recommended, owner OK'd, 2026-12-30), in a session of its
  own. The plan, after a read-only second opinion from Gemini and ChatGPT Astra the same day
  (their claims below were checked in the code unless marked):
  1. Measure first: one heavy kernel compiled alone under shader validation, cold, watching
     the compiler's real memory (`footprint -p` or `vmmap -summary` on `MTLCompilerService`),
     then a few in a row. That tells one oversized kernel from too many at once.
  2. Under shader validation, one compile at a time through one shared limit over every
     path: `Renderer`'s compile queue (one lane per core), its synchronous compiles
     (`pipeline(_:)`, `beamPipeline(_:)`), the tests' own `TestGPU.kernel` and
     `TestGPU.kernels` (`DispatchQueue.concurrentPerform`), and the window's
     `warmPipelinesInBackground`; no learned warm-up there (`KernelList.forTestRun`). The
     retry (`Renderer.tryingTwice`) is likely part of the failure today: every compile in
     flight fails together and retries together into the new compiler process.
  3. Check on `Slice4DTests` and `PipelineKeyTests` first, then the whole suite.
  Not to do: let a failed compile fail its test instead of stopping the app (that reverses
  the 2026-12-26 decision in `rendering.md` for a failure that serial compiles should end);
  validate a subset by pipeline name (`MTL_SHADER_VALIDATION_ENABLE_PIPELINES`: the kernels
  are built without a label, so every variant has one name; groups of suites do the same).
  If one kernel alone is too big: the Debug build's `MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE`
  overridden to `YES` for the validated run (untested), then single checks off
  (`…_STACK_OVERFLOW`, `…_NAN_INF`, `…_TEXTURE_USAGE`), then `noinline` on
  `distanceEstimate()` for that run only (`rendering.md`, "Fewer copies of the distance
  function": far smaller compiles, slower and slightly different pictures).
  Not checked: that step 67c-4a's parallel compile waves are what tipped it (Gemini, from
  `finished.md`: the validated run passed in `401 s` at the end of Batch C); that a hard
  memory limit exists (Apple's `Info.plist` for the service names none); whether the
  validated runs of 2026-12-30 left slow timings in `build/…/test-kernels.txt` (the learned
  list; delete it if a plain run turns slow).
