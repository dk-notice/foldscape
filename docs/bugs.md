# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

## Step 48 checklist (from 2026-12-15 fresh-eyes review)

### Responsiveness, power & test isolation
- **Idle 120 Hz display-link wakeup** (`Foldscape/Renderer/ViewportRenderer.swift`): `MTKView` is
  never paused after convergence, waking the main thread 120×/s indefinitely.
- **Pipeline prewarm mismatch & duplicate compile** (`Foldscape/Renderer/Renderer.swift`): launch
  prewarm builds `foldsRepeat = false` while the default icosahedral scene uses `foldsRepeat = true`,
  and `buildInBackground` compiles before checking `pipelines[key] == nil`.
- **Drag-rate JSON serialization on keyframed tracks** (`Foldscape/UI/KeyChangeCache.swift`): every
  slider drag tick on a keyed track triggers `JSONEncoder`/`JSONSerialization` round-trips on the
  main thread; skip live diffing while `beforeDrag != nil`.
- **Unreleased `Denoiser` VRAM & peak RAM in `FinalImage`**
  (`Foldscape/Renderer/ViewportRenderer.swift`, `Foldscape/Renderer/FinalImage.swift`):
  `previewDenoiser` and `stillDenoiser` (~500+ MB on large Retina windows) stay allocated forever
  even when Denoise is off, in debug views, or after `stillDenoiser` fades out at 128 samples;
  `FinalImage` holds both SDR and HDR `MTLTexture`s + CPU copies alive across
  `CGImageDestinationFinalize()` (~1.6 GB peak at 8K HDR) instead of releasing textures right after
  copying.
- **`UserDefaults.standard` leaks real app preferences into tests** (`Foldscape/UI/AppState.swift`,
  `FoldscapeTests/TestAppState.swift`): inject `UserDefaults` into `AppState` and pass an ephemeral
  per-test suite in tests. Also replace fixed temp paths and `Task.sleep(for: .milliseconds(200))`
  in `FoldscapeTests/FinalRenderTests.swift`, `FoldscapeTests/MovieTests.swift`, and
  `FoldscapeTests/VideoRenderTests.swift`, and align `SWIFT_DEFAULT_ACTOR_ISOLATION` on the test
  target in `Foldscape.xcodeproj/project.pbxproj`.
