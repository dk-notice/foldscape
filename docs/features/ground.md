# Ground

## What it does

A level, matte ground under the fractal that catches its shadows and lights it a little from below.
It is endless (out to the horizon) or a disc, and is seen from above only.

| Endless, touching the shape | Disc (radius 3) |
|---|---|
| ![An endless ground under the default shape](../images/feature-ground-endless.jpg) | ![A disc under the default shape](../images/feature-ground-disc.jpg) |

Both pictures are the default scene with Show ground on, so the ground sits at the shape's lowest
point. For an endless ground melting into the horizon, see the fog pictures on
[Sky and fog](sky-and-fog.md).

## How to use it

Inspector → Light tab, **Ground** section. Every row: [controls.md, Light tab](../controls.md#light-tab).

- **Show ground:** the ground appears touching the shape's lowest point (measured on the picture
  shown).
- **Height** (±5 on the slider, ±20 typed) and **Touch Shape**, which measures the lowest point
  again: use it after moving or changing the fractal.
- **Color** (mid grey by default), **Shape** (Endless or Disc) and the disc's **Radius** (0.5–20 on
  the slider, 0.1–50 typed). A disc is centered under the fractal's [placement](placement.md), so it
  moves with it.
- Reset puts color, shape and radius back and keeps whether it shows and its height (it also makes
  a half-dissolved ground whole).

Double-clicking the ground focuses the lens on it, and ⌘-double-click orbits a spot on it, like the
shape ([controls.md, In the picture](../controls.md#in-the-picture)). Frame Shape and Get Out ignore it.

The ground is saved and undone (Show ground and Touch Shape are one undo step each). It goes with the
light: the mixer's B carries it, and the timeline blends it. With a ground on both ends, height, color
and radius blend straight and Endless ↔ Disc switches at halfway. With a ground on one end only, it
**dissolves** in or out.

## How it works

The ground is the plane y = height. A ray meets it after one division, so every ray tests it directly
and keeps whichever is nearer: the plane, or the fractal found by marching
([math.md, "Sphere tracing"](../math.md#sphere-tracing)). The fractal is still marched only inside
its [bounding ball](../math.md#the-bounding-ball), so an endless ground costs no more than a disc, and
its edge is exact. A disc is the same plane, ending at its radius.

Its settings reach the shader inside the lighting uniforms (`LightingUniforms` in `SharedTypes.h`),
because shadow rays test it as well as camera rays.

Only rays going down meet it; rays going up pass through. So a camera under the ground doesn't see it (the shape still gets the light that
bounces off its top), and parts of the shape below the ground are never shadowed by it.

A ground hit is shaded like the shape: matte, facing straight up, with shadow rays to the sun and
every light, and bounces. Shadow rays are blocked by it, so it can shadow the shape too. With the
ground off, nothing in the shader changes (the reference pictures stayed the same).

**The lowest point** (Show ground, Touch Shape) is measured by the renderer with small probe pictures
looking straight up from below the shape: a narrow view from far below (backing off if the shape
fills it), then a wider and a narrow one close under the lowest point found so far. Each pass stops up to half a pixel short of the surface,
so the passes refine it to about 0.001 × the fractal's size. If the shape changes while measuring,
it measures again.

**Dissolving:** a blend with a ground on one end gives it a hidden amount between 0 and 1. Each ray
(camera, bounce and shadow alike) passes through it with chance 1 − amount, so the average shows the
ground partly there, shadows included. The random number is drawn only when a ray meets a part-way
ground, so every other picture keeps its random numbers and renders still repeat exactly. Show
ground (off, then on) makes a dissolved ground whole again.

**Probes and debug views:** the pointer's surface probe sees the ground (double-click focus,
⌘-double-click, scrolling towards the pointer). Frame Shape, Get Out and the lowest point measure the
shape alone, with the ground switched off in their copy of the scene. The Normals, Depth and
Albedo [debug views](../how-it-works.md#debug-views) show it, and the denoiser's guides see it.

## Files

- Model: `Foldscape/Model/Ground.swift` (settings, ranges, the hidden amount); blending in
  `Blend.swift`.
- Renderer: `GroundUniforms+Ground.swift` (the disc's center under the placement),
  `Renderer+CameraProbes.swift` (`lowestPoint`, and the probes that switch the ground off).
- Shaders: `Foldscape/Shaders/Ground.h` (`groundDistance`); the ground hit in `radiance()` and the
  shadow rays in `PathTracer.h`; `DebugViews.h` (`groundBeforeShape`); the focus probe in
  `Render.metal`.
- Interface: `Foldscape/UI/Inspector+Ground.swift`, `AppState+Ground.swift` (Show ground, Touch
  Shape).

## How it was checked

- `GroundTests` (a bare box over a grey 0.5 ground, so expected values are arithmetic): far ground
  under a white sky shows its color (0.5); the box's shadow is black and the lit ground is albedo ×
  sun × sin 45°; a white ground lights the box's sides more than a black one; a disc ends at its
  radius; from below, the picture's corners (rays that miss the box) are exactly as without a ground; an off ground changes
  nothing.
- `GroundModelTests`: round trip, older files (no ground), clamping, blends (both ends, one end,
  neither), the mixer and timeline carry it, the GPU values (off when hidden or dissolved, the disc
  under the placement).
- `GroundUndoTests`: Show ground measures and sets the height in one undo step; Touch Shape moves
  only the height (and keeps it when nothing is measured); showing again makes a half-dissolved
  ground whole.
- `GroundRenderTests`: the lowest point of a lifted, enlarged box and of a box tilted 20° on an edge,
  both within 0.003; the surface probe finds the ground but Frame Shape gives the same camera with or
  without it; Normals and Depth show it; the furnace with a white box on a white ground and with a
  white ground far below (exact); a half-dissolved ground averages halfway and repeats exactly.
- The opt-in `GroundSheets` renders the option sheet the look was chosen from (matte, endless, with
  an optional disc).
- Gallery and reference pictures unchanged with the ground off.
- On screen: the Ground section's controls (Show ground, Height, Touch Shape, Color, Endless / Disc,
  Radius) were checked by hand in the app after step 24b (2026-12-02); they work.

## Not checked

- The cost of a ground was not measured.

## Known limits

- Matte only. A mirror or water ground is planned (step 30b, [plan.md](../plan.md)).
- A disc has a hard edge.
- A shadow on far ground is only as sharp as one ground pixel there (by design: a ground hit sets
  the footprint later rays use).
- A bounce ray still marches the fractal to its bounding ball even when the ground is nearer (a
  possible speed-up, not measured).
- ⌘-double-clicking the endless ground near the horizon makes a point far away the orbit center; ⌘0
  resets the camera.
- A hidden, half-dissolved ground (Keep Mix part-way through a dissolve) shows as ticked with no
  amount control; untick and tick Show ground to make it whole.
- Show ground and Touch Shape measure the picture shown: while mixing towards another shape, that is
  the mixed shape's lowest point, set into end A's ground.

## History

[Step 24a](../steps/24a-ground-renderer.md) (the ground in the renderer, the option sheet),
[24b](../steps/24b-ground-scene.md) (the ground in the scene: the Ground section, Touch Shape,
blending, probes).
