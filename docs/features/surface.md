# Surface

## What it does

The Surface tab sets what the fractal is made of: a matte surface (light scatters evenly, with no
shine) whose color comes from how the formula built each point. There are two ways to color it:

| Gradient (the default) | Gradient, Repeat 4 | Planes |
|---|---|---|
| ![Gradient coloring](../images/feature-surface-gradient.jpg) | ![Gradient repeated four times as often](../images/feature-surface-gradient-repeat-4.jpg) | ![Planes coloring](../images/feature-surface-planes.jpg) |

- **Gradient:** a looping ramp of 2–5 colors laid along the form, so colors run in smooth bands that
  follow its layers.
- **Planes:** each patch takes the color of the fold plane that mirrored it most, so colors come in
  blocks along the mirror planes, over a banding that follows the fractal's structure.

Both can add a **top color** on surfaces that face up, like snow or moss.

## How to use it

Inspector → Surface tab (⌥⌘2), **Material** section. Every row:
[controls.md, Surface tab](../controls.md#surface-tab).

- **Coloring:** Planes or Gradient. A third choice, Mixed, shows when the scene is part-way between
  the two: after Keep Mix part-way through a mix, or with the timeline's cursor between keys that
  differ.
- **Gradient:** the strip shows one loop of the ramp. Click a swatch to change a color; the stepper
  sets how many are used. The set buttons (Geode, Kaleido, Orchid, Earth, **From planes** to copy the
  plane colors, and **More sets** with thirteen more) fill in the colors; you can then change them.
  **Repeat** (0.1–10) makes the bands narrower; **Offset** (0–1) slides the colors along them (1 is
  a whole loop).
- **Planes:** one swatch per fold plane in use. **Fold color** (0–1) is how much the plane colors
  replace the banding's own hue (at 1 only the banding's light and dark remain). **Fold detail**
  (0–1): 0 lets the first, biggest folds choose the color (large patches with straight edges), 1 the
  last (one main color with fine veins). **Banding** dark and light are the two ends of the banding.
- **Both:** **Top color**, **Slope amount** (how much of it covers surfaces facing straight up) and
  **Slope angle** (the tilt from straight up where it starts).

A color swatch opens a color wheel with hue, saturation and brightness. One drag, one typed value or
one set button is one undo step.

## How it works

While the formula folds a point (see [Shape](shape.md)), it keeps a record of what happened, and
the surface color is read from that record at the point where a ray hits:

- **Banding** uses the orbit trap: the closest the point came to the origin while iterating. It
  blends Banding dark → light.
- **Planes** keeps, for each fold plane, a weighted count of the iterations in which that plane
  actually mirrored the point. Iteration i counts falloff^i, and Fold detail sets the falloff from ½
  (early folds weigh most) to 2 (late folds weigh most). The plane with the largest count gives its
  color, scaled to the banding's brightness so the terraces still show. ("Strongest plane wins" was
  chosen from comparison pictures: averaging the planes came out one muddy tint.)
- **Gradient** uses the orbit: the average distance from the origin over the iterations, iteration i
  weighted ½^i, so the first, biggest copies set broad bands and later ones add ripples. That value
  times Repeat, plus Offset, picks a place on the looping ramp. Neighbouring colors are blended in
  **Oklab**, a color space where equal steps look equal, so teal to magenta stays bright halfway
  instead of passing through grey.
- **Top color** is blended in by how much the surface faces up, starting at the slope angle.

The ray marcher stops up to a pixel's width short of the surface, and every iteration multiplies that
gap by the scale. So before reading the orbit, the hit point is first stepped onto the surface
(three distance estimates along the normal); without that the gradient's colors changed with the
render size. This costs about 1 ms per sample with Gradient on; Planes doesn't need it.

Colors are stored as linear reflectance (0–1: the share of light reflected) but edited as screen
colors, so equal slider steps look equal. Most defaults reflect 0.2–0.6 of the light, like real
materials: light that bounces n times is scaled by the reflectance n times, and at 0.86 crevices
filled with light.

The path tracer only sees "a trap value, an orbit value and one weight per color": it never learns
what a fold plane is, so another formula could fill the same slots.

Maths: [math.md, "Colour"](../math.md#colour).

## Files

- Model: `Foldscape/Model/Material.swift` (settings, ranges, defaults), `GradientSet.swift` (the
  named sets), `GradientRamp.swift` (the ramp on the CPU, for the strip and tests), `Oklab.swift`,
  `ScreenColour.swift`; blending in `Blend.swift`.
- Renderer: `MaterialUniforms+Material.swift` (sends the gradient colors in Oklab).
- Shaders: `colourSources()` in `Foldscape/Shaders/DistanceEstimate.h` (the record);
  `surfaceColour()`, `foldColour()`, `gradientColour()` in `PathTracer.h`; `onSurface()` in
  `Marcher.h`.
- Interface: `Foldscape/UI/Inspector+Material.swift`, `GradientStrip.swift`, `ColourSwatch.swift`,
  `ColourWheel.swift`, `HSBColour.swift`.

## How it was checked

- `ColourSourcesTests` (on the GPU): a point behind one plane gets that plane's weight; an unmirrored
  point gets none; a tie goes to the first plane.
- `GradientTests`: Oklab round trip; the ramp passes through every color and loops; lightness stays
  between neighbouring colors; the sets are valid; From planes uses the planes in use; ramps of
  different lengths blend without colors popping; a blend crossfades the two colorings.
- `GradientSizeTests`: the same scene at 240 × 150 and 960 × 600 gives the same average colors.
- `HSBColourTests`: screen ↔ linear round trips; the defaults show as written.
- `FurnaceTests`: an all-white surface (and a grey gradient) in a white sky reflects what it should.
- `GalleryTests` and `ReferenceImageTests` cover every preset's colors and one gradient scene;
  `UndoTests` a color drag and a set button; `SceneFileTests` older files and clamping.
- Speed: Planes, Gradient and a crossfade measured within 0.1 ms of each other before `onSurface()`
  was added; with it, Gradient is about 1 ms per sample slower.
- Looks were chosen from render sheets: the fold-color rule, the default colors, the four featured
  gradient sets and the default (Deep Pastels at Repeat 1).

## Not checked

- No test checks that the Fold detail slider's looks (patches → veins) stay as described; only the
  gallery pictures would catch a change.
- The twelve sets adapted from FractalSet (under More sets) were made by a recipe (lightness and
  color limits in Oklab, in the comment on `GradientSet.aurora`), not chosen from pictures.

## Known limits

- With Planes, only two or three plane colors show in a typical view: some planes rarely win.
- At low iteration counts the gradient can come out speckled (3 iterations in the pictures on
  [Shape](shape.md)); not investigated.
- The surface is matte only. Roughness and metal are planned in Batch 3
  ([plan.md](../plan.md)).

## Decisions

- **Strongest plane wins, plus the Fold detail slider.** Chosen from comparison renders of three
  rules. Averaging gave one muddy tint (most planes mirror most points). "The last plane to mirror
  the point" gave one color with veins, nearly what strongest gives at Fold detail 1, so one rule
  and the slider cover both looks (step 7).
- **Fold detail maps to falloff = 2^(2·detail − 1); the default is 0.1.** 0 gives big wedges with
  straight edges, about 0.35 a blotchy camouflage (the least liked), 0.65–1 one main color with fine
  veins (step 7).
- **Always seven plane colors and five gradient colors stored,** whatever the number in use, so
  removing a plane and adding it back keeps its color. Only those in use show a swatch; a list of
  the wrong length in a file is cut or topped up from the defaults (steps 7, 13b).
- **Our own color popover, not the system color picker.** The system picker sends a stream of
  changes with no start or end, so a drag could not be one undo step. The popover keeps its own hue
  while open: worked out again from the color each time, the hue is lost whenever saturation or
  brightness touches 0 (step 7).
- **Defaults are written as screen colors and converted** (`ScreenColour.linear`). Before, screen
  numbers sat in the linear fields and came out pale: terracotta (0.70, 0.25, 0.14) showed as
  salmon. Fold color is 1 by default because below it the banding's beige greys every plane color
  (step 13a).
- **A field missing from a file means its old value, not today's default**
  (`Material.forOlderFiles`: the pre-13a colors, Fold color 0.8, the gradient off and written out
  in full), so changing a default never changes a saved scene. `Material.earthTones` feeds the
  defaults, older files and the Earth set, so its numbers must not change (steps 13a, 13b).
- **The gradient reads the orbit average, not the trap.** The trap is a minimum and sits on one
  value over whole surfaces. The weight is ½ per iteration (`orbitFalloff`): versions weighting
  later iterations more came out noisy, then flat (step 13b).
- **The gradient has its own colors, not the plane swatches.** The number of plane swatches follows
  the plane count (3 on Coral), and one swatch editing two colorings would surprise. From planes
  copies them over (step 13b).
- **Sets fill in colors; files store the colors, not the set's name.** So a set can be changed
  afterwards, and two scenes blend color by color (step 13b).
- **Planes ↔ Gradient crossfades: the shader mixes the two finished colors** by `gradientAmount`.
  When two ramps of different lengths blend, the shorter is resampled at the longer one's steps;
  rounding the count instead made colors pop in twice (step 13b).
- **The More sets were remapped, not copied.** FractalSet's palettes run from near black to white,
  for 2D images; on a lit surface black reads as a hole and white floods crevices with light. Hence
  the recipe: lightness into 0.36–0.86, channels at most 0.85 (step 13b).
- **`onSurface()` runs at every hit, bounces included, with three steps.** Correcting only the
  camera's hit cost 0.3 ms instead of 1 but left bounced light a little size-dependent. Capping |p|
  at the bounding radius was tried and was not enough; one or two steps were not enough, five no
  better. The bug showed at scale 2.75 (Fractal Dodecahedron: lilac at 480 × 300, green in the
  window), much less at scale 2. Guarded by `GradientSizeTests` (step 13b).
- **Coloring is a uniform, not a function constant.** Measured on the then default scene at
  1600 × 1000, 2026-11-30: 15.3 ms per sample with Planes, Gradient or a crossfade, 15.4 before the
  gradient existed. Fold colors cost 2 % or less over plain banding at 2304 × 1800 on an M4 Max
  (steps 7, 13b).
- **The default is Deep Pastels at Repeat 1.** Pastels as written came out nearly white under the
  exposure of the time, so Deep Pastels is Pastels with Oklab lightness × 0.72 and chroma × 2.2.
  Repeat was picked again after the size fix, because the small render sheets had not matched the
  window (step 17b).
