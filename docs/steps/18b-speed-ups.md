# Step 18b — Window speed-ups

Builds the winners from 18a's measurements (`18a-speed-measurements.md`). The still picture and
final renders are unchanged (reference and gallery tests pass as before). Orbiting a full-size
window went from 30 to 60 fps.

## Results (M4 Max, built-in 120 Hz screen, window nearly full screen, in front)

`OrbitBenchmark`, 8 s at 30° a second, Debug build:

| Scene | main (before) | 18b |
|---|---|---|
| Default | 30 fps, GPU 19.1 ms | **60 fps**, GPU 12.5 ms (preview 40 % size) |
| Megastructure | 30 fps, GPU 16.6 ms | **60 fps**, GPU 12.5 ms |

95th-percentile gap between frames: 33.3 → 16.7 ms on both.

Playback (fly-around clip, Time Profiler, 6 s): window layout 60 % → 2 % of the main thread's
work; the main thread's work in all down ~40 %.

## What was built

- **120 Hz frame-rate cap** (`ViewportRenderer.init`, `preferredFramesPerSecond`). A frame that
  misses a refresh waits for the next one; at 120 Hz the wait is shorter.
- **8×4 thread groups** for the main kernel (`Renderer.sampleGroupWidth = 8`): identical
  pictures, 7–17 % faster samples, so refining and final renders gain too.
- **Adaptive preview size** (`Renderer/PreviewSize.swift`): ½ size, or 44 / 40 / 36 / 33 % when a
  moving frame takes more than 15 ms (two refreshes less a margin). It judges every 8 preview frames,
  predicting each size's time as CPU time (fixed) plus GPU time (scales with pixels). Grows back only
  with 20 % to spare, so it doesn't flip. Fixed steps because each change rebuilds the MetalFX
  denoiser (a few hundredths of a second, and its memory of earlier frames). The key shows the size:
  `preview (40 % size) · 12.5 ms per frame · 60 fps`.
- **Sample pass first** (`ViewportRenderer.draw`): the sample kernel gets its own command buffer,
  committed before the denoiser is encoded. Encoding MetalFX's denoiser takes 1.5–2.3 ms of CPU,
  which sat in front of the GPU's work every frame; with it, a 12 ms GPU frame took ~15.5 ms and
  often missed the second refresh.
- **Playback outside SwiftUI** (`UI/ClockLayerView.swift`): the ruler's cursor and the playing time
  are layers moved by a display link, not SwiftUI `TimelineView`s, whose redraw every frame made
  SwiftUI lay out the whole window. Same rule as 18a's drag fix: nothing SwiftUI watches changes at
  frame rate. Its layers turn off their own implicit animations; no explicit `CATransaction` commit
  (measured: that alone was a quarter of the main thread's playback work).
- **Removed:** `SpeedExperiment` (18a's environment knobs), over-relaxed marching
  (`FrameUniforms.marchRelaxation` and the marcher's relaxed path, back to the pre-18a shader),
  the frames-in-flight option (one frame at a time stays), `PreviewSpeedSheets` (its numbers are
  in the 18a note). **Kept:** `OrbitBenchmark`, now read from its own environment variables, for
  step 19 and later speed work (`docs/howto.md`, "Window frame rate").

## Decisions and why

- **Target 60 fps, not 120:** a frame of 9–16 ms shows at 60; reaching 120 would need ≤ 8 ms, so
  ⅓ size or less, softer for little gain. Light scenes and small windows reach 120 at ½ by
  themselves.
- **Not two frames in flight:** it would hide the CPU encode too, but adds a frame of lag behind the
  mouse; sending the sample pass first gets the gain without it.
- **Not `present(afterMinimumDuration:)`:** made no difference with the window in front, and would
  stop light scenes going above 60.
- **Background windows measure badly.** With the window behind others, macOS showed frames
  irregularly (some presents dropped, two frames on one refresh): 35–53 fps for the same build that
  gives a steady 60 in front. Benchmarks run without `open -g`.
- Over-relaxed marching and frame interpolation are out of step 19's Fast mode too (owner agreed;
  `docs/ideas.md`, Not wanted).

## Tests

- `PreviewSizeTests`: stays at ½ when fast, shrinks just enough, CPU time doesn't shrink with the
  picture, never below ⅓, waits for 8 frames, ignores frames drawn before a change, grows back only
  with room to spare, enlargement never above 3×.
- All tests pass; reference and gallery images unchanged (8×4 groups and the restored marcher
  give identical pictures). `SharedTypesTests` back to the pre-18a `FrameUniforms` layout.
- On screen (computer use): the key shows `preview (40 % size)` while orbiting; playback moves the
  cursor and time together, pause and clicking a key put the cursor where it should be.

## Owner's check

2026-12-01: the real drag runs at 60 fps and looks like a fully rendered fractal while moving.

## Try in the app

Make the window large and drag to orbit the default scene: the key bottom-left should read about
60 fps (30 before), with the preview size beside it. Let go and the picture sharpens to full detail
as before. Play the fly-around clip: the cursor and time run smoothly.
