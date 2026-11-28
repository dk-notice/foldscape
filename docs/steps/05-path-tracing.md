# Step 5 — Progressive path tracing

## What was built

- **5a, accumulation.** Each frame adds one sample per pixel to a running sum in an `rgba32Float`
  texture; a second pass (`presentImage`) divides, tone maps and writes the drawable. Any change to
  the scene, debug view or window size restarts. Refining stops at the **Samples** target (Render
  section; 16–16384, default 1024) and the GPU rests. Sample 0 aims at pixel centres, later samples
  at random points in the pixel (anti-aliasing). The key bottom-left shows
  `312 / 1024 samples · 18.4 ms per sample`.
- **5b, the path tracer.** A port of `reference/shadertoy/kifs_pt_bufferA.glsl`: matte surfaces, next
  event estimation toward a sun with an angular size, sky light, cosine-weighted bounces. Step 2's
  soft-shadow trick and ambient occlusion are gone. New model parts `Lighting` (sun azimuth,
  elevation, size, brightness, colour; sky brightness, horizon and zenith colours; bounces 1–8) and
  `Material` (the sandstone colours; no UI until step 7). Inspector **Light** section.
- **5c, preview vs refine.** A change restarts at half resolution per axis, stretched to the window
  (about 4× faster); after 0.15 s without changes it restarts at full resolution. Debug views skip
  the preview. The key shows `preview (half resolution) · 9.8 ms per frame` meanwhile.

## Key decisions

- **Undoable vs viewing choices.** Lighting and material are part of the scene: saved, undoable
  (undo now covers everything but the camera). The samples target is a viewing choice like the
  debug view: not saved, not undone.
- **Bounces are a uniform, not a function constant.** Measured at 1440×1800, default scene, 3 bounces:
  26.5 ms per sample as a uniform, 26.25 baked in (about 1%). A constant would have made 126 × 8 =
  1008 pipelines. The loop runs to `MaxBounces` (8) and stops at `LightingUniforms.bounces`.
- **Debug views stay in the main kernel.** Compiled without them: 26.3 ms vs 26.4 (about 0.5%).
- **Colours have no inspector controls.** A colour picker sends a stream of changes with no clear
  start and end, which doesn't fit one-drag-one-undo-step. They're editable in a saved file.
- **Random numbers depend only on pixel and sample number** (`Random.h`, PCG hash). Offscreen renders
  are exactly repeatable, so the Shaded reference image (256 samples) compares tightly.
- **Sun brightness doesn't change with its size** (as in the reference): resizing the sun only
  softens shadows. Camera rays see a soft glow around the sun, not a disc.
- **One frame on the GPU at a time.** A heavy scene takes ~90 ms a sample; with the usual three
  frames queued, the first preview after a change waited behind them.
- **Shaders split by concept**: `Marcher.h`, `PathTracer.h`, `DebugViews.h`, `Random.h`,
  `Present.metal`; `Render.metal` keeps the kernel.

## Timings (M4 Max, GPU time per sample)

| Scene | 2304×1800 (full window) | 1152×900 (preview) |
|---|---|---|
| Default | 46 ms | 10 ms |
| 20 iterations, 7 planes | 88 ms | 20 ms |

The macOS GPU watchdog cancels work that hogs the GPU for seconds; one sample per frame is far below
that, so no tiling. Offscreen renders commit 8 samples per command buffer.

## Tests

- **Furnace** (`FurnaceTests`): sun off, sky 1 everywhere, 8 bounces, values read from the raw
  accumulation. A white box comes out at exactly 1 (no light created or lost); a grey (0.5) box at
  0.5; the white fractal at least 98% of the sky (some paths don't escape its crevices in 8 bounces).
  Within a pixel of a box edge the normal blends two faces and an occasional bounce hits the next
  face (measured: 9 of 19 200 pixels); the grey-box test allows that.
- **Reference images:** Normals unchanged. Shaded re-approved by the owner (2026-11-28), path traced
  at 256 samples.
- Lighting/material tolerant decoding and clamping; a light drag is one undo step; undoing a load
  restores lighting and material.

## Gotchas

- `git checkout <file>` to undo a temporary measurement edit would also throw away uncommitted work in
  that file. Copy the file to the scratchpad and restore from there.
- Sampling a texture in Metal needs `access::sample`; `access::read` has no `sample()`.
- Linear filtering of `rgba32Float` (the preview stretch) relies on the GPU supporting 32-bit float
  filtering, which Apple Silicon Macs do.
- Two menu presses sent back to back by Claude's automation sometimes lose the second; repeat it.

## Try in the app

- Watch the default view refine: grainy at first, smooth after a few seconds, then "done".
- Drag to orbit: a softer, faster picture while moving, sharp again a moment after you stop.
- Light → Sun elevation 60: front-lit, bright sandstone. Sun size 0: hard shadow edges; 15: very soft.
- Bounces 1 (direct light only: dark crevices), then 5 (crevices fill with warm light).
- Sky brightness 0: only the sun lights the shape. ⌘Z undoes each change.
- Presets → Coral or Cathedral: step 4 presets open with the reference's light.
