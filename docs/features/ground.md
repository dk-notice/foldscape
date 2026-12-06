# Ground

## What it does

A level ground under the fractal that catches its shadows and lights it a little from below.
It is endless (out to the horizon) or a disc, and is seen from above only. It is matte, or has a
shine: a mirror, brushed metal, still water, a polished floor. It is flat, or has ripples: water
in a breeze, rings spreading from the shape, rippled sand.

| Endless, touching the shape | Disc (radius 3) |
|---|---|
| ![An endless ground under the default shape](../images/feature-ground-endless.jpg) | ![A disc under the default shape](../images/feature-ground-disc.jpg) |

Both pictures are the default scene with Show ground on, so the ground sits at the shape's lowest
point. For an endless ground melting into the horizon, see the fog pictures on
[Sky and fog](sky-and-fog.md).

| A mirror | Brushed | Dark and polished, like still water |
|---|---|---|
| ![The default shape on a mirror ground](../images/feature-ground-mirror.jpg) | ![The same ground at Roughness 0.3](../images/feature-ground-brushed.jpg) | ![A dark polished ground](../images/feature-ground-water.jpg) |

These three are seen from lower down (pitch 12°), where a reflection shows best. The mirror is a
light grey ground (0.8) at Metal 1, Roughness 0; brushed is the same at Roughness 0.3; the third
is a near-black blue-green at Metal 0, Roughness 0.

| Ripples: Waves | Rings | Choppy |
|---|---|---|
| ![The dark polished ground with wave trains running one way](../images/feature-ground-ripples-waves.jpg) | ![The same with rings spreading from under the shape](../images/feature-ground-ripples-rings.jpg) | ![The same with an irregular, choppy surface](../images/feature-ground-ripples-choppy.jpg) |

The dark polished ground again with Ripples 0.1 at the starting size (0.3), in each pattern.

## How to use it

Inspector → Light tab, **Ground** section. Every row: [controls.md, Light tab](../controls.md#light-tab).

- **Show ground:** the ground appears touching the shape's lowest point (measured on the picture
  shown). If no shape is in sight, or it keeps changing while it is measured (more than three
  times), the ground keeps its old height; a lowest point below −20 is held at −20.
- **Height** (±5 on the slider, ±20 typed) and **Touch Shape**, which measures the lowest point
  again: use it after moving or changing the fractal.
- **Color** (mid grey by default).
- **Roughness** (0–1; 1 is matte) and **Metal** (0–1), which work as on the
  [surface](surface.md). A new ground is matte. Recipes: a mirror is Metal 1, Roughness 0 with a
  light color (the color tints the reflection, and a dark one dims it); raise Roughness for
  brushed metal; still water or polished stone is Metal 0, Roughness 0 with a dark color, whose
  reflection is faint seen from above and strong from a low camera.
- **Ripples** (0–0.3 on the slider, up to 1 typed): how steep the waves are; 0 is flat. **Ripple
  size** (0.02–5 on the slider, 0.01–10 typed): the length of the longest waves, in the scene's
  units. **Pattern:** Waves run one way, as wind raises them (along the world's x axis); Rings
  spread from under the fractal and flatten outwards; Choppy has no direction. Ripples show best
  on a ground with a shine, where the sun glitters on them at any Roughness. On a matte ground they show as light and
  shade, like rippled sand.
- **Shape** (Endless or Disc) and the disc's **Radius** (0.5–50 on
  the slider, 0.1–50 typed). A disc is centered under the fractal's [placement](placement.md), so it
  moves with it.
- Reset puts color, roughness, metal, ripples, ripple size, pattern, shape and radius back and keeps whether it shows and its height (it also makes
  a half-dissolved ground whole).

Double-clicking the ground focuses the lens on it, and ⌘-double-click orbits a spot on it, like the
shape ([controls.md, In the picture](../controls.md#in-the-picture)). Frame Shape and Get Out ignore it.

The ground is saved and undone (Show ground and Touch Shape are one undo step each). It goes with the
light: the mixer's B carries it, and the timeline blends it. With a ground on both ends, height, color,
roughness, metal, radius and ripples blend straight, the ripples' size on a log scale, and Endless ↔ Disc
and the ripples' pattern switch at halfway. When one end is flat, the other end's ripple size and
pattern are used all the way, so its ripples just grow. With a ground on one end only, it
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

A ground hit is shaded like the shape, facing straight up, with shadow rays to the sun and
every light, and bounces. Shadow rays are blocked by it, so it can shadow the shape too. With the
ground off, nothing in the shader changes (the reference pictures stayed the same).

**The shine** is the fractal's own ([Surface](surface.md), "The shine"; `Gloss.h`), given the
ground's Roughness, Metal and color: mirror facets, a highlight from each light, a bounce off a
facet or out of the matte layer. A ground at Roughness 1 and Metal 0 doesn't go there: it runs
the matte lines it always had, so its pictures kept every bit.

One thing differs from the fractal. **A bounce off the ground's mirror facets doesn't use up one
of the path's bounces** (Light tab, Bounces). So what shows in the ground gets as many bounces of
light as the same thing seen directly, and the reflection of the shape is lit as the shape is.
Such a bounce leaves upwards, so the next thing the ray meets is the shape or the sky, never the
ground again, and a path grows by at most as many rays as it had.

**Ripples** don't raise the ground: it stays the flat plane, and only the way it faces is tilted
at each point by the slope of a wave pattern (a bump map, the usual way to draw water). So
ripples change what the ground reflects and how light falls on it, not where rays meet it. Each
pattern is a sum of waves whose slope is worked out directly (`Ground.h`):

- **Waves:** a handful of wave trains within 35° of the x axis, each shorter one a little less steep.
- **Rings:** one circular wave about the point under the fractal's placement, half as steep 12
  wave lengths out as at the middle.
- **Choppy:** a few layers of smooth random bumps ("value noise"), each finer and turned.

Ripples is the slope's root mean square (for Rings, at the middle); Ripple size scales the whole
pattern.

Far away a wave is smaller than a pixel, and its tilts would differ from sample to sample
without ever settling. So each wave **fades out as the pixel's footprint on the ground nears
its length** (from a quarter of a wave per pixel to a whole one; the footprint is longer along
the view at a low angle), and a shiny ground is made rougher there by the tilt taken away, which is
what the hidden waves do on average. Far water is a soft sheen. That added roughness stops
where a non-metal's shine would start to fade out (Roughness 0.7), so rough water still reflects.

A ray leaving a tilted ripple can point down into the plane. It is turned back up (its
direction mirrored in the plane), as the next wave would send it, with no light lost or gained.
With Ripples 0 none of this runs.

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
Albedo [debug views](../how-it-works.md#debug-views) show it, and the denoiser's guides see it
(a shiny ground's mirror color and roughness too). Normals shows the ripples' tilt, and the
denoiser's guides have it.

## Files

- Model: `Foldscape/Model/Ground.swift` (settings, ranges, the hidden amount, the ripples);
  blending in `Blend.swift`.
- Renderer: `GroundUniforms+Ground.swift` (the disc's center under the placement; matte or shiny),
  `Renderer+CameraProbes.swift` (`lowestPoint`, and the probes that switch the ground off).
- Shaders: `Foldscape/Shaders/Ground.h` (`groundDistance`; the ripples: `rippledNormal` and the
  three patterns); the ground hit in `radiance()` and the
  shadow rays in `PathTracer.h`; the shine in `Gloss.h`; `DebugViews.h` (`groundBeforeShape`); the focus probe in
  `Render.metal`.
- Interface: `Foldscape/UI/Inspector+Ground.swift`, `AppState+Ground.swift` (Show ground, Touch
  Shape).

## How it was checked

- `GroundTests` (a bare box over a grey 0.5 ground, so expected values are arithmetic): far ground
  under a white sky shows its color (0.5); the box's shadow is black and the lit ground is albedo ×
  sun × sin 45°; a white ground lights the box's sides more than a black one; a disc ends at its
  radius; from below, the picture's corners (rays that miss the box) are exactly as without a ground; an off ground changes
  nothing.
- `GroundTests`, with a shine (a white polished metal ground, so a mirror):
  - the ground shows the sky's brightness from the mirrored direction, within 0.02 (a sky that
    brightens with height, seen from a camera 30° up, at four pixels near the picture's sides);
  - the picture in the ground is the picture a camera mirrored below the ground takes with no
    ground, upside down: at most 1 ground pixel in 50 differs (pixels on the outline);
  - with two bounces the reflected grey box is lit, not black: the mirror used up no bounce;
  - at Roughness 0.5 the reflection is blurred: pixels a mirror shows as pure sky darken, pixels
    it shows as pure box lighten;
  - a metal ground at Roughness 0.2: its brightest pixel is within 3 pixels of where a mirror
    would show the sun, and over 10 times brighter than a matte ground there;
  - on the grey ground, Roughness 0.5 changes the picture, but a roughness too near 1 for the
    shader to tell from 1 gives the matte picture, value for value.
- `GroundTests`, with ripples:
  - Ripples 0 gives the flat picture value for value, whatever size and pattern say (matte and
    mirror);
  - each pattern on a white mirror changes more than 1 pixel in 20 under a sky that brightens
    with height, and under an even white sky no ground pixel is brighter than the sky and the
    ground's mean stays above 0.9;
  - ripples of the smallest size (too small for a pixel) blur the box's reflection, as a rough
    ground does;
  - on a matte ground in a low sun, ripples make some points over 10 % brighter than the flat
    ground and some over 10 % darker.
- `GroundModelTests`: round trip, older files (no ground; a ground with no shine stays matte and
  flat), clamping, blends (both ends, one end, neither; the ripples' rules, and a flat end
  taking the other's size and pattern), the mixer and timeline carry it, the GPU values
  (off when hidden or dissolved, the disc under the placement, shiny only with a shine the shader
  can see, the ripples passed on with a size that is never 0).
- `GroundUndoTests`: Show ground measures and sets the height in one undo step; Touch Shape moves
  only the height (and keeps it when nothing is measured); showing again makes a half-dissolved
  ground whole.
- `GroundRenderTests`: the lowest point of a lifted, enlarged box and of a box tilted 20° on an edge,
  both within 0.003; the surface probe finds the ground but Frame Shape gives the same camera with or
  without it; Normals and Depth show it; the furnace with a white box on a white ground and with a
  white ground far below (exact); the same with a shine on the ground, six pairs of Roughness and
  Metal from a rough metal to a mirror (far below: exact; touching the box: no pixel brighter
  than the sky and a mean of at least 0.995); the same with ripples of 0.3 in each pattern, matte,
  satin and a mirror; the Normals view shows each pattern's tilts (leaning both ways alike) and
  none once the ripples are too small for a pixel; a half-dissolved ground averages halfway and repeats exactly.
- `EverySettingTests`: the ground's Roughness, Metal and ripples survive a save and load,
  clamping, undo and Swap, and move with a blend.
- The opt-in `GroundSheets` renders the option sheet the look was chosen from (matte, endless, with
  an optional disc), the shine sheets (the ground's Roughness across, its Metal and color
  down, on the default scene and Megastructure), and the ripple sheets the patterns and bars
  were chosen from (the three patterns down; steepness or size across; on a mirror and on dark
  water).
- Gallery and reference pictures unchanged with the ground off.
- A matte ground was compared before and after the shine was added: the gallery's contact sheet
  and every earlier picture of these docs (six of them with a ground) came out byte for byte the
  same (one-off, step 30b).
- Speed, default scene with a ground at 1600 × 1000 (M4 Max): a matte ground took 13.2 ms per
  sample before and 12.9 to 13.4 after; a mirror ground 11.2, a metal ground at Roughness 0.5
  13.4 (one-off, step 30b).
- On screen: the two bars were dragged in the app (Metal to 1, Roughness to 0: the shape stood on
  a mirror) and Undo put Roughness back in one step (step 30b). The ground's shine was then
  checked by hand in the app (2026-12-02); it works.
- Flat grounds were compared before and after the ripples were added: the gallery's contact
  sheet and all 61 pictures of these docs came out byte for byte the same (one-off, step 30c).
- Speed, default scene with a ground at 1600 × 1000 (M4 Max), before and after the ripples: a
  flat matte ground 13.3 and 13.4 ms per sample, a flat mirror 12.2 and 12.4; a rippled mirror
  12.4 (Rings) to 12.8 (Choppy), rippled matte 13.6 to 14.1 (one-off, step 30c).
- The test for ripples too small to see was run with the added roughness switched off: it
  failed, as it should (one-off, step 30c).
- On screen: both ripple bars were dragged and each pattern clicked on a mirror ground, the
  Normals view showed the tilts, and Undo put Ripple size back in one step (step 30c). The ripples
  were then checked by hand in the app (2026-12-03); they work.
- How many samples a shiny ground needs was measured with the opt-in `SampleSheets` (a mirror, a
  brushed metal ground and rippled water beside a matte ground): [Rendering](rendering.md),
  Decisions, "Sample numbers". The speckles a shiny ground showed, and their cure:
  [Surface](surface.md), Decisions.
- On screen: the Ground section's controls (Show ground, Height, Touch Shape, Color, Endless / Disc,
  Radius) were checked by hand in the app after step 24b (2026-12-02); they work.

## Not checked

- A highlight from the headlight or an extra light on the ground has no test of its own: they go
  through the same code as the sun's.
- The bars of the ground's Roughness and Metal are rows of `RangeSheets`; those sheets were not
  looked at (the shine sheets were). The same goes for the two ripple bars (the ripple sheets
  were).
- How ripples blend in the mixer and on the timeline was checked on numbers only, not looked at.

## Known limits

- Ripples only tilt the way the ground faces: waves cast no shadows on one another, the shape's
  shadow keeps a straight edge, and where the ground meets the shape the line is level.
- Ripples stand still: nothing moves them in a video. Waves always run along the world's x
  axis ([ideas.md](../ideas.md)).
- Where waves fade out with distance depends on the pixel's size, so a picture rendered larger
  shows ripples a little further out than the window does.
- Steep or very small ripples on a metal ground turn it pale towards the sun: sunlight
  scattered by the waves, as on real water. It also settles slower than a flat ground.
- Far from the world's origin (thousands of units) with a small Ripple size, ripples turn
  blocky: the positions run out of float digits.
- The mirror doesn't show the sun as a disc, only a small soft highlight, and the sky in it has
  no halo (as on a polished fractal: [Surface](surface.md), Known limits). Fog and the glow don't
  show in a reflection either: both belong to the camera's own ray.
- Sunlight that reaches the shape by way of a shiny ground is spread wider than the ground's
  Roughness says, and is 2 to 3 % dimmer: the cure for the bright speckles a shiny ground used
  to show round the shape's foot ([Surface](surface.md), Decisions).
- While the picture moves, the denoiser may smear a reflection: its guide images describe the
  ground, not what shows in it.
- A rough ground seen from low down, looking towards the sun, shows a wide bright glare, as a wet
  road does. That is the model working, but it can turn the ground white.
- A disc has a hard edge.
- A shadow on far ground is only as sharp as one ground pixel there (by design: a ground hit sets
  the footprint later rays use).
- A bounce ray still marches the fractal to its bounding ball even when the ground is nearer (a
  possible speed-up, not measured).
- ⌘-double-clicking the endless ground near the horizon makes a point far away the orbit center; ⌘0
  resets the camera.
- A half-dissolved ground (Keep Mix part-way through a dissolve) shows as ticked with no
  amount control; untick and tick Show ground to make it whole.
- Show ground and Touch Shape measure the picture shown: while mixing towards another shape, that is
  the mixed shape's lowest point, set into end A's ground.

## Decisions

- **A plane met exactly, not a second shape for the marcher.** The worry was that an endless ground
  would break the bounding ball (rays march only inside it). It doesn't: the plane needs no
  marching, so the ball is untouched (step 24a).
- **Seen from above only.** A camera under the ground then sees the shape instead of a blank wall
  (step 24a).
- **`noGround` is 1e30, not `INFINITY`.** Metal's fast maths may assume there are no
  infinities: with `INFINITY` the comparisons failed and no ground showed (step 24a).
- **Matte, endless, with an optional disc,** chosen from the option sheet (`GroundSheets`). A
  shadow-only ground (the sky behind, darkened by the shadows) was on the sheet and dropped, and
  its code removed: it looked almost like no ground. "Sunk in" barely differed from touching; the
  Height setting covers it (step 24a).
- **The ground has the fractal's two settings, Roughness and Metal, not a Matte / Mirror / Water
  choice.** The two cover all three, are already known from the Surface tab, and blend in the
  mixer and on the timeline. Ripples were left for a step of their own: a flat shine reuses
  `Gloss.h`'s shine as it is (`glossBounce()` now also says whether it chose the mirror), and waves are a look to choose from sheets (step 30b).
- **A matte ground keeps its own shader lines** (`GroundModeMatte`), as the matte fractal does:
  every earlier picture with a ground stays bit for bit. Which mode runs is decided from the
  Float values the shader gets, so a roughness that rounds to 1 is matte (step 30b).
- **A mirror bounce off the ground isn't counted against Bounces.** Counted, the reflection got
  one bounce of light fewer than the shape beside it (at Bounces 2: the sun alone, its shaded
  side black), and looked too dark beside the shape. It costs nothing measurable: a mirror ground rendered
  faster than a matte one (11.2 against 13.2 ms per sample), because its bounces leave for the
  sky. The fractal's own mirror bounces are still counted: there a chain of them has no end
  (step 30b).
- **Ripples tilt the flat plane; they are not a raised surface.** A raised surface would have to
  be marched like the fractal, giving up the exact, cheap plane, to show waves far smaller than
  the scene. The price is no shadows between waves (step 30c).
- **Waves too small for a pixel fade out and roughen the ground instead** (the idea of Toksvig's
  "Mipmapping Normal Maps", 2005, and LEAN mapping, 2010). Left in, they are glitter noise that
  never settles; simply faded, far water would be a perfect mirror (step 30c).
- **A ray leaving a ripple downwards is turned back up, not dropped.** Dropped, it leaves dark
  specks and loses light; turned up, a white rippled ground still disappears exactly in the
  furnace (step 30c).
- **Three patterns, chosen from the ripple sheets** (`GroundSheets`): Waves, Rings and Choppy
  looked different enough to keep all three, and a new ground starts on Choppy, the most natural
  water. Waves was first six trains spread over 130°, which wove a regular net; trains within 35°
  of one heading give long crests (step 30c).
- **Ripples is a slope, not a height,** so changing Ripple size keeps how broken the reflection
  is. Its bar ends at 0.3: on the sheets a reflection was broken up beyond telling by 0.25.
  Ripple size's bar is logarithmic, 0.02–5 (step 30c).
- **In a blend, a flat end takes the other end's ripple size and pattern.** Blending them with
  the flat end's unused values showed another pattern for half the blend, then jumped (step 30c).
- **The Roughness and Metal bars are plain 0–1,** as on the Surface tab; on the shine sheets the
  steps from 0.6 down to 0 each looked different (step 30b).
- **The color is clamped to 0–1 in the model.** Above 1 the ground would reflect more light than
  it receives (step 24b).
- **The lowest point takes three probe pictures, not one.** Each march stops up to half a pixel
  short of the surface, so the first alone (12° wide from 60 × the size below) left a gap of about
  0.09 under a box of size 2. The next two (30° from 2 × the size, 12° from 0.25 × the size) bring
  it to about 0.001 × the size (step 24b).
- **Probes are told apart by the scene, not a shader flag.** Frame Shape, Get Out and the lowest
  point send a copy of the scene with `ground.isShown = false`; the pointer's probe sends the scene
  as it is and needs no path of its own (step 24b).
- **The dissolve amount is saved,** like a shape morph, so Keep Mix part-way through a dissolve
  keeps the picture (step 24b).
- **The ground goes with the light in the mixer.** It sits in the Light tab, and the mixer's B
  holds shape, material and light; a B without a ground dissolves A's out as the mix moves
  (step 24b).
- **Views that take one look show a dissolving ground once it is half in** (`groundSeen`: the
  Normals and Depth views, the surface probe, where the glow stops; the Albedo view averages like the picture). They can't average over samples
  (step 24b).
