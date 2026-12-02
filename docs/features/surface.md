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

## History

[Step 7](../steps/07-materials.md) (fold colors), [13a](../steps/13a-colour-defaults.md) (the
default colors), [13b](../steps/13b-gradient.md) (gradient, and the size fix),
[17b](../steps/17b-default-look.md) (Gradient as the default).
