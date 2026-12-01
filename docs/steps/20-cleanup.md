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

## Try in the app

Nothing should look or behave differently. Worth a glance: the gradient strip in the Look tab, the
Earth gradient set, Smooth camera path in the Timeline menu, a short video render.
