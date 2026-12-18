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
  **Size** (Window size and × 2 to × 4, HD, 4K, 8K, Custom), **Samples** (32 to 2048, default 128)
  and **Format**.
- Below the choices, an estimate: `5760 × 3600 · about 4 min · 0.5 GB of memory`
  (for a PNG; 16-bit formats need more). While the dialog opens it times a short trial render, so
  for a moment the time reads "measuring time…" (see How it works). If the size isn't the
  window's shape, it adds that the height shows the same and the sides show more (or less).
- Below 128 samples the dialog adds: "Draft: a little grainy. The window looks cleaner below 128
  samples because it's denoised; the file isn't."
- **Render…** asks where to save. It suggests a dated name such as "Obsidian Geode 2026-12-01 at
  19.42.07.png" (the scene file's name, or "Foldscape" before the scene is saved), so a second
  render never asks to replace the first.
- While it runs, a strip at the top of the picture shows `Final render 3840 × 2160 · 312 / 1024
  samples · 4 min left`, with **Stop & Save** (finish the sample under way, then save what's done)
  and **Cancel** (stop without saving). The Dock icon shows a progress bar too.
- When it's saved, the strip says `Saved “name.png”` with **Show in Finder**. macOS shows a
  notification when Foldscape isn't the front app.
- **File → Open** a PNG or HEIC made by Foldscape and its scene comes back. The picture isn't a
  scene file, so Save then asks where to save.

What gets rendered is the scene as it is once you have chosen where to save (always the Shaded
view, with every light even while Solo is held): the scene as the inspector shows
it, blended towards the mixer's B if you are mixing ([Mixer](mixer.md)). Edits made after that
don't change the render.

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
sample number, never from the tile. A tiled render is exactly what one untiled pass would give, bit
for bit. The whole picture's sum of samples is kept in GPU memory (16 bytes a pixel), because
chromatic aberration reads across tile edges. 8K is about 530 MB for that alone.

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
128 samples while a render runs. Classic Metal has no job priorities; pausing is the workaround.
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

- Model: `Foldscape/Model/FinalRenderSettings.swift` (sizes, samples, formats, the draft rule),
  `ExportEstimate.swift` (the time estimate's arithmetic and measured save costs),
  `RenderFileName.swift` (the dated name), `SceneFile+Image.swift` (the scene inside a picture).
- Renderer: `Foldscape/Renderer/FinalRender.swift` (tiles, jobs, stop; `present` hands a video frame's picture to be written while the next renders), `FinalImage.swift` (the
  formats), `ExportTrial.swift` (the estimate's trial render); the kernel itself is the window's ([Rendering](rendering.md)). Grain:
  `Foldscape/Shaders/Present.metal`.
- Interface: `Foldscape/UI/FinalRenderDialog.swift`, `AppState+FinalRender.swift` (start, stop,
  save, notifications), `FinalRenderStrip.swift`, `DockProgress.swift`.

## How it was checked

- `FinalRenderTests`: a tiled render with ragged edge tiles equals one untiled pass; a PNG equals
  the offscreen picture (with grain and vignette) and carries its scene; Stop keeps whole samples;
  Cancel while paused throws and keeps nothing; saving before `run()` throws `notRendered`;
  `startFinalRender` clears stale `unsavedFinalRender` and retry-save guards overlapping calls;
  `FinalImage.Picture.takeImage()` drops its GPU texture after copying; every format writes its file (PNG 16-bit within
  1/255 of the PNG, HEIC within 2/255 on average with a gain map present, EXR values past white and
  its scene beside it).
- `GrainSizeTests`: grain is one pixel up to 1800 pixels tall (a short picture matches the top of a
  tall one); in a picture 4 × taller neighbouring pixels share their grain, with the same spread.
- `FinalRenderSettingsTests`: a size too big for 16384 shrinks both sides alike.
- `SampleSettingsTests`: the draft note starts where the window stops denoising (128).
- `RenderFileNameTests`: the name's format, and a second later is another name.
- `ExportEstimateTests`: the estimate's arithmetic (pixels, samples, frames, 16-bit saves,
  movies); the trial picture keeps the export's shape at about 640 × 360's pixel count; a video's
  trial takes up to eight frames, first and last included; the trial costs more
  for a close view than a far one; no scenes gives no estimate; a video's saves overlap the next frame, and where saves outlast renders, three at once set the pace, while a still is always render plus save.
- Guess against actual, in the app on an M4 Max (default scene, window idle): the old guess was
  0.67 × the real time for HD at 64 samples and 4K at 32. The trial (without the 1.1) gave
  0.84–0.88 × for stills, and the first trial after the GPU had idled 1.7 ×, which the warm-up
  cured (one-off, export timing a).
- On screen (step 12c, computer use): quitting during a final render with unsaved edits, **Save
  What’s Done and Quit**, then Cancel at the next question: the app stayed and the render carried on.
- Checked by hand (`v2.0`, 2026-12-16): typing a custom width without pressing Return and clicking
  Render… committed the new width; progress strip, pause while orbiting, resume on release, and
  HDR (HEIC) highlights in Preview all worked as described.

## Not checked

- How close the time estimate comes is not tested (timings on a busy test machine don't repeat):
  only the one-off comparison above, on one Mac and the default scene.
- The Save panel's suggested name can't be driven from a test or background computer use.

## Known limits

- One render at a time, and not while a video renders.
- During a final render the window stops refining at 128 samples.
- The quit question during a final render doesn't close with Escape.
- If the file can't be written, the render is kept and the strip offers **Save as PNG 16-bit…**;
  closing the strip gives it up. That dated name uses the time of the retry, not of the render.
- Above about 8K the memory adds up quickly: the dialog's estimate says how much.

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
  per pixel of HD. (export timing a)
- **Grain's reference height is 1800 pixels** (`GrainReferenceHeight`), so the window's grain looks
  as it did before final renders existed. (step 10)
- **Final renders get a dated name; videos keep the scene's name.** The date (macOS screenshot
  style) stops a second render asking "Replace?". Videos don't get one, because choosing the same
  movie again is how a stopped video resumes. (step 27a)
- **Small traps in the image code:** a `CGImage` with 32-bit float components and `noneSkipLast`
  fails to create (use `premultipliedLast` with alpha 1); XMP written with a custom prefix reads
  back by the same `prefix:name` path without registering the namespace again; `thread` is a Metal
  keyword, so no kernel parameter may be called that. (step 10)
