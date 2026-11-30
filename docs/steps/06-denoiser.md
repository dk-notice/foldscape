# Step 6 — Denoiser

## What was built

- **6a, guide images and a denoised preview.** The main kernel also writes four guide images from
  each camera ray's first hit (`Shaders/Guides.h`): depth, motion, normal, albedo. While moving,
  each half-size preview frame is one fresh sample that Apple's MetalFX denoiser cleans and
  enlarges to the window (`Renderer/Denoiser.swift`). **Denoise** switch in the Render section;
  **Albedo** (⌘6) and **Motion** (⌘7) debug views show two of the guide images.
- **6b, the still picture.** A second, full-size denoiser cleans the running sum while refining.
  The picture fades from denoised to raw: denoised share = 1 − log₂(samples) ÷ 7, so all
  denoised at 1 sample, half at about 11, raw from 128 (the denoiser then stops). View → Denoise (⌘D).
- **6c, measurements, review fixes, docs.**

## What MetalFX needs (found by trying, macOS 26 SDK)

- Class `MTLFXTemporalDenoisedScaler` (classic Metal; there's a Metal 4 twin we don't use).
  Input-to-output scale 1×–3× on this Mac; we use 2× (preview) and 1× (still).
- **All seven inputs are required** (the debug layer stops on a missing one): colour, depth,
  motion, normal, diffuse albedo, specular albedo, roughness. Our surfaces are matte, so
  specular albedo is a constant 0 and roughness 1, filled once (`GuideImages`).
- Built for a noisy **one-sample** image each frame; it averages over time itself.
- Exposure: a 1×1 texture holding the post exposure (`Post.exposureScale`, default ×1.1).
- `preExposure` = samples in the colour sum. MetalFX uses it to compare frames, but the output
  comes back **still scaled** like the input: the present pass divides it (first try was 118
  steps too bright).

## Key decisions

- **Motion vectors.** `ViewportRenderer` keeps last frame's camera (`previousCamera`, the Double
  `OrbitCamera`, never written to the model). The shader projects each first-hit point (or the
  sky's direction) through both cameras; conventions in `docs/math.md`, "Guide images".
  Measured while orbiting, 12 frames, error vs a clean render: ours 7.8, reversed 12.7, none 12.0.
- **Edits with no motion** (fractal, light, material, size, debug view, Denoise): the preview
  denoiser's memory is wiped. Measured keeping it during drags: better only for sun brightness
  (15.8 vs 17.3); worse for sun direction (16.6 vs 14.9; shadows lag) and shape (17.8 vs 15.8).
- **Jitter.** Preview frames shift every pixel by one Halton (2, 3) offset; MetalFX wants it with
  the opposite sign to ours (measured, small but consistent). The still accumulation keeps step 5's
  per-pixel random spread: a frame-wide Halton spread converged worse (1.07 vs 0.87 at 512 samples).
- **Fade to raw, not always denoised** (owner chose 2026-11-28). Error vs a 4096-sample render,
  800×600: raw 20.8 / 9.6 / 3.3 / 1.2 at 1 / 4 / 32 / 256 samples; denoising the average
  10.7 / 8.0 / 4.9 / 4.1 (it levels off: it smooths away real detail); the fade 10.7 / 7.3 / 3.3 / 1.2,
  at the best blend at every count. Also tried feeding the denoiser fresh samples while still:
  no better, and it needs the worse frame-wide jitter.
- **Guide images in the same kernel**, behind a uniform (`writesGuides`). Writing them costs
  nothing measurable (43.9 vs 44.3 ms), so no function constant. Still 126 pipelines.
- **Tests stay on the raw image.** Offscreen renders pass no denoiser inputs and get exactly
  step 5's samples; furnace and reference images unchanged. No stored denoised image: MetalFX
  is Apple's code and may change with macOS.
- **Toggling Denoise restarts the picture**, like switching debug views. (Review: it throws away
  samples even past 128, where it changes nothing. Kept simple.)

## Timings (M4 Max, GPU time per frame)

| Scene | Full 2304×1800 raw | denoised | Preview 1152×900 → full, raw | denoised |
|---|---|---|---|---|
| Default | 43.8 ms | 57.9 | 10.0 | 14.8 |
| 20 iterations, 7 planes | 86.4 | 100.5 | 19.6 | 24.7 |

The full-size denoiser runs only for the first 128 samples (about 7 s on the default scene).

## Tests

- `GuideImageTests`: motion and depth checked against camera maths done in Double on the CPU
  (rebuilding each point from depth); the two matrices given to MetalFX reproduce depth and pixel position.
- `DenoiserTests`: one denoised sample beats one raw sample against a 256-sample render (6.2 vs
  10.2; test allows up to 0.75×); the fade schedule's shape.

## Gotchas

- MetalFX returns its output scaled by `preExposure`; divide yourself.
- A denoiser made with `requiresSynchronousInitialization` false is quick to create but slow for
  its first frames while it compiles in the background (warm it up before timing).
- The motion guide must not divide by a point's distance in front of last frame's camera when
  that's ≤ 0 (behind it): such points get no motion.
- The horizontal bands in the default view are the fractal's mirror symmetry (the Normals view
  shows them too), not a denoiser artefact.

## Try in the app

- Drag to orbit with Denoise on, then off (⌘D): clean vs grainy while moving.
- Let go: clean at once, sharpening over a few seconds as it fades to raw.
- Presets → Coral, or Iterations 20: the raw preview is grainiest there.
- View → Motion (⌘7) and drag: red is moving right, green moving down.
