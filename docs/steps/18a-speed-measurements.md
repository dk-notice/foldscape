# Step 18a — Window speed measurements

Measuring only: every candidate is off by default, so the app looks and behaves as before.
The one visible change is the frame rate in the key while the picture moves. Step 18b builds the
winners the owner picks.

## What was built

- **Frame rate in the key**: `preview (half resolution) · 19.9 ms per frame · 40 fps` while
  something moves. Measured from when frames actually reached the screen
  (`CAMetalDrawable.presentedTime`, `RenderProgress.recordPreviewPresented`), not from GPU time.
- **Knobs, off by default**: `FrameUniforms.marchRelaxation` (over-relaxed marching in
  `Marcher.h`; 1 is exactly the old marcher, so the reference and gallery images are unchanged),
  `Renderer.sampleGroupWidth` (thread-group shape).
- **`SpeedExperiment`** (`Renderer/SpeedExperiment.swift`): the window's experiments, read from
  `FOLDSCAPE_*` environment variables (frame-rate cap, frames in flight, preview size, relaxation,
  preview bounces, group width), plus **`OrbitBenchmark`** (`Renderer/OrbitBenchmark.swift`), which orbits the drawn camera at 30° a
  second (never the model) and writes the on-screen frame rate to
  `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeOrbitBenchmark.txt`. Temporary: 18b turns the winners
  into real settings and removes it. Example:
  `open -g --env FOLDSCAPE_ORBIT_BENCHMARK=8 --env FOLDSCAPE_FPS=120 build/Build/Products/Debug/Foldscape.app`
  (a scene file after `-a <app>` opens that scene; your own Foldscape must be quit first).
- **`PreviewSpeedSheets`** (opt-in test, `TEST_RUNNER_SPEED_SHEETS=1 scripts/test.sh PreviewSpeedSheets`,
  about 2 min): GPU time of the moving preview per candidate at 2304×1800, quality sheets (the
  last of 40 orbiting frames vs a 512-sample render), full-size sample timings, MetalFX pass costs.
  Output in `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeSpeed`.

## Results (M4 Max, built-in 120 Hz screen, macOS 27, 2026-11-30)

### On screen, orbiting (OrbitBenchmark, window nearly full screen, about 3400×2200 pixels)

| Setup | Default fps | Megastructure fps |
|---|---|---|
| Today (60 Hz cap, one frame at a time) | **30** | **30** |
| 120 Hz cap | 40 | 39 |
| 2 frames in flight | 51 | 38 |
| 120 + 2 in flight | 50 | 38 |
| 120 + 2 in flight + 8×4 groups | 53 | 43 |
| … + 2 bounces while moving | 63 | 57 |
| … + ⅓ preview size instead of ½ | 94 | 95 |

**The main finding:** the GPU needs only ~19 ms per preview frame (enough for ~50 fps), but the
window shows 30. `MTKView` caps the window at 60 Hz by default, and with one frame at a time each
19 ms frame waits for the next refresh, so it costs two refreshes (33 ms). At 120 Hz the wait is
shorter (three refreshes of 8.3 ms, 40 fps). A frame of ≤ 16 ms gives 60 fps, ≤ 8.3 ms gives 120.

### Offscreen, moving preview at 2304×1800, denoised (GPU ms per frame; error vs 512 samples)

| Scene | Today (½) | ⅓ size | Relaxed 1.2 | Relaxed 1.5 | 1 bounce | 2 bounces | 8×4 groups | 16×2 groups |
|---|---|---|---|---|---|---|---|---|
| Default | 13.7 · 5.9 | 6.8 · 8.4 | 12.0 · 5.9 | 13.6 · 5.9 | 8.0 · 38.9 | 10.2 · 6.4 | 12.8 · 5.9 | 13.2 · 5.9 |
| Megastructure | 10.7 · 8.2 | 6.4 · 14.2 | 10.4 · 8.1 | 10.6 · 8.2 | 7.0 · 39.7 | 9.4 · 8.6 | 9.7 · 8.2 | 10.2 · 8.2 |
| Coral | 7.4 · 3.0 | 4.1 · 4.0 | 7.5 · 3.0 | 7.2 · 3.0 | 5.7 · 20.1 | 6.7 · 3.2 | 7.2 · 3.0 | 7.4 · 3.0 |

Error: mean difference in 8-bit steps. On the sheets: ⅓ size is visibly blotchy at edges
(Megastructure); 1 bounce turns every shadow black; 2 bounces darkens deep crevices slightly.

### Full-size samples (refining, final renders): GPU ms per sample

| Scene | Today | 8×4 groups | 16×2 groups | Relaxed 1.2 | Relaxed 1.5 |
|---|---|---|---|---|---|
| Default | 32.6 | 30.3 (−7 %) | 32.0 | 29.9 | 31.5 |
| Megastructure | 20.3 | 16.9 (−17 %) | 18.1 | 19.3 | 19.8 |
| Coral | 11.4 | 10.6 (−7 %) | 10.9 | 10.2 | 10.6 |

8×4 groups give exactly the same picture. Relaxation's difference from plain marching at 64
samples is noise-like (paths diverge after a slightly different hit point), no holes or bands.

### MetalFX passes at 2304×1800

- Frame interpolation: 2.4 ms per invented frame.
- Spatial scaler (enlarging the raw preview when Denoise is off): 1.0 ms from ½, 0.2 ms from ⅓.

### Real drags were slower still: fixed in 18a

The owner's own drag showed **16 fps** at 19 ms per frame, where the automatic orbit and timeline
playback showed 30. A time profile of the drag (`xcrun xctrace record --template 'Time Profiler'
--attach <pid>`, then `xctrace export` of the time-profile table, main thread only) showed the main
thread **100 % busy**, about half of it in `NSHostingView.layout`: every mouse event wrote the camera
into `AppState.scene`, which the whole interface observes, so SwiftUI re-laid out the window (and
rebuilt the inspector rows) each time; `ViewportRenderer.draw` got 0.4 %.

Fix (`AppState+CameraMove.swift`): while the mouse or trackpad moves the camera it lives in
`AppState.movingCamera`, which SwiftUI doesn't observe; `scene` and `shownScene` include it, so the
renderer and everything else see the camera where it is. It's written into the scene once, when
the drag ends or the scroll or pinch gesture ends (trackpad phases; each mouse-wheel click at once).
Result, the owner's drag: **16 → 30 fps** (the 60 Hz cap's limit at 19 ms). The Camera tab's
numbers now update on release, not during the drag.

Seen in the same profile, for later: during **playback** the moving timeline cursor also makes
SwiftUI re-lay out the window (60 % of the main thread), and encoding the MetalFX denoiser costs
~11 % of the main thread per frame.

## Conclusions, for 18b (owner decides)

- **Clear wins, no visible change:** the 120 Hz cap (one line); 8×4 thread groups (one line,
  also 7–17 % faster refining and final renders, identical pictures).
- **Adaptive preview size** (plan's candidate): ½ when the frame fits the refresh, smaller only
  when it doesn't. MetalFX takes any enlargement from 1× to 3×, so the size can sit anywhere
  between ½ and ⅓ to reach 60 fps on heavy scenes and large windows, and stay ½ elsewhere.
- **Two frames in flight:** helps the default (40 → 50) but not Megastructure, and the picture
  trails the mouse by an extra frame. Better left out once the frame fits the refresh.
- **2 bounces while moving:** +20 %, slightly darker crevices while moving that brighten on
  release. A Fast-mode item (step 19).
- **Not worth it:** over-relaxed marching (≤ 10 %, inconsistent, nothing at 1.5: fractal
  crevices make the big steps fail); 1 bounce (black shadows); frame interpolation (2.4 ms plus a
  frame of lag, for a gain the adaptive size gets anyway); the spatial scaler (only with Denoise
  off); adaptive sampling (parked: it speeds settling, not orbiting).
- **Display link (`CAMetalDisplayLink`):** not built separately. `MTKView` already runs from the
  display's refresh; a display link can't beat the GPU's own speed, only time frames to the
  refresh, which the 120 Hz cap plus a frame that fits the refresh already does.

## Tests

- `CameraMoveTests`: the picture follows at once and the scene is written on release; a move
  between keys adds one key; an edit mid-move keeps the moved camera; moving the cursor writes the
  camera where it was moved; Open drops a move in progress; when a scroll or pinch gesture ends.
- All tests pass; reference and gallery images unchanged (relaxation 1 and the default group
  width are the old code paths). `SharedTypesTests` checks the new `FrameUniforms` field.
- On screen: the key shows `· 40 fps` while orbiting and drops it once refining.

## Try in the app

Drag to orbit and read the fps in the key bottom-left: about 30 in a large window (16 before
the drag fix). The Camera tab's numbers change when you let go.
