# Step 1b — Ray-march a sphere

Since then: the sphere became the KIFS (step 2) and the lighting the path tracer (step 5). The marcher
decisions below still hold.

## What was built

The kernel now reads `generateRay → march → shade` (sky on a miss). The shape is a unit sphere at the
origin, lit by the debug sky's sun plus a soft sky fill. The default window is 1440×930 points, the
shape of the owner's 16" MacBook Pro screen (1728×1117).

## Key decisions

- **Formula boundary:** only `Shaders/DistanceEstimate.h` knows the shape (today's list of its functions
  is in `docs/architecture.md`). The marcher, normals and shading only call it.
- **Bounding ball instead of a max distance.** The camera can be up to 10,000 units out, so a fixed cutoff
  would hide the shape. `intersectBounds()` clips each ray to a ball of `boundingRadius`: rays that miss
  it skip marching, and the march stops when it leaves. The intersection uses the ray's closest approach
  to the origin, not the textbook quadratic, which cancels to noise in float at large distances.
- **Hit tolerance = one pixel's width at distance t** (`pixelAngle × t`, from `docs/math.md`), floored at
  `1e-6 × (1 + |p|)` so it never drops below float resolution.
- **256 max steps.** A sphere needs 10–30; fractal crevices need more. Running out of steps counts as a hit
  (as in the reference shader) so crevices won't show pinholes.
- **`march` returns `t`, step count and why it stopped** (`MarchEnd`), ready for 1c's debug views.
- **Normals:** tetrahedron finite differences (Inigo Quilez, "Normals for an SDF"): 4 samples instead of 6.
  The offset is one pixel wide with a floor of `1e-5 × (1 + |p|)`, 10× the hit floor, because a
  difference of nearly equal numbers needs more headroom above rounding.
- **Linear light.** Shading is linear; the output format encodes (since step 9 the window is 16-bit
  float linear, offscreen renders are sRGB).
- **One sun:** the sky and the lighting use the same sun direction (today `LightingUniforms.sunDirection`),
  so the visible sun and the light agree.

## Try in the app

- Scroll far out (thousands of units): the shape shrinks to a dot but never disappears.

## Known limits

- The normal is undefined (NaN) at the shape's exact centre. Controls can't put the camera there.
