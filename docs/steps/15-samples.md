# Step 15 — Samples test

No app change. Sheets and clips to choose new sample numbers; step 16 applies them.

## What was built

- `FoldscapeTests/SampleSheets.swift`, an **opt-in test** (off unless `TEST_RUNNER_SAMPLE_SHEETS=1`; kept
  for step 27, shiny materials, to re-check these numbers):
  - `sheets()`: four scenes (Default, Megastructure, Coral, Default with aperture 0.04) at 1600×1000.
    One run to 1024 samples, fed to the still denoiser after every sample as the window does; at
    4, 8, 12, 16, 32, 64, 128, 1024 it presents three versions: **raw** (final renders, video),
    **window** (the denoised → raw fade), **denoised** alone. Each is compared with a 4096-sample raw
    render. A sheet per scene: 400×250 crops at one render pixel per sheet pixel (shrinking hides grain),
    8× difference images, numbers; plus `numbers.md`.
  - `clips()`: Default and Megastructure orbiting 20° in 3 s at 60 fps, quarters at 8 / 12 / 16 / 32
    samples, per-frame noise seeded as `VideoRender` does, H.264.
- Run: about 6 min for the sheets, 2 min for the clips. Output in
  `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeSamples`.

## Results (M4 Max, macOS 26)

Mean difference from the 4096-sample render in 8-bit steps, and the share of pixels off by more than 8:

| Default scene | 4 | 8 | 12 | 16 | 32 | 64 | 128 | 1024 |
|---|---|---|---|---|---|---|---|---|
| Raw | 8.9 (35 %) | 6.2 (22 %) | 5.0 (16 %) | 4.4 (12 %) | 3.1 (5.5 %) | 2.2 (2.0 %) | 1.6 (0.5 %) | 0.6 (0 %) |
| Window | 5.2 (19 %) | 4.5 (13 %) | 4.0 (11 %) | 3.7 (8.9 %) | 2.9 (4.7 %) | 2.2 (1.8 %) | = raw | = raw |
| Denoised | 5.5 (21 %) | 4.9 (17 %) | 4.7 (16 %) | 4.6 (16 %) | 4.4 (15 %) | 4.3 (15 %) | 4.3 (15 %) | 4.2 (14 %) |

- Raw halves its error per 4× samples, as Monte Carlo should. The window's fade beats both raw and
  denoised alone up to ~32 samples: window at 12 ≈ raw at ~20.
- **Denoised alone levels off** (it smooths away real detail): worse than raw from ~32 on, every scene.
- **Wide aperture is the hard case:** raw 4.1 (8.5 % over 8) at 128, clean only by ~1024. The denoiser
  does badly on blur: denoised error *rises* from 4 to 8 samples (12.2 → 14.6), and the window's fade is
  slightly worse than raw at 64 (6.0 vs 5.8). Likely cause: the guide images are one sharp ray per pixel
  while the picture is blurred (`docs/ideas.md`, guide images averaged over lens samples).
- Megastructure (large flat walls) and Coral are easier than the default; the denoiser helps
  Megastructure most (denoised ≈ window up to 16).
- **The numbers disagree with the eye:** the owner sees no difference between 12 and 128 in the window,
  where 11 % vs 0.5 % of pixels are "over 8". A one-pixel error of 8/255 on a Retina screen is often
  invisible, and denoiser errors look like plausible surface rather than grain. The chosen numbers are on
  the cautious side; they hold up for zoomed or printed finals.
- Full table: rerun the test (`numbers.md`).

## Decisions (owner, 2026-11-30: "use the numbers you suggest")

- **Window sample target:** default 1024 → **256**; choices 16, 32, 64, 128, 256, 1024, 4096, 16384.
- **Final render:** choices from **32** (adds 32 and 64 as drafts); default 1024 → **256** (1024 for
  wide-aperture scenes).
- **Video:** choices from **8** (adds 8 and 12); default 256 → **32**.
- **No denoised final render** (worse than raw from ~32 samples, and finals start at 32+).
  Denoised video drafts stay "not wanted" (4 denoised ≈ 8–12 raw, and it smears detail).
- Step 16 also checks the window's fade with a wide aperture (end it sooner when the aperture is
  wide?), measured with this test.

## Try

Nothing in the app. To see the sheets again: the command in the test file's comment.
