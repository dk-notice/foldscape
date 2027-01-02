# Ground

## What it does

A level ground under the fractal that catches its shadows and lights it a little from below.
It is endless (out to the horizon) or a disc, whose rim can fade softly into the backdrop, and is
seen from above only. It is matte, or has a shine: a mirror, brushed metal, still water, a
polished floor. It is flat, or has ripples: water in a breeze, rings spreading from the shape,
rippled sand. Six recipes set a whole ground in one click.

| Endless, touching the shape | Disc (radius 3) |
|---|---|
| ![An endless ground under the default shape](../images/feature-ground-endless.jpg) | ![A disc under the default shape](../images/feature-ground-disc.jpg) |

Both pictures are the default scene with Show ground on, so the ground sits at the shape's lowest
point.

| The disc with Edge fade 0.5 |
|---|
| ![The disc with its rim fading into the sky behind it](../images/feature-ground-edge-fade.jpg) |

The same disc with its outer half fading out. For an endless ground melting into the horizon, see the fog pictures on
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

Inspector → World tab, **Ground** section. Every row: [controls.md, World tab](../controls.md#world-tab).

- **Header switch (Show ground):** flipping the **Ground** header switch on puts the ground at the shape's lowest point (measured on the picture
  shown). If no shape is in sight, or it keeps changing while it is measured (more than three
  times), the ground keeps its old height; a lowest point below −20 is held at −20.
- **Recipes:** six chips at the top set what the ground is made of, as one undo step: **Matte
  Stone** (a warm mid grey, matte), **Obsidian** (near black, Roughness 0.12), **Still Water**
  (a dark blue-green, Roughness 0), **Rippled Water** (the same with Ripples 0.1, Choppy, size
  0.3), **Mirror** (a light metal, Roughness 0) and **Dark Mirror** (a dark metal, Roughness
  0.08: black acrylic, which reflects from any angle where Obsidian and the waters reflect a few
  percent seen from above). A recipe sets Color, Roughness, Metal and Ripples (with the ripples'
  size and pattern when it has ripples); Height, Shape, Radius, Edge fade, Wind direction and
  Water drift stay. A chip shows selected while the ground still has its values. The chips are
  two rows of three, and are hidden while Show Only Animated Settings is on (they are not
  settings).
- **Height** (±20, on a tile without a bar: a drag moves it 0.01 a point) and **Touch Shape**, which measures the lowest point
  again: use it after moving or changing the fractal.
- **Color** (mid grey by default).
- **Roughness** (0–1; 1 is matte) and **Metal** (0–1), which work as on the
  [surface](surface.md). A new ground is matte. Recipes: a mirror is Metal 1, Roughness 0 with a
  light color (the color tints the reflection, and a dark one dims it); raise Roughness for
  brushed metal; still water or polished stone is Metal 0, Roughness 0 with a dark color, whose
  reflection is faint seen from above and strong from a low camera.
- **Ripples** (0–0.3 on the slider, up to 1 typed): how steep the waves are; 0 is flat. Beside it, **Ripple
  size** (0.02–5 on the slider, 0.01–10 typed; the length of the longest waves, in the scene's
  units; dimmed while Ripples is 0). Once Ripples is above 0, **Pattern**, **Wind direction** (dimmed for Rings), and **Water drift** appear underneath: Waves run along
  the chosen **Wind direction** (`−180°…180°`, default `0°` along `+x`); Rings spread from under
  the fractal and flatten outwards; Choppy has no wave-crest alignment and drifts downwind along
  **Wind direction**. **Water drift** (bar `0–10` wave cycles, typed `±1000`, keyframeable on the
  Timeline) advances Waves with deep-water dispersion, expands Rings outward, and drifts Choppy
  downwind for repeatable animated water in videos. Ripples show best on a ground with a shine,
  where the sun glitters on them at any Roughness. On a matte ground they show as light and shade,
  like rippled sand.
- **Shape** (Endless or Disc), the disc's **Radius** (0.5–50 on
  the slider, 0.1–50 typed) and its **Edge fade** (0–1; both dimmed for an endless ground). A disc is centered under the fractal's [placement](placement.md), so it
  moves with it. Edge fade is the share of the radius, counted in from the rim, over which the
  disc fades into what is behind it: 0 is a hard edge, 0.5 fades the outer half, 1 fades from
  the middle. Its shadows and reflections fade with it.
- Reset puts color, roughness, metal, ripples, ripple size, pattern, wind direction, water drift, shape, radius and edge fade back and keeps whether it shows and its height (it also makes
  a half-dissolved ground whole).

Double-clicking the ground focuses the lens on it, and ⌘-double-click orbits a spot on it, like the
shape ([controls.md, In the picture](../controls.md#in-the-picture)). Frame Shape and Get Out ignore it.

The ground is saved and undone (Show ground and Touch Shape are one undo step each). It goes with the
light: the mixer's B carries it, and the timeline blends it. With a ground on both ends, height, color,
roughness, metal, radius, edge fade and ripples blend straight, the ripples' size on a log scale, and Endless ↔ Disc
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

- **Waves:** a handful of wave trains within 35° of the **Wind direction** heading, each shorter
  one a little less steep, advancing with deep-water dispersion (`1 / √wavelength`) as **Water
  drift** increases.
- **Rings:** one circular wave about the point under the fractal's placement, half as steep 12
  wave lengths out as at the middle, expanding outward by one wavelength per **Water drift** cycle.
- **Choppy:** a few layers of smooth random bumps ("value noise"), each finer, turned, and
  advected downwind along **Wind direction** as **Water drift** increases.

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

**Dissolving:** a blend with a ground on one end gives it a hidden amount between 0 and 1. A
bounce or shadow ray passes through it with chance 1 − amount, so the average shows the ground
partly there, shadows included; the camera's own ray is treated as told under Edge fade, below.
The random number is drawn only when a ray meets a part-way ground, so every other picture keeps
its random numbers and renders still repeat exactly. Show ground (off, then on) makes a
dissolved ground whole again.

**Edge fade** (step 86) is the same dissolve with a share that depends on the place: whole up to
1 − Edge fade of the radius from the disc's middle, gone at the rim, eased at both ends
(`groundThere()` in `Ground.h`, which also holds the blend's amount; the two multiply). Bounce
and shadow rays pass through by that chance, so the rim's shadow and the light it bounces fade
with it. The camera's own ray is treated better, in two ways, because a yes or no drawn
independently for each sample showed as grain on the rim at a video's 32 samples:

- **With nothing but the sky behind the ground** (the shape's march left its bounding ball) the
  ray meets the ground every time, and the result is mixed with the sky by the share, as picture
  fog is mixed in. What the ground reflects then gets every sample.
- **With the shape behind it, or with fog's Light shafts on,** the ray passes or not, but by a
  stratified sample of its own (`DimGroundThere` in `Random.h`): of a pixel's samples the share
  that meet the ground is the share there to within one sample.

A ground dissolving during a blend takes the same two paths. A whole ground takes neither and
draws no number, so its pictures kept every bit.

**Probes and debug views:** the pointer's surface probe sees the ground (double-click focus,
⌘-double-click, scrolling towards the pointer). Frame Shape, Get Out and the lowest point measure the
shape alone, with the ground switched off in their copy of the scene. The Normals, Depth and
Albedo [debug views](../how-it-works.md#debug-views) show it, and the denoiser's guides see it
(a shiny ground's mirror color and roughness too). Normals shows the ripples' tilt, and the
denoiser's guides have it.

## Files

- Model: `Foldscape/Model/Ground.swift` (settings, ranges, the hidden amount, the ripples),
  `GroundRecipe.swift` (the recipes, what one sets and which chip is selected);
  blending in `Blend.swift`.
- Renderer: `GroundUniforms+Ground.swift` (the disc's center under the placement; matte or shiny),
  `Renderer+CameraProbes.swift` (`lowestPoint`, and the probes that switch the ground off).
- Shaders: `Foldscape/Shaders/Ground.h` (`groundDistance`, `groundThere`; the ripples: `rippledNormal` and the
  three patterns); the ground hit in `radiance()` and the
  shadow rays in `PathTracer.h`; the shine in `Gloss.h`; `DebugViews.h` (`groundBeforeShape`); the focus probe in
  `Render.metal`.
- Interface: `Foldscape/UI/Inspector+Ground.swift`, `AppState+Ground.swift` (Show ground, Touch
  Shape).
- Tests: `GroundTests` (the ground, its shine and ripples against sums worked out by hand),
  `GroundModelTests` (file, clamping, blends, the GPU values), `GroundUndoTests`,
  `GroundRenderTests` (lowest point, furnace, debug views), `GroundEdgeFadeTests` (the faded
  rim), `GroundRecipeTests`, `EverySettingTests` (save, load,
  undo); `GroundSheets` (option, shine, ripple, recipe and Edge fade sheets; opt-in) and `SampleSheets`
  (samples a shiny ground needs; opt-in); the gallery and reference pictures with the ground off.

## Known limits

- Ripples only tilt the way the ground faces: waves cast no shadows on one another, the shape's
  shadow keeps a straight edge, and where the ground meets the shape the line is level.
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
- A mirror's reflection on a faded rim is a little grainier than on a whole disc at the same
  samples (about 1.4 times the error at 32 samples, measured on the default shape, against 2.7
  times before the camera's ray was mixed with the sky); why is not known.
- Where the shape itself is behind a faded rim, or fog's Light shafts are on, the rim is
  grainier still: the camera's ray there passes or not, sample by sample.
- A faded rim seen in a reflection on the shape, and the rim's shadow, settle as a dissolve
  does: by chance per ray.
- Edge fade is round and centered under the shape; from a low camera a disc is a thin strip,
  and the fade with it.
- A shadow on far ground is only as sharp as one ground pixel there (by design: a ground hit sets
  the footprint later rays use).
- A bounce ray still marches the fractal to its bounding ball even when the ground is nearer (a
  possible speed-up, not measured).
- ⌘-double-clicking the endless ground near the horizon makes a point far away the orbit center; ⌘0
  resets the camera.
- A half-dissolved ground (Keep Mix part-way through a dissolve) shows on with no
  amount control; flip the **Ground** header switch off and on to make it whole.
- Show ground and Touch Shape measure the picture shown: while mixing towards another shape, that is
  the mixed shape's lowest point, set into end A's ground.

Not verified:

- A highlight from the headlight or an extra light on the ground has no test of its own: they go
  through the same code as the sun's.
- The bars of the ground's Roughness and Metal are rows of `RangeSheets`; those sheets were not
  looked at (the shine sheets were). The same goes for the two ripple bars (the ripple sheets
  were).
- How ripples blend in the mixer and on the timeline was checked on numbers only, not looked at.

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
  the scene. The price is no shadows between waves (step 30c). Speed, default scene at 1600 × 1000
  (M4 Max), ms per sample: flat matte 13.3, flat mirror 12.2, rippled mirror 12.4 (Rings) to 12.8
  (Choppy), rippled matte 13.6 to 14.1.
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
- **In a blend, a flat end takes the other end's ripple size, pattern, wind direction, and drift.**
  Blending them with the flat end's unused values showed another pattern for half the blend, then
  jumped (steps 30c, 66b).
- **Keyframeable Water drift in wave cycles and Wind direction in `−180°…180°` (step 66b).** Because
  the renderer has no wall-clock time (so renders repeat identically), water motion is driven by
  keyframing `ripplePhase` on the Timeline (`Blend.value`, `−1000…1000`) while `rippleAngle` blends
  shortest-way-round (`Blend.angle`). At `0°` and `0`, the shader skips rotation and phase offset so
  existing rippled-ground renders stay bit-identical.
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
- **Edge fade is the dissolve made a function of radius, not a fade of the ground's color**
  (step 86). Camera, bounce and shadow rays then agree, and nothing has to match the backdrop's
  color: the rim shows whatever is behind it. It is a share of the Radius (0–1), so a look
  survives a change of Radius; default 0, so older pictures and the built-in presets keep every
  bit. The three functions that answer for a partly-there ground (`groundDistance`,
  `groundLetsBy`, `groundSeen`) all read `groundThere()`.
- **The fade is eased (the smoothstep curve)** (recommended, owner OK'd, 2027-01-01, from a
  one-off sheet of three curves): a straight ramp showed a faint line where the fade starts,
  and a long tail ((1 − x)²) made the disc look smaller than its Radius.
- **The camera's ray mixes a partly-there ground with the sky; it doesn't draw a yes or no**
  (step 86; proposed by Gemini and ChatGPT in a second opinion, owner agreed to try it,
  2027-01-01). The fractal is marched before the ground is tested, so where it was missed, what
  is behind the ground is the sky's formula and needs no second path. At 32 samples a faded
  matte rim's error against a settled picture went from 0.044 (independent draws) to 0.014
  (stratified draws, which the ray still uses where it can't be mixed) to 0.005 (mixed), and a faded mirror's, scaled by the share left, from 2.7 to 1.4 times a
  whole mirror's (`GroundEdgeFadeTests`). The guides and one-look views get the same mix, and
  count the ground as a surface where it is at least half there.
- **Recipes write plain numbers and are not saved as a choice** (step 86), like the Surface
  tab's materials and the Light tab's moods: every value stays editable and blends. A recipe
  is what the ground is made of; where it is and how far it reaches stay. The six and their
  values: recommended, owner OK'd on a sheet, 2027-01-01 (Dark Mirror proposed by Gemini: a
  non-metal reflects about 4 % seen from above, so Obsidian and the waters could not give a
  plinth's reflection).
- **The dissolve amount is saved,** like a shape morph, so Keep Mix part-way through a dissolve
  keeps the picture (step 24b).
- **The ground goes with the light in the mixer.** It is saved with the sky and fog (the Sky track), and the mixer's B
  holds shape, material and light; a B without a ground dissolves A's out as the mix moves
  (step 24b).
- **Views that take one look show a dissolving ground once it is half in** (`groundSeen`: the
  Normals and Depth views, the surface probe, where the glow stops; the Albedo view averages like the picture). They can't average over samples
  (step 24b).
