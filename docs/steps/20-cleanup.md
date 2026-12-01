# Step 20 — Cleanup

Tidying only: no change on screen, in files or in pictures. Done one layer at a time, each merged on
its own: 20a Model and Shaders, 20b Renderer + final render and video (with `swift-concurrency-pro`),
20c UI (with `swiftui-pro`). Then tag `v1.1`.

How it was checked: all tests pass, and the gallery contact sheet (every preset, old files,
gradient, depth of field) is **byte-identical** to the one rendered before the cleanup (stricter than
the reference tests' tolerance). Recipe: copy `gallery-contact-sheet.png` from
`$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages` after `scripts/test.sh GalleryTests` on the
old and the new commit, then `cmp` them.

## 20a — Model and Shaders (done)

`/simplify`'s four reviews (reuse, simplification, efficiency, altitude) per area.

Changed:
- `Model/Direction.swift`: `Double.radians` / `.degrees` and `SIMD3(azimuth:elevation:)`, the one
  angles-to-direction convention for the camera, fold planes and the sun (the sun used to borrow
  `FoldPlane`).
- `clampedComponents(to:)` moved to `Comparable+Clamped.swift` and used for the camera target;
  `OrbitCamera.pitchRange`; `Timeline` uses `clamped(to:)`.
- `GradientRamp` (struct): clamps the material and converts its colours to Oklab once, then samples
  many times (the inspector strip draws 96 samples; blending gradients of different lengths resamples
  every frame). `Material.gradientStops` moved beside it.
- `Material.earthTones`: the seven screen colours behind the default plane colours, `forOlderFiles`
  and the Earth set, written once. Never change them (older files depend on them).
- `VideoRenderSettings.Format.frameFormat` is the one 8/16-bit answer (`framesFormat` removed; the
  video record's raw values "png"/"png16" are the same).
- `Fractal.usesExtendedStack` (a pipeline choice) moved to the renderer
  (`FractalUniforms+Fractal.swift`). `Timeline.setCameraPath` removed (the property is public).
  Memberwise inits restored by moving custom inits into extensions (`SceneFile.Envelope`,
  `VideoFolder.Record`).
- Shaders: `SRGB.h` holds the sRGB curve both ways (was in `Present.metal` and again in
  `DebugViews.h`); `motionView` moved to `DebugViews.h`; grain seeds through `RandomStream`. Stale
  comments fixed.

Looked at and left (and why):
- `onSurface()` stays in `Marcher.h`: it only calls `distanceEstimate()`, so it doesn't break the
  formula boundary.
- Per-frame shader hoists (bounding radius per march, sun basis per bounce): below measurement noise.
- `generateRay()` recomputing the aspect instead of `CameraUniforms.aspect`: switching might change
  the last bit.
- Two-copy duplicates (`finishedLight` overloads, smoothstep): the third-copy rule.
- A decode helper for the ~75 `decodeIfPresent … ?? d.x` lines: churn for little gain.
- File types and GPU bytes on `FinalRenderSettings.Format`: not a layer break (no Metal or SwiftUI).

## 20b — Renderer, final render and video (done)

`/simplify`'s four reviews over `Renderer/` and the final-render and video files in `UI/`, then the
`swift-concurrency-pro` skill. Then `/code-review` on the changes (one minor note, left: see below).

Changed:
- `MTLDevice.makeTexture2D` (`MTLDevice+Texture2D.swift`): the seven hand-written texture setups in the
  renderer. `OrbitCamera.tanHalfFieldOfView`: the projection's starting value, was written five times
  (rays, the denoiser's matrices, the focus probe).
- `UI/RenderText.swift`: duration, gigabytes and file size for both dialogs and strips (was on
  `FinalRenderDialog`, borrowed by the others). `FinalRenderSettings.Size.name(window:)`;
  `RenderProgress.estimatedSeconds` (was `AppState.estimatedRenderSeconds`, in the video file);
  `VideoRenderSettings.Format.movieContentType` decides mov vs mp4 for the save panel and the name.
- `VideoRender.outcome(error:)` works out finished / movie saved / stopped / failed; `AppState` only stores
  it and notifies. `VideoRenderOutcome` lives beside `VideoRender`. `VideoRenderTests` check each outcome.
- `FinalImage.hdrHeadroom` is `ViewportRenderer.maxHeadroom` (was a second 4).
- Dead code: Denoiser's output size, `VideoRender.samples`, `PreviewSize.record`'s unused result, defaults
  every caller overrode; one clock in `RenderProgress`; stale comments.
- Concurrency (below): reading a finished picture back from the GPU moved off the main thread.

`swift-concurrency-pro`: no bugs or races. Every wait for the GPU resumes exactly once; Stop and Cancel are
checked where it matters. Real but small:
- `FinalImage` read the picture back on the main thread (10–25 ms per 4K video frame, a stutter in the
  window during video renders). The readback now happens in `FinalImage.encode`, an `@concurrent`
  function (was `Task.detached`). `FinalImage.Picture` is `@unchecked Sendable`: the compiler can't see
  that `present` waited for the GPU and nothing writes the texture again. `sending` was tried; it can't
  work because the textures went through the renderer on the main actor first.
- `Renderer` builds pipelines in the background with an `@concurrent` function instead of
  `Task.detached` + `MainActor.run`.
- `ViewportRenderer`'s sample-pass timing uses `nonisolated(unsafe) let`, like the focus probe (was a
  one-field `@unchecked Sendable` struct).
Fine as is: the frame-finished hops to the main actor (they are how one frame in flight works), the progress
task per encoded movie frame, polling `isReadyForMoreMediaData`.

Looked at and left (and why):
- `finalRenderRunningSnapshot` in `ViewportRenderer`: stopping at 128 samples to share the GPU is a
  renderer decision; moving the cap into `MetalViewport` would put renderer knowledge in the UI.
- `MovieWriter.Codec.fileType` / `fileExtension` still pick mov vs mp4 for AVFoundation (code review
  note): the writer needs its own type, and a new format touches `Codec` anyway.
- Two-copy duplicates (third-copy rule): the two strips' look and Show in Finder, the custom width ×
  height fields, the start-render setup in the two `AppState` extensions, the two GPU-wait continuations,
  medians in `PreviewSize` and `OrbitBenchmark`. The strips belong to 20c.
- Microsecond costs per frame (`DenoiserSlot`'s size array, the resting window still taking snapshots).
- Speed ideas found on the way are parked in `docs/ideas.md` (Rendering speed): faster draft videos,
  frames on a network share, faster Making movie, tiles side by side.

## Try in the app

Nothing should look or behave differently. Worth a glance: the gradient strip in the Look tab, the
Earth gradient set, Smooth camera path in the Timeline menu, a short video render (20b: a 4K one should
leave the window a little smoother than before), the estimates in both render dialogs, a final render
saved as HDR.
