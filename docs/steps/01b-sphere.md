# Step 1b — Ray-march a sphere

## What was built

The kernel now reads `generateRay → march → shade` (sky on a miss). The shape is a unit sphere at the
origin, lit by the debug sky's sun plus a soft sky fill. The default window is 1440×930 points, the
shape of the owner's 16" MacBook Pro screen (1728×1117).

## Key decisions

- **Formula boundary:** `Shaders/DistanceEstimate.h` holds `distanceEstimate(p)` and `boundingRadius`,
  nothing else. Step 2 replaces that file. The marcher, normals and shading only call those two.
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
- **Linear light + sRGB drawable.** The drawable is `.bgra8Unorm_srgb`, so the GPU encodes on write.
  Shading is linear. The sky's colours were picked as screen values, so `sky()` converts them with the
  exact sRGB curve, and the sky looks the same as in 1a.
- **One sun:** `sunDirection()` is shared by the sky and the lighting, so the visible sun and the light agree.

## Try in the app

- Default view: a ball lit from the right (the sun is behind it, up and to the right), shadow side bluish.
- Drag round to the other side: the sun is behind you and the ball is fully lit.
- Scroll in until the surface fills the window: smooth, no speckle.
- Scroll far out (thousands of units): the ball shrinks to a dot but never disappears.

## Known limits

- **Inside the ball** (distance < 1 with the target at the origin) the screen is one flat colour: the first
  distance sample is negative, so the march "hits" at the camera. Expected for now.
- The normal is undefined (NaN) at the shape's exact centre. Controls can't put the camera there.
- No shadows or ambient occlusion yet; those come with path tracing (step 5).

## Gotchas met

- macOS can restore a window's last size, so a new `defaultSize` may not show on a machine that has run the
  app before. Clearing the app's saved settings (`defaults delete local.foldscape.Foldscape`) before
  launching showed the new size.
