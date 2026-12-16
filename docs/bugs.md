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

### License hygiene
- **Third-party Shadertoy GLSL files in MIT repo** (`reference/shadertoy/README.md`): four verbatim
  copies of Shadertoy `M3SGWK` (CC BY-NC-SA 3.0) sit in `reference/shadertoy/`, contradicting
  `README.md` ("uses no outside code") and MIT licensing. Remove those four files from git and keep
  only the URL and notes in `reference/shadertoy/README.md`.

### GPU & shader bugs
- **`sphereFold` float32 overflow → `NaN` black pixels / 256-step stall**
  (`Foldscape/Shaders/DistanceEstimate.h`, `Foldscape/Shaders/Marcher.h`): `sphereFold()` can push
  `stretch` and `p` past float32 max on valid `inner`/`outer` settings, poisoning `accumulation`
  (and MetalFX history) with `NaN` or causing false hits when `stretch` hits `+INF`. Needs an
  escape/stretch bailout inside `iterate()`.
- **`rgba16Float` overflow → `+INF`/`NaN` black pixels in MetalFX and OpenEXR**
  (`Foldscape/Renderer/Denoiser.swift`, `Foldscape/Shaders/Present.metal`,
  `Foldscape/Renderer/FinalImage.swift`): bright specular or close-headlight sums can exceed
  half-float max (`65,504`) in `Denoiser.output` and unclamped OpenEXR output, turning pixels black
  under tone mapping or writing `+INF` to EXR. Clamp to finite half-float headroom.
- **Unprotected `NaN` / divide-by-zero paths:**
  - `Foldscape/Renderer/Renderer+SurfaceProbe.swift`: `cross(direction, SIMD3(0, 1, 0))` produces
    `NaN` on vertical rays near viewport edges at high pitch; use `camera.up` or a fallback axis.
  - `Foldscape/Shaders/Marcher.h`: `surfaceNormal()` calls `normalize()` without a zero-length guard
    on ties/plateaus.
  - `Foldscape/Shaders/Guides.h`: `imagePosition()` divides by `ahead` without guarding `ahead == 0`
    for the current camera.
- **Silent GPU error handling:**
  - `Foldscape/Renderer/FinalRender.swift`: `save()` silently returns without error if
    `accumulation` is `nil`.
  - `Foldscape/Renderer/ViewportRenderer.swift`: completion handler ignores `buffer.status == .error`
    and feeds `gpuEndTime - gpuStartTime` into `PreviewSize` even when `gpuEndTime == 0`.
  - `Foldscape/Renderer/Renderer+CameraProbes.swift` and
    `Foldscape/Renderer/Renderer+SurfaceProbe.swift`: read `.shared` probe textures via `getBytes()`
    without checking `commandBuffer.status == .error`.
- **First-job GPU watchdog risk in `FinalRender`** (`Foldscape/Renderer/FinalRender.swift`):
  `jobPixels` starts at `4,000,000` (~16 tiles), which can trip the GPU watchdog on heavy scenes or
  base Apple Silicon before adaptive sizing kicks in. Start at 1 tile (`262,144` px) and ramp via
  the existing `×2` adaptation.
- **Bounce-ray `tolerance` inherited from ground hits** (`Foldscape/Shaders/PathTracer.h`):
  `tolerance` is computed once on `bounce == 0` and reused with `coneAngle = 0` on later bounces.
  Grazing a shiny foreground ground shrinks `tolerance` so reflected fractal rays crawl to
  `maxBounceSteps` (slow + dark artifacts); distant ground hits blow up `4 * tolerance` and blur
  reflections.
- **Denoised preview glow jitter** (`Foldscape/Shaders/Present.metal`,
  `Foldscape/Renderer/ViewportRenderer.swift`): MetalFX un-jitters RGB, but `accumulation.a` (glow)
  is sampled directly with bilinear filtering, visibly jittering while orbiting with Denoise on.

### Swift lifecycle, concurrency & model bugs
- **Autosave cancellation race recreates backup on clean quit**
  (`Foldscape/UI/AppState+Autosave.swift`): `try? await Task.sleep(...)` swallows
  `CancellationError` and runs `backUpIfNeeded()` before re-checking `Task.isCancelled`, racing
  `removeBackup()` in `applicationWillTerminate`.
- **`MovieWriter` async-failure hang & Stop ignored during finalization**
  (`Foldscape/UI/MovieWriter.swift`, `Foldscape/UI/VideoRender.swift`): `while !input.isReadyForMoreMediaData`
  never checks `writer.status == .writing` (hangs forever on disk-full / encoder error) and allocates
  `CVPixelBuffer` before waiting; `MovieWriter.check()` and post-encode file replacement / frame
  deletion don't check `Task.checkCancellation()`.
- **Final render retry-save race & stale `unsavedFinalRender`**
  (`Foldscape/UI/AppState+FinalRender.swift`): `saveUnsavedFinalRenderAsPNG()` starts an untracked
  `Task` without guarding `!isSavingFinalRender`, and `startFinalRender()` doesn't clear a prior
  `unsavedFinalRender`.
- **`NumberField` commit races on Render dialogs and slider drags**
  (`Foldscape/UI/FinalRenderDialog.swift`, `Foldscape/UI/VideoRenderDialog.swift`,
  `Foldscape/UI/SliderBar.swift`): Render dialogs call `dismiss()` before `FileMenu.afterEditing`,
  dropping half-typed dimensions/seconds; `SliderBar` starts `onDrag(true)` synchronously before
  `endTyping()` commits.
- **Mouse-wheel `movingCamera` save race** (`Foldscape/UI/AppState+Files.swift`): during the 250 ms
  wheel-commit window, `hasUnsavedChanges` ignores `movingCamera` and ⌘S re-dirties 250 ms later.
- **Uncancelled `placeGround` probe** (`Foldscape/UI/AppState+Ground.swift`): can apply onto a
  different scene/key if the user switches files, scrubs, or undoes while queued.
- **`Comparable.clamped(to:)` passes `NaN` through** (`Foldscape/Model/Comparable+Clamped.swift`):
  `Double.nan` survives `min(max(...))`.
- **Corrupted scene files misreported as not a Foldscape scene** (`Foldscape/Model/SceneFile.swift`):
  valid header + bad field discards `DecodingError` and throws `notAScene`.
- **Wall-clock playback timer** (`Foldscape/Model/Playback.swift`): uses `Date` instead of monotonic
  time; backwards clock jumps produce negative timestamps.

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
