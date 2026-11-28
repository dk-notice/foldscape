# Shadertoy reference shaders

Working GLSL versions of what Foldscape is aiming for. Use them as the known-good visual target and as
the reference implementation of `map()` (→ `distanceEstimate()` in Metal).

- `kifs_preview.glsl` — single pass (Image tab). Direct sun, soft shadows, cheap AO. Roughly step 3–4.
- `kifs_pt_bufferA.glsl` + `kifs_pt_image.glsl` — two-pass progressive path tracer with next event
  estimation and thin-lens depth of field. Roughly steps 5–8.
  Setup: Buffer A's iChannel0 = Buffer A; Image's iChannel0 = Buffer A.

GLSL → Metal notes: `vec3` → `float3`, `mat2` multiplication order differs (GLSL `v *= m` is a
row-vector multiply), `mix` is the same, `fract` is the same, `mod` differs for negatives (`fmod`).
