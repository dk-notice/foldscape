# Rendering

## What it does

The window's picture is path traced: each pixel's color is an average of random light paths, called
**samples**. One sample is grainy; the picture cleans up as samples build up, until it reaches the
**Samples** target and the GPU rests. While anything moves, the window shows a quick, smaller
**preview** instead, cleaned up by Apple's MetalFX **denoiser**, so orbiting stays smooth.

| 1 sample, raw | 1 sample, denoised | 16 samples, raw | 256 samples (the default target) |
|---|---|---|---|
| ![One raw sample: heavy grain in the crevices](../images/feature-rendering-samples-1.jpg) | ![One denoised sample: smooth but soft](../images/feature-rendering-denoised-1.jpg) | ![Sixteen raw samples: fine grain](../images/feature-rendering-samples-16.jpg) | ![The default scene, clean](../images/feature-lights-sun.jpg) |

All four are the default scene at 480 × 300. The denoised one is a single sample cleaned up by the
denoiser, as the first frame of a move looks (the moving window denoises a smaller picture and
builds up memory over frames); the window's still picture fades from that to the
raw average by 128 samples.

## How to use it

- **Toolbar → Samples:** how far the window refines: 16, 32, 64, 128, 256 (default), 1024, 4096 or
  16384 per pixel. More is cleaner and slower.
- **Toolbar → Denoise** (View → Denoise, ⌘D): on by default. Off shows the raw samples.
- **The line at the bottom left of the picture** (Shaded view) says what the window is doing: `312 / 1024
  samples · 18.4 ms per sample` while refining, `1024 samples · done · 18.4 ms per sample` when finished, and `preview
  (40 % size) · 12.5 ms per frame · 60 fps` while something moves.
- **View → ⌘1–⌘7:** the shaded picture or a [debug view](../how-it-works.md#debug-views). Debug
  views have no noise: one sample is the finished picture, and they skip the preview.
- Light bounces (Light tab → Sky → Bounces) set how many times a path bounces: [Sky and
  fog](sky-and-fog.md).

These are viewing choices: not saved, not undone. Final renders and videos choose their own sample
counts and are never denoised ([controls.md, Render dialogs](../controls.md#render-dialogs)).

## How it works

One frame, step by step, is in [how-it-works.md, "One frame"](../how-it-works.md#one-frame); path
tracing itself in [math.md, "Path tracing, briefly"](../math.md#path-tracing-briefly). In short:

**Preview, then refine.** Each frame the window compares the scene, the view, Denoise and the
window's size with the last frame's. Any change restarts the picture, as a preview in the Shaded
view. Post settings and HDR don't ([Lens and post](lens-and-post.md)), and nor does the Samples
target: raising it carries on from the current count. Once nothing has changed for 0.15 s, it
starts again at full size and adds one sample per frame up to the target, then stops drawing.

**The preview** renders half the window's width and height (a quarter of the pixels), and smaller
(44, 40, 36 or 33 %) when a moving frame takes more than 15 ms, the time that still makes 60 frames
a second with a margin. It judges every 8 frames, predicting each size's time as a fixed CPU part
plus a GPU part that scales with the pixels, and grows back only with 20 % to spare, so it doesn't
flip back and forth. With Denoise on, each preview frame is one fresh sample that MetalFX cleans and
enlarges to the window; it averages over time itself, following how each pixel moved since the last
frame. Its memory of earlier frames is wiped when anything but the camera changes, when the preview's
size changes and after refining.

**The denoiser** needs, besides the color, **guide images** written by the same kernel from each
camera ray's first hit: depth, motion, normal and albedo (two of them are the Albedo and Motion
debug views; conventions in [math.md, "Guide images"](../math.md#guide-images)). While refining, a
second, full-size denoiser cleans the running average, and the picture shown fades from denoised to
raw: denoised share = 1 − log₂(samples) ÷ 7, so all denoised at 1 sample, half at about 11, raw
from 128, after which the denoiser stops. Why fade at all: the denoiser also smooths away real
detail, so its error levels off while the raw average's keeps falling. Measured against a
4096-sample render (800 × 600), the fade was the best blend at every count: error 10.7 / 7.3 / 3.3
/ 1.2 at 1 / 4 / 32 / 256 samples, against raw's 20.8 / 9.6 / 3.3 / 1.2.

**Pictures repeat exactly.** Random numbers come from the pixel and the sample number only, never
the clock, so the same scene at the same size and sample count gives the same picture every time.
The reference-image tests depend on this.

**Fast enough to orbit.** Orbiting a nearly full-screen window on an M4 Max runs at 60 frames a
second on the default scene and Megastructure (30 before step 18b). What got it there:

- the window may redraw at 120 Hz, so a frame that misses a refresh waits less;
- the GPU works on pixels in blocks of 8 × 4 (7–17 % faster samples, identical pictures);
- the adaptive preview size above;
- the sample pass is sent to the GPU before the denoiser is set up (encoding MetalFX took 1.5–2.3 ms
  of CPU in front of every frame);
- nothing SwiftUI watches changes at frame or mouse rate: the moving camera and playback's clock are
  kept out of its sight.

One frame at a time is on the GPU. Over-relaxed marching, frame interpolation and two frames in
flight were measured and dropped ([ideas.md](../ideas.md), Not wanted).

## Files

- Renderer: `Foldscape/Renderer/ViewportRenderer.swift` (preview and refine, the fade, showing the
  kept picture again), `Renderer.swift` (`encodeSample`, `encodePresent`, `renderOffscreen`),
  `Denoiser.swift`, `GuideImages.swift`, `PreviewSize.swift`, `RenderProgress.swift` (the progress
  line's numbers), `OrbitBenchmark.swift` (an automatic orbit for measuring the frame rate).
- Shaders: `Foldscape/Shaders/Render.metal` (the main kernel), `PathTracer.h`, `Marcher.h`,
  `Guides.h`, `Random.h`, `Present.metal`.
- Interface: `Foldscape/UI/MetalViewport.swift` (feeds the renderer a snapshot each frame),
  `DebugViewKey.swift` (the line at the bottom left), the toolbar in `ContentView.swift`,
  `AppState+CameraMove.swift` and `ClockLayerView.swift` (kept out of SwiftUI).

## How it was checked

- `ReferenceImageTests` and `GalleryTests`: fixed scenes at a fixed size and sample count match
  stored pictures (the gallery: every preset, older files, a blend, a gradient, depth of field).
- `FurnaceTests`: a white shape under a uniform white sky disappears; a grey one reflects half.
- `DenoiserTests`: one denoised sample is much closer to a 256-sample render than one raw sample
  (measured 6.2 against 10.2; the test allows up to 0.75 ×); the fade goes from all denoised at 1
  sample to raw from 128.
- `GuideImageTests`: the motion and depth guides match camera maths done in `Double` on the CPU, and
  the matrices given to MetalFX reproduce them.
- `PreviewSizeTests`: stays at half size when fast, shrinks just enough, never below a third, waits
  for 8 frames, ignores frames from before a change, grows back only with room to spare.
- `SampleSettingsTests`: each default is one of its choices; the final render's draft note starts
  where the window stops denoising (128).
- `CameraMoveTests`: the moving camera reaches the picture at once and the scene on release.
- Measurements: the sample numbers were chosen from sheets comparing raw, window and denoised
  pictures with a 4096-sample render (step 15, opt-in `SampleSheets`); the speed-ups from step
  18a's timings and `OrbitBenchmark` ([howto.md](../howto.md#timing-a-shader-change), "Window frame rate").
- On screen: the progress line showed `preview (40 % size)` while orbiting (step 18b, computer
  use). The 60 fps comes from `OrbitBenchmark` and a drag by hand in a large window, which ran at
  60 fps and looked fully rendered while moving (2026-12-01).

## Not checked

- No stored picture of the denoiser's output: MetalFX is Apple's code and may change with macOS, so
  the tests only check that it beats raw.

## Known limits

- With a wide aperture the denoiser does badly at first (its guides are a single ray per pixel
  while the picture is the blurred average of many), and the fade is slightly worse than raw between about 48 and 128
  samples ([Lens and post](lens-and-post.md)).
- The denoised picture can look cleaner than its error says: at 12 samples about 11 % of pixels are
  off by more than 8 of 255 from a clean render, which is hard to see. A final render below 128
  samples is raw, so it looks grainier than the window; the dialog says so.
- In a window behind others, macOS shows frames irregularly, so frame rates measured there are low.
- During a final render or a video render the window stops refining at 128 samples, leaving the GPU to the render.
- Turning Denoise on or off restarts the picture even past 128 samples, where it changes nothing.

## History

[Step 5](../steps/05-path-tracing.md) (path tracing),
[6](../steps/06-denoiser.md) (the denoiser and its fade),
[15](../steps/15-samples.md) and [16](../steps/16-sample-settings.md) (the sample numbers),
[18a](../steps/18a-speed-measurements.md) and [18b](../steps/18b-speed-ups.md) (window speed).
