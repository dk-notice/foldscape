# Bugs

<!-- template:start intro -->
Known faults that are not fixed yet. A small one can be fixed in a `/light-step` session; a
bigger one gets a `/next-step` session of its own ("Kind of session" there). An entry says what
was seen, where and when, whether it has been reproduced, and a first guess at the cause. A
fixed bug is deleted from here in the commit that fixes it. Limits accepted on purpose are not
bugs: they are under "Known limits" on the feature's page in
[features/](features/).
<!-- template:end intro -->

- **Studio thumbnails look noticeably different from the real scene when selected (owner reported 2026-12-17).**
  Seen in the Studio Drawer (`Presets`, `Forms`, `Vary`, `Pins`): e.g. `Obsidian Geode` reads as dark
  charcoal with sparse dots in its thumbnail vs warm copper-brown with glowing ember cavities in the
  viewport; `Kintsugi Basalt` and `Tidal Monolith` show similar shifts.
  **Likely causes (`Foldscape/Renderer/ThumbnailRenderer.swift`):**
  1. **Resolution-coupled marcher stop (`pixelRadius`):** thumbnails render at `112 × 84` (~15–20×
     coarser per axis than a Retina viewport), so rays stop far earlier on the outer shell before
     entering fine cavities/creases, shifting both silhouette detail and `Cavity`/`Creases` colors.
  2. **Low sample count (`12` raw samples, no denoiser):** emissive crevices and glossy/water
     reflections are severely under-sampled compared to the 256-sample denoised viewport.
  **Options for a follow-up session:** (1) *(Recommended)* decouple or tighten thumbnail marcher
  detail (`pixelRadius` / higher Retina thumbnail size like `224 × 168`) and raise sample count (e.g.
  32–48 samples or progressive refinement / denoised thumbnails) for live `Forms`/`Vary`/`Pins`/user
  presets, and consider bundling or higher-sample disk-caching the 14 static built-in preset
  thumbnails so they match the real scene closely; (2) keep live rendering only, at `224 × 168` and
  ~32 samples with tighter `pixelRadius`.
