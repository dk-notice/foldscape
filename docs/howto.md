# How to check, measure and extend

Recipes and gotchas for working on Foldscape. The one place for each; step notes link here.

## Build and run

- Build: `xcodebuild build -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' -derivedDataPath build`.
  The app lands in `build/Build/Products/Debug/Foldscape.app`.
- For the owner to try a change: build, then give a one-line `open <full path>/Foldscape.app` command
  (not "open Xcode and press ⌘R").
- macOS restores the window's last size. To see a new default size: `defaults delete local.foldscape.Foldscape`.
- Opening the project in the Xcode app doesn't change the hand-made project file.

## Tests

- Run them with `scripts/test.sh` (all), `scripts/test.sh SuiteName` or `scripts/test.sh SuiteName/testName`;
  several names may be given. It prints one summary line, then each failure with its message, and exits 1
  on any failure. Full log: `build/test.log`; results: `build/TestResults/last.xcresult`.
- What the script guards against, from earlier sessions: `xcodebuild test` waits silently while this
  checkout's app is open (once for 30 minutes), so it refuses to start then; Swift Testing runs nothing
  for a test name without `()`, so it adds them; an old result is easy to mistake for a new one, so it
  deletes the last result first and says so when no tests ran; a failed build still leaves a result
  bundle, so it looks for compiler errors first.
- Tests never touch the source folder: macOS guards ~/Documents and asks again after every build
  (each build is signed afresh). Read from the test bundle, write to the temp folder.
- Never put a failing-prone `#expect` inside a per-pixel loop: each failure is symbolicated (~0.1 s)
  and the run looks hung for minutes. Count mismatches, expect once.
- Furnace and reference tests check the raw image; offscreen renders never denoise. There's no stored
  denoised image (MetalFX may change with macOS).
- GPU test kernels (`FoldscapeTests/*Check.metal`) include the shader header they check. A bool
  function constant left unset counts as off (`ColourSourcesTests` leaves both unset);
  `BoundingBallTests` sets all four from the fractal, so a new constant that changes
  `distanceEstimate()` must be set there too.
- Testing undo: turn `groupsByEvent` off and open/close groups yourself (`UndoManager.groupedByHand()`
  and `asOneEvent` in `FoldscapeTests/TestAppState.swift`); closing the automatic group by hand crashes
  the test host later. An `AppState` for tests: `AppState(presetLibrary: .noPresets)`.
- Several checkouts testing at once (parallel agents) share the temporary folder: run each through one
  lock, `lockf -t 3000 <lock file> scripts/test.sh` (step 26).
- Timing tests run in parallel with other tests unless run alone.

## Reference images

What the reference and gallery tests render and their tolerance: [testing.md](testing.md#reference-and-gallery-pictures).

- On failure, `ReferenceImageTests` writes `<name>-actual.png` and `<name>-difference.png` (8×
  amplified) to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages`; `GalleryTests` writes
  `gallery-<name>-actual.png` and `gallery-changes.png` there (old / new / difference). A missing
  or wrong-size reference gets only its `-actual.png`. A new preset or gallery file fails once for
  want of a picture; a removed one leaves an orphan it names.
- **Re-approve only after showing the owner** (the changes sheet, or `-actual` and `-difference`).
  Then `scripts/approve-references.sh` (copies every `-actual.png` from the last run over its stored
  PNG; older leftovers are skipped), run the tests again, and commit the PNGs.
- If a formula ever looks wrong, temporarily swapping in the textbook Menger sponge (`docs/math.md`)
  separates formula bugs from marcher bugs.

## Metal validation run

Apple's two runtime checks, run on the whole test suite at the end of each batch (`docs/plan.md`,
Part 2) or after a risky renderer change. Not every run: the second is about four times slower.
`man MetalValidation` lists every setting; the test host needs the `TEST_RUNNER_` prefix.

```bash
# API validation: how the app calls Metal (wrong pipeline state, a resource freed too early)
TEST_RUNNER_MTL_DEBUG_LAYER=1 TEST_RUNNER_MTL_DEBUG_LAYER_ERROR_MODE=nslog TEST_RUNNER_MTL_DEBUG_LAYER_WARNING_MODE=nslog scripts/test.sh
# Shader validation: what the shaders read and write on the GPU (outside a buffer, a missing texture)
TEST_RUNNER_MTL_SHADER_VALIDATION=1 TEST_RUNNER_MTL_SHADER_VALIDATION_REPORT_TO_STDERR=1 scripts/test.sh
```

- Check that it was on: `build/test.log` says "Metal API Validation Enabled" or "Metal GPU
  Validation Enabled".
- A shader fault doesn't fail a test by itself: the command buffer still completes and an invalid
  read returns 0. The report ("Invalid Metal usage: Invalid load in … executing compute function
  …", with the shader file and line) is only in the log, so `scripts/test.sh` looks for it and
  exits 1. Checked with a throwaway kernel that read 800 MB past a 64-byte buffer.
- `nslog` makes an API error a log line instead of a crash, so one run lists them all. What an API
  error line looks like in that mode was not seen (there were none); the script's "failed
  assertion" pattern for it is a guess.
- API validation also logs warnings, which are not faults: "unused binding in compute encoder"
  (a buffer or texture bound for a pipeline whose function constants leave it unused), "redundant
  setting of …" and "endEncoding without encoding GPU work".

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
- Comparing looks (step 13a): a throwaway test renders variants through `renderOffscreen` (480×300,
  384 samples) and pastes them into one labelled PNG with CoreGraphics/CoreText. Environment values reach
  the test host only with a `TEST_RUNNER_` prefix (`TEST_RUNNER_EXP=1.8 scripts/test.sh …` → `EXP`).
- Glow sizes on several presets (step 25b): `GlowSheets` (opt-in, `TEST_RUNNER_GLOW_SHEETS=1`,
  optional `TEST_RUNNER_GLOW_PRESETS="Megastructure,Coral"` and `TEST_RUNNER_GLOW_STRENGTH`), written to
  `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeGlow/glow-sizes.png`.
- Presets in Planes beside Gradient (step 27a): `PresetColoringSheets` (opt-in,
  `TEST_RUNNER_PRESET_SHEETS=1`), written to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapePresets/preset-coloring.png`.
- Comparing sample counts (step 15): `SampleSheets` (opt-in, `TEST_RUNNER_SAMPLE_SHEETS=1`, run alone)
  renders raw / window-fade / denoised sheets against a 4096-sample render, and 8–32-sample clips.
- **Window frame rate** (step 18): the key shows fps while the picture moves, from when frames reached
  the screen. For a repeatable number, `OrbitBenchmark` orbits at 30° a second and appends one line
  (fps, 95th-percentile frame gap, GPU median) to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeOrbitBenchmark.txt`:
  `open -n --env FOLDSCAPE_ORBIT_BENCHMARK=8 --env FOLDSCAPE_BENCHMARK_LABEL=mine build/Build/Products/Debug/Foldscape.app`
  (add `-a <app> <scene>.foldscape` to orbit a scene; a preset's `.preset.json` copied as `.foldscape` works).
  Wait ~12 s, then `pkill -x Foldscape`. Run it **without `-g`**: a window behind others is shown less
  reliably by macOS (18b measured 35–50 fps behind, a steady 60 in front, same build). Only one
  Foldscape may run: the owner quits theirs first. Main's build in the main checkout gives the baseline.
- Where a frame's time goes: temporary `FileHandle.standardError` lines in `draw` and the completed
  handler (draw start, GPU start/end, `presentedTime`), app opened with `open --stderr <log>`. 18b found
  the denoiser's CPU encode and dropped presents this way. Main-thread work: `xcrun xctrace record
  --template 'Time Profiler' --attach <pid> --time-limit 6s`, then `xctrace export` of the time-profile
  table and count main-thread samples per symbol.
- Temporary edits for measuring: copy the file to the scratchpad and restore from there. Never
  `git checkout` a file with uncommitted work.

## Checking on screen (computer use)

- Ask the owner for computer-use access (background control of Foldscape, bundle
  `local.foldscape.Foldscape`) at the start of each session that needs screenshots.
- Launch the built app with `open -g`. If no window appears, call `open_application` again.
- Works in the background: drags, scrolling, menus (`app_menu`), focusing an inspector box with
  `app_focus` and typing into it, saving (type a plain name, expand the panel first).
- Doesn't work in the background: pop-up menus (Tone map, Symmetry, Shape: need full-screen control
  for that step), choosing a file in an Open panel, ⌘-shortcuts and reading menu checkmarks, Escape to
  close a popover, Shift/right-drag pan, Option-scroll, pinch. The owner checked those by hand.
- Two menu presses sent back to back sometimes lose the second; repeat it.
- An Open panel (choosing a folder, step 14): ask for full-screen control for that step, ⇧⌘G, type the
  path, Return, click the panel's button; then release full-screen control.
- A **Save panel** (a movie, step 14b) can't be driven at all: computer use refuses ⇧⌘G, paths in the
  name box, and every click or Return in it ("could not read the save sheet's target folder"). Fill the
  dialog, open the panel, then ask the owner to click its button. Background screenshots work again after.
- **Only one Foldscape may run.** Computer use finds apps by bundle ID, so with the owner's copy (from
  `main`) open it reaches that one, not the branch build. Ask the owner to quit theirs first.
- Computer use clicks an element by pressing it through accessibility when it can. A SwiftUI view placed
  with `.position` gets an accessibility frame as big as its parent, so clicks anywhere there pressed it
  (step 12d's keys): place small views with `.offset`, and give a clickable background its own element.
- A drag on a view that moves during the drag (a key on the ruler) must measure in `.global`
  coordinates; in its own it seems to shrink as the view follows the mouse.
- `.button`-style toggles look grey in a background window whether on or off: check their state another way.
- Quitting a test run with unsaved edits shows "Save changes?" as its own window (`app_list_windows`).
- Number boxes: in the inspector `mode: replace` was refused in step 12c; `app_click` the box with
  `count: 2`, then `app_type` with `overwrite_existing: true`, then Return worked in the background too.
- Opening a scene the way Finder does: `open -g <file>.foldscape` (for a file you can't name in the Open
  panel). `open -g --stderr <log> <file>` captures the app's stderr (use `FileHandle.standardError`:
  `print` output is lost when the app is killed). A freshly launched, active window sometimes captures
  black while it renders fine; take the screenshot again later.
- A test scene with a mixer in it (B filled, amount set) shows the mixer without the B pop-up menu.
- Alerts ("Save changes?") are their own window: `app_list_windows`, then screenshot that `window_id`.
- **Crash backup (27b):** killing a test copy with unsaved edits leaves
  `~/Library/Application Support/Foldscape/Autosave/`, and the next launch (the owner's too) asks
  "Restore…?". Quit test copies through the menu (Don't Save), or delete that folder after a kill.
- Number boxes: `app_type` with `mode: replace` works only while Foldscape is in the background. Once
  it's frontmost (e.g. after full-screen control): `app_click` the box with `count: 2` (selects the
  value), then `app_type` without `element_index`, `overwrite_existing: true`, then Return; or click a
  slider's track (it sets the exact value). Slider drags don't register in the background.
- Screenshots can't show HDR brightness: the owner checks HDR (window and HEIC) by eye.
- Without screenshots, offscreen renders through the same renderer and `Denoiser` show the look.

## Adding a scene part (e.g. step 12's mixer or timeline)

The timeline (step 12d) is the most involved example: `AppState.scene` decides where an edit goes.
In `AppState` (`@Observable`) a `didSet` that assigns its own property calls itself forever: clamp in a
computed property over a private stored one (`currentTime`).

1. `Model/X.swift`: `nonisolated struct X: Codable, Equatable` with defaults, an `init(from:)` using
   `decodeIfPresent` (missing fields keep defaults, so no file version bump) and `clamped()`.
   Model extensions need `nonisolated extension` too.
2. `SceneModel`: the field, its `decodeIfPresent` line (today's default for a missing part; the
   three `forOlderFiles` are not to be added to), and `clamped()`.
3. Undo (unless it's like the camera): `AppState.Undoable` (field, `init`, the `undoable` setter:
   a part left out is neither undone nor written). A part inside `SceneModel` is then edited through
   `AppState.set(_:to:actionName:)`; one outside it (like the mixer) also needs a `setX(_:actionName:)`. Its rows
   go in a `UI/Inspector+X.swift` file (`InspectorCheckboxTests` reads only `Inspector*` files). Sliders pass `Inspector.drag(actionName)` as `SliderRow`'s `onDrag`
   (`beginEditDrag`/`endEditDrag`), so one drag is one undo step.
4. GPU side, if the shader needs it: a struct in `Shaders/SharedTypes.h`, `Renderer/XUniforms+X.swift`,
   bound in `Renderer.encodeSample`, and a layout test in `FoldscapeTests/SharedTypesTests.swift`. A
   small part can ride in an existing struct instead (the ground and fog are in `LightingUniforms`,
   the placement in `FractalUniforms`).
5. Blending: a rule in `Model/Blend.swift` (the timeline blends every setting, the mixer what B
   carries; the rules are listed in `docs/features/mixer.md`), the part in `SceneModel.blend`, and,
   if B should carry it, in `Mixer` (the `Channel` field, both its initializers (from a scene and
   from a file), `applied(to:)` and `clamped()`) and in `AppState.swapMixerEnds`. `clamped()` and `blend`
   rebuild the scene field by field, so a part left out there silently resets to its default.
6. Tests: the new values in `SceneModelTests.edited`, defaults and clamping in `SceneFileTests`, undo in
   `UndoTests`, the blend in `MixerTests` or the part's own tests.
7. `ViewportRenderer` restarts on any scene change by itself. Anything that should only re-present
   (like `post`) must be stripped from `Inputs` there.

## Adding a function constant

Only with a measured speed reason (`CLAUDE.md`). Today there are four (`docs/how-it-works.md`).
1. An index in the `FunctionConstant` enum in `SharedTypes.h`.
2. In the shader: `constant bool xValue [[function_constant(...)]]` plus
   `constant bool x = is_function_constant_defined(xValue) && xValue;` so unset (test kernels) is off.
3. `Renderer.PipelineKey` field, `makePipeline` sets it, `encodeSample` picks it from the model
   (e.g. `Fractal.usesExtendedStack`). Non-default keys build their 21 iteration counts in the background
   on first use (`siblings`).
4. Each bool doubles the possible pipelines (504 today; 126 built at launch).

## Docs for a step

Every step leaves the docs as true as the code (`CLAUDE.md`). Before merging:

1. **Feature page** (`docs/features/`) of each feature the step changed: what it does, how to use it,
   how it works, files, how it was checked, not checked, known limits, history (template in
   `docs/features/README.md`). A new feature gets a new page, listed in that README.
2. **README** if a user would see the change (a control, a preset, a picture, the build).
3. **`docs/testing.md`** if a suite, a kind of test or a gap was added or removed. Name only suites
   that exist (several share one file).
4. **`docs/controls.md`** for any control added, renamed or removed; **`docs/how-it-works.md`** for
   any change to terms, folders, layers or the frame.
5. **Pictures:** add a scene in `DocsPictures.featurePictures()` or its helper for that page (the
   default scene with one thing changed; when that alone shows nothing, change what it needs and say so in the caption), run
   `scripts/docs-pictures.sh`, look at every new picture, commit them with the change. The script
   stops on stray "name 2.jpg" copies (a file-sync service such as iCloud Drive makes them when
   the project sits in a synced folder); delete them. Run the script again whenever a preset, the default look
   or the renderer changes; when it changes existing pictures, look at them and commit them with
   that change.
6. **Step note** `docs/steps/NN-name.md`, and a row in `docs/plan.md`'s table of finished steps.
7. **Fact-check:** run `scripts/check-docs.py` (every link, every file and every test suite the
   docs name must exist; no built idea left in `docs/ideas.md`), then a separate agent reads every changed doc against the code and lists what's wrong
   or missing; fix the real ones. (In 27c it found real errors in every session.)
8. **`state.md`:** a current snapshot; rewrite, don't append. Decisions a later step must respect
   stay there; how a feature behaves belongs on its page.

**The code-only read, at the end of each batch** (before tagging; `docs/plan.md`, Part 2): fresh
agents, each given one group of docs (for example the README and `controls.md`; `how-it-works.md`
and `math.md`; a few feature pages each; `testing.md` and `howto.md`) and told to read only those
docs and the code: no step notes, no `state.md`, no `plan.md`. Each lists every place where a doc
and the code disagree, with the file and line on both sides. Check each finding against the code,
fix the docs (or park a code fix in `docs/ideas.md`), and commit before the tag. Run
`scripts/check-docs.py` first, so the agents needn't check links and names. The first read (27c-4b)
found real points in every group; most were a sentence that was right for the common case
and wrong at an edge.

## Fresh-eyes code review (end of a batch)

Before tagging a batch, beside the code-only read of the docs (`docs/plan.md`, Part 2). The review
of each step looks at that step's changes; this one looks at the whole code with no history, which
is how the "missed field silently resets" fault was found after 25 step reviews had passed it
(an outside review, 2026-12-02; it became step 27d).

1. Start one fresh agent with the repository only: the code, the README and `CLAUDE.md` (so it knows
   the fixed architecture). No `state.md`, `docs/plan.md`, `docs/ideas.md` or step notes.
2. Ask for at most ten points, most serious first, each with the file and line, what could go
   wrong (a concrete case) and a suggested fix: places where a future change breaks something
   silently, rules that live in the wrong layer, code that two places must keep in step by hand,
   tests that would pass while the behaviour is wrong. Not style, not naming.
3. Check every point against the code. Then sort them:
   - real and small: fix now, with a test where one fits, before the tag;
   - real and bigger: propose a step to the owner, or park it in `docs/ideas.md` with the reason;
   - not taken: add it to "Not taken" in `docs/ideas.md` (under "From an outside code review") with
     the reason, so it isn't raised again. Points already on that list are dropped without a note.
4. Say in the batch's last step note how many points came back and where each went.
