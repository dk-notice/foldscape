# How to check, measure and extend

Recipes and gotchas for working on Foldscape. The one place for each.

## Reading by kind of step

Read by `/next-step` on top of its own list. A model-only step with nothing on screen needs none of
these.

- Touches the renderer or the shaders, or a term you don't know: `docs/how-it-works.md` (terms,
  layers, one frame).
- Changes a shader's speed or adds a function constant: "Timing a shader change" and "Adding a
  function constant".
- Adds a scene part: "Adding a scene part".
- A cleanup: "Checking a cleanup", including its "Project additions".
- The "Metal validation run" is for the end of a batch.

## Build and run

- Build: `xcodebuild build -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`.
  The app lands in `build/Build/Products/Debug/Foldscape.app`.
- For the owner to try a change: build, then give a one-line `open <full path>/Foldscape.app` command
  (not "open Xcode and press ⌘R").
- macOS restores the window's last size. To see a new default size: `defaults delete io.github.dk-notice.Foldscape`.
- Opening the project in the Xcode app doesn't change the hand-made project file.

## The art copy

A second Foldscape, built from `main`, for making pictures while a step is being built in the
project's own folder.

- `scripts/art-copy.sh` keeps a built copy of `main` (this clone's branch, not GitHub's) in
  `~/Library/Caches/Foldscape/Art/`: when `main` has moved on since its last build it copies
  the latest commit there and builds it. Then it launches the copy with `--control` and prints
  its socket. `scripts/art-copy.sh build` stops before launching.
- It is a **Release build** (since 2027-01-01), so pictures, videos and timings made with it
  are what a user's copy gives: on a clip of 973 key times a cursor move took `4.1 s` on the
  Debug build it used to be and `0.62 s` on Release
  ([the dense-timeline measurements](research/timeline-dense-keys.md)). The project's own
  `build/` and the tests stay Debug. The app to launch or look for is
  `~/Library/Caches/Foldscape/Art/Foldscape.app`, a link the script points at the built app.
  A copy built as Debug before that day is rebuilt as Release the next time the script runs,
  even when `main` hasn't moved; its old Debug app stays in the copy's `build/` folder and
  can be deleted (started by hand, the script says so and launches nothing).
- Checked on the Release copy through the control channel (2027-01-01, a trial copy in
  another folder): opening a scene of 2,397 keys; adding, retiming, easing, selecting and
  deleting a key; `eval`; reading and setting an inspector control; `capture-window`;
  `render` of a still; and `video start` to `video wait` of a one-second H.264 movie, whose
  frames matched stills rendered at the same times. The rest of the channel's commands were
  not run on it.
- Talk to it with `scripts/control.sh --socket <that socket> …`: its socket is
  `foldscape-art.sock`, beside the default `foldscape.sock`, which stays the step's own window's.
- Its bundle ID is `io.github.dk-notice.Foldscape.Art`, so computer use, which finds an app by
  bundle ID, is given the step's build and not the art copy. It is signed by the same team.
  (Tried 2026-12-27: built, launched, answered `state` on its socket and quit, with another
  Foldscape open. Not tried: computer use with both open.) A copy built by hand before that
  day has the app's own bundle ID until the script rebuilds it.
- It is never rebuilt while it runs. Started when `main` has moved on, or while a Debug copy
  is still open, the script says what the running copy is and how to update it (quit it, then
  run the script again), and ends with exit code 2. A running copy is found whether it was
  launched from the link or from the built app, Debug or Release.
- It shares the GPU with every other copy: a timing test can run slow, or a GPU test time
  out, while it renders (`scripts/test.sh` says when another copy is open).
- Under `--control` it keeps no preferences and writes no crash backup, as any `--control`
  launch.

## Tests

- Run them with `scripts/test.sh` (all), `scripts/test.sh SuiteName` or `scripts/test.sh SuiteName/testName`;
  several names may be given. It prints one summary line, then each failure with its message, and exits 1
  on any failure. Full log: `build/test.log`; results: `build/TestResults/last.xcresult`.
- What the script guards against, from earlier sessions: `xcodebuild test` waits silently while this
  checkout's app is open (once for 30 minutes), so it refuses to start then; Swift Testing runs nothing
  for a test name without `()`, so it adds them (a test that takes arguments needs its argument
  labels too, which it can't guess: `'SuiteName/testName(label:)'`, in quotes for the shell, with the
  label a caller writes, `_` for an argument without one (`testName(_:)`, not run to check) and
  one per argument (`(roughness:metal:)`); named without them it runs nothing); an old result is easy to mistake for a new one, so it
  deletes the last result first and says so when no tests ran; a failed build still leaves a result
  bundle, so it looks for compiler errors first; a test host that dies between two tests can leave
  no test marked failed, so a pass also needs xcodebuild's exit code 0 and the result `Passed`.
- Several checkouts testing at once (parallel agents) share the temporary folder: run each through one
  lock, `lockf -t 3000 <lock file> scripts/test.sh` (step 26).
- Timing tests run in parallel with other tests unless run alone.
- The tests run inside a bare host, not the app (`TestHost` in `FoldscapeApp.swift`): no window,
  no viewport, no Studio Browser and no `AppState`, so a run reads none of the user's
  preferences, presets or palettes, and nothing renders beside the tests. A test builds what it
  needs.
- Tests that need the main thread (`AppState`, `Renderer`, a view) run on it one after another;
  a suite marked `nonisolated` runs beside them on other threads. "Writing a test" says which
  to choose.
- After a shader edit every kernel has to be compiled again, the slow part of a full run. A full
  run (no suite named) therefore starts by compiling the kernels the last runs asked for, side by
  side (`docs/features/rendering.md`, "Warming the tests' kernels"). The list is learned and kept
  in `build/Build/Products/Debug/test-kernels.txt`: after `build/` is deleted, the first run after
  a shader edit is slow again and the one after it is not (the same after a new function
  constant: the old list no longer reads). A run of named suites neither warms nor adds to the
  list.

## Writing a test

Read before adding or changing a test.

- Tests never touch the source folder: macOS guards folders such as ~/Documents and may ask for
  access. Read from the test bundle, write to the temp folder. (The exceptions, all through `#filePath`:
  the source checks `InspectorCheckboxTests`, `InspectorHelpTests` and `InspectorMarkTests` read
  `Foldscape/UI` (`InspectorCheckboxTests` also `Foldscape/FoldscapeApp.swift` and `AppDelegate.swift`); `BuiltInPresetTests` reads `Foldscape/Presets`, and its `writePresetsOut` writes
  it.)
- A scene file stored for a test is `.json` unless it is meant as a gallery picture:
  `GalleryTests` renders every `.foldscape` in the test bundle and wants a stored reference
  for each (`FoldscapeTests/MoodScenes/`, step 90).
- Never put a failing-prone `#expect` inside a per-pixel loop: each failure is symbolicated (~0.1 s)
  and the run looks hung for minutes. Count mismatches, expect once.
- Furnace and reference tests check the raw image; offscreen renders never denoise. There's no stored
  denoised image (MetalFX may change with macOS).
- GPU test kernels (`FoldscapeTests/*Check.metal`) include the shader header they check. A test
  runs one through `TestGPU` (`FoldscapeTests/TestKernel.swift`): `kernel(_:key:)` compiles
  it and keeps it for the whole run, whichever test asks (two tests asking at the same moment
  for one not yet kept each compile it), and `run` hands it the arguments as buffers in
  the order given, with the output buffer after them, and returns what it wrote. Every
  `TestGPU()` is the same device, library and queue. A kernel
  that calls `distanceEstimate()` compiles with `PipelineKey(for: fractal)`, the
  renderer's own choice, so a new constant reaches the tests by itself (`ExtendedStackTests` also
  compiles a copy with `extendedStack` on, to compare, and `PipelineKeyTests` one with each option
  forced on, but for the 4D slice: `PipelineKeyTests.notForced`). A bool function constant left unset counts
  as off (`GradientCheck`, `CameraRayCheck` set none).
- A test that drives the window's drawing (`ViewportRenderer`) frame by frame uses
  the `Viewport` in `FoldscapeTests/ViewportRendererTests.swift`, an offscreen view that draws only when asked (`Viewport.compiled` has its kernel first: a frame without one only starts the compile). A suite that
  renders uses `ReferenceImageTests.renderer`, so a kernel is compiled once for all of them; a
  test builds its own `Renderer()` only when it needs one that has compiled nothing yet.
- Testing undo: turn `groupsByEvent` off and open/close groups yourself (`UndoManager.groupedByHand()`
  and `asOneEvent` in `FoldscapeTests/TestAppState.swift`); closing the automatic group by hand crashes
  the test host later. An `AppState` for tests: `AppState.forTests()` (isolated preset library, and preferences kept in memory, `UserDefaults.ephemeral()`: never a named suite, which leaves a file in `~/Library/Preferences` for good; `presetLibrary:` gives it a library of the test's own). Built by hand with `AppState(presetLibrary:userDefaults:)` it reads the user's real Palettes folder and can write Open Recent.
- A test that renders with several kernels, or with one that is slow to compile (the 4D slice's
  above all), compiles them first without holding the main thread:
  `await ReferenceImageTests.compileKernels(for:)` with the shapes it will render (`beam: true`
  for a shaded render of 64 × 64 or more, which needs the beam prepass's kernel too), as
  `Slice4DTests/unfoldLoopClosesBitIdenticallyAndStaysSolidAtEveryAngle` does. `renderOffscreen`
  compiles a missing kernel on the main thread, where every other test waits for it. A sweep
  over many test kernels collects their keys and compiles them side by side with
  `TestGPU.kernels(_:for:)`, as `PipelineKeyTests` does.
- Never wait a fixed time for an async result: await the task itself. Where there is no task to
  await, `await waitByYielding { … }` (`TestAppState.swift`), which gives up and fails the test
  after a minute; a bare `while … { await Task.yield() }` hangs the whole run when the thing never
  comes.
- **Which thread a suite runs on.** The test target is main-actor by default, and everything on
  the main actor runs one test after another. A suite that touches only the model, or only
  `TestGPU`, is declared `nonisolated struct` and runs beside the rest. A suite where only some
  tests need `AppState` or the renderer is `nonisolated` too, with `@MainActor` on those tests and
  on the helpers that render. A suite with timing checks against a real clock stays on the main
  actor (`ControlChannelSocketTests`: two of its checks failed beside the busy pool). A shared
  constant another suite borrows from a main-actor suite is marked `nonisolated`.
- **A value from the GPU is checked for not-a-number where it is read.** `min()`, `max()` and `<`
  pass a NaN by, so a comparison alone can't fail on one: the helpers that read estimates or
  pixels (`BoundingBallTests.estimates`, `ExtendedStackTests.estimates`,
  `FurnaceTests.expectNoLightCreated`) expect every value finite first. After a GPU job a test
  submits itself, it expects `commandBuffer.status == .completed`: a new texture reads as zeros,
  which some checks would take for an answer.
- **The same picture is rendered once.** A picture several tests (or several cases of one) start
  from is kept: in a `RenderedOnce` (`GroundTests.sharedAverages`, `GlossRenderTests.sharedBrightness`)
  or a `static let` (`ReferenceImageTests.shaded`);
  a test that reads an accumulation image and wants its picture too presents that one
  (`Renderer.presentOffscreen`). Not for a test whose point is that a picture repeats: that one
  renders twice.
  `CameraMoveTests/aMouseWheelSpinIsWrittenOnceItStops` slept fixed times and failed on a busy Mac;
  it now awaits `AppState.stillWheelCommit` (step 26). A deadline on the clock is the same trap:
  `FinalRenderTests/stopWhilePausedEndsTheRender` gave the render 10 s and failed in 11 of 24
  full runs, because its deadline and the render both waited for the main thread. It now counts
  how often the render asks whether to pause (step 67c-4a).
- A helper that contains `#expect` takes `sourceLocation: SourceLocation = #_sourceLocation` and
  passes it on, so a failure points at the test that called it (`FurnaceTests.expectNoLightCreated`).
  Use `try #require` instead of a force unwrap (step 26).
- Tests whose expected values were worked out on the first default shape (six planes, scale 2,
  camera distance 2.3) start from `Fractal.reference`, `OrbitCamera.reference` or
  `SceneModel.reference` (`FoldscapeTests/ReferenceShape.swift`), so a new default look doesn't
  break them (step 17b).

<!-- template:start writing-a-test -->
- A test checks behavior a user would notice or a rule a later change could break silently. Name
  it as a sentence about that behavior.
- A test earns its place by guarding something a plausible change could break and no other test
  catches. Don't test what a reader can check by looking: wiring, constants, or a library's own
  behavior.
- Assert relations ("inside", "larger than", "changed", "unchanged after undo") rather than exact
  values we chose, so changing a default doesn't break tests that aren't about it.
- Before adding a test, name the fault it catches and search the tests for one that already
  catches it. A new case in an existing test beats a new test.
- Build expensive setup (a scene, a renderer, a big table) once per group and share it, unless
  the test changes it. A test that takes more than a second says why in its comment.
- A test that reads a doc (a `.md` file, `docs/`) takes its pattern out of `NOT_READ_BY_TESTS`
  (`scripts/guard.py`; "Guards"), or a change to that doc could reach `main` untested.
- A bug fix comes with a test that fails before the fix.
- To prove a test catches a fault, commit the work first, then plant the fault, see the test fail,
  and undo it with `git checkout <file>`. Never `git checkout` a file with uncommitted edits: it
  throws them away.
- Where the project can be driven without its interface (`AGENTS.md`, "Architecture"), test
  features through that route: it is the same path a user's action takes.
<!-- template:end writing-a-test -->

## Reference images

What the reference and gallery tests render and their tolerance: [testing.md](testing.md#reference-and-gallery-pictures).

- On failure, `ReferenceImageTests` writes `<name>-actual.png` and `<name>-difference.png` (8×
  amplified) to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages`; `GalleryTests` writes
  `gallery-<name>-actual.png` and `gallery-changes.png` there (old / new / difference). A missing
  or wrong-size reference gets no difference picture: only its `-actual.png` (and, for the
  gallery, a row in `gallery-changes.png` without a difference). A new preset or gallery file fails once for
  want of a picture; a removed one leaves an orphan it names.
- **Re-approve only after showing the owner** (the changes sheet, or `-actual` and `-difference`).
  Then `scripts/approve-references.sh` straight after the failing run (copies every `-actual.png`
  from the last run over its stored PNG; older leftovers are skipped), run the tests again, and
  commit the PNGs. Any later `scripts/test.sh` run, `docs-pictures.sh` included, makes the failed
  run's pictures count as old, and they are skipped.
- If a formula ever looks wrong, temporarily swapping in the textbook Menger sponge (`docs/math.md`)
  separates formula bugs from marcher bugs.

## Metal validation run

Apple's two runtime checks, run on the whole test suite at the end of each batch (`docs/plan.md`,
Part 2) or after a risky renderer change. Not every run: the second took `2076 s` on 2027-01-01
against `40 s` for a plain run, and longer when its kernels are new to macOS's shader cache.
`man MetalValidation` lists every setting; the test host needs the `TEST_RUNNER_` prefix.

```bash
# API validation: how the app calls Metal (wrong pipeline state, a resource freed too early)
TEST_RUNNER_MTL_DEBUG_LAYER=1 TEST_RUNNER_MTL_DEBUG_LAYER_ERROR_MODE=nslog TEST_RUNNER_MTL_DEBUG_LAYER_WARNING_MODE=nslog scripts/test.sh
# Shader validation: what the shaders read and write on the GPU (outside a buffer, a missing texture)
TEST_RUNNER_MTL_SHADER_VALIDATION=1 TEST_RUNNER_MTL_SHADER_VALIDATION_REPORT_TO_STDERR=1 scripts/test.sh
```

- Check that it was on: `build/test.log` says "Metal API Validation Enabled" or "Metal GPU
  Validation Enabled".
- Under shader validation Foldscape compiles one kernel at a time and a full run doesn't warm
  its kernels first (`docs/features/rendering.md`, "One compile at a time under shader
  validation"): side by side, the instrumented kernels ended Apple's compiler. A kernel takes
  `11`–`115 s` there the first time; macOS's shader cache keeps it for the next validated run
  (`Slice4DTests` and `PipelineKeyTests` together: `1271 s`; `Slice4DTests` again right
  after: `135 s`). Start the run in the background: it outlasts a 10-minute command.
- A full validated run forgets the recorded pass when it starts, like any full run ("Guards"),
  and the tests below fail in it: before a merge, a plain full `scripts/test.sh` comes last.
- Tests that fail only under shader validation, none a shader fault (2026-12-31; the same
  kinds on 2026-12-24): `PipelineCacheTests`'s three hit assertions (validation compiles past
  the binary archive), `GalleryTests` on `Bioluminescent Cavern` and
  `Slice4DTests/threeDAndZeroedFourDMatchOnDefaultScene` (the instrumented shaders round
  differently), and a test that waits for a frame and can run out of its time in a full run
  (one in `ViewportRendererTests`; one in `ControlVideoTests` too on 2027-01-01):
  run those again alone.
- Another copy of Foldscape being started or quit during the run may end it: on 2026-12-31 the
  test host quit with exit code 0 twenty minutes in, when another tool restarted its art copy
  (the cause was not proven; the next two runs were left alone and finished).
- A shader fault doesn't fail a test by itself: the command buffer still completes and an invalid
  read returns 0. The report ("Invalid Metal usage: Invalid load in … executing compute function
  …", with the shader file and line) is only in the log, so `scripts/test.sh` looks for it and
  exits 1. Checked with a throwaway kernel that read 800 MB past a 64-byte buffer.
- `nslog` makes an API error a log line instead of a crash, so one run lists them all. What an API
  error line looks like in that mode was not seen (there were none); the script's "failed
  assertion" pattern for it is a guess.
- API validation also logs warnings, which are not faults: "unused binding in compute encoder"
  (a buffer or texture bound for a pipeline whose function constants leave it unused), "redundant
  setting of …" and "endEncoding without encoding GPU work". Step 34b traced the last two: none
  come from Foldscape's own calls. The redundant settings (several hundred a run) are MetalFX re-binding its own
  resources inside the denoiser's `encode` (on the main thread), and some SwiftUI's own; the empty
  encoders are SwiftUI's renderer at launch, before any test starts.

## Timing a shader change

- In the app, the key bottom-left shows GPU time per sample (or per preview frame), from the command
  buffer's `gpuStartTime`/`gpuEndTime`.
- For a decision (e.g. whether a function constant earns its place): a throwaway test file that renders
  the default scene offscreen at 1600×1000, 64 samples, best of 5, run alone (above). Delete it after.
- Compare against the old shader in the same session: `git worktree add --detach <scratchpad>/old main`,
  build it into its own derived-data folder, then alternate `test-without-building` runs of old and new.
- Baseline (step 11b, M4 Max, that setup): default scene (then the reference box, now `SceneModel.reference`) 15.4 ms per sample, Sierpinski Tetrahedron
  3.2, icosahedron with 5 fold passes 10.6. Full window 2304×1800: default ~44 ms per sample.
- Measuring the denoiser: warm it up first (it compiles in the background for its first frames), and
  remember its output comes back scaled by `preExposure`.
- **Window frame rate** (step 18, upgraded 2026-12-21): the key shows fps while the picture moves, from when frames reached
  the screen. For repeatable numbers, `OrbitBenchmark` orbits at 30° a second (2 s warm-up, waiting up to 6 s for `Auto`
  preview scale to settle 0.5 s); the app appends its result as one line (`drawable`, `preview`, `denoise`, settled `scale` and `changes`,
  `fps`, `p95` frame gap, total `GPU`, separate `sample` vs `denoise+present` GPU medians, and `frames`; plus
  "(N without a shown-time)" when macOS gave no `presentedTime` for frames that were shown (seen for most frames at
  212 ms and 315 ms a frame, not at 58 ms or faster; in between wasn't measured): those are timed by when the app was
  told instead, a few milliseconds earlier than the refresh that showed them, so single frame gaps and `p95` are
  rougher there than `fps`; one that came within two 60 Hz refreshes of the last frame shown is taken as dropped) to
  `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeOrbitBenchmark.txt`:
  `open -n --env FOLDSCAPE_ORBIT_BENCHMARK=8 --env FOLDSCAPE_BENCHMARK_LABEL=mine --env FOLDSCAPE_BENCHMARK_PRESET="Gossamer Cage" --env FOLDSCAPE_BENCHMARK_PREVIEW=full --env FOLDSCAPE_BENCHMARK_DENOISE=off --env FOLDSCAPE_BENCHMARK_QUIT=1 build/Build/Products/Debug/Foldscape.app`
  `FOLDSCAPE_ORBIT_BENCHMARK` isolates `UserDefaults` and skips `Autosave/`, so preview/denoise overrides never change
  saved preferences or stall on a recovery alert. For the standard 4-scene suite (`Default`, `Gossamer Cage`,
  `Bioluminescent Cavern`, `Fossil Reliquary`), run `scripts/benchmark.sh` (or `scripts/benchmark.sh --matrix` for
  `Full/Raw`, `Full/Denoise`, `720p/Denoise`, and `Auto/Denoise`). Run it **without `-g`**: a window behind others is
  shown less reliably by macOS (18b measured 35–50 fps behind, a steady 60 in front, same build). Only one
  Foldscape may run: the owner quits theirs first. Main's build in the main checkout gives the baseline.
- **Main-thread time while scrubbing** (step 68b-2): `scripts/scrub-benchmark.py` starts the built
  app with its control channel, builds a clip of 10 keys with every track keyed, then moves the
  cursor between keys (`scrub`) and sets Scale on a key (`drag`) 5 times a second for 6 s each
  while Time Profiler samples the app. It prints the main thread's busy time per event and
  Foldscape's functions by the time spent in each and what it calls. The rate is slow on
  purpose: at 20 or 60 events a second the Debug build falls behind and every run reads the same.
  It runs with the inspector's Fractal tab showing; before step 70a that was the Shape tab, with
  nine sections where Fractal has four, so a time from before that step isn't comparable.
  A result near 1000 / rate means it fell behind and is too low: lower `--rate` (step 68b-2's
  old code needed `--rate 2`). An event's time includes the frames that draw the picture again
  after it, so compare runs at one rate only.
  Compare with the old code built in a detached worktree (`--app <path>`), in the same sitting;
  two runs of one build differed by up to `10 ms` an event at 6 s, less at `--seconds 12`. Only
  one Foldscape may run, and the window comes to the front. A release build for it needs
  `ARCHS=arm64` (as `scripts/release.sh` passes): `Float16` doesn't compile for Intel.
- **A clip with many keys:** `scripts/scrub-benchmark.py --keys 1000` repeats that clip's ten
  keys to 1000 key times, 0.05 s apart, every track keyed at each, and `--scene <file>` opens a
  saved scene's own clip. An event can take seconds there, so nothing is paced: each event is
  sent once the app answers promptly again after the one before, the profiler records until
  the run's events are done (`--events`, 8 unless given), and a last run, `toggle`, hides and
  shows the timeline (the `drag` run is left out of a scene whose busiest track is neither
  Camera nor a Shape track keyed as often). `--timings` (with several sizes, `--keys 10,100,1000`) profiles nothing
  and launches once per size: it times showing and hiding the timeline, moving the cursor,
  selecting, retiming and editing a key and the zoom buttons, each from the command until
  the app answers promptly again; how fast it answers a question asked ten times a second
  while playing for 3 s; and the app's memory. A time
  under about 30 ms there is below what it can tell apart. `--curves` (or `--curves
  fractal.scale`, to name the plotted setting) shows the Curve Editor. On a dense clip or
  a scene the profiled runs are then its own (`scrub` moves the cursor onto keys, `toggle`
  closes and opens it); on the fixed ten-key clip they are the usual two with it showing.
  `--timings` adds opening and closing it, cursor moves and selecting a key with it
  showing, editing one when the busiest track is Camera, and the zoom buttons and cursor
  moves on the zoomed graph. What was measured with it:
  [the dense-timeline measurements](research/timeline-dense-keys.md).
- Where a frame's time goes: temporary `FileHandle.standardError` lines in `draw` and the completed
  handler (draw start, GPU start/end, `presentedTime`), app opened with `open --stderr <log>`. 18b found
  the denoiser's CPU encode and dropped presents this way. Main-thread work: `xcrun xctrace record
  --template 'Time Profiler' --attach <pid> --time-limit 6s`, then `xctrace export` of the time-profile
  table and count main-thread samples per symbol.
- **Compile time of the kernels** (the wait before a preset's first picture on a build nobody has
  run before): it grows with the shader, so measure it in a step that adds shader code. In a
  detached worktree, change a number in `PathTracer.h` (a new value each run: that makes every
  kernel new to both the binary archive and macOS's own shader cache), build, launch that app with
  `--control`, and time from launch until the Studio Drawer's 20 preset thumbnails are shown (a
  temporary line in `ThumbnailRenderer.storeInCache` that appends the time to a file). Baseline:
  `docs/features/rendering.md`, "Compiling kernels in parallel". Not under `scripts/test.sh`: a
  test run showed about twice the compiles the test asked for (probably the test host app's own
  window and drawer, which it had until 2027-01-01), its times were worse than the app's, and a full run now compiles the tests'
  kernels at the same time.
- **Compile time of one kernel, alone** (step 67c-1's numbers): copy `Foldscape/Shaders/` to a
  temporary folder, change one number the kernel always uses (the `1e-6` beside
  `camera.targetDistance` in `renderSample`; a new value each run, so macOS's shader cache has
  never seen the kernel), compile each `.metal` file with
  `xcrun -sdk macosx metal -c -gline-tables-only -frecord-sources -I <folder>` and join them with
  `xcrun -sdk macosx metallib`. A throwaway Swift program then loads that library, sets the
  function constants of the combinations to time (`PipelineKey.constantValues` lists them) and
  times `makeComputePipelineState` for `renderSample`, one after another. Time the old shaders
  the same way in the same sitting: the numbers move with the machine and with debug
  information. The combinations timed in 67c-1 are in `docs/features/rendering.md`, "Fewer
  copies of the distance function".
- **Render speed of every preset:** a throwaway test that renders the default scene and each
  built-in preset with `renderAccumulation` at 1600 × 1000, two samples first to compile and warm
  up, then 16 samples, best of 5, run alone, and nothing else on the GPU (another copy of
  Foldscape rendering moved single presets by up to 10 %). Run the unchanged code twice first to
  see the noise (`1.1 %` at most in 67c-1).
- A cold full `scripts/test.sh` run varies widely (`88` to `191 s` for the same shaders in
  67c-1): change a number as above before each run, and compare two runs of each version.
- Temporary edits for measuring: copy the file to the scratchpad and restore from there. Never
  `git checkout` a file with uncommitted work.

## Checking it works

On screen, with computer use (background control of the built app). `/next-step` asks for the
access below in its proposal, so one OK covers the plan and the check.

- Ask the owner for computer-use access (background control of Foldscape, bundle
  `io.github.dk-notice.Foldscape`) at the start of each session that needs screenshots.
- Build ("Build and run"), then launch the built app with `open -g <app> --args --control`. If no window appears, call `open_application` again.
- **Launch with `--control` unless the check is about what a plain launch does** (remembered
  preferences, Open Recent, the crash backup). A plain `open` runs on the owner's saved
  preferences and leaves behind what the check changed (the suspect when the owner found
  **Trackpad Scroll Zooms** and **Invert Mouse Scroll Zoom** both on, 2026-12-30); `--control`
  keeps its preferences in a temporary place. After a plain launch, put back every remembered
  preference the check changed: read it first (`defaults read io.github.dk-notice.Foldscape`).
- The inspector's own controls need no computer use: launch with `--control` and use
  `scripts/control.sh controls`, `press`, `set` and `choose` (pop-up menus included), then
  `capture-window` to look (`docs/features/control-channel.md`). A video needs none either:
  `video start <path> …`, `video wait`, then read the report and look at a frame.
- Works in the background: drags, scrolling, menus (`app_menu`), focusing an inspector box with
  `app_focus` and typing into it, saving (type a plain name, expand the panel first).
- Doesn't work in the background: pop-up menus (Tone map, Symmetry, Form, Shape: need full-screen control
  for that step), choosing a file in an Open panel, ⌘-shortcuts and reading menu checkmarks, Escape to
  close a popover, Shift/right-drag pan, Option-scroll, pinch. The owner checked those by hand.
- Under full-screen control (tried 2026-12-28) real clicks, arrow keys, ⌘-shortcuts, pop-up
  menus and right-click menus all work. To scrub a number tile, press, move in a few steps and
  release (`left_mouse_down`, `mouse_move`, `left_mouse_up`): a one-call drag jumps straight to
  its end and the tile doesn't move. Still out of reach: the Option key with the mouse (an
  Option-click opened the box, an Option-drag moved at the plain speed), a key pressed while
  the button is down (switching apps mid-drag), the pointer's shape and its hiding, and
  pinch. Tooltips come up unreliably under a scripted pointer: one not seen proves nothing.
  The window's close, minimize and zoom buttons sit at the left of the title bar: click
  elsewhere on it.
- Two menu presses sent back to back sometimes lose the second; repeat it.
- A background scroll (`app_scroll`) arrives as a trackpad scroll, so it orbits. To zoom with
  it, tick **View → Navigation → Trackpad Scroll Zooms** first (`scripts/control.sh menu`;
  under `--control` the setting isn't remembered). Whether the spot under the pointer stayed
  put can be measured: `light-click highlight <x> <y>` replies with the surface point there
  (undo it after; an `error:` reply made no step, so don't undo that one).
- An Undo in the middle of a drag (tried 2027-01-02): start a shell loop in the background
  that reads the dragged value through `--control` (`controls`, or `keys`) until it leaves
  its start value, then sends `undo` once; then send an `app_drag` with a `path` of 20
  points. The `undo` lands while the button is down. It goes to the same undo manager as ⌘Z,
  but it isn't the key press: that stays a hand check.
- An Open panel (choosing a folder, step 14): ask for full-screen control for that step, ⇧⌘G, type the
  path, Return, click the panel's button; then release full-screen control.
- A **Save panel** (a movie, step 14b) can't be driven at all: computer use refuses ⇧⌘G, paths in the
  name box, and every click or Return in it ("could not read the save sheet's target folder"). Fill the
  dialog, open the panel, then ask the owner to click its button. Background screenshots work again after.
- **Only one Foldscape with the app's own bundle ID may run.** Computer use finds apps by bundle ID, so with the owner's copy (from
  `main`) open it reaches that one, not the branch build. Quit theirs first, with the owner's OK
  (`/next-step` asks for it in the proposal): through its menu; if it asks to save, stop and ask.
  Look at which copies are open before quitting one (`pgrep -lf Foldscape.app`): the art copy
  ("The art copy", above) has a bundle ID of its own and belongs to another session, so leave it running.
- Computer use clicks an element by pressing it through accessibility when it can. A SwiftUI view placed
  with `.position` gets an accessibility frame as big as its parent, so clicks anywhere there pressed it
  (step 12d's keys): place small views with `.offset`, and give a clickable background its own element.
- The Timeline ruler's keys are accessibility children of one AppKit view (`RulerKeysView`):
  `app_ax_find` with `title_contains: "key at"` lists the ones in view, and `app_click` with a
  key's `element_index` selects it. A click by coordinate between keys arrives as a real click
  and moves the cursor; `app_drag` from a key's middle retimes it.
- The Curve Editor's dots and knobs are children of one AppKit view too (`CurveKeysView`):
  `title_contains: "key at"` lists the dots, a dot's `element_index` selects it, `app_drag`
  from a dot or a knob drags it, and `app_click` with `count: 2` in the plot, below the band
  of seconds, adds a key. Its
  right-click menu and tooltips need full-screen control, as everywhere.
- A drag on a SwiftUI view that moves during the drag must measure in `.global`
  coordinates; in its own it seems to shrink as the view follows the mouse. (The ruler's
  and the Curve Editor's key views are AppKit and measure in the window's points.)
- `.button`-style toggles look grey in a background window whether on or off: check their state another way.
- Quitting a test run with unsaved edits shows "Save changes?" as its own window (`app_list_windows`).
- Number boxes: `app_type` with `mode: replace` works only while Foldscape is in the background
  (and was refused in the inspector in step 12c). What always works, front or back: `app_click` the
  box with `count: 2`, then `app_type` (no `element_index` once frontmost) with
  `overwrite_existing: true`, then Return. A single background `app_click` only places the cursor
  through accessibility; what a real click does there (select the value) needs full-screen control.
- Opening a scene the way Finder does: `open -g <file>.foldscape` (for a file you can't name in the Open
  panel). `open -g --stderr <log> <file>` captures the app's stderr (use `FileHandle.standardError`:
  `print` output is lost when the app is killed). A freshly launched, active window sometimes captures
  black while it renders fine; take the screenshot again later.
- A test scene with a mixer in it (B filled, amount set) shows the mixer without the B pop-up menu.
- **Crash backup (27b):** killing a test copy (`pkill`) with unsaved edits leaves a recovery copy in
  `~/Library/Application Support/Foldscape/Autosave/`, and the next launch (the owner's, or a test
  run's) asks "Foldscape quit unexpectedly. Restore your unsaved changes to “Name”?" (or "…your
  unsaved scene?"); a test run then waits until the runner times out
  (step 31c). Quit test copies through the menu (Don't Save), or delete that folder after a kill.
- Alerts ("Save changes?") are their own window: `app_list_windows`, then screenshot that `window_id`.
- Sliders (the inspector's own bars since step 28a): `app_drag` along a bar works in the background
  (a press jumps to the pointer, then the value follows). A plain `app_click` on a bar goes through
  accessibility and lands near, not on, the clicked value (the middle of Scale's 1–3 bar gave 2.008).
  The mixer's Mix bar and the color popover's Brightness are the same bars since step 73-2. The
  mixer's Tracks line is shown, and its weights set, with `scripts/control.sh mixer-tracks`.
  Holding Option for a fine drag can't be sent: the owner checks it.
  (Full-screen control can't either: a drag sent with Option still jumps, because the bar reads the
  keyboard's own state, `NSEvent.modifierFlags`.) A real double-click on a bar or a panel divider
  needs full-screen control (`double_click`).
- The mouse pointer isn't in screenshots. To check a cursor, rest the pointer there with
  full-screen control and compare `NSCursor.currentSystem` (size and hot spot) with the cursor
  expected, from a one-off `swift` script; it only reads.
- The Dock keeps an app's old icon across rebuilds. After changing the icon, quit the app, then
  `lsregister -f build/Build/Products/Debug/Foldscape.app` (in
  `/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/`)
  and launch it again.
- Screenshots can't show HDR brightness: the owner checks HDR (window and HEIC) by eye.
- Tooltips need full-screen control (step 38b): `mouse_move` onto the control, a second small
  move, a 3 s `wait`, then `zoom`. Between two tooltips move the pointer out of the window (the
  menu bar) and wait 3 s, or the first tooltip stays. Background control can't bring one up, and
  `app_ax_find` doesn't show tooltip text. (Step 34c had found no way.)
- Without screenshots, offscreen renders through the same renderer and `Denoiser` show the look.

## SwiftUI and Swift gotchas

Each cost a bug once (steps 1 to 14):

- `CommandGroup(replacing: .saveItem)` also removes Close; use `before: .saveItem` (`FileMenu`).
- Menu commands, buttons, checkboxes and moves of the timeline's cursor don't end typing in a
  number box: run them through `FileMenu.afterEditing`, or the typed value arrives after the
  command (at the new cursor, for a move).
- Model types and their extensions are marked `nonisolated` (the project defaults to the main
  actor); without it their `Codable` conformance doesn't compile.
- In a `.commands` menu, read app state in the commands' body, not only inside a `Binding`'s `get`,
  or the checkmark goes stale.
- Two `ForEach(0..<3, id: \.self)` in one `Section` show the first one's rows twice: IDs must be
  unique across the section.
- In a shader, sampling a texture needs `access::sample`; `access::read` has no `sample()`.
- Profiling the app's CPU side: `xcrun xctrace record --template 'Time Profiler' --attach <pid>`,
  then `xcrun xctrace export` of the time-profile table; look at the main thread (step 18a found
  SwiftUI layout there, not Metal).
- What stops the user during a render checks `AppState.isRendering` (a final image or a video),
  not `finalRender != nil`.

## Choosing a look from render sheets

Judge whole looks together, not one setting at a time: light, tone map and surface colour interact
(step 13a). Before choosing from a sheet of small renders, check one candidate in the window: in
step 17b the sheets did not match the window, because of a bug that depended on the picture's size.

**The sheet suites that are kept.** None is a pass/fail test, and each is off unless its variable
is set. What each renders: [testing.md](testing.md#opt-in-sheets-and-pictures). Each writes into
its own folder under `$(getconf DARWIN_USER_TEMP_DIR)`:

- `RangeSheets` (a bar's range and curve, step 28b): `TEST_RUNNER_RANGE_SHEETS=1 scripts/test.sh RangeSheets`,
  optional `TEST_RUNNER_RANGE_ROWS=Halo,Fog` (only the numbers whose name contains one of those),
  `TEST_RUNNER_RANGE_TILE=640` (tiles 640 pixels wide instead of 240, for a fine effect) and
  `TEST_RUNNER_RANGE_SAMPLES=192` (samples a tile instead of 48, for a wide lens, grainy at 48).
  Writes `FoldscapeRanges/<number>.png`, the number's name in lower case with hyphens and without
  its "(%)" (`fog-hug-ground.png`, `glow-size.png`).
- `MorphSheets` (symmetry and plane-offset morph strips, step 49):
  `TEST_RUNNER_MORPH_SHEETS=1 scripts/test.sh MorphSheets`. Writes
  `FoldscapeMorphs/symmetry-morphs.png` (0 %, 25 %, 50 %, 75 %, 100 % across built-in symmetry and
  offset pairs).
- `StructuralColorSheets` (structural gradient sources, expanded drivers, and emissive showcase
  previews, step 50): `TEST_RUNNER_STRUCTURAL_SHEETS=1 scripts/test.sh StructuralColorSheets`.
  Writes `FoldscapeStructural/gradient-sources.png`, `expanded-drivers.png`, and `showcase-looks.png`.
- `PresetStudioSheets` (curated preset hunting contact sheets and museum-specimen morph strips,
  step 51b): `TEST_RUNNER_PRESET_STUDIO_SHEETS=1 scripts/test.sh PresetStudioSheets`. Writes
  `FoldscapePresetStudio/01-new-specimens.png` through `05-specimen-morphs.png`.
- `HeadlightSheets` (a headlight's settings seen from inside hollows, steps 29 and 29b):
  `TEST_RUNNER_HEADLIGHT_SHEETS=1 scripts/test.sh HeadlightSheets`. Writes
  `FoldscapeHeadlight/<setting>.png` (`new-and-old.png`, `fall-off.png`, `brightness.png`,
  `beam-width.png`, `distance.png`, `size.png`, `soft-edge.png`). Its five views (`HeadlightSheets.caves`) are the ones to
  borrow for anything else that must look right in the dark inside a shape.
- `NewBulbSheets` (the light **+** adds, step 71b-1): `TEST_RUNNER_NEW_BULB_SHEETS=1 scripts/test.sh NewBulbSheets`.
  Writes `FoldscapeNewBulb/new-bulb.png`: four scenes of very different sizes down; the sun
  alone, the old fill light, a lamp at a fixed distance and the bulb at three brightnesses across. The scenes
  to borrow for any light whose strength could hang on the shape's size.
- `MeterSheets` (the Meter's percentile and landing level, step 80):
  `TEST_RUNNER_METER_SHEETS=1 scripts/test.sh MeterSheets`. Writes `FoldscapeMeter/meter.png`:
  scenes down (built-in presets, then shapes on a pure black sky under the moods), the
  scene as saved and five pairs of the two numbers across; the log (`build/test.log`) has
  one `METER ROW` line a scene with the same numbers. Its tiles
  are rendered at four times their size and metered at half that (as the window meters, but
  without the vignette, lens distortion or fringes), then shrunk: a meter reads
  a small render of a lacy shape differently (its holes are already blended into its faces),
  the trap to remember for any sheet about a reading of the picture.
- `MoodSheets` (the Macro Softbox and Backlit Coral moods, step 90):
  `TEST_RUNNER_MOOD_SHEETS=1 scripts/test.sh MoodSheets`. Writes `FoldscapeMoods/macro-softbox.png`
  and `backlit-coral.png` (six candidates across, five scenes down) and `survey.png` (every
  built-in preset under one candidate of each mood, as saved and as wax). Its scenes are
  pictures from the Lumen gallery, stored in `FoldscapeTests/MoodScenes/`: on the built-in
  presets and the Megastructure fixture the candidates could hardly be told apart. The
  scenes to borrow for a light meant for close-ups and thin, translucent parts.
- `GroundSheets` (kinds of ground, colors and heights, step 24a; the ground's shine, step 30b; ripples, step 30c):
  `TEST_RUNNER_GROUND_SHEETS=1`. Writes `FoldscapeGround/ground-options.png` and
  `ground-shine-default.png`, `ground-shine-megastructure.png` (the ground's Roughness across,
  its Metal and color down), and `ripple-steepness-<scene>-<ground>.png` and
  `ripple-size-<scene>-<ground>.png` (the three patterns down; the scene is `default` or
  `megastructure`, the ground `mirror` or `water`).
- `MaterialSheets` (Roughness against Metal, step 30a): `TEST_RUNNER_MATERIAL_SHEETS=1 scripts/test.sh MaterialSheets`.
  Writes `FoldscapeMaterials/<scene>.png` (`default.png`, `gold.png`, `megastructure.png`,
  `megastructure-steel.png`, `hollow.png`): seven Roughness values across, three Metal values
  down. The sheets to choose material values from. Also `coat.png` and `coat-roughness.png`
  (step 32): six surfaces down (`coatBases()`: matte, satin, rough metal), Coat or Coat
  roughness across. And `presets.png` (step 33a): every Material preset across, a sphere and a rounded
  cube (`ball()`: the fractal at 0 iterations is its bare base shape) and the default seen close
  down. The sphere shows a material far more plainly than the fractal: use it for the next preset.
- `SampleSheets` (sample counts, steps 15 and 31a; run alone): `TEST_RUNNER_SAMPLE_SHEETS=1`. Renders raw /
  window-fade / denoised sheets against a 4096-sample render, and 8–32-sample clips, into
  `FoldscapeSamples/`. One test each: `SampleSheets/sheets` (the step 15 scenes), `SampleSheets/clips`,
  `SampleSheets/shinySheets` (shiny surfaces and grounds, each beside its matte twin; about 12
  minutes) and `SampleSheets/speckles` (one half-shiny ground up to 4096 samples against 16384). Optional
  `TEST_RUNNER_SAMPLE_SCENES="Gold,Mirror"`: only the scenes whose name contains one of those
  (for `SampleSheets/sheets` and `SampleSheets/shinySheets`; the table is then written as
  `chosen-numbers….md`, beside the full one).

**Making a new sheet.** Two patterns to copy: `FoldscapeTests/RangeSheets.swift` (one sheet per
setting, a row of tiles along its values) and `FoldscapeTests/MaterialSheets.swift` (one sheet, scenes
down and values across).

1. A new file `FoldscapeTests/XSheets.swift` holding
   `@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["X_SHEETS"] != nil)) struct XSheets`.
   Environment values reach the test host only with a `TEST_RUNNER_` prefix, which is taken off
   on the way: `TEST_RUNNER_X_SHEETS=1 scripts/test.sh XSheets` arrives as `X_SHEETS`. Put the
   command and the output file in the file's header comment.
2. One tile: copy the base scene, change the one thing the tile is about, and render it with
   `ReferenceImageTests.renderer.renderOffscreen(width:height:samples:scene:debugView:)` (`.shaded`),
   wrapped in `PixelImage(texture:)`. Offscreen renders are never denoised, so a tile needs enough
   samples to be judged: the kept suites use 240 × 160 at 48 samples up to 360 × 240 at 512
   (all but `SampleSheets`, which crops bigger renders and runs the denoiser itself). Use
   the default scene and at least one preset (or the architectural `try SceneModel.megastructureFixture()`).
   A preset's scene: `try SceneModel.builtInPreset("Brain Coral")` (`FoldscapeTests/BuiltInPreset.swift`).
3. For equal tiles in rows and columns, each under a caption, use `TileGrid`
   (`FoldscapeTests/TileGrid.swift`): `render(_:samples:caption:column:row:)` renders a tile as
   step 2 does and places it, `write(_:into:)` writes the PNG. For another layout, paste the
   tiles on a `Canvas` (`FoldscapeTests/Canvas.swift`) yourself: `text(_:x:y:size:)` for the
   labels, `image(_:x:y:)` for a tile, then `pixelImage().writePNG(to:)`. Either way, write into a
   folder under `NSTemporaryDirectory()` (never the source folder: "Writing a test") and print the folder.
4. Look at the PNG, and check one candidate in the window (above) before choosing from it.
5. Keep the suite or delete it: "Docs for a step", 7. A kept one is added to the list above and
   to the table in `docs/testing.md`.

## Shader gotcha: no infinities

Metal compiles shaders with fast maths unless told otherwise, and fast maths may assume there are no
infinities. Don't use `INFINITY` as a "nothing" value or let an exponent overflow: use a huge finite
number (`noGround` is 1e30 in `Ground.h`) and cap exponents (`fogClearance()` in `Fog.h` caps at
60). With `INFINITY`, comparisons failed and the ground did not show (step 24a).

## Adding a scene part (e.g. step 12's mixer or timeline)

The timeline (step 12d) is the most involved example: `SceneDocument.editing(_:at:)` decides where an
edit goes, and `AppState.scene` calls it.
In `AppState` (`@Observable`) a `didSet` that assigns its own property calls itself forever: clamp in a
computed property over a private stored one (`currentTime`).

1. `Model/X.swift`: `nonisolated struct X: Codable, Equatable` with defaults, an `init(from:)` using
   `decodeIfPresent` (missing fields keep defaults, so no file version bump) and `clamped()`.
   Model extensions need `nonisolated extension` too.
2. `SceneModel`: the field, its `decodeIfPresent` line (today's default for a missing part), and its line in `clamped()`. A value only a blend
   sets (a fade) is listed in `InspectorMarkTests.withoutARow` and in
   `CurveEditorTests`' internal list.
3. Undo needs nothing for a part inside `SceneModel`: undo records the whole `SceneDocument` with
   the live camera put aside. Such a part is edited through
   `AppState.set(_:to:actionName:)`. One outside it (like the mixer) needs its own field in
   `SceneDocument`, a stored property in `AppState` with its line in the `document` getter and
   setter (left out, it is neither undone nor written back), its field in `SceneFile.Contents` and the file
   code around it to be saved and opened (`AppState.fileContents`, which Save and the crash backup
   both use; `SceneFile`'s `Envelope` and `data(for:)`; the `load` functions in `AppState.swift`
   and `AppState+Files.swift`, and `restore`), a changed value in `EveryDocumentPartTests.changed`
   (that suite fails until it is stored, saved and undone), and a `setX(_:actionName:)`. Its rows
   go in a `UI/Inspector+X.swift` file (`InspectorCheckboxTests`' checkbox and button checks read only `Inspector*` files, `InspectorHelpTests` and `InspectorMarkTests` only `Inspector+…` ones). Sliders and number tiles pass `Inspector.drag(actionName)` as `SliderRow`'s or `ScrubField`'s `onDrag`
   (`beginEditDrag`/`endEditDrag`), so one drag is one undo step. A new slider row's range and
   curve are chosen on a sheet, not by feel: define a candidate bar in
   `Foldscape/UI/InspectorBars.swift`, give it to the inspector's row (`bar:`) and to a new row
   in `RangeSheets.rows`, run the sheet ("Choosing a look from render sheets"), look, and
   change the bar there until it is right. Both read the one definition.
   Why: `docs/features/inspector.md`, Decisions.
4. GPU side, if the shader needs it: a struct in `Shaders/SharedTypes.h`, `Renderer/XUniforms+X.swift`,
   bound in `Renderer.encodeSample`, and a layout test in `FoldscapeTests/SharedTypesTests.swift`. A
   small part can ride in an existing struct instead (the ground and fog are in `LightingUniforms`,
   the placement in `FractalUniforms`).
5. Blending: a rule in `Model/Blend.swift` (the timeline blends every setting, the mixer what B
   carries; the rules are listed in `docs/features/mixer.md`), the part's line in
   `SceneModel.blend`, and, if B should carry it, in `Mixer.Channel` (the field, both its
   initializers (from a scene and from a file), `written(into:)`, `blended(into:_:)` and
   `clamped()`, plus `Mixer.Channel.tracks` if the part is in a track not yet listed:
   `MixerWeightTests.theChannelIsItsTracks` fails until it is); Swap and the picture at B use `written(into:)`. A `clamped()` or `blend`
   changes a copy of the value it was given (`var mix = a`) and never rebuilds it with the
   memberwise initializer: a setting with no line of its own then keeps its value instead of
   resetting to its default. (The one value made new is the `ShapeMorph` in
   `Fractal.blendShapes`, where there is none to copy: a setting added to `ShapeMorph` needs
   adding there by hand, and no test would say so.)
6. Tests: `EverySettingTests` fails until the new part, or a new setting in an old part, has a
   value in its `changed` scene (and a different one in `other`), is loaded, and moves with a
   blend, and until a new part is either carried by B or listed in `partsThatStayWithA`. Its
   failure messages say which. `other` is the default scene plus extra lights and a shown fog,
   ground and glow, so only settings inside those need a second value there. Two more lists in
   the test are by hand: a switch or kind that must be alike at both ends for its neighbours to
   blend goes in `sameAtBothEnds`, a setting whose blend is the larger end's in `takeTheLarger`.
   It reads the scene's settings only: the mixer's amount and the timeline's own settings have
   their own tests. A new part (or a new field of `Lighting`, which two tracks share) needs a line
   in `TrackSetting.all`, which says which timeline track holds it:
   `TrackTests.everySettingIsInExactlyOneTrack` fails until it has one. Every value it saves
   needs an on-screen name for a key's tooltip, in `SettingName.all` in inspector order:
   `KeyChangesTests.everySavedValueHasAName` lists the missing ones. A number among them also
   needs an entry in `CurveParameter`'s list for its track, so the Curve Editor can plot it
   (`CurveEditorTests`, which a run of the suites above doesn't include). A list whose items can be
   added or removed also needs a `.count` name for its length (as `lights`); the test doesn't
   check that. Then defaults and out-of-range clamping in `SceneFileTests`, and
   the blend rule itself in `MixerTests` or the part's own tests. `BuiltInPresetTests` fails too,
   until the built-in presets are written out again with the new setting
   (`TEST_RUNNER_WRITE_PRESETS=1 scripts/test.sh BuiltInPresetTests/writePresetsOut`; their looks
   stay as they are).
7. `ViewportRenderer` restarts on any scene change by itself. Anything that should only re-present
   (like `post`) must be stripped from `Inputs` there.

## Adding a function constant

Only with a measured speed reason (`AGENTS.md`). Today there are ten (`docs/how-it-works.md`).
1. An index in the `FunctionConstant` enum in `SharedTypes.h`.
2. In the shader: `constant bool xValue [[function_constant(...)]]` plus
   `constant bool x = is_function_constant_defined(xValue) && xValue;` so unset (test kernels that don't call `distanceEstimate()`, e.g. `GradientCheck`) is off.
3. A `PipelineKey` field (`Renderer/PipelineKey.swift`): in its `init(planeCount:…)`, `hasOptions`,
   and `constantValues`, picked from the model in `init(for:)` (e.g. `Fractal.usesExtendedStack`;
   `ExtendedStackTests` checks that `extendedStack`'s list misses no setting it guards). Add the flag
   to `PipelineKeyTests.options` too: `PipelineKeyTests` checks every option's condition (an
   option whose kernel draws another shape when forced on for a shape that doesn't use it, as
   the 4D slice's does, goes in its `notForced` with the reason).
4. Each bool doubles the possible pipelines (3,072 today; 6 plain plane-count kernels plus the launch scene's key when it uses options, built at launch and persisted in `PipelineCache`).

## The window picture

`docs/images/window.jpg` (the README's picture of the whole window, also on the
[Inspector](features/inspector.md) page) is a screenshot, so `scripts/docs-pictures.sh` can't make
it. Build the app, quit any running Foldscape, then:

```bash
scripts/window-picture.sh
```

It launches the app with `--control` on fresh preferences (putting the user's preferences aside
and restoring them on exit), sizes the window to 1440 × 930 in Darkroom mode, opens both the left
Studio Drawer (`Presets`) and the right Inspector (`Fractal` tab with fresh-launch section states),
hides the Mixer strip, sets `scripts/control.sh samples 256` and waits via `scripts/control.sh wait-samples 256` for the default scene to
converge, captures the whole window with `scripts/control.sh capture-window` (`screencapture -o -x
-l`, needs Screen Recording permission), quits cleanly via `scripts/control.sh quit`, and scales the
result to 1440 pixels wide (1440 × 930). Look at the result before committing: the status pill at
bottom left must say "done".

## The hero picture

The README opens with [*One Light*](images/hero.webp) by Lumen. The [scene ZIP](clips/one-light.zip)
contains the editable scene and timeline. The ZIP lets readers download the scene from GitHub
without opening its JSON in the browser.

To reproduce the loop, open the scene in Foldscape and render a PNG sequence to an empty
`frames/` folder at 720 × 406, 30 fps, 64 samples with adaptive sampling on. The 100 frames
cover one turn in 3⅓ seconds. WebP uses whole milliseconds, so repeat 33, 34, 33 ms to keep
the timing. From the repository root, use `img2webp` from Homebrew's `webp` package.

```bash
frames=()
i=0
for frame in frames/frame_*.png; do
    frames+=(-d "$((33 + (i % 3 == 1)))" "$frame")
    i=$((i + 1))
done
img2webp -loop 0 -sharp_yuv -lossy -m 6 -q 76 "${frames[@]}" -o docs/images/hero.webp
```

The WebP is about 1.7 MB. Keep future loops short because every version stays in the repository's
history. Match the end keys to the start, omit the duplicate endpoint from the export and update
the scene ZIP and README alt text with the picture.

<!-- template:start procedures -->
<!-- Shared by every project made from the template; /update-from-template replaces it. This
project's own steps for any procedure below go under "Project additions" at the end of this file;
a session doing a procedure reads both. -->

## Docs for a step

Every step leaves the docs as true as the code (`AGENTS.md`). Before merging:

1. **Feature page** (`docs/features/`) of each feature the step changed: what it does, how to use
   it, how it works, files (the code and its tests), known limits, decisions (template in
   `docs/features/_template.md`). A new feature gets a new page, listed in
   `docs/features/README.md`.
2. **README** if a user would see the change.
3. **`docs/testing.md`** if a suite, a kind of test or a gap was added or removed: what each suite
   covers and what it doesn't, in a few lines, not each test's assertions (the test names and
   code say that, and a paraphrase of every test goes stale with every step). Name only tests
   that exist.
4. **`docs/how-it-works.md`** for any change to terms, folders or layers.
5. **Decisions and the step's row.** Every choice of the step that a later change could undo by
   mistake goes in the "Decisions" section of its feature page: the choice, the reason, the number
   or the rejected alternative, and the step number, in one to four lines. When a later step
   changes a decision, rewrite the entry; don't add a second one. Add a row to "Finished steps"
   in `docs/finished.md` and delete the step's section from its batch in `docs/plan.md` (anything
   in it a later step still needs moves to that step first). Not for a `/light-step` session: it
   isn't a step.
   What was built and how it was tested go in the merge commit's message (start it "Step NN: …").
   A count of things in the code ("51 settings") goes stale unseen: write one only where a test
   or `scripts/check-docs.py` holds it, or say what to count. In the plan, name the thing, not the
   number.
6. **One-off checks** leave nothing in the repository: a fault planted to prove a test catches it,
   a before/after comparison, a timing, a throwaway test. Each answers one question once: say
   what was done and what happened in the merge commit's message (and the report), not on a
   feature page, where it would pile up and nobody could re-check it.
7. **Fact-check:** run `scripts/check-docs.py`, then a separate agent reads every changed doc
   against the code and lists what's wrong or missing; fix the real ones. (In the project this
   workflow came from, it found real errors in nearly every session.) A `/light-step` session skips
   the agent when only `tweaks.md`, `bugs.md`, `ideas.md`, `plan.md` or `finished.md` changed.
8. **`state.md`:** rewrite it by the rules at its top.
9. **This project's own items**, if any: "Project additions" below.

## Checking a cleanup

A cleanup must not change behavior. Before starting, record what the code produces on the old
commit (stored reference outputs, a throwaway test that writes results to a file in a stable
form, e.g. JSON with sorted keys); record it twice and compare the two first: something can
change from run to run on unchanged code (an order taken from a dictionary, a timestamp), and
it is cheaper to find that before the cleanup. Then do the same on the new commit and compare
byte for byte. Delete
the throwaway test and note the check in the merge commit ("Docs for a step", 6). A tidy-up that could
change a result's last digit is left alone, even where the code repeats itself.

Areas can be tidied in parallel, each on its own branch and worktree, if each owns one set of files
and touches no other: a change that needs another area's files is written down and made after the
merge.

## Undoing a step

For the owner, when a merged step turns out wrong and no session has the context. Every step is
one merge commit on `main`, so it can be undone as a unit.

- **Undo step 7:** find its merge with `git log --oneline --merges --grep "^Step 7:"` (sessions
  that aren't steps say "Bug: …", "Light: …" or "Template update: …"), then
  `git revert -m 1 <commit>`, run `scripts/test.sh`, and `git push`. This adds a new commit that
  reverses the step; nothing is erased.
- **Undo the undo:** find the revert with `git log --oneline --grep "Revert"`, then
  `git revert <that commit>` (no `-m 1`: it isn't a merge). Merging the old branch again does not
  bring the step back.
- **If the revert stops with a conflict,** a later step changed the same lines: run
  `git revert --abort` and ask a Claude session to undo it by hand.
- **Look at an earlier version:** commit or put aside any changes first, then `git checkout v1.1`
  (or any commit), build and try it, then `git checkout main` and build again. Looking changes
  nothing in git.
- **Abandon a step that was never merged:** first keep a way back: `git tag dropped/<branch>
  <branch>` and `git push origin dropped/<branch>`. Then `git checkout main` and
  `git branch -D <branch>`. Only the owner runs the `-D`; Claude never deletes an unmerged branch.
- Never `git reset --hard` or force-push on `main` once it's pushed: revert instead.

A later step that built on the undone one may break even when the revert goes through; the tests
will say so.

## Guards

Rules a script can check exactly are enforced by scripts, not left to a session's memory. The
hooks are in `.claude/settings.json` ("hooks", the template's); each script's header says what
it does in full.

| Script | When it runs | What it does |
|---|---|---|
| `scripts/guard.py` | Before every Bash command Claude Code runs (a hook; other agents don't run it: `AGENTS.md`, top) | Blocks, with the reason and the fix: force-push, deleting `main` on GitHub, `git reset --hard` on `main`, discarding all uncommitted work at once (`git clean -f`, `git checkout .`, `git restore .`), `git branch -D`, `--no-verify`, `scripts/test.sh` or `git merge` followed by `\|`, `&&`, `;` or a new line, a push to `main` that the last full pass doesn't cover (below), a merge of a branch into `main` before `check-tests.py`, `check-docs.py` and a full test run passed on its last commit, a new branch from `main` while `origin/main` is ahead, the test tool run by hand (`TEST_TOOL`), and a commit that could carry a secret (below) |
| `.githooks/pre-push`, `.githooks/pre-commit` | When git pushes or commits, for every agent and every terminal, once turned on in the clone (`git config core.hooksPath .githooks`) | Git's own hooks, running the guard's rules: refuse a push that deletes `main`, rewrites it (a force-push) or isn't covered by the last full pass, and a commit that could carry a secret. What Claude Code's guard blocks and these can't: below |
| `scripts/land.py` | At the end of a step (`/next-step`, step 5) | Lands a step branch: runs `check-docs.py` and `check-tests.py`, merges into `main` with `--no-ff` once the guard's merge check passes, pushes once its push check passes, and deletes the branch; stops at the first problem with what to do next. The guard treats it like `test.sh`: a command of its own |
| `scripts/test.sh` | By hand | A full run calls `scripts/record-pass.py` (shared) before and after: a pass with nothing uncommitted or untracked writes the commit to `build/tests-passed` (the guard's push check reads it) and appends the commit and its run time to `build/test-times.log`; otherwise it says the pass wasn't recorded |
| `scripts/session-start.py` | When a session starts, resumes or is cleared | Reports whether `main` is behind, ahead of or diverged from GitHub, uncommitted changes, and the last CI run (or that the project has no CI). Changes nothing |
| `scripts/check-tests.py` | `/next-step` before the merge, and CI if the project has it | Fails when a test disappeared since the base, even with the count unchanged (a test swapped for another), unless `docs/testing.md` names it under "Removed with the owner's OK" or lists it under "Renamed" with a new name that exists; when a file gained more skip markers than new lines naming it in that list; and when a removed or renamed test is still named in a doc. Prints the step's "Test cost": tests added and gone, and the full-run time at the base and now. A pass with nothing uncommitted is recorded for the guard's merge check, as `check-docs.py`'s is |

- **A pass covers** the commit it ran on, and a later commit in its history whose changes are
  only to files no test reads: `NOT_READ_BY_TESTS` at the top of `scripts/guard.py`, docs by
  default (`docs/*`, `*.md`). So a merge of a tested branch into a `main` that hadn't moved, or a
  docs-only commit, pushes without another run; any other change needs one. A file left off the
  list costs a test run, never an untested push. A test that reads a doc takes its pattern out
  ("Writing a test").
- **No secrets in a commit:** before any `git commit`, the guard reads what it could include:
  every changed line of a tracked file, in the working copy and as staged, and every new file
  git doesn't ignore. It
  blocks on a private key, a token in a format that is almost never anything else (AWS, GitHub,
  Anthropic, OpenAI, Slack, Google, Stripe live keys), or a new or changed `.env` file
  (`.env.example` is fine), naming the file, line and kind but never the value. A key belongs in
  the environment or a git-ignored file. A known fake (a vendor's published test key in a
  fixture) is skipped by adding its path to `SECRET_ALLOW`, with the owner's OK.
- **Agents other than Claude Code** (Codex, Antigravity) don't run `scripts/guard.py` as a
  hook, so the two git hooks carry its push and secret rules to them, loading the rules from
  `scripts/guard.py` so they can't differ. A clone has them on after one
  `git config core.hooksPath .githooks`; `scripts/session-start.py` says when it doesn't. Git
  has no hook for the rest: `--no-verify` (it skips both hooks), `git branch -D`,
  `git reset --hard`, discarding uncommitted work, a merge into `main` before the checks
  passed (`scripts/land.py` checks that one), and the test tool run by hand. For those agents
  these are rules to follow, not blocks.
- **The project's settings** are at the top of `scripts/guard.py` (`TEST_TOOL`, `NOT_READ_BY_TESTS`,
  `SECRET_ALLOW`)
  and `scripts/check-tests.py` (`TEST_FILES`, `TEST_PATTERN`, `SKIP_PATTERN`), set at step 0;
  the logic below them is shared text.
- **A block that looks wrong:** `python3 scripts/guard.py --explain '<command>'` prints the
  verdict without running anything. If the guard is wrong, tell the owner; don't work around it.
- **Limits:** the guard reads the command as typed. It can't see commands built from variables
  or run inside another script, or git aliases. The secret scan knows only the formats it
  lists: a password or a key in another shape gets through. A guard script that crashes or is missing lets
  the command through with a note, rather than blocking every command. `check-tests.py` reads
  declarations as text: a test weakened from inside (an assertion deleted), one commented out
  with `/* */`, or a case dropped from a parameterized test is the review's to catch. The
  removed-test check catches only names that left on this branch, in backticks, not ones a doc
  named wrongly before. "Behind GitHub" is as of the last fetch: the session-start hook fetches;
  a long session may want `git fetch` before a new branch. The merge check watches `git merge`
  and `git pull .`; other ways onto `main` (`git reset --hard <branch>`, a rebase that
  fast-forwards, cherry-picks) aren't checked: the steps never use them. The pass records are per
  checkout, so checks run in another worktree don't count for a merge in this one.

## Helpers

On a big or reading-heavy step (a batch end, a docs audit, a step that reads many sources), the
session stays the lead and hands self-contained pieces to helper agents. Each helper works in a
fresh context and returns a short report, so the lead's conversation stays small. That matters
because every turn re-reads the whole conversation: its size drives most of a session's cost. One
batch end run this way cost 57% less than the one before it, with comparable findings. A small
step gains little: each helper reads its files from scratch.

- **The lead keeps** the plan, judgment calls, checking findings, the review's verdicts, checking
  it works, the merge and the release.
- **Sonnet helpers:** reading docs against the code, applying fixes already decided, tests the
  plan already spells out, lookups, drafts (a changelog section, stale lines in `state.md`).
- **Opus helpers:** a fresh-eyes review, and careful reading of sources where a slip would end up
  in the product. A large self-contained piece of code goes to an Opus helper in its own worktree
  (`AGENTS.md`, "Worktrees only for parallel work").
- **The brief:** what to read and what not to, the project's conventions that apply (for example
  which dated tags to keep), and the report format: one line per finding,
  `file:line — what's wrong — fix`, then a count. Free-form reports fill the lead's context, and
  tallies taken from them come out wrong.
- **Order:** run independent helpers at the same time, but don't start one that reads files
  another helper is still changing.
- **Checks:** check any doubtful finding against the code before acting on it, and take counts
  from the reports, not from memory. The last correction check runs after every other edit, the
  lead's own included.
- **Report** to the owner which pieces went to helpers, and on which model.

## Batch-end checks

Before tagging a batch (`docs/plan.md`, Part 2). Note what each found under "Batch-end checks" in
`docs/finished.md`, and add the batch's row to its "Finished batches". The checks below are run
with helpers ("Helpers" above).

### Is the part done?

At the end of a part (or a release), go through its "done when" list (`state.md`, or the part's
section of `docs/plan.md`) one condition at a time, and name for each the test that holds it or
the run that shows it, then run it. A condition with neither is a gap: fix it or raise it with
the owner before tagging.

### Code-only read of the docs

Fresh Sonnet helpers, each given one group of docs (for example the README and `how-it-works.md`; a
few feature pages each; `testing.md` and `howto.md`) and told to read only those docs and the code:
no `state.md`, no `plan.md`, no `finished.md`. Each lists every place where a doc and the code
disagree, with the file and line on both sides. Run `scripts/check-docs.py` first, so the
helpers needn't check links and names. Check each finding against the code, fix the docs (or
note a code fault in `docs/bugs.md`), and commit before the tag. Then one more helper checks the corrections themselves, after all other
doc edits (the lead's included): corrections are often wrong or loose.

### Fresh-eyes code review

The review of each step looks at that step's changes; this one looks at the whole code with no
history, which catches faults that many step reviews pass.

1. Start one fresh Opus helper with the repository only: the code, the README and `AGENTS.md`
   (so it knows the fixed architecture). No `state.md`, `docs/plan.md`, `docs/finished.md` or
   `docs/ideas.md`.
2. Ask for at most ten points, most serious first, each with the file and line, what could go
   wrong (a concrete case) and a suggested fix: places where a future change breaks something
   silently, rules that live in the wrong layer, code that two places must keep in step by hand,
   tests that would pass while the behavior is wrong. Not style, not naming.
3. Check every point against the code. Then sort them:
   - real and small: fix now, with a test where one fits, before the tag;
   - real and bigger: propose a step to the owner, or park it in `docs/ideas.md` with the reason;
   - not taken: add one line to "Not taken" in `docs/ideas.md` with the reason, so it isn't raised
     again. Points already on that list are dropped without a note.
4. Say under "Batch-end checks" in `docs/finished.md` how many points came back and where each went.

### Dependency audit

When `AGENTS.md`'s "Exposure" isn't "None" and the project has outside packages, run the
language's audit tool (`pip-audit`, `npm audit`, `cargo audit`, …). A known flaw in a package is
fixed by updating it, or raised with the owner, before the tag.

### Outside review (optional)

A review by a different AI model breaks the blind spots one model family shares (it designed,
wrote, tested and reviewed the same code). Offer it to the owner; they run it, since it's their
account: another model (Gemini, ChatGPT, …) given the repository and asked for a critique with
concrete bugs, file and line. Check every claim against the code before acting on it: some will
be wrong or already handled. Sort the real ones as in "Fresh-eyes code review", step 3, and note
under "Batch-end checks" how many points came back and where each went.

### Trimming `state.md` and `docs/plan.md`

`state.md` is read in full by every session, so it should hold only the current batch, pointers,
and the rules a step must respect. Without this pass, both files only grow.

1. One fresh Sonnet helper reads `state.md` against `docs/plan.md`, the feature pages and the
   code, and only *lists* (doesn't edit) four kinds of line: lines about finished batches, lines
   that repeat another doc (naming the doc), lines that are no longer true (saying what is true
   now), and rules a named test already enforces (naming the test), which move to their feature
   page's "Decisions".
2. Check each one against the rules at the top of `state.md`. A line that holds something written
   nowhere else gets a home first, then is deleted; a pointer-style line moves to "Where things
   are". Rule sections ("Decisions that steer future work", "Owner decided") are never cut to save
   space: a rule there changes only when it is no longer true, and the owner is told.
3. In `docs/plan.md`, any finished step that still has a section in its batch: delete it (its
   row in `docs/finished.md` stays; its detail is in its merge commit and on its feature page).
   `docs/plan.md` holds only the work ahead; `docs/finished.md` is history and isn't trimmed.
4. Note under "Batch-end checks" in `docs/finished.md` the line counts of `state.md` and
   `docs/plan.md` before and after, and where the moved lines went.

### Tests still lean

Tests only grow unless someone prunes them, and a slow suite is paid for at every run. Run this
at each batch end, or sooner when the test script warns that a full run is over its budget.
Nothing is removed without the owner's OK.

1. In a quiet checkout (no other session testing), one full `scripts/test.sh`; note the total
   time and count, and the slowest groups. Time the slowest groups alone too: in a parallel run,
   a group that waits for a shared resource (the main thread, a GPU) shows its waiting time, not
   its own. Note any test that failed or varied between runs (flaky). If a run would touch
   anything outside this machine (a real database, a paid service), ask the owner first.
2. Sonnet helpers, read-only, one per group of tests, given "Writing a test", the kinds below,
   and the tests that must stay: reference data, a past bug or a recorded decision no other test
   holds, broad sweeps, the only guard for a fault. When unsure, keep it. Each returns
   `file:line — kind — time (measured or estimated) — reason — suggestion`, slowest first, then
   a count. The kinds:
   - **Shared fixture:** expensive setup (a scene, server, database, large file) built per test
     when it could be built once per group and shared. Say what is safe to share (no test
     changes it) and what must stay per test. Usually the biggest win.
   - **Lazy initialization:** startup work the tests don't need, which could wait until first
     use.
   - **Memoization:** the same result computed many times.
   - **Test double:** a real wait, network or disk where a fake clock or in-memory stand-in
     would do.
   - **Culling:** a brute-force check where a cheap bound (a bounding box, an index) would skip
     most of the work.
   - **Incremental check:** re-checking what didn't change.
   - **Infrastructure:** tests that could run in parallel but don't, a rebuild forced on every
     run, a test build sharing a folder with the app build.
   - **Duplicate:** a test whose fault another already catches; name the other test.
   - **Low value:** a test of wiring, constants, generated code or a library's own behavior.
3. Check every doubtful finding against the code: a "duplicate" is often stricter than the test
   said to cover it.
4. Report to the owner: time and count today, and the slowest groups; each proposed change with
   the time saved (labeled measured or estimated), the protection given up, and how it will be
   proven safe; a recommended set and the expected total time after it; what not to cut.
5. Stop. Agreed changes are a light step. Each sped-up test is proven safe: the same results
   before and after, and a planted fault it still catches ("Writing a test"). Each removed test
   is named under "Removed with the owner's OK" in `docs/testing.md`. Note under "Batch-end
   checks" in `docs/finished.md` the time and count before and after.

<!-- template:end procedures -->

### Project-specific checks

- A Metal validation run of the whole test suite: "Metal validation run" above.

## Project additions

Foldscape's own steps for the shared procedures above.

### Docs for a step

- **README** also for a control, a preset, a picture or a change to the build.
- **`docs/testing.md`:** several suites share one file; name suites, not files.
- **`docs/hand-checks.md`** for anything the step leaves that only a person can check in the app
  (an item under its area: what to do, what to see, which page records it); delete an item once
  its result is on its page.
- **`docs/controls.md`** for any control added, renamed or removed. **`docs/how-it-works.md`** also
  for a change to the frame.
- **Pictures:** add a scene in `DocsPictures.featurePictures()` or its helper for that page (the
  default scene with one thing changed; when that alone shows nothing, change what it needs and say so in the caption), run
  `scripts/docs-pictures.sh` with the new pictures' names (`scripts/docs-pictures.sh
  feature-lights-fill 'feature-ground-*'`: a file name in `docs/images/` without `.jpg`, or a
  pattern in quotes; only those are rendered and copied, seconds instead of the full run's three
  minutes), look at every new picture, commit them with the change. The script
  stops on stray "name 2.jpg" copies (a file-sync service such as iCloud Drive makes them when
  the project sits in a synced folder); delete them. Run the script with no names whenever a preset, the default look
  or the renderer changes; when it changes existing pictures, look at them and commit them with
  that change. Two pictures are not made by the script: `docs/images/window.jpg`, a screenshot
  of the app's window ("The window picture", above; retake it when the window's layout changes),
  and `docs/images/hero.webp`, the moving picture at the top of the README ("The hero picture",
  above).
- One-off checks: a sheet suite that will be used again is the exception. It stays, off unless
  its environment variable is set, listed in `docs/testing.md` ("Opt-in sheets and pictures")
  and above ("Choosing a look from render sheets"): the next new row's bar on `RangeSheets`, the
  next material preset on `MaterialSheets`. A sheet made to settle one choice that won't
  come up again is deleted like any other one-off.
- Fact-check: `scripts/check-docs.py` here also checks that every test suite and test the docs
  name exists, and that the number of tests in `docs/testing.md` is the number in the code.

### Checking a cleanup

A cleanup must not change a single pixel, which is stricter than the reference tests' tolerance
(one exception, further down: a difference that is the compiler's rounding alone).
Before starting, run `scripts/test.sh GalleryTests` on the old commit and copy
`gallery-contact-sheet.png` out of `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages`; do the
same on the new commit and `cmp` the two files: they must be byte-identical. Then run
`scripts/docs-pictures.sh`: `git status` must show no changed picture in `docs/images/`. (Its
pictures are bigger and have more samples than the gallery's: in step 30a a change to the path
tracer left the gallery sheet identical and still changed a few pixels in 4 of the 55 it made then.) Also run
`OrbitBenchmark` before and after.

**When the change is to numbers, not pictures** (model code: clamping, blending, loading), the
gallery proves little: compare the numbers themselves. Write a throwaway test that runs the code
on scenes that exercise it (`EverySettingTests.changed` has every setting changed, and `other` differs from it in nearly
every one)
and writes each result as JSON with `JSONEncoder`'s `.sortedKeys` to a file in the temp folder.
Run it on the old commit (a second checkout, as in "Timing a shader change", or before starting),
move the file aside, run it on the new code and `cmp` the two: they must be byte-identical.
Delete the test; note the check in the merge commit ("Docs for a step", 6). Step 27d compared blend
and clamp results this way.

For that reason a cleanup leaves alone any tidy-up that could change the last bit of a float, even
where the code repeats itself: `generateRay()` works out the aspect itself instead of reading
`CameraUniforms.aspect`. Moving per-frame values out of shader loops (the bounding radius per march,
the sun's basis per bounce) was tried and was below measurement noise (steps 20, 26).

**A shader change made for compile time** (step 67c's rule; recommended, owner OK'd,
2026-12-24) is kept only if it compiles measurably faster, no built-in preset renders slower
beyond run-to-run noise, and its pictures pass the check above. A compile gain for a render
slowdown is the owner's call. A tidy-up that only removes repeated code is kept on a looser
rule: not slower to compile, not slower to render, and the same pictures.

**When a shader change moves a few pixels and should not have** (owner, 2026-12-24, step
67c-1): the shaders are compiled with fast math, which lets the compiler reorder arithmetic, and
it reorders differently when the code around a calculation changes; a fractal's fine detail turns
a last-bit difference into a visibly different pixel here and there. To tell that from a real
change, compile both versions without fast math and compare again: add `MTL_FAST_MATH = NO;` to
the Debug build settings in `Foldscape.xcodeproj/project.pbxproj` for the two runs (never
committed; the pictures then differ from the stored references, so `GalleryTests` fails while its
sheet is still written). Byte-identical there means the code computes the same thing, and the
change may be kept: say in the commit which pictures differ with fast math and by how much, and
show the owner any stored reference before re-approving it. Not byte-identical there proves
nothing yet: that mode still lets the compiler fuse a multiply and an add
(`docs/research/deep-zoom-precision.md`), so look closer (the same comparison in a debug view, one
sample) before keeping the change, and treat it as a behavior change until shown otherwise. Scenes worth adding to that comparison: the Grooves bump, which no preset or
gallery scene has, and the Curvature driver on a full-size preset with a space warp (East Gate;
the gallery has it in one small scene only).

The areas can be tidied at the same time, each on its own branch and checkout, if each owns one set
of files (`Foldscape/Model/`; `Shaders/` and `Renderer/`; `Foldscape/UI/`; `FoldscapeTests/`) and
touches no other: a change that needs another area's files is written down and made after the
merge. Step 26 ran four this way with no merge conflicts; the test runs share one lock (Tests,
above).

### Undoing a step

- A few steps (like 34b) were merged as several merge commits, and older steps say "Merge step 8:
  …" or "Housekeeping: …": pick every merge of the step.
- After looking at an earlier version, build again: the app in `build/` is the old version until
  you do.

### Code-only read of the docs

Not run in this project since 2026-12-15 (`AGENTS.md`, "Owner's decisions on the shared rules").
Not taken by that read, so not to be
raised again: the feature pages don't list every bar's range or every row hidden while a section
is off (`controls.md` lists every row but only some ranges; a bar's range and curve are in its row
in `Foldscape/UI/Inspector*.swift`, its typing limit in the `…Range` constants in
`Foldscape/Model/` (Yaw and a light's Azimuth have no typing limit: `clamped()` wraps them round); the reason for a range may still go in a page's Decisions); small helper files
are left out of `how-it-works.md`'s folder tree.

### Fresh-eyes code review

- "Not taken" points go in `docs/ideas.md`, "Not taken" (one line each).
- Why it exists: the "missed field silently resets" fault was found this way after 25 step reviews
  had passed it (an outside review, 2026-12-02; it became step 27d).

### Picking the next batch

- After the batch-end checks and the tag, before the next batch is picked: `/triage`
  (`.claude/skills/triage/`) goes through `docs/bugs.md`, `docs/tweaks.md` and `docs/ideas.md`
  with the owner, using a checklist page, and applies what they choose.
