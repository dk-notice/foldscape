# Step 16 — New sample settings

Step 15's choices (owner, 2026-11-30), applied. No rendering change: a render at a given count is
exactly what it was.

## What was built

| | Choices | Default |
|---|---|---|
| Window (toolbar) | 16, 32, 64, 128, 256, 1024, 4096, 16384 | 1024 → **256** |
| Final render | **32, 64**, 128 … 16384 | 1024 → **256** |
| Video | **8, 12**, 16, 32 … 4096 | 256 → **32** |

- `FinalRenderSettings.isDraft` (below 128): the dialog notes that the window looks cleaner there
  because it's partly denoised, and the file isn't. 128 is `windowRawFromSamples`, where the window's
  fade (`ViewportRenderer.denoisedWeight`) reaches 0; a test keeps the two together (the model can't
  import the renderer).
- `VideoRenderSettings.isDraft` (below 32, or half size): the "Draft" line in the video dialog moved
  from below 128, so the new default isn't called a draft.

## Key decisions

- **Wide-aperture fade check dropped** (owner agreed): step 15 found the window's fade worse than raw
  only between ~48 and 128 samples, by ~4 %: a few seconds while settling. Parked in `docs/ideas.md`.
- The movie size estimate still doubles below 128 samples: grainier frames compress worse (14b's
  measurement), so it stays.
- No denoised final render (step 15).

## Tests

`SampleSettingsTests`: each default is in its choices; the final-render draft line sits where the
window stops denoising; the video draft rule.

## Try in the app

- The toolbar says 256 samples; the window settles there and the GPU rests.
- File → Render Final Image…: Samples 256; choose 32 or 64 and a draft note appears.
- File → Render Video… (needs two timeline keys): Samples 32, no "Draft" line; choose 8–16 or tick
  "Draft: half size" and it appears.
