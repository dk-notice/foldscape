# Shadertoy reference shaders

Working GLSL versions of what Foldscape is aiming for. Use them as the known-good visual target and as
the reference implementation of `map()` (→ `distanceEstimate()` in Metal).

- `kifs_preview.glsl` — single pass (Image tab). Direct sun, soft shadows, cheap AO. Roughly step 3–4.
- `kifs_pt_bufferA.glsl` + `kifs_pt_image.glsl` — two-pass progressive path tracer with next event
  estimation and thin-lens depth of field. Roughly steps 5–8.
  Setup: Buffer A's iChannel0 = Buffer A; Image's iChannel0 = Buffer A.
- `folded_megastructure_*.glsl` — from https://www.shadertoy.com/view/M3SGWK: a fly-through where
  folds with no scale copy one modelled slab-and-ring object. Its `fractal_position()` is built as
  fold-stack options (step 11b; the Megastructure preset reproduces it). Its tunnel, rings texture,
  camera light and sky are still parked in `docs/ideas.md`. Tabs: `common`, `rings` (2D pattern buffer used as texture), `digits` (debug
  number printer), `image` (the 3D scene). Channel setup is inferred, noted at the top of `image`.

GLSL → Metal notes: `vec3` → `float3`, `mat2` multiplication order differs (GLSL `v *= m` is a
row-vector multiply), `mix` is the same, `fract` is the same, `mod` differs for negatives (`fmod`).
