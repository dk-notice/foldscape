# Step 24a — Ground in the renderer

The first half of step 24 (ground). 24a puts a ground into the shader and renders an option
sheet; 24b puts the chosen ground into the model and the Light tab.

## What was built

- `Shaders/Ground.h`: the plane y = height. Where a ray meets it is one division
  (`groundDistance`), so every ray tests it directly and keeps whichever is nearer, the plane or
  the fractal's march. Kinds (`GroundMode`): off or matte. A radius above 0 makes it a disc round
  `centre` (x, z); 0 is endless.
- `GroundUniforms` sits in `LightingUniforms` (`SharedTypes.h`), because shadow rays test it too.
- `PathTracer.h`: in `radiance()`, a ground hit is a matte surface with normal +y and the
  ground's colour (next event estimation, bounces, extra lights as for the shape). Shadow rays
  (`reachesSky`, `reachesPoint`) are blocked by it.
- `Renderer.encodeSample`, `renderAccumulation`, `renderOffscreen` take an optional `ground`.
  Nothing in the app passes one yet: until 24b only tests and the sheet do.

## Decisions and why

- **A plane met exactly, not a second shape for the marcher.** The plan feared an endless
  ground would break the bounding ball (rays only march inside it). It doesn't: the fractal still
  marches only inside its ball; the plane needs no marching. So an endless ground costs the same
  as a disc, and its edge is exact.
- **Seen from above only.** Rays going down meet it, rays going up pass through. A camera under
  the ground sees the shape as if there were none (no blank wall), and parts of the shape below
  the ground are never shadowed by it.
- `noGround` is `1e30`, not `INFINITY`: Metal's fast maths may assume no infinities, and with
  `INFINITY` the comparisons failed and no ground showed.
- Off changes no float: every reference and gallery picture is unchanged.

## Tests

- `GroundTests` (a bare box over a ground at y = −2, grey 0.5, so expected values are arithmetic):
  a far ground point under a white sky is 0.5; the box shades its foot; the box's shadow is
  black and the lit ground is albedo × sun × sin 45°; a white ground lights the box's sides
  more than a black one; a disc ends at its radius; from below, rays that miss the box are
  exactly as without a ground; off changes nothing.
- `SharedTypesTests`: the new layout (ground at 224, `LightingUniforms` 272 bytes).
- `GroundSheets` (opt-in): `TEST_RUNNER_GROUND_SHEETS=1 scripts/test.sh GroundSheets` renders
  the option sheet to `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeGround/ground-options.png`:
  default scene and Megastructure, high and low sun, plus the default from low down (horizon);
  columns: no ground, matte grey / warm / dark, grey disc, grey sunk in. The ground
  height is the shape's lowest point, measured by a focus probe looking straight up from below.

## The owner's pick (2026-12-01, from the sheet)

**Matte, endless, with an optional disc.** Shadow-only (the sky behind, darkened by the shadows:
a compositing "shadow catcher") was on the sheet and was dropped, and its code removed; it looked
almost like no ground. "Sunk in" barely differs from touching: a height control covers it.

## Known limits (for 24b or 25)

- Debug views (normals, depth, steps) and the surface probe don't see the ground yet (24b; Frame
  Shape and Get Out must keep ignoring it).
- The ground's colour isn't clamped on its way to the GPU: 24b clamps it in the model (above 1 it
  would reflect more than it receives).
- A bounce ray marches the fractal to the bounding ball's exit even when the ground is nearer;
  stopping at the ground is a possible speed-up, to be measured before it's done.
- A ground hit sets the hit width later rays use (one pixel's footprint there), so a shape's
  shadow on far ground is resolved to about a ground pixel: as fine as can be seen, by design.
- An endless ground meets the sky in a hard line at the horizon; fog is step 25.
- A disc has a hard edge.
