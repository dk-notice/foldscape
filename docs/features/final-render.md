# Final render

## What it does

Saves the picture as an image file, at any size up to 16384 pixels a side, with as many samples as
you choose. The render runs in the background while the window stays usable. It is the window's
picture rendered again, larger and cleaner, with the same look. Formats: PNG, 16-bit PNG, HDR
(HEIC) and OpenEXR.

![The default scene, rendered like a final render](../images/default.jpg)

The default scene at 960 × 600 with 512 samples. The pictures in these docs are raw like a final
render unless a caption says otherwise (`scripts/docs-pictures.sh`).

## How to use it

- **File → Render Final Image… (⌘R)**, or the toolbar's **Render…** button, opens the
  dialog. Its rows are in [controls.md, Render Final Image](../controls.md#render-final-image):
  **Size** (Window size and × 2 to × 4, sizes of the locked shape, destinations, Custom: see
  below), **Samples** (32 to 2048, default 128),
  **Adaptive sampling** (on by default: stops shooting samples on clean backdrop and flat areas while
  keeping full samples on noisy crevices, metals, and out-of-focus edges) and **Format**.
- Below the choices, an estimate: `5760 × 3600 · up to about 4 min · 0.6 GB of memory`
  (for an adaptive PNG; turning Adaptive sampling off shows `about 4 min` and 4 bytes per pixel less
  memory; 16-bit formats need more). While the dialog opens it times a short trial render, so
  for a moment the time reads "measuring time…" (see How it works). If the size isn't the
  shape of the window's picture (the locked shape, under an [aspect lock](aspect-lock.md)), it
  adds that the height shows the same and the sides show more (or less).
- Below 128 samples the dialog adds: "Draft: a little grainy. The window looks cleaner below 128
  samples because it's denoised; the file isn't."
- **Render…** asks where to save. It suggests a dated name such as "Undertow 2026-12-01 at
  19.42.07.png" (the scene file's name, or "Foldscape" before the scene is saved), so a second
  render never asks to replace the first. If the last render couldn't be saved and is still in the
  strip, **Render…** first asks `The last final render isn’t saved`: Cancel or **Render Without
  Saving**.
- While it runs, a strip at the top of the picture shows `Final render 3840 × 2160 · 312 / 1024
  samples · 4 min left`, with **Stop & Save** (finish the sample under way, then save what's done)
  and **Cancel** (stop without saving). The Dock icon shows a progress bar too.
- When it's saved, the strip says `Saved “name.png”` with **Show in Finder**. macOS shows a
  notification when Foldscape isn't the front app.
- **File → Open** a PNG or HEIC made by Foldscape and its scene comes back. The picture isn't a
  scene file, so Save then asks where to save.
- **Scripted exact-size PNGs:** when launched with `--control`, `scripts/control.sh render <path.png> <width> <height> <samples> [adaptive|uniform]` runs the same `FinalRender` pipeline at any size without opening a dialog ([Control channel](control-channel.md)).

What gets rendered is the scene as it is once you have chosen where to save (always the Shaded
view, with every light even while a Solo is on): the scene as the inspector shows
it, blended towards the mixer's B if you are mixing ([Mixer](mixer.md)). Edits made after that
don't change the render.

### Sizes that follow the aspect lock

The **Size** menu has four groups, here and in Render Video ([Timeline and
video](timeline-and-video.md)):

1. **Window size** and its multiples (× 2 to × 4; a video, × 2). Under an
   [aspect lock](aspect-lock.md) the window's picture has the locked shape, so these do too.
2. **Sizes of the locked shape**, small to large. The short side is 1080, 2160 or 4320 pixels
   (a video: 720, 1080 or 2160) and the long side follows the shape, to the nearest even pixel:
   locked to an upright `3:4`, `Instagram Grid (1080 × 1440)`, `3:4 (2160 × 2880)` and
   `3:4 (4320 × 5760)`. A size with a side over 16384 pixels is left out (a still under a
   Custom lock near `4:1` gets two sizes). With no lock they are the `16:9` sizes: HD, 4K and 8K (a video: 720p,
   HD, 4K).
3. **Destinations of another shape** than the locked one; all of them with no lock.
4. **Custom**, any width and height.

The destinations, each listed in group 2 when the lock has its shape, turned the same way:

| Destination | Pixels | The lock's shape |
|---|---|---|
| iPhone Wallpaper | 1320 × 2868 | iPhone, Portrait on |
| Instagram Portrait | 1080 × 1350 | `5:4`, Portrait on (`4:5`) |
| Instagram Grid | 1080 × 1440 | `4:3`, Portrait on (`3:4`) |
| Reels | 1080 × 1920 | `16:9`, Portrait on (`9:16`) |
| MacBook | 3456 × 2160 | `16:10` |
| Ultrawide | 3440 × 1440 | `2.39:1` |

A size of another shape than the window's picture renders the same height of the scene and
more or less at the sides; the estimate line says which. The dialog remembers the last size
while the app runs. If the lock changes to a shape whose list no longer has that size, the
menu goes back to Window size; a destination, Custom and the window's sizes are in every list
and stay chosen.

## How it works

**The same kernel, in tiles.** A final render gives a frozen copy of the scene to the window's
renderer, in 512 × 512 tiles. One GPU job starts at 1 tile (so heavy scenes never trip the GPU
watchdog on the first batch) and ramps up towards about 60 ms of work: short enough that macOS never
cancels it as stuck, and that the window's frames fit in between. After each job the next one's
size is adjusted towards 60 ms. Every tile gets sample 1, then every tile sample 2, and so on, so
the picture is even whenever it stops. During save, `FinalImage.Picture.takeImage()` releases each
GPU texture immediately after copying pixels to CPU memory so GPU textures aren't held across
ImageIO compression.

**Tiles never show.** Each pixel's random numbers come from its place in the whole picture and the
sample number, never from the tile. A non-adaptive tiled render is exactly what one untiled pass
would give, bit for bit. Adaptive renders are tested equal whatever the tiling too. The shaders a
render needs are compiled in the background before its first job. The whole picture's sum of samples is kept in GPU memory (16 bytes a
pixel), because chromatic aberration reads across tile edges. 8K is about 530 MB for that alone.

**Adaptive sampling (default on).** When **Adaptive sampling** is checked and the target exceeds
`16` samples (`FinalRenderSettings.adaptiveMinSamples`), `renderSample` also maintains Welford's
online per-pixel RGB(+glow) `M2` variance in a 4-byte-per-pixel `r32Float` texture (~33 MB at 4K,
~133 MB at 8K, released as soon as the render finishes). After sample 16 (an exact 4 × 4
Owen-scrambled Sobol prefix) and every 16 samples thereafter, `evaluateAdaptiveBlocks`
(`AdaptiveExport.metal`) computes each 8 × 8 block's perceptual display-referred relative standard
error (`exposureScale × stdErr / max(0.05, sqrt(exposedMean) + 0.5 × exposedMean)`). When a block's
RMS error is at most `0.018` and its worst pixel is within `2.5 ×` that ceiling, the block freezes
at its current sample count in an `r16Uint` block-count texture so every thread in that 8 × 4 SIMD
group skips future samples together, and `FinalRender` stops dispatching tiles with zero active
blocks left. Once finished (or on **Stop & Save**), `normalizeAdaptiveAccumulation` divides every
pixel's sum by its block's actual sample count so `Present.metal` stays unchanged (`sampleCount = 1`)
for chromatic aberration, glow, PNG 8/16-bit, HDR HEIC, and OpenEXR. Unchecking **Adaptive sampling**
(or choosing 16 samples or fewer) runs the exact uniform path bit for bit.

**Raw, never denoised.** From 128 samples the window shows the raw average too
([Rendering](rendering.md)), so a final render at the window's size and sample count is exactly the
window's picture with HDR highlights off. Below 128 the window still mixes in the denoiser's
picture, which is why it looks cleaner than the file.

**The time estimate comes from a trial render.** When the dialog opens, the scene is rendered
small (about 640 × 360 pixels at the picture's shape, 8 samples) through the final render's own
code, after one untimed warm-up of the same size. Its GPU time per pixel per sample, times 1.1 for
the gaps between jobs, times the picture's pixels and samples, is the render; saving adds a measured
0.03 s per megapixel (PNG) or 0.07 s (PNG 16-bit, HEIC, EXR). Changing size or samples only
rescales the number; a change of shape runs the trial again. If the trial fails, the time is
left out. The code: `ExportTrial` (the trial) and `ExportEstimate` (the arithmetic).

**Sharing the GPU.** The render waits whenever the window shows its moving preview (the strip then
says "paused while the window moves"), so orbiting stays smooth, and the window stops refining at
128 samples while a render runs. Stop ends the wait: the sample under way is finished even while
the window moves. Classic Metal has no job priorities; pausing is the workaround.
While rendering, the app tells macOS it is doing work you asked for, so the Mac doesn't sleep when
idle.

**The formats** all go through Apple's ImageIO, from the same present pass as the window (post
included; [Lens and post](lens-and-post.md)):

| Format | What it holds |
|---|---|
| PNG | 8-bit sRGB: the window's picture with HDR highlights off. Scene inside. |
| PNG 16-bit | The same in 16 bits per color: no banding if it is edited heavily elsewhere. Scene inside. |
| HDR (HEIC) | The 16-bit picture as the base, plus a gain map made from the same picture with highlights up to 4 × white (the window's limit). Preview and Photos show the highlights on an HDR screen and the ordinary picture elsewhere. Quality 0.95. Scene inside. |
| OpenEXR | Half float, linear sRGB: the light before the tone curve (exposure, glow, vignette and chromatic aberration only), clamped to finite half-float headroom (`65,000`) so highlights never write `+INF`, for finishing in another app. The scene goes beside it as `name.exr.json`. |

For the HDR file the base image is Foldscape's own: left to itself, ImageIO tone maps the HDR
picture its own way, which came out noticeably darker.

**The scene inside** is the same JSON as a scene file ([Files and presets](files-and-presets.md)),
stored as standard XMP metadata (`foldscape:scene`; in a PNG an iTXt chunk). Other apps keep it and
ignore it.

**Grain follows the picture's size.** Grain is one pixel across up to 1800 pixels tall, then
`height ÷ 1800` pixels across, equally strong. So a 4K render's grain looks like the window's when
both are seen at the same size.

## Files

- Model: `Foldscape/Model/FinalRenderSettings.swift` (a size in pixels, samples, formats, the draft rule),
  `ExportSizes.swift` (the Size menu's groups under a lock, and the destinations),
  `ExportEstimate.swift` (the time estimate's arithmetic and measured save costs),
  `RenderFileName.swift` (the dated name), `SceneFile+Image.swift` (the scene inside a picture).
- Renderer: `Foldscape/Renderer/FinalRender.swift` (tiles, adaptive convergence loop, jobs, stop; `presentedFrame(as:)` hands a video frame to be written while the next renders), `FinalImage.swift` (the
  formats), `ExportTrial.swift` (the estimate's trial render); the kernel itself is the window's ([Rendering](rendering.md)). Adaptive helpers: `Foldscape/Shaders/AdaptiveExport.metal`. Grain:
  `Foldscape/Shaders/Present.metal`.
- Interface: `Foldscape/UI/FinalRenderDialog.swift`, `ExportSizePicker.swift` (the Size menu,
  shared with the video dialog), `AppState+FinalRender.swift` (start, stop,
  save, notifications), `FinalRenderStrip.swift`, `DockProgress.swift`.
- Tests: `FinalRenderTests` (tiling, formats, Stop, Cancel, saving), `GrainSizeTests`,
  `FinalRenderSettingsTests` (the size cap), `ExportSizesTests` (the sizes under every lock),
  `SampleSettingsTests` (the draft note),
  `RenderFileNameTests`, `ExportEstimateTests` (the estimate's arithmetic and trial).

## Known limits

- One render at a time, and not while a video renders.
- During a final render the window stops refining at 128 samples.
- The quit question during a final render doesn't close with Escape.
- Quit while a kept render is being saved again from the strip waits for that file, then goes on
  quitting; if the save fails again the app stays open with the strip
  (`FinalRenderTests.aRetriedSaveUnderWayTellsQuitHowItEnded` holds the answer Quit waits for,
  not the quit itself).
- If the file can't be written, the render is kept and the strip offers **Save as PNG 16-bit…**;
  closing the strip gives it up. That dated name uses the time of the retry, not of the render.
- Above about 8K the memory adds up quickly: the dialog's estimate says how much.

Not verified:

- How close the time estimate comes is not tested (timings on a busy test machine don't repeat):
  only the one-off comparison in Decisions, on one Mac and the default scene.
- The Save panel's suggested name can't be driven from a test or background computer use.
- The Size menu's dividing lines weren't seen: background control reads a menu's items without
  opening it ([hand checks](../hand-checks.md)).

## Decisions

- **Never denoised.** Against a 4096-sample render, the denoiser alone stops improving (error
  about 4.3 of 255 from 32 samples up, default scene at 1600 × 1000) while raw keeps falling (3.1
  at 32, 1.6 at 128): denoised is worse than raw from about 32 samples, where the choices start.
  Raw also makes the file equal the window's picture from 128 samples; `FinalRenderTests` checks
  a PNG against the offscreen picture, exactly. (steps 10, 15)
- **Samples run from 32 to 2048 and default to 128** (they were 128–16384 defaulting to 1024, then
  32–16384 defaulting to 256 in step 16; updated 2026-12-18). 32 and 64 are drafts; 128 is where
  direct-lit scenes are spotless raw and where the window's denoiser fade reaches 0 (`isDraft`
  turns off); emissive indirect-bounce scenes (`Obsidian Geode`, `Bioluminescent Cavern`) and wide
  apertures can step up to `256–2048` while dropping multi-hour `4096–16384` stops (measurements in
  [Rendering](rendering.md), Decisions). (steps 15, 16; owner, 2026-12-18)
- **The draft note's 128 is the window's number, kept in two places.** The model can't import the
  renderer, so `FinalRenderSettings.windowRawFromSamples` repeats where
  `ViewportRenderer.denoisedWeight` reaches 0; `SampleSettingsTests` fails if they drift apart.
  (step 16)
- **Random numbers come from the pixel's place in the whole picture** (`FrameUniforms.tileOrigin`
  shifts each tile's threads), so tiling can never show. Tile origin, output format and grain size
  are uniforms, not function constants: no new pipelines. (step 10)
- **The whole sum stays in GPU memory although the work is tiled,** because chromatic aberration
  reads across the picture, so the present pass needs all of it at once. (step 10)
- **One GPU job at a time, awaited, about 60 ms each** (`FinalRender.jobMilliseconds`,
  `commitAndWait`): the main thread is never blocked, the window's frames fit between jobs, and no
  job runs long enough for macOS to cancel it. (step 10)
- **The render pauses only while the window is in preview and still drawing**
  (`RenderProgress.isFollowingTheMouse`). Preview alone isn't enough: a window minimised mid-drag
  never leaves preview, and the render would wait for ever. (step 10)
- **A size Metal can't allocate fails with a message** (`makeAccumulationIfPossible`) instead of
  crashing, and a failed save keeps the render. (step 10)
- **The HEIC's base picture is written by Foldscape, not derived by ImageIO**
  (`kCGImageDestinationEncodeIsBaseImage`, then `…GenerateGainMapWithBaseImage`): ImageIO's own
  base came out noticeably darker. The HDR picture must go through
  `CGImageCreateCopyWithContentHeadroom(4, …)`, or the gain map comes out empty. (step 10)
- **HEIC is compared on averages in the tests.** It is lossy with half-resolution colour: in a
  tiny noisy test picture single pixels differ from the PNG by up to about 35 of 255. (step 10)
- **An EXR's scene goes in `name.exr.json`, not `name.json`,** which may be the user's own scene
  file. (step 10)
- **The time estimate times a trial render instead of scaling the window's time.** The window's time
  per frame includes its denoiser below 128 samples (65 ms against 41 at 3440 × 2148) and runs
  about 1.4 × faster per pixel than the tiled export, so the old guess was 0.67 × the real time
  once the window had settled, and right only by chance while it was still denoising. The trial is timed in GPU time, because the
  window's frames run between its jobs; 0.23 megapixels, because 240 × 135 measured twice the time
  per pixel of HD. Measured on an M4 Max (default scene, window idle): the trial without the 1.1
  gave 0.84–0.88 × the real time for stills; the first trial after the GPU had idled gave 1.7 ×,
  which the warm-up cured. (export timing a)
- **Grain's reference height is 1800 pixels** (`GrainReferenceHeight`), so the window's grain looks
  as it did before final renders existed. (step 10)
- **Final renders get a dated name; videos keep the scene's name.** The date (macOS screenshot
  style) stops a second render asking "Replace?". Videos don't get one, because choosing the same
  movie again is how a stopped video resumes. (step 27a)
- **Adaptive export sampling threshold (`0.018` block-RMS with `2.5×` single-pixel spike guard, `16`-sample minimum/interval).** Measured on M4 Max (2026-12-21, `1280 × 800` GPU time at 128s / 256s; `400 × 250` 128s RMSE vs. 1024s reference in 8-bit steps): `Default` `1.27×` / `1.76×` (`0.83 → 1.02` RMSE), `Megastructure` `1.82×` / `3.51×` (`1.36 → 1.79`), `Gold Metal` `1.25×` / `1.55×` (`2.21 → 2.31`), `DOF 0.04` `1.12×` / `1.40×` (`1.09 → 1.26`), while noisy emissive scenes (`Obsidian Geode` `7.42 → 7.42`, `Bioluminescent Cavern` `12.97 → 12.97`) keep full samples on active crevices with `0.97–1.01×` runtime. Strict single-pixel max over a `10 × 10` halo was measured and rejected: variance-of-variance kept smooth fractal faces running to 128 samples and only froze sky blocks already skipped by the beam prepass. Never exposed as a viewport quality toggle. (step 62)
- **The sizes of a locked shape come from one rule, not a table per shape** (step 75;
  recommended, owner OK'd, 2026-12-31): a short side of 1080, 2160 or 4320 pixels (a video: 720,
  1080, 2160), the long side from the lock's ratio, rounded to the nearest even pixel so a video
  needs no further rounding. For `16:9` it gives HD, 4K and 8K exactly, and it covers Custom
  shapes. A size over 16384 pixels is left out instead of being listed and then shrunk.
- **A destination is only a pixel size; its shape is the lock's** (step 75). One counts as the
  locked shape when its ratio is within 1 % (`ExportSizes.sameShapeTolerance`): the iPhone's
  screen is 9 : 19.55 against the lock's 9 : 19.5, and 3440 × 1440 is 2.389 : 1 against 2.39 : 1;
  the lock's two nearest shapes are 6 % apart. The different-shape note uses the same 1 %.
- **Destinations of other shapes stay in the menu** (step 75; recommended, owner OK'd,
  2026-12-31), below the locked shape's own sizes: an iPhone wallpaper can be rendered without
  changing the lock, and the note says the sides will differ. The rejected alternative listed
  only matching sizes.
- **"MacBook" is 3456 × 2160** (step 75; recommended, owner OK'd, 2026-12-31): the `16:10` part
  of a 16-inch MacBook Pro's 3456 × 2234 screen (Apple's tech specs). No MacBook screen with a
  notch is `16:10` as a whole, and macOS scales a wallpaper to fill.
- **The control channel's `video` size names don't follow the lock** (step 75): `size=hd` means
  1920 × 1080 whatever the window is locked to, so the same line always means the same video.
- **Small traps in the image code:** a `CGImage` with 32-bit float components and `noneSkipLast`
  fails to create (use `premultipliedLast` with alpha 1); XMP written with a custom prefix reads
  back by the same `prefix:name` path without registering the namespace again; `thread` is a Metal
  keyword, so no kernel parameter may be called that. (step 10)
