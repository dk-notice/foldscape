# Rendering

## What it does

The window's picture is path traced: each pixel's color is an average of random light paths, called
**samples**. One sample is grainy; the picture cleans up as samples build up, until it reaches the
**Samples** target and the GPU rests. While anything moves, the window shows a quick, smaller
**preview** instead, cleaned up by Apple's MetalFX **denoiser**, so orbiting stays smooth.

| 1 sample, raw | 1 sample, denoised | 16 samples, raw | 256 samples, raw |
|---|---|---|---|
| ![One raw sample: heavy grain in the crevices](../images/feature-rendering-samples-1.jpg) | ![One denoised sample: smooth but soft](../images/feature-rendering-denoised-1.jpg) | ![Sixteen raw samples: fine grain](../images/feature-rendering-samples-16.jpg) | ![The default scene, clean](../images/feature-lights-sun.jpg) |

All four are the default scene at 480 × 300. The denoised one is a single sample cleaned up by the
denoiser, as the first frame of a move looks (the moving window denoises a smaller picture and
builds up memory over frames); the window's still picture fades from that to the
raw average by 128 samples.

## How to use it

- **Viewport Quality popover → Samples:** how far the window refines: 16, 32 (default), 64, 128,
  256, 512 or 1024 per pixel. More is cleaner and slower; your choice is remembered across launches.
- **Viewport Quality popover → Preview & Target fps:** choose **Auto** (default: adapts moving
  preview between 50 % and 33 % to meet the **Target fps** floor of `30`, `60` default, or `120`
  fps), **Full** (100 % native resolution while moving, with no preview downscaling), or lock a
  lighter fixed moving-preview height (**720p**, **540p**, **360p**, or **180p**) for fast orbiting
  on heavy scenes. Preview and Target fps are remembered across launches and never affect still refining, final
  renders, or video exports.
- **Viewport Quality popover → MetalFX Denoise** (View → Denoise, ⌘D): on by default. Off shows the raw samples.
- **The line at the bottom left of the picture** (Shaded view) says what the window is doing: `312 / 1024
  samples · 18.4 ms per sample` while refining, `1024 samples · done · 18.4 ms per sample` when finished, and `preview
  (40 % size) · 12.5 ms per frame · 60 fps` (or `preview (Full)` / `preview (360p) · ...` when a non-Auto preview preset is active) while something moves.
- **View → ⌘1–⌘8:** the shaded picture or a [debug view](../how-it-works.md#debug-views). Debug
  views have no noise: one sample is the finished picture, and they skip the preview.
- Light bounces (Light tab → Global → Bounces) set how many surfaces a light path may touch (1 is
  direct light only): [Sky and fog](sky-and-fog.md).

These are viewing choices: not saved in scene files, not undone (Samples, Preview, and Target fps
are remembered across launches in preferences). Final renders and videos choose their own sample
counts and are never denoised ([controls.md, Render dialogs](../controls.md#render-dialogs)).

## How it works

One frame, step by step, is in [how-it-works.md, "One frame"](../how-it-works.md#one-frame); path
tracing itself in [math.md, "Path tracing, briefly"](../math.md#path-tracing-briefly). In short:

**Preview, then refine.** Each frame the window compares the scene, the view, Denoise and the
window's size with the last frame's. Any change restarts the picture, as a preview in the Shaded
view. Post settings (except the glow's Show and Size, and its Strength to or from 0) and HDR
don't ([Lens and post](lens-and-post.md)), and nor does the Samples
target: raising it carries on from the current count. Once nothing has changed for 0.15 s, it
starts again at full size and adds one sample per frame up to the target, then pauses the
`MTKView` display link so the CPU and GPU rest with zero idle wakeups until any scene, view,
drag, resize or display change wakes it. The Motion view draws one more frame 0.15 s after the
camera stops, so it goes back to gray.

**The gradient driver image.** In the Shaded and Material Mask views the picture's first sample
(every frame of a moving preview) also writes, per pixel, the gradient driver's value and the
gradient's share of the color at the camera ray's first hit, and the value of the Material
Mask's pattern there. The gradient ramp's histogram, eyedropper and band highlight and the
mask's band bar read it ([Surface](surface.md), "How it works"). It is kept beside its accumulation
image until the next restart, one for the preview's size and one for the full size.

**A frame the GPU fails to draw** isn't counted: the picture starts again, up to 3 retries, then
stops until something changes. Each failure is logged (subsystem `io.github.dk-notice.Foldscape`,
category `viewport`). Its gradient driver image isn't read either: the histograms and the
eyedroppers go back to the image they had before that frame, or to none when the failed frame
wrote that very image (a retry of the same picture does) or was a debug view's, which has
none, until a frame is drawn.

**The preview** defaults to **Auto**, rendering half the window's width and height (a quarter of
the pixels), and stepping smaller (44, 40, 36 or 33 %) when a moving frame exceeds the **Target
fps** budget (15 ms for the 60 fps default, 30 ms for 30 fps, or 7.5 ms for 120 fps). It judges
every 8 frames, predicting each size's time as a fixed CPU part plus a GPU part that scales with
the pixels, and grows back only with 20 % to spare, so it doesn't flip back and forth. **Full**
keeps 100 % native resolution while moving (useful for sharpness checks and benchmarking); optional
fixed presets (**720p**, **540p**, **360p**, **180p**) lock the moving preview height (clamped to
the viewport height, preserving aspect ratio) without adaptive stepping. With Denoise on, each
preview frame is one fresh sample that MetalFX cleans and enlarges (capped at MetalFX's 3× maximum
so low fixed presets like `180p`–`360p` still denoise cleanly before `Present.metal` linearly
stretches the remainder to the window); it averages over time itself, following how each pixel moved
since the last frame. Its memory of earlier frames is wiped when anything but the camera changes,
when the preview's size changes and after refining.

**The denoiser** needs, besides the color, **guide images** written by the same kernel from each
camera ray's first hit: depth, motion, normal, diffuse albedo, specular albedo and roughness (two of them are the Albedo and Motion
debug views; conventions in [math.md, "Guide images"](../math.md#guide-images)). While refining, a
second, full-size denoiser cleans the running average, and the picture shown fades from denoised to
raw: denoised share = 1 − log₂(samples) ÷ 7, so all denoised at 1 sample, half at about 11, raw
from 128, after which the denoiser stops. Why fade at all: the denoiser also smooths away real
detail, so its error levels off while the raw average's keeps falling. Measured against a
4096-sample render (800 × 600), the fade was the best blend at every count: error 10.7 / 7.3 / 3.3
/ 1.2 at 1 / 4 / 32 / 256 samples, against raw's 20.8 / 9.6 / 3.3 / 1.2.

**Pictures repeat exactly.** Path-tracing samples come from hash-based Owen-scrambled Sobol-Burley
sequences keyed solely on pixel, sample number (plus the window's frame count for the denoised
preview, and the frame number × 65,536 for a video's frames), and fixed per-bounce dimension slots,
never the clock, so the same scene at the same size and sample count gives the same picture every
time. Unbiased Russian Roulette retires dim paths after 3 completed non-mirror-ground bounces, and
multi-light scenes switch to single-light defensive importance sampling on deeper indirect bounces
(`bounce ≥ 2`). The reference-image tests depend on this determinism.

**Fast enough to orbit.** Orbiting a nearly full-screen window on an M4 Max runs at 60 frames a
second on the default scene and Megastructure (30 before step 18b). What got it there:

- the window may redraw at 120 Hz, so a frame that misses a refresh waits less;
- the GPU works on pixels in blocks of 8 × 4 (7–17 % faster samples, identical pictures);
- a conservative 8 × 8 coarse **beam prepass** (`beamPrepass` in `Render.metal`) advances pinhole
  primary rays across empty space and culls sky-only blocks (encoded once per preview frame, and
  cached once per still refine or final render; skipped for debug views, small renders, depth
  of field, and sphere folds), paired with capped diffuse-bounce cone-widening
  (`0.012 × blur`, capped at `4 × minTolerance`, leaving shiny-ground mirror reflections uncapped)
  in `PathTracer.h` / `Marcher.h`;
- the adaptive preview size above;
- the sample pass is sent to the GPU before the denoiser is set up (encoding MetalFX took 1.5–2.3 ms
  of CPU in front of every frame);
- nothing SwiftUI watches changes at frame or mouse rate: the moving camera and playback's clock are
  kept out of its sight.

One frame at a time is on the GPU. Over-relaxed marching, frame interpolation and two frames in
flight were measured and dropped: the numbers are under Decisions, below.

## Files

- Renderer: `Foldscape/Renderer/ViewportRenderer.swift` (preview and refine, the fade, showing the
  kept picture again), `Renderer.swift` (`encodeSample`, `encodePresent`, `renderOffscreen`), `PipelineKey.swift`
  (which compiled kernel draws a shape), `PipelineCache.swift` (disk-backed `MTLBinaryArchive` cache),
  `KernelList.swift` (the kernels a full test run compiles ahead), `CompileLimit.swift` (one
  compile at a time under Metal shader validation),
  `Denoiser.swift`, `GuideImages.swift`, `DriverImage.swift` and `DriverReadout.swift` (the gradient
  driver image and the histogram reported from it), `BandHighlight.swift`, `PreviewSize.swift`, `ViewportOptions.swift` (the viewing choices
  read each frame), `RenderProgress.swift` (the progress
  line's numbers), `OrbitBenchmark.swift` (an automatic orbit for measuring the frame rate, run via `scripts/benchmark.sh`).
- Model: `Foldscape/Model/PreviewResolution.swift`, `PreviewFrameRateFloor.swift`,
  `OrbitBenchmarkRequest.swift` (the benchmark's launch settings and results file).
- Shaders: `Foldscape/Shaders/Render.metal` (`renderSample` and `beamPrepass`), `AdaptiveExport.metal`,
  `PathTracer.h`, `Marcher.h`, `Guides.h`, `Random.h`, `Present.metal`.
- Interface: `Foldscape/UI/MetalViewport.swift` (feeds the renderer a snapshot each frame, and wakes it),
  `DebugViewKey.swift` (the line at the bottom left), the toolbar in `ContentView.swift` and
  `ViewportQualityPopover.swift`, `AppState+CameraMove.swift` and `ClockLayerView.swift` (kept out
  of SwiftUI).
- Tests: `ReferenceImageTests` and `GalleryTests` (stored pictures), `FurnaceTests` (energy),
  `BeamPrepassTests` (coarse beam prepass conservatism and exclusions),
  `SamplingTests` (Owen-scrambled Sobol `(0, 2)`-net stratification, Russian Roulette dark
  multi-bounce boundedness, and 4-light stochastic indirect transport linearity; `SamplingCheck.metal`),
  `PipelineCacheTests` (`MTLBinaryArchive` round-trip, key invalidation, corruption recovery, a full archive started afresh, a cache folder deleted during a flush, no compiles while encoding in background jobs, one compile for jobs wanting the same kernel at once, an urgent request raising the queued compile it joins, a failed compile tried once more, test isolation),
  `KernelListTests` (the list a full test run warms from), `CompileLimitTests` (when kernels
  compile one at a time),
  `PipelineKeyTests` (every function constant's condition), `ViewportRendererTests` (failed frames, the Motion view, a new kernel compiled off the main thread),
  `DenoiserTests`, `GuideImageTests`, `PreviewSizeTests`, `SampleSettingsTests`,
  `CameraMoveTests`, `SettingReachesGPUTests` (every setting reaches the GPU),
  `ExtendedStackTests` and `GradientAgreementTests`, `SampleSheets` (opt-in).

## Known limits

- The gradient driver image takes 16 bytes a pixel at the window's full size (about 86 MB in a
  2366 × 2280 window; 8 until step 70e-2 added the mask's pattern) and as much again per preview pixel, from the first Shaded or Material Mask picture on
  (another debug view shown later doesn't free it), whether or not the Color tab is open: written
  with the first sample, it can't be made later without drawing the picture again.

- With a wide aperture the denoiser does badly at first (its guides are a single ray per pixel
  while the picture is the blurred average of many), and the fade is slightly worse than raw between about 48 and 128
  samples ([Lens and post](lens-and-post.md)).
- The denoised picture can look cleaner than its error says: at 12 samples about 11 % of pixels are
  off by more than 8 of 255 from a clean render, which is hard to see. A final render below 128
  samples is raw, so it looks grainier than the window; the dialog says so.
- In a window behind others, macOS shows frames irregularly, so frame rates measured there are low.
- During a final render or a video render the window stops refining at 128 samples, leaving the GPU to the render.
- Turning Denoise on or off restarts the picture even past 128 samples, where it changes nothing.
- A combination of shape options no build has compiled yet takes time to compile: `1`–`7 s` for
  most, about a minute for the largest with the 4D slice (`58 s` with every option, step
  67c-4b). The window keeps the last picture until
  then, and its key says `preparing shader…` ("The window never compiles a kernel itself").

Not verified:

- A shape's kernel that fails to compile twice in a row stops the app (with the crash backup, at most
  15 s of edits are lost). Seen only under Metal shader validation, where Apple's compiler
  process (`MTLCompilerService`) ran out of memory with many kernels compiling at once; never
  in a plain run, and not under validation since kernels compile one at a time there ("One
  compile at a time under shader validation"). The retry
  itself is tested, not a real compiler failure, which no test can cause. The few fixed kernels
  built at launch (present, bloom, adaptive sampling) are tried once.
- No stored picture of the denoiser's output: MetalFX is Apple's code and may change with macOS, so
  the tests only check that it beats raw.

## Decisions

### Path tracing

- **Bounces are a uniform, not a function constant.** Measured on the default scene at 1440 × 1800
  with 3 bounces: 26.5 ms per sample as a uniform, 26.25 baked in, about 1 % (M4 Max). A constant
  would multiply the number of pipelines by 8. The loop runs to the scene's count (at most
  `MaxBounces`, 8); mirror bounces off a shiny ground may stretch it, to at most 16. (step 5)
- **The debug views stay in the main kernel.** Compiled without them it was 26.3 ms against 26.4,
  about 0.5 %: not worth a second kernel. (step 5)
- **One frame on the GPU at a time** (`ViewportRenderer.frameInFlight`). A heavy scene takes about
  90 ms a sample; with the usual three frames queued, the first preview after a change waited
  behind them. Two in flight was measured again later and dropped again (table below). (steps 5, 18b)
- **Sample 0 goes through pixel centres; later samples through random points in the pixel.** The
  guide images are written by that first sample, so they have no noise or jitter (with a lens they do carry its blur: [Lens and post](lens-and-post.md)). (steps 5, 6)
- **The preview is stretched with linear filtering of an `rgba32Float` image** when Denoise is off.
  That relies on the GPU filtering 32-bit float textures, which Apple Silicon does. (step 5)
- **Test and docs-picture renders put 8 samples in each command buffer** (`Renderer.renderAccumulation`, behind `renderOffscreen`), not all of them (final renders use jobs of about 60 ms: [Final render](final-render.md)): macOS cancels a
  GPU job that runs for seconds. The window's one sample per frame is far below that. (step 5)

### The denoiser

- **MetalFX needs all seven inputs** (`MTLFXTemporalDenoisedScaler`, classic Metal, macOS 26 SDK):
  colour, depth, motion, normal, diffuse albedo, specular albedo, roughness. The debug layer stops
  on a missing one. All are written by the sample pass from the camera ray's first hit
  (`GuideImages`, `writeGuides()` in `Render.metal`). A matte surface, a matte ground and the sky
  write specular albedo 0 and roughness 1; a surface with a shine writes its mirror color seen
  head on (4 % for a non-metal, less where its shine fades out above Roughness 0.7; the surface color for a metal), no diffuse albedo for a metal,
  and the surface's roughness (the Roughness slider's, or a material driver's; roughened on rippled water) (whether MetalFX wants that or its square is not in its
  header: a guess). Under a coat the roughness written moves from the surface's towards the sharper of the coat's (at most 0.7) and the surface's, by the Coat amount, and a non-metal's mirror color fades with that roughness: a coat over a matte surface writes the coat's 4 % × Coat, or less once that roughness passes 0.7 (Coat below about ⅓ at the default Coat roughness) ([Surface](surface.md)). Fog fades all of it towards "no shine", as it fades the color (steps 6, 30a). It also wants a 1 × 1 exposure texture holding the post exposure.
  (step 6)
- **The denoiser averages and clamps its input to finite half-float headroom (`65,000`) before
  MetalFX (`prepareDenoiserInput`, `preExposure = 1`).** Passing the raw running sum with
  `preExposure = sampleCount` caused bright specular highlights or large sample counts to overflow
  MetalFX's `rgba16Float` output (`65,504` max) into `+INF`/`NaN` black pixels. Unused denoiser
  instances are also released when Denoise is off, in debug views, or once the still denoiser fades
  out at 128 samples. (steps 6, 48)
- **Motion vectors point from this frame back to the last** (conventions in
  [math.md](../math.md#guide-images)). Measured while orbiting, 12 frames, error against a clean
  render: 7.8 this way, 12.7 reversed, 12.0 with none. A point that was beside or behind last
  frame's camera gets no motion: projecting it would divide by zero or flip. (step 6)
- **The preview denoiser's memory is wiped on every edit that isn't a camera move.** Keeping it
  during slider drags was measured: better only for sun brightness (error 15.8 against 17.3), worse
  for sun direction (16.6 against 14.9: shadows lag) and for the shape (17.8 against 15.8). (step 6)
- **Preview frames shift every pixel by one Halton (2, 3) offset, given to MetalFX with the
  opposite sign** (`0.5 − jitter` in `Denoiser.swift`): measured, the reversed sign came out
  sharpest. The still picture keeps a random point per pixel instead: a frame-wide Halton shift
  converged worse (error 1.07 against 0.87 at 512 samples). (step 6)
- **The still picture fades to raw instead of staying denoised.** Denoising the running average
  levels off: error 10.7 / 8.0 / 4.9 / 4.1 at 1 / 4 / 32 / 256 samples, against the fade's
  10.7 / 7.3 / 3.3 / 1.2 (800 × 600, against 4096 samples). Feeding the still denoiser a fresh
  sample each frame, as the preview does, was no better and needs the worse frame-wide jitter.
  (step 6)
- **The fade ends at 128 samples whatever the aperture.** With aperture 0.04 the fade is worse
  than raw between about 48 and 128 samples, by about 4 %: a few seconds while settling. Ending it
  sooner for wide apertures was judged not worth a special case. (steps 15, 16)
- **Guide images come from the same kernel, behind a uniform** (`writesGuides`), not a function
  constant: writing them costs nothing measurable (43.9 against 44.3 ms). (step 6)
- **Offscreen renders never denoise,** so the furnace and reference tests compare exact raw
  samples. See Known limits for why no denoised picture is stored. (step 6)
- **When timing the denoiser, warm it up first.** A new one is quick to make but slow for its
  first frames while it compiles in the background. (step 6)

### Sample numbers

- **The window's default target is 32, remembered across launches, and capped at 1024** (it was
  1024, then 256 in step 16; updated 2026-12-18). On 1:1 native-pixel `1280 × 800` crops across
  direct-lit scenes (`Fractal Dodecahedron`, `Tidal Monolith`), raw renders already match `256` by
  `32–64` samples (`Tidal Monolith` Δ1.6 at 32s, `Fractal Dodecahedron` Δ2.0 at 32s vs. `1024`s),
  and with MetalFX Denoise on by default, stopping at `32` lets the GPU go quiet ~8× sooner than
  `256`. Emissive indirect-bounce scenes (`Obsidian Geode`, `Bioluminescent Cavern`) and wide
  apertures still benefit from `64–256` (or up to `1024` for inspection), and persisting the chosen
  count in `UserDefaults` lets anyone keep a higher or lower personal default with no extra UI.
  Multi-minute interactive targets (`4096`, `16384`) were removed from the viewport menu. Earlier
  `SampleSheets` measurements (M4 Max, macOS 26, 2026-11-30): on the default scene at 1600 × 1000,
  raw error against 4096 samples is 1.6 of 255 at 128 samples (0.5 % over 8) and 0.6 at 1024; wide
  aperture (0.04) is 4.1 (8.5 % over 8) at 128 and clean by about 1024. (steps 15, 16; owner,
  2026-12-18)
- **Denoised alone is never the final answer:** on the default scene its error stays near 4.3
  from 32 to 1024 samples (15 % of pixels over 8). It was worse than raw from about 32 samples on
  in all four scenes measured. This is why final renders and videos are raw. (step 15)

- **A shine doesn't require raising the viewport's default.** Raw error against a 4096-sample render, the
  default shape (and Megastructure in steel) at 1600 × 1000, as mean steps of 255 and the share of pixels off by more than 8, at 128
  and 1024 samples (`SampleSheets/shinySheets`, M4 Max, 2026-12-03, after step 31b):

  | Scene | 128 samples | 1024 samples |
  |---|---|---|
  | Matte | 0.77 (1.1 %) | 0.27 (0.0 %) |
  | Satin (Roughness 0.5) | 0.86 (1.4 %) | 0.30 (0.0 %) |
  | Polished (Roughness 0.15) | 0.92 (1.7 %) | 0.33 (0.1 %) |
  | Gold (Metal 1, Roughness 0.3) | 1.39 (4.3 %) | 0.54 (1.2 %) |
  | Megastructure in steel (Metal 1, Roughness 0.3) | 1.78 (6.0 %) | 0.74 (1.4 %) |
  | Matte ground | 0.72 (0.6 %) | 0.26 (0.0 %) |
  | Mirror ground | 0.73 (1.4 %) | 0.25 (0.0 %) |
  | Brushed metal ground (Roughness 0.2) | 1.37 (1.9 %) | 0.53 (0.0 %) |
  | Rippled water | 1.34 (0.7 %) | 0.52 (0.0 %) |

  A non-metal's shine and a mirror ground settle like matte. A metal surface is the slow
  case: at 128 samples gold is where its matte twin (0.79) is at about 40, so about three to
  four times the samples for the same grain; at 1024 about 1 % of its pixels are still off by
  more than 8. Its grain is even,
  not speckles. Before step 31b the grounds were far worse (mirror 1.54 and 4.6 % at 128, 0.80
  and 2.8 % at 1024; brushed metal 2.30 and 1.11), because of bright speckles; their cure is
  on the [Surface](surface.md) page. The parked speed ideas (adaptive sampling, quality modes)
  were weighed here and not chosen. A polished shape seen so that its detail is finer than
  a pixel is slower still (16.6 % of pixels off by more than 8 at 256 samples in one view);
  Glitter smoothing on the [Surface](surface.md) page is for that. (step 31)
- **A reflection is another reason final renders are raw:** denoised alone, the mirror ground
  stays at 1.8 (5.7 % of pixels over 8) and rippled water at 2.9 (7.2 %) even at 1024 samples.
  The denoiser's guide images describe the ground, not what shows in it. The window fades to
  raw by 128 samples, so it isn't affected. (step 31)

### Window speed

Measured on an M4 Max, built-in 120 Hz screen, macOS 27, on 2026-11-30 (the "As built" row on
2026-12-01, Debug build). "Before" means: 60 Hz cap, one frame at a time, the GPU's own thread
groups (rows of 32 pixels), preview always at half size. The switches used for these
measurements (environment-variable knobs in the app, an opt-in timing test and a relaxation
factor in the marcher) were removed afterwards and are in git history at step 18a;
`OrbitBenchmark` stayed ([howto.md](../howto.md#timing-a-shader-change), "Window frame rate").

On screen, orbiting at 30° a second, window nearly full screen (about 3400 × 2200 pixels):

| Setup | Default fps | Megastructure fps |
|---|---|---|
| Before | 30 | 30 |
| 120 Hz cap | 40 | 39 |
| 2 frames in flight | 51 | 38 |
| 120 Hz + 2 in flight | 50 | 38 |
| 120 Hz + 2 in flight + 8 × 4 groups | 53 | 43 |
| … + 2 bounces while moving | 63 | 57 |
| … + ⅓ preview size instead of ½ | 94 | 95 |
| As built (120 Hz, 8 × 4, adaptive size, sample pass first) | 60 | 60 |

As built, the GPU took 12.5 ms a frame at 40 % size on both scenes (19.1 and 16.6 ms before), and
the 95th-percentile gap between frames fell from 33.3 to 16.7 ms.

Offscreen, the moving preview at 2304 × 1800, denoised. GPU ms per frame · error against a
512-sample render (mean difference in 8-bit steps, last of 40 orbiting frames):

| Scene | Before (½) | ⅓ size | Relaxed 1.2 | Relaxed 1.5 | 1 bounce | 2 bounces | 8 × 4 groups | 16 × 2 groups |
|---|---|---|---|---|---|---|---|---|
| Default | 13.7 · 5.9 | 6.8 · 8.4 | 12.0 · 5.9 | 13.6 · 5.9 | 8.0 · 38.9 | 10.2 · 6.4 | 12.8 · 5.9 | 13.2 · 5.9 |
| Megastructure | 10.7 · 8.2 | 6.4 · 14.2 | 10.4 · 8.1 | 10.6 · 8.2 | 7.0 · 39.7 | 9.4 · 8.6 | 9.7 · 8.2 | 10.2 · 8.2 |
| Coral | 7.4 · 3.0 | 4.1 · 4.0 | 7.5 · 3.0 | 7.2 · 3.0 | 5.7 · 20.1 | 6.7 · 3.2 | 7.2 · 3.0 | 7.4 · 3.0 |

Full-size samples (refining, final renders), GPU ms per sample at 2304 × 1800:

| Scene | Before | 8 × 4 groups | 16 × 2 groups | Relaxed 1.2 | Relaxed 1.5 |
|---|---|---|---|---|---|
| Default | 32.6 | 30.3 (−7 %) | 32.0 | 29.9 | 31.5 |
| Megastructure | 20.3 | 16.9 (−17 %) | 18.1 | 19.3 | 19.8 |
| Coral | 11.4 | 10.6 (−7 %) | 10.9 | 10.2 | 10.6 |

MetalFX passes at 2304 × 1800: frame interpolation 2.4 ms per invented frame; the spatial scaler
(enlarging the raw preview when Denoise is off) 1.0 ms from ½ size, 0.2 ms from ⅓.

What was built, and why:

- **120 Hz cap** (`preferredFramesPerSecond = 120`). `MTKView` caps a window at 60 Hz by default.
  With one frame at a time, a frame that misses a refresh waits for the next: a 19 ms frame cost
  two 60 Hz refreshes (30 fps) though the GPU could do 50. At 120 Hz the wait is shorter (three
  refreshes of 8.3 ms, 40 fps). (steps 18a, 18b)
- **8 × 4 thread groups** (`Renderer.sampleGroupWidth = 8`): 7–17 % faster full-size samples with
  identical pictures (the reference and gallery tests pass unchanged); 16 × 2 gained less. (steps 18a, 18b)
- **The preview aims at 60 fps, not 120.** At the 120 Hz cap every frame of 9–16 ms shows at 60;
  120 needs 8.3 ms or less, so ⅓ size or smaller, which is softer for little gain. Light scenes
  and small windows reach 120 at half size anyway. The budget is 15 ms (two refreshes less a
  margin for slow frames). (step 18b)
- **Fixed preview resolution presets (`Full` and `720p`–`180p`) with 3× MetalFX output cap and Target fps floor (`30` / `60` / `120 fps`)** (step 58b; `Full` added 2026-12-21). `PreviewResolution` defaults to `.auto` and `PreviewFrameRateFloor` to `.fps60` (`15 ms`), leaving existing adaptive behavior bit-for-bit unchanged by default. `Full` keeps native 100 % viewport resolution during preview without adaptive stepping. For fixed heights smaller than a third of a Retina viewport (`180p`–`540p`), capping MetalFX's denoiser output to at most `3×` the input (`PreviewSize.denoiserOutputSize`) lets MetalFX still denoise the moving preview instead of returning `nil` and falling back to noisy raw pixels, while `Present.metal` stretches the remaining fraction linearly with zero shader changes.
- **The preview size moves in fixed steps (50, 44, 40, 36, 33 %), not smoothly,** because each
  change rebuilds the MetalFX denoiser: a few hundredths of a second, and its memory of earlier
  frames is lost. Never below a third: MetalFX enlarges 3 × at most. A fixed ⅓ was rejected: it is
  visibly blotchy at edges (Megastructure, error 14.2 against 8.2). (steps 18a, 18b)
- **The sample pass has its own command buffer, committed before the denoiser is encoded.**
  Encoding MetalFX takes 1.5–2.3 ms of CPU, which sat in front of the GPU's work: a 12 ms GPU frame
  took about 15.5 ms and often missed the second refresh. (step 18b)
- **Nothing SwiftUI observes may change at frame or mouse rate.** A real drag ran at 16 fps while
  the automatic orbit ran at 30: a time profile showed the main thread 100 % busy, half of it in
  `NSHostingView.layout`, because each mouse event wrote the camera into the observed scene and
  SwiftUI laid out the whole window. The moving camera now lives in `AppState.movingCamera`
  (unobserved) and is written on release, which is why the Camera tab's numbers update only then.
  Playback had the same fault (the timeline cursor: window layout was 60 % of the main thread, 2 %
  after); its cursor and clock are layers moved by a display link (`ClockLayerView.swift`). Those
  layers switch off their own implicit animations and make no explicit `CATransaction` commit: that
  commit alone was a quarter of the main thread's playback work. (steps 18a, 18b)

What was measured and rejected. Don't try these again without a new reason:

- **Over-relaxed marching** (bigger steps, Keinert et al. 2014): at most 10 % at factor 1.2,
  inconsistent between scenes, nothing at 1.5, because the fractal's crevices make the big steps
  fail. Its pictures differed from plain marching only like noise. Removed from the
  shader. (steps 18a, 18b)
- **Two frames in flight:** 40 → 50 fps on the default scene, no gain on Megastructure, and the
  picture trails the mouse by one more frame. It would also hide the CPU encode time, but sending
  the sample pass first gets that without the lag. (steps 18a, 18b)
- **MetalFX frame interpolation:** 2.4 ms per invented frame plus a frame of lag, for a gain the
  adaptive preview size already gives. (step 18a)
- **Denoised video drafts** (MetalFX on each draft frame at 2–4 samples): about 4× quicker, but
  detail smears and frames can flicker. On stills, 4 denoised samples matched 8–12 raw ones with
  the detail smeared, and raw 12–16 samples already look finished. (dropped as 14d, measured in
  step 15; owner, 2026-11-30)
- **A thermal or Low Power governor** (lower resolution or a sample cap when the Mac is hot or in
  Low Power Mode): the window already idles at its sample target, `PreviewSize` already shrinks
  the moving picture when frames slow, macOS throttles the chip itself, and a silent sample cap
  would look like a bug. (owner, 2026-12-01)
- **1 bounce while moving:** every shadow turns black (error 38.9 against 5.9). (step 18a)
- **2 bounces while moving:** about 20 % faster, but crevices are slightly darker while moving and
  brighten on release. Not built; it is part of the parked quality modes in
  [ideas.md](../ideas.md). (step 18a)
- **`present(afterMinimumDuration:)`:** no difference with the window in front, and it would stop
  light scenes going above 60 fps. (step 18b)
- **A separate display link (`CAMetalDisplayLink`):** not built. `MTKView` already runs from the
  display's refresh; a display link only times frames to the refresh, which the 120 Hz cap and a
  frame that fits already do. (step 18a)
- **The MetalFX spatial scaler** for the raw preview: cheap (1.0 ms), but it only matters with
  Denoise off. Not built. (step 18a)
- **Benchmarks run with the window in front.** Behind other windows macOS showed frames
  irregularly: 35–53 fps for a build that gives a steady 60 in front. So start `OrbitBenchmark`
  without `open -g`. (step 18b)
- **The denoiser's test bar.** One denoised sample measured 6.2 error against 10.2 for one raw
  sample (against a 256-sample render); `DenoiserTests` allows up to 0.75 × the raw error.
- **A paused view is woken by reading the renderer's own closures** (step 68a-2).
  `updateNSView` calls what `ViewportRenderer` pulls, not a hand-kept list that a new setting could
  miss. `ViewportOptions` has no default values on purpose: a new field that isn't filled doesn't
  compile.

### Beam prepass, bounce cones & marcher cleanups (step 61a)

Measured on M4 Max (2026-12-20, Debug build, alternating warm runs against `main` in a detached
worktree; offscreen `1600 × 1000`, 32 samples, best / median of 5 in ms per sample):

| Scene | `main` (best / med) | Step 61a (best / med) | Change (best / med) |
|---|---|---|---|
| Default | 10.28 / 10.85 | 10.19 / 10.30 | −0.9 % / −5.0 % |
| Brain Coral | 23.82 / 23.85 | 23.16 / 23.17 | −2.8 % / −2.8 % |
| Megastructure | 6.81 / 6.86 | 6.48 / 6.50 | −4.8 % / −5.2 % |
| Glitter (0.5) | 10.76 / 10.83 | 9.09 / 9.17 | −15.5 % / −15.3 % |
| Headlight | 13.07 / 13.16 | 12.57 / 12.71 | −3.8 % / −3.4 % |
| Warp Inversion | 77.95 / 78.21 | 68.57 / 68.69 | −12.0 % / −12.2 % |
| DOF (0.04) | 11.01 / 11.12 | 10.97 / 11.07 | −0.4 % / −0.4 % |
| Tile Landscape | 39.49 / 39.83 *(buggy)* | 47.98 / 48.03 *(exact)* | seam-clamped fix |

Warm back-to-back `OrbitBenchmark` on the default scene: `main` `58.8 fps` (95th-percentile frame
gap `25.0 ms`, `471 frames`) → Step 61a `59.4 fps` (`16.7 ms`, `476 frames`).

- **Conservative 8 × 8 coarse beam prepass** (`beamPrepass` in `Render.metal`, `Renderer.makeBeamDepth` /
  `encodeBeamPrepass`, encoded once per preview frame and cached once per still refine or final
  render): each coarse block
  computes the 4-corner chord bound `beamSin` (`max |d_corner − dir|`, a conservative upper bound on
  the cone half-sine) plus a `2 × pixelAngle` tolerance margin
  (`guardAngle = beamSin + 2 * pixelAngle`) and steps only by `(d - guardRadius) / (1 + guardAngle) * 0.99`
  (up to 64 steps), writing `1e30` for guaranteed cone-sphere sky misses or rays exiting past
  `tExit`. Full-res rays start at
  `max(tEnter, tMin)` with zero overshoots (`BeamPrepassTests`). Skipped (`canUseBeamPrepass`) for
  debug views, renders under `64 × 64`, depth of field
  (`lensRadius > 0`), and sphere folds (approximate running derivative). Starting at `tBeam` shifts where rays stop inside the
  sub-pixel hit shell, so stored reference PNGs were re-approved with the owner after confirming
  `< 0.65 / 255` converged signed bias at 256 samples.
- **Capped diffuse-bounce cone-widening** (`bounceCone = fromShinyGround ? pixelAngle : max(pixelAngle, 0.012 * blur)`,
  with `bounceMaxCone = fromShinyGround ? 1e30 : 4 * tolerance` in `surfaceTolerance()`):
  keeps sharp mirror bounces at `pixelAngle` (and leaves shiny-ground mirror reflections uncapped)
  while trimming diffuse bounce steps. An uncapped `0.025 * blur`
  bounce cone was rejected: distant unbounded `WarpInversion` rays falsely hit shells ~1 unit away
  (regressing `68.7 → 82.4 ms/sample`) and `Megastructure` darkened by `−1.90 / 255` at 256 samples
  (down to `−0.65 / 255` with `0.012 * blur` and the `4×` cap).
- **Soft-shadow cone-widening was measured and rejected.** Passing a runtime `coneAngle` into
  `reachesSky()` / `reachesPoint()` (later unified into `shadowUnoccluded()` in step 61b) broke
  Metal's compile-time constant folding of `0.0 * t` across the inlined shadow-ray `march()` calls
  and raised register pressure, slowing `Megastructure` by +5.8 % (`6.35 → 6.72 ms/sample`) and
  `WarpInversion` by +12.8 % (`68.7 → 77.5 ms/sample`). Both shadow helpers (`reachesSky()` and
  `shadowUnoccluded()`) stay at compile-time literal `0.0`.
- **Shared 4-tap gradient, `onSurface()` early exit, point-shadow `tMax`, and CPU-precomputed
  bounds:** `surfaceGradient()` feeds both `normalFromGradient()` and Glitter smoothing's
  `bendFromGradient()` (`−15.5 %` on Glitter 0.5); `onSurface()` exits immediately once `|d|` is
  already inside the float32 floor `1e-7 × (1 + |p|)`; point-light shadow rays (originally
  `reachesPoint()`, now `shadowUnoccluded()`) pass `tMax = distance` into `march()`; and
  `(unwarpedBoundingRadius, boundingRadius, isUnbounded)` are computed once per frame on CPU in
  `FractalUniforms`.

### Owen-scrambled Sobol, Russian Roulette & stochastic indirect lights (step 61b)

Measured on M4 Max (2026-12-21, Debug build; offscreen GPU time at `1600 × 1000`, 32 samples, best
of 5 in ms per sample; 32-sample RMSE at `400 × 250` against a 2048-sample `main` reference, in
8-bit steps; relative efficiency = `(ms_main × RMSE²_main) / (ms_new × RMSE²_new)`):

| Scene | `main` ms/s | Step 61b ms/s | `main` RMSE 32 | Step 61b RMSE 32 | Efficiency | 1s MetalFX RMSE |
|---|---|---|---|---|---|---|
| Default | 9.23 | 9.45 | 2.79 | 1.87 | 2.17× | 7.78 → 7.71 |
| DOF (0.04) | 11.01 | 11.13 | 3.15 | 2.45 | 1.64× | 8.79 → 8.94 |
| Gold Metal | 8.24 | 8.43 | 4.72 | 4.52 | 1.07× | 10.54 → 10.37 |
| Fractal Dodecahedron (3L, 4B) | 21.46 | 19.00 (−11.5 %) | 3.83 | 3.25 | 1.57× | 10.39 → 10.63 |
| Obsidian Geode (3L, 6B) | 24.18 | 17.38 (−28.1 %) | 11.55 | 11.48 | 1.41× | 15.08 → 15.02 |
| Bioluminescent Cavern (5B) | 58.25 | 38.69 (−33.6 %) | 27.60 | 26.61 | 1.62× | 52.84 → 52.58 |
| 4-Light Satin (4L, 4B) | 23.28 | 18.22 (−21.7 %) | 1.44 | 1.10 | 2.19× | 4.40 → 4.57 |
| Dark 6-Bounce (6B) | 13.40 | 8.89 (−33.7 %) | 2.41 | 1.64 | 3.25× | 7.07 → 7.08 |

Warm `OrbitBenchmark`: Default `59.4 fps` (95th-percentile frame gap `16.7 ms`, GPU median
`13.3 ms`, `475 frames`, matching Step 61a's `59.4 fps` / `13.5 ms`); `Obsidian Geode` `59.1 fps`
(`25.0 ms`, `12.1 ms`, `472 frames`).

- **Pure hash-based Owen-scrambled Sobol-Burley (Burley 2020) with fixed per-bounce dimension slots**
  in `Random.h` (`sample1D()`, `sample2D()`, `sobolDim1()` via 5-op branchless parallel prefix):
  zero lookup tables or extra memory, exact `(0, 2)`-net stratification over every power-of-2
  prefix (including `VideoRender`'s `65536`-aligned frame offsets), and fixed per-bounce slots so
  skipped branches never shift later dimensions (`SamplingTests`). Shirley–Chiu `concentricDisc()`
  replaces polar mapping for thin-lens DOF (`CameraRay.h`) and Malley's cosine hemisphere
  (`PathTracer.h`). Static film grain in `Present.metal` keeps `pcgHash()` directly so post grain
  stays bit-identical; `RandomStream.next()` keeps a PCG fallback for dissolving grounds and
  `GlossCheck.metal`. Stored `kifs-shaded.png` (`−0.001 / 255` signed bias) and 20 `gallery-*.png`
  baselines were re-approved with the owner; `kifs-normals.png` stayed bit-identical.
- **Unbiased Russian Roulette starts after 3 completed non-mirror-ground bounces (`pathDepth >= 3`)**
  with survival probability `p = clamp(max3(throughput), 0.05, 1.0)` on its dedicated Sobol slot.
  White paths have `p = 1` (never terminated or scaled, keeping `FurnaceTests` exact) and
  `max3(throughput / p) ≤ 1` for all albedos. Starting at bounce 2 was measured and rejected:
  although it cut 5–6 bounce time further, it raised `Default` 32-sample RMSE by +43 %
  (`1.87 → 2.68`, cutting net efficiency from the Sobol-only `2.19×` down to `1.23×`).
- **Stochastic indirect light sampling starts uniformly at `bounce ≥ 2`** for multi-light scenes
  (`lightCount > 0`), after local back-face and point-light beam culling, picking one eligible
  light with a defensive 80 % power-weighted + 20 % uniform PDF through a single unified
  `shadowUnoccluded()` march (keeping the `lightCount == 0` `reachesSky()` fast path intact).
  Stochastic selection on `bounce == 0` or `bounce == 1` was measured and rejected: both added
  direct / 1st-bounce GI variance and SIMD divergence (`Fractal Dodecahedron` efficiency dropped to
  `1.04×` / `1.34×`, `4-Light Satin` to `0.86×` / `1.78×`), and removing the 20 % defensive floor
  on matte bounces worsened shadowed crevices (`Fractal Dodecahedron` RMSE `3.59 → 3.67`).

### Uniform iterations & `MTLBinaryArchive` pipeline cache (step 62)

- **Iteration count is a uniform (`FractalUniforms.iterations`), no longer a function constant.**
  Benchmarked on M4 Max (2026-12-21, Debug build, `1600 × 1000`, 32 samples, best of 5 in ms/sample):
  `Default` `9.763 → 9.786` (`+0.2 %`), `Megastructure` `6.496 → 6.341` (`−2.4 %` faster),
  `Brain Coral` `21.412 → 21.917` (`+2.4 %`), `Obsidian Geode` `17.364 → 17.593` (`+1.3 %`),
  `Bioluminescent Cavern` `38.802 → 38.384` (`−1.1 %` faster), `Warp Inversion` `49.967 → 50.572`
  (`+1.2 %`), mean `+0.27 %`. Dropping `FunctionConstantIterations` cuts the pipeline ceiling 21×
  (`64,512 → 3,072`, ten function constants), drops launch background compiles from `147 → 7`,
  eliminates pipeline switches while dragging or animating Iterations, and keeps the on-disk archive
  21× smaller. (step 62)
- **Disk-backed `MTLBinaryArchive` (`PipelineCache.swift`):** persists compiled `presentImage`,
  adaptive-export, `renderSample`, and `beamPrepass` pipelines under
  `~/Library/Caches/io.github.dk-notice.Foldscape/PipelineCache/pipelines-<key>.binarchive`, where
  `<key>` hashes the bundled `default.metallib` (SHA-256 via `CryptoKit`), `MTLDevice.name`, and
  `ProcessInfo.operatingSystemVersionString`. Lookups try `MTLPipelineOption.failOnBinaryArchiveMiss`
  lock-free against the immutable launch-loaded archive so warm hits avoid redundant writes and
  never wait on background work; cold misses compile normally, append serially into a separate
  mutable archive on a background queue (nothing more is recorded past `512 MB` on disk, or `512` new
  entries per launch; a launch that finds the file at or over 512 MB deletes it and starts afresh), and flush atomically after a 1 s debounce and on
  `NSApplicationWillTerminateNotification`. A flush writes into a temporary folder of its own and
  moves the file into place: Metal's `serialize(to:)` crashes, without an error, when the folder
  it writes into is deleted meanwhile (reproduced 2026-12-24 in a program of its own; deleting
  only the file is harmless), and a test's cleanup or a cache cleaner can delete the cache folder. Quit waits for that last flush, whose cost is the write of the whole file (about 4 ms per MB). Stale keys are deleted automatically, corrupt archives
  rebuild cleanly, and `defaultDirectory` returns `nil` under `xcodebuild test`. Measured across 20
  pipelines (4 fixed + 7 launch + 4 Batch B feature options + 5 beam prepasses): `2,860 ms` cold →
  `81 ms` warm (`35.3×` faster, `7.9 MB` on disk). (step 62)

- **The archive's ceiling is `512 MB`, a backstop and not a budget** (2026-12-24; it was `64 MB`).
  A day of use on one build made a `72.8 MB` file, so nothing more was recorded and the next
  launch deleted it. Measured sizes of one `renderSample` kernel in an archive (6 planes): plain
  `0.63 MB`; one option on `0.63`–`0.97 MB`; Menger fold with mid-fold split planes `1.07 MB`;
  every option but the 4D slice `5.07 MB`; every option `10.93 MB`; a `beamPrepass` kernel
  `0.05`–`0.23 MB`. The 20 built-in presets use 14 combinations. An archive is thrown away only
  by a new build, a macOS update or another GPU, so someone who stays on one release keeps
  adding to it. Writing it takes about `4 ms` per MB (`0.12 s` at 30 MB; larger files not
  measured), on a background queue.

### The window never compiles a kernel itself

- **A frame that needs a kernel the renderer doesn't have starts a background compile and keeps
  the last picture** (2026-12-24). Before, the frame compiled it on the main thread and the app
  hung until it was done: turning on Menger fold with mid-fold split planes, `3.7 s`; a 4D
  combination, a minute. `ViewportRenderer.kernelsAreReady` asks before each frame, and until
  the answer is yes nothing is restarted: the picture on screen stays, Post edits still show on
  it, and the control channel's `wait-samples` waits for the new shape while `capture` refuses
  until it is drawn. The compile
  takes the next free lane ahead of thumbnails' compiles still queued, also when a thumbnail
  queued that same kernel first (the window's request raises it). The key says
  `preparing shader…` once the wait has lasted a quarter of a second, so a kernel answered by
  the binary archive or macOS's shader cache shows no notice.
- **The pointer's probe keeps the rule too** (outside review #6, 2026-12-31): scrolling toward
  the pointer and double-clicking run the shape's kernel for a few rays
  (`Renderer+SurfaceProbe.swift`), and during `preparing shader…` they compiled it on the main
  thread after all, hanging the app until it was done. Without the kernel the probe now answers
  nothing; what the scroll and the double-click then do is on the [Camera](camera.md) page.
  The frame-rate benchmark's clock likewise starts only with the first frame that has its
  kernel: it used to run through the compile, so a run after a shader change could report a
  short run or `0 fps`.
- **Checked in the app** (M4 Max, Debug build, `--control`): with a 4D, Menger, split-plane and
  smooth-fold combination no build had compiled, the new shape came `56.6 s` after the edit, and
  `state` was answered in `0.025 s` throughout.
- **Cold compile times of one `renderSample` kernel, alone** (M4 Max, 6 planes, a stand-alone
  timer on a metallib built from the shaders): plain `1.4 s`; Menger fold `1.3 s`; Menger fold,
  megastructure options and mid-fold split `3.7 s`; the same with fold passes above 1 `7.1 s`;
  megastructure options, smooth folds, 4D slice, Menger fold and space warp `72.5 s`.
- **Keeping the distance function out of line was tried and dropped** (2026-12-24): the compile
  is slow because `distanceEstimate()` is copied into every place the path tracer calls it.
  `noinline` on it cut the compiles above to `1.1`–`1.5 s`, but rendering was `20`–`80 %` slower
  on 19 of the 20 built-in presets (1600 × 1000, 16 samples, best of 5, one run; `Porcelain 4D`,
  the 4D one, `1.6 %`) and some pictures changed. `noinline` on `march()` and
  `surfaceGradient()` instead: compiles `2.4`–`29 s`, rendering `19`–`122 %` slower. What
  did cut the compiles is below ("Fewer copies of the distance function").

### Fewer copies of the distance function (step 67c-1)

- **Why a kernel is slow to compile:** Metal's compiler copies `distanceEstimate()` into every
  place that calls it, some dozens in `renderSample`, and each copy grows with the shape's
  options. Two changes cut the copies without a real function call:
  - `surfaceCurvature()` takes its five samples in a loop: one copy instead of five in each of
    the six places a gradient source or material driver can ask for curvature.
  - `distanceEstimateCore()` calls `evaluateDistance()` once under space warp, where the branch
    with the sphere inversion and the one without each had a call: half the copies in every
    kernel with a space warp.
- **Measured** (2026-12-24, M4 Max, 6 planes, a stand-alone timer on a metallib built from the
  shaders with debug information, one cold compile at a time; these baselines are about 1.5 times
  the ones under "The window never compiles a kernel itself", measured before the day's shader
  fixes and without debug information): plain `2.2 → 2.0 s`; Menger fold, megastructure options
  and mid-fold split `5.8 → 4.5 s`; the same with fold passes above 1 `10.8 → 6.3 s`;
  megastructure options, smooth folds, 4D slice, Menger fold and space warp `109 → 17.5 s`; every
  option but the 4D slice `189 → 30 s`. A full `scripts/test.sh` run after a shader edit: `88 s`
  and `93 s`, against `182 s` and `155 s` with the old shaders the same evening.
- **Render speed:** every built-in preset and the default scene rendered `2`–`9 %` faster
  (1600 × 1000, 16 samples, best of 5, one run; two runs of unchanged code differed by up to
  `1.1 %`).
- **Pictures, and the rule this step set** (owner, 2026-12-24): with the loop the
  gallery sheet and the docs pictures stayed byte-identical, as did scenes with the Curvature
  driver (measured together with a loop in the Grooves bump that was dropped later). With the single `evaluateDistance()` call the gallery sheet
  and all docs pictures but East Gate's are too; East Gate's differs in `1,587` of its `576,000`
  pixels by at most `6` of 255. Compiled without fast math, the old and new shaders give
  byte-identical pictures (the gallery's scenes and 24 pictures with the Grooves bump and the
  Curvature driver; the new side included the loops dropped below), so the difference is how the compiler rounds, not what the code
  computes: with fast math it may reorder arithmetic, and it does so differently when the code
  around it changes. A change that passes that check is accepted (`docs/howto.md`, "Project
  additions", "Checking a cleanup").
- **Tried and dropped:**
  - `noinline` on `microBumpNormal`, `surfaceCurvature`, `subsurfaceRandomWalk` and
    `volumetricFogLight` (the slowest kernels compiled in `9` and `31 s`): rendering `6`–`34 %`
    slower on most presets, also with only one of the first two marked, and also in presets
    that never run them. With the earlier result for `distanceEstimate()` and `march()`, a real
    call anywhere in the bounce loop costs render speed.
  - The same loop in `surfaceGradient()` (four samples): with the two kept changes the slowest
    kernels compiled in `12` and `20.5 s`, but The Stepwell rendered `7 %` slower, and one
    gallery reference (East Gate) left its tolerance. With a loop in the Grooves bump as well,
    East Gate rendered `6 %` and The Stepwell `3.5 %` slower, and Grooves pictures changed.
  - `surfaceCurvature()` worked out once per hit and handed to the drivers: `44 → 42 s` and
    `92 → 82 s` on top of the loop. With it and every change above but `noinline` (`10` and
    `16 s`), the default scene and seven presets rendered `3`–`9 %` slower than before the step;
    without it, all but the two named above were faster.
  - Not unrolling the fold-pass loops (`#pragma clang loop unroll(disable)`): no change in
    compile time.

### 4D kernels without the 3D loop (step 67c-4b)

- **A kernel compiled for a 4D slice runs the 4D loop and holds no 3D one.**
  `evaluateDistance()` and `colourSources()` choose between `iterate()` and `iterate4D()` on
  the function constant alone. Before, they also read the model's switch from the uniforms, so
  every 4D kernel carried both loops in each copy of the distance function. The renderer picks
  a 4D kernel only for a shape whose slice is on (`PipelineKey(for:)`, from
  `Fractal.usesSlice4D`), and the window keeps the last picture while a new kernel compiles, so
  no 4D kernel ever draws a shape whose slice is off. A kernel compiled with the option forced
  on for such a shape would now draw another shape: `PipelineKeyTests` doesn't force this one
  (`notForced`).
- **Measured** (2026-12-25, M4 Max). Cold compile of one kernel, alone: megastructure options,
  smooth folds, 4D slice, Menger fold and space warp `16.3 → 9.4 s`; every option `136 → 58 s`;
  every option but the 4D slice unchanged at `29 s`. In the app (Debug build, `--control`,
  shaders no build had compiled, the drawer's thumbnails done first): from turning on the 4D
  slice, smooth folds and the Menger fold in `East Gate` to the new shape's first full-size
  sample, `18.0` and `17.5 s` before, `10.0` and `10.0 s` after. A full `scripts/test.sh` run
  after a shader edit: `97` and `99 s` before, `92` and `94 s` after.
- **Render speed:** the default scene and every built-in preset within `2 %` of the old
  shaders, as two runs of the old shaders were of each other (1600 × 1000, 16 samples, best of
  5, two runs each). The one built-in preset with a 4D slice, `Porcelain 4D`, `60.0 → 59.2 ms`
  a sample. Three more 4D scenes made for the timing: the default scene with a slice
  `28.5 → 28.4 ms`, `East Gate` with one `62.6 → 61.4 ms`, `Fossil Reliquary` with one
  `155.8 → 158.5 ms` (`1.7 %` slower in both runs).
- **Pictures:** the gallery sheet differs in 9 pixels of `Porcelain 4D`'s tile by 1 of 255;
  the docs pictures in three, all with a 4D slice: the two 4D Unfold pictures in 8 and 12
  pixels by 1 of 255, `Porcelain 4D` in `3,044` of its `576,000` pixels by at most 11. Compiled
  without fast math, old and new shaders give byte-identical pictures (the gallery sheet and
  those three), so it is the compiler's rounding ("Fewer copies of the distance function"). The
  three docs pictures were rendered anew. `Slice4DTests/threeDAndZeroedFourDMatchOnDefaultScene`,
  which compares a 4D kernel's picture with the 3D kernel's exactly, still passes.

### Compiling kernels in parallel

- **Background compiles run several at once, and one compile serves every caller that wants the
  same kernel** (2026-12-23). A kernel no build has compiled before takes seconds (the largest
  of the built-in presets', `Porcelain 4D`'s, `7.5 s` before step 66a and `12.9 s` after 66b, one after another
  in a Debug test run on M4 Max), and the Studio Drawer's used to compile one at a time, because
  each thumbnail held the single render slot while its kernel compiled. Now `Renderer`'s background compiles
  go through one queue with a lane per core at user-initiated priority (lower priorities are kept
  mostly on the efficiency cores), and `ThumbnailRenderer` compiles before it queues for the
  slot, so a tile whose kernel is ready never waits behind one still compiling.
- **Measured** (M4 Max, 16 cores, Debug build, launched with `--control`, the Studio Drawer open
  on `Presets`, a shader edited first so neither the binary archive nor macOS's own shader cache
  had the kernels): time from launch until the draft thumbnail of all 20 built-in presets was
  shown, `58.6 s` one at a time, `23.0 s` with 4 lanes, `21.8 s` with 8, `18.0 s` with 16; until
  half of them were shown, `36.7 s`, `11.1 s`, `8.6 s` and `5.5 s`. One run each. Metal's
  compiler speeds up far less than the lane count, so the slowest kernels still set the total.
  A launch whose kernels are in the binary archive is unaffected.
- **The window while they compile:** `OrbitBenchmark` (default scene, `2366 × 2280`, full preview,
  no denoise) launched cold gave `17.9 fps` one at a time and `18.0 fps` with 16 lanes, the same
  as warm (`17.8` and `18.0`), 95th-percentile frame gap `70.8 ms` in all four. That view is
  limited by the GPU; a lighter one was not measured.
- **A compile is not cancelled** when its thumbnail scrolls away or the drawer closes: it runs to
  its end and the kernel is kept. The 20 built-in presets need about 10 kernels between them, and
  Vary's mutations change numbers, rarely the options that pick a kernel, so the wasted work is
  bounded.

### Warming the tests' kernels

- **A full test run compiles the kernels it will ask for side by side, at launch**
  (2026-12-23). After a shader edit every kernel is new to macOS's shader cache. A test that
  renders compiles its kernel on the main thread (`renderOffscreen`), and the tests run on the main
  thread, so each compile held up every other test. Measured before the change (M4 Max, 16 cores,
  Debug build, one number in `PathTracer.h` changed first): a full `scripts/test.sh` run took
  `321 s`; the tests asked for 52 different `renderSample` kernels, `381 s` of compiling in all,
  and 33 of them compiled one after another on the main thread for `273 s`. Two other such runs
  took `287 s` and `226 s`; a run with nothing to compile, `44 s`.
- **Later full runs after a shader edit:** `88` and `93 s` after step 67c-1, against `155` and
  `182 s` with the shaders before it; `96`–`105 s` on 2026-12-25 (step 67c-3), `37 s` with
  nothing to compile; `92` and `94 s` with step 67c-4b's change.
- **How:** `KernelList` keeps the kernels a full test run asked for in a file beside the built
  app (`test-kernels.txt`, in the build folder), with how long each took: every `renderSample`
  and `beamPrepass` kernel a test compiled. The test host puts them on the compile queue when it
  launches (`Renderer.warmListedKernels`; until 2027-01-01 the tests ran inside the whole app,
  and its window's renderer started this), slowest first, at low
  priority within the queue so a test awaiting `ensurePipeline` gets the next free lane. Each
  compiled kernel is kept for the run and handed to the renderer that asks for it (one without a
  binary archive, on the same GPU); until 2027-01-01 they were dropped and each renderer compiled
  its own again, which macOS's shader cache answered at once (62 repeat compiles in the measured
  run took `0.0 s` together). A sweep of the tests' own kernels (`TestGPU.kernels(_:for:)`) compiles
  on the same queue, so the two never compile more at once than the queue's lanes; a single
  test kernel (`TestGPU.kernel(_:key:)`) compiles where the test runs. The list is
  learned, not written by hand: a kernel no full run has asked for in 14 days is dropped, and a
  line that doesn't decode, or holds a plane count the shader can't take, is skipped. Only under
  tests, and only on a full run (`scripts/test.sh` sets `TEST_RUNNER_WARM_KERNELS` when no suite
  is named, which the test host sees as `WARM_KERNELS`): a run of one suite would start dozens of
  compiles it doesn't need, and the opt-in sheet and picture suites would fill the list with
  kernels no full run asks for, so such a run neither warms nor adds to the list. The app itself
  has the binary archive for this.
- **One compile per kernel at a time, for every caller:** a caller that wants a kernel another
  thread is compiling waits for that compile, then gets the kernel from macOS's cache, instead of
  compiling it a second time beside the first. It waits only for a compile that is running, and a
  running compile waits for no other kernel's caller (under shader validation only for its turn,
  "One compile at a time under shader validation"), so the wait always ends. This holds in the app too (a frame
  that needs a kernel a background job is compiling).
- **A test that needs many slow kernels compiles them without holding the main thread.**
  `Slice4DTests/unfoldLoopClosesBitIdenticallyAndStaysSolidAtEveryAngle` turns the 4D slice on for
  every built-in preset; with the warm-up alone it still held the main thread for about `50 s`,
  waiting for one kernel after another. It now awaits `ensurePipeline` for all of them first
  (`docs/howto.md`, "Writing a test"), and so do the other tests of `Slice4DTests` and
  `SpaceWarpGPUTests` that render a 4D kernel (step 67c-4a).
- **Measured after** (same Mac and method, the list already learned): `112 s`, `111 s`, `115 s`
  and `113 s` with the warm-up alone; `76 s`, `92 s` and `93 s` with the test change too; `36 s`
  with nothing to compile. Run to run it varies with which test reaches the main thread first.
- **What sets the rest:** the kernels with the 4D slice (measured 2026-12-23; steps 67c-1 and
  67c-4b have since cut their compile times, "Fewer copies of the distance function" and "4D
  kernels without the 3D loop"). In the measured runs macOS's compiler
  used about 14 cores for the first 40 s, then one core for 20 s more on the slowest kernel alone
  (6 planes with the megastructure options, smooth folds, the 4D slice, the Menger fold and a
  space warp): `48 s` compiled by itself, `68 s` beside the others. About 20 of the tests'
  `renderSample` kernels have the 4D slice, and they took about two thirds of the compile time.
- **Tried and not kept** (one run each): compiling the shaders without debug information (the
  same 40 s and 20 s); compiling the quick kernels before the slow ones (`121 s`: a mid-sized
  kernel then came last and a test waited `65 s` for it).
- **Limits:** the first run after the build folder is deleted has no list. Nor has the first
  after `PipelineKey` gains an option (a new function constant): the stored lines no longer
  decode, and that run lists the kernels again. The test-only check
  kernels (`FoldscapeTests/*Check.metal`) are compiled by the tests themselves and are not warmed.
- **A shape's kernel that fails to compile is tried once more, then the app stops** (recommended, owner OK'd,
  2026-12-26; `Renderer.tryingTwice`). macOS starts a fresh compiler process for the next compile,
  so a second try is likely to work. Rejected for now: carrying on without the kernel (the last
  picture and a notice), because the viewport, final renders, videos, thumbnails and probes all
  assume a kernel exists, and each would need its own answer for a failure never seen in a plain
  run.

### One compile at a time under shader validation

- **Launched with Metal shader validation (`MTL_SHADER_VALIDATION`), Foldscape compiles one
  kernel at a time** (recommended, owner OK'd, 2026-12-30). Every compile of an app goes to one
  process of Apple's compiler (`MTLCompilerService`), validation makes each kernel far bigger
  to compile, and side by side they ended that process on a failed memory allocation: at the
  end of Batch E the validated test run could no longer complete. A plain run is untouched and
  still compiles a lane per core.
- **Measured before the change** (2026-12-30, M4 Max, 64 GB, under shader validation, a
  stand-alone tool compiling `renderSample` from the app's built shader library, the
  compiler's memory read once a second as `footprint` reports it):

  | Compiled | Time | Compiler's peak memory | Result |
  |---|---|---|---|
  | 6 planes, no options | `11.4 s` (`1.8 s` plain) | `0.5 GB` | compiled |
  | 6 planes, megastructure options, smooth folds, 4D slice, Menger fold, space warp, alone | `49 s` (`9.5 s` plain) | `1.5 GB` | compiled |
  | five of the tests' kernels, one after another | `13`–`115 s` each | `2.5 GB` at most | compiled |
  | every option (no test asks for it) | `491 s` | `6.8 GB` | compiled |
  | 16 of the tests' kernels side by side | all failed at `190 s` | `5.8`–`6.3 GB` when last read | the compiler ended 4 times |

  Between compiles the compiler's memory fell back to about `0.3 GB`, so compiles in a row
  don't add up. Side by side, each compiler process lived `35`–`40 s`, and Metal had already
  tried again by itself before giving up ("after multiple retries"), each time with all 16.
  Where the compiler's limit is was not found: the readings were about 6 s apart there, and
  its crash reports give address space (`10`–`11 GB`), not memory used.
- **How:** `CompileLimit.shared` is one lock that every compile Foldscape starts takes in that mode: the
  renderer's shape kernels (queued or on the calling thread), its fixed kernels, the binary
  archive's, the denoiser's, and the tests' own (`TestGPU`). The compile queue has one lane
  then, so the window's compile still goes ahead of thumbnails'. A full test run doesn't warm
  its learned kernels in that mode, and adds nothing to the list (`KernelList.forTestRun`): the
  times there would be the instrumented kernels'.
- **Measured after** (2026-12-31, same Mac): the whole suite under shader validation ran to its
  end in `1588 s` with no failed compile and no crash of the compiler, the first complete run
  since the end of Batch D (`4644 s` then, with 15 crashes of the compiler, one of which
  stopped a test); part of its kernels were in macOS's shader cache from validated runs of two
  suites just before.
- **Not done:** letting a failed compile fail its test instead of stopping the app (the
  2026-12-26 rule above stays); validating only some kernels by pipeline name
  (`MTL_SHADER_VALIDATION_ENABLE_PIPELINES`: the kernels are built without a label, so every
  variant has one name).
- **Limits, in that mode only:** what Apple's frameworks compile for themselves (MetalFX's
  denoiser, SwiftUI) is outside the limit. A caller on the main thread waits for the kernel
  being compiled: a new renderer's fixed kernels, a new denoiser, a flush of the binary
  archive. A test with a time limit can run out there.
- **Not tried:** two or three at a time. The largest of the tests' kernels took `2.5 GB` alone
  and the compiler's limit is not known.
