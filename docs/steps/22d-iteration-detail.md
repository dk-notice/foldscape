# Bug: iterations past 12 changed nothing (2026-12-01)

Raising Iterations above 12 left the picture the same, even zoomed in very close on the default
Fractal Dodecahedron.

## Cause

Not a lost setting: the kernel for every iteration count (a function constant) was built and used.
The marcher's hit test counts a ray as on the surface once the distance estimate is under a width
with a floor for float rounding (`surfaceTolerance` in `Shaders/Marcher.h`). That floor was
10⁻⁶ × (1 + |p|), about 2.4·10⁻⁶ near the shape. At scale 2.75 each iteration's detail is 2.75 times
smaller: iteration 13's is about 2·10⁻⁶ across, so it lay inside the floor and the marcher stopped
on a slightly fatter surface instead of seeing it.

The floor has been there since step 5b. It only began to show with step 17b's default (scale 2.75):
at the old default's scale 2, iterations up to about 18 are larger than the floor.

## Fix

- Hit floor 10⁻⁷ × (1 + |p|): two float steps of a coordinate near the shape (one step between 1
  and 2 is 1.2·10⁻⁷).
- Normal offset floor (`normalOffset`, also the bounce and shadow rays' hit width) 10⁻⁶ × (1 + |p|),
  still 10× the hit floor. No speckles in shaded close-ups at 64 samples.
- No reference image changed: the floor only matters when the pixel's width is below it, i.e.
  closer than about 10⁻³ in a 1000-pixel-tall window.

## Test

`IterationDetailTests`: zooms in on the default scene the way scrolling does (probe the surface
under the middle, orbit it from 10× closer, repeat) to 10⁻⁴ away, renders the normals view at
160 × 100, and counts pixels that change from 12 → 13 and 13 → 14 iterations. Before the fix
13 → 14 changed 23%; after, 96% (limit 60%).

## Known limit: float

Past about 14 iterations at scale 2.75 nothing more can appear. The formula multiplies a point's
rounding error (about 10⁻⁷) by the scale every iteration, so by iteration 16 the result is noise;
from 10⁻⁵ away the shaded close-up turns flat and blocky whatever the count. Detail at 15–20
iterations would need double-float arithmetic in the formula (`docs/ideas.md`, Camera, "Deep-zoom
precision"). Lower scales allow more iterations (the error grows by the scale each time); only
scale 2.75 was measured.

## Checked on screen

The default scene saved 10⁻⁴ from its surface (shaded): at 12 iterations plain boxes; at 14 every
box breaks into fine new tiles; 20 looks like 14 at that distance.

## Try in the app

Scroll in on the default shape until the boxes are large (camera distance about 10⁻⁴), then step
Iterations from 12 to 14: the surface gains a finer layer at each step.
