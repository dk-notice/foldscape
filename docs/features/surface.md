# Surface

## What it does

The Surface tab sets what the fractal is made of: its color, which comes from how the formula
built each point, and how it reflects, from matte like chalk to polished, and from stone to metal.
There are two ways to color it:

| Gradient (the default) | Gradient, Repeat 4 | Planes |
|---|---|---|
| ![Gradient coloring](../images/feature-surface-gradient.jpg) | ![Gradient repeated four times as often](../images/feature-surface-gradient-repeat-4.jpg) | ![Planes coloring](../images/feature-surface-planes.jpg) |

- **Gradient:** a looping ramp of 2–5 colors laid along the form, driven by one of three
  structural **Source** modes: **Orbit** (smooth bands following the form's layers, the default),
  **Cavity** (deep hollows/cores to outer tips), or **Creases** (crisp veins along symmetry fold
  planes).
- **Planes:** each patch takes the color of the fold plane that mirrored it most, so colors come in
  blocks along the mirror planes (or feathered transitions with **Plane blend**), over a banding
  that follows the fractal's structure.

Both can add a **top color** on surfaces that face up, like snow or moss. Any plane or gradient
color can also **emit light** (**Emission** inside its swatch), turning crevices, veins or cores
into real path-traced light sources that illuminate surrounding matte surfaces and reflect in
shiny ones.

**Roughness** and **Metal** set how the surface reflects. A new scene is matte (Roughness 1,
Metal 0):

| Roughness 0.3 | Roughness 0.3, Metal 1 | The same in one gold color |
|---|---|---|
| ![The default scene with a polished surface](../images/feature-surface-roughness-03.jpg) | ![The default scene as a polished metal](../images/feature-surface-metal.jpg) | ![The default shape in gold](../images/feature-surface-gold.jpg) |

- **Roughness** below 1 puts a shine over the color: the lights show as highlights, soft and wide
  at first, small and sharp towards 0, where the surface also mirrors the sky and the shape itself.
- **Metal** at 0 is stone, plastic or paint: the shine is colorless and the color lies under it.
  At 1 the surface is a metal: it has no color underneath, and its reflections take the surface
  color. (The third picture changes the coloring too: Planes, with Banding light a gold and
  Banding dark the same gold at 0.7 of its brightness, Fold color 0 and Slope amount 0.)

**Coat** lays a clear glossy layer over the surface, like lacquer, glaze or a film of water. A
new scene has none (Coat 0):

| No coat | Coat 1 | Gold at Roughness 0.5 under Coat 1 |
|---|---|---|
| ![The default scene seen close, matte](../images/feature-surface-coat-0.jpg) | ![The same view under a full coat](../images/feature-surface-coat-1.jpg) | ![A rough gold shape under a full coat](../images/feature-surface-coat-gold.jpg) |

- The coat has its own sharp reflections, whatever is below: a crisp highlight over a matte
  color (glazed ceramic), or over the wide soft one of a satin or rough metal surface (lacquer,
  car paint).
- The color under a coat comes out darker and richer, as a wet stone does.
- **Coat roughness** sets how sharp the coat's reflections are, apart from the Roughness of the
  surface below.

(The pictures are the default scene with the camera at 0.45 of its distance; the third has the
gold coloring above.)

The **Material** quick chips (**Chalk**, **Satin**, **Stone**, **Glazed**, **Gold**, **Copper**)
and **More finishes…** menu set all four in one click, from a list of named materials:

- **Finishes** keep the scene's colors and set only how it reflects: Chalk, Satin, Polished
  Stone, Glazed Ceramic, Lacquer, Brushed Metal, Polished Metal, Car Paint.
- **Metals** (below the line: Gold, Copper, Brushed Steel) also give the whole surface their own
  color, since a metal's reflection is its color.

**Roughness and Metal per color** gives each color its own: the plane colors, the gradient's
colors and the top color. Gold rims in matte stone, a polished tracery, metal wedges:

| One Roughness and Metal (matte) | The green rims gold, per color |
|---|---|
| ![The default scene seen close, matte](../images/feature-surface-coat-0.jpg) | ![The same view with its green gradient color turned into polished gold](../images/feature-surface-per-colour.jpg) |

(The default scene with the camera at 0.45 of its distance; on the right its third gradient
color is gold with Roughness 0.2 and Metal 1, every other color matte.)

## How to use it

Inspector → Surface tab (⌥⌘2): the **Color** section (Coloring down to Slope angle) and the
**Finish** section (the Material quick chips and More finishes… menu down to Coat roughness). Each section's **Reset** puts back
only its own settings. Every row: [controls.md, Surface tab](../controls.md#surface-tab).

- **Coloring:** Planes or Gradient. A third choice, Mixed, shows when the scene is part-way between
  the two: after Keep Mix part-way through a mix, or with the timeline's cursor between keys that
  differ.
- **Gradient:** the strip shows one loop of the ramp. Click a swatch to change a color (or set
  its **Emission**); the stepper sets how many are used. The set buttons (Geode, Kaleido, Orchid,
  Earth, **From planes** to copy the plane colors, and **More sets** with thirteen more) fill in
  the colors; you can then change them. **Source** chooses what drives the ramp: **Orbit** (the
  default), **Cavity** (deep hollows to outer tips) or **Creases** (symmetry seams and veins;
  **Mixed** appears part-way through a Mixer or Timeline crossfade between two different sources).
  **Repeat** (0.1–10) makes the bands narrower; **Offset** (0–1) slides the colors along them (1 is
  a whole loop).
- **Planes:** one swatch per fold plane in use. **Fold color** (0–1) is how much the plane colors
  replace the banding's own hue (at 1 only the banding's light and dark remain). **Fold detail**
  (0–1): 0 lets the first, biggest folds choose the color (large patches with straight edges), 1 the
  last (one main color with fine veins). **Plane blend** (0–1, default 0): 0 keeps crisp
  winner-take-all patches; higher values feather the seams where competing planes meet without
  turning weak planes into mud. **Banding** dark and light are the two ends of the banding.
- **Emission** (inside each plane and gradient color's swatch popover, default 0, curved bar 0–12,
  typed up to 100): makes that color emit real path-traced light (`color × emission`), illuminating
  nearby matte surfaces and reflecting in glossy ones. Works independently of *Roughness and Metal
  per color*, so a matte or glazed stone can still have a glowing core. A glowing swatch shows a
  small sun icon in its bottom-right corner. Color's Reset clears emissions; Finish's Reset and
  Finish presets keep them (Metal presets switch to plain banding, hiding active glow while keeping
  the stored values).
- **Both:** **Top color**, **Slope amount** (how much of it covers surfaces facing straight up) and
  **Slope angle** (the tilt from straight up where it starts).
- **Material quick chips & More finishes…:** click one of the six everyday chips (**Chalk**,
  **Satin**, **Stone**, **Glazed**, **Gold**, **Copper**; the active chip highlights when your
  settings match) or open **More finishes…** for all eight finishes and three metals, as one undo
  step. A preset fills in the numbers and the file stores the numbers, so they can be changed
  afterwards. Finishes set Roughness, Metal, Coat and Coat roughness. A metal also sets Coloring to
  Planes with Fold color 0 and Slope amount 0, and Banding from 0.7 of its color to its color.
  Glitter smoothing is never changed.
- **Roughness** (0–1; 1 is matte) and **Metal** (0–1). Gold, copper or steel is Metal 1 with that
  metal's color as the surface color. A metal takes about three to four times the samples of a matte surface to settle; a non-metal's shine costs almost nothing.
  The [ground](ground.md) has its own Roughness and Metal (Light tab).
- **Glitter smoothing** (0–1, default 0; grayed out while nothing in use shines and there is no coat; with Roughness and Metal per color on, each color in use counts, the top color only while Slope amount is above 0). A polished shape whose
  detail is finer than a pixel glitters: each pixel holds many tiny facets, a few of which flash
  the sun at the camera, and the picture takes thousands of samples to settle. Raising the
  slider calms that, and the picture comes out a little darker and softer. Flat polished faces
  keep their sharp highlights at any setting.
- **Coat** (0–1, default 0): how much of a clear coat lies over the surface. **Coat roughness**
  (0–1, default 0.1; greyed out while Coat is 0): 0 is a polished coat. A coat costs 1 to 3 %
  more time per sample. How many samples it needs was not measured (a guess: about as many
  as the surface below, since a non-metal's shine cost almost nothing).

| Glitter smoothing 0 | 0.5 |
|---|---|
| ![A polished metal shape on a mirror ground, glittering](../images/feature-surface-glitter-smoothing-0.jpg) | ![The same view with Glitter smoothing 0.5](../images/feature-surface-glitter-smoothing-05.jpg) |

Both at 256 samples: a polished metal shape (Roughness 0, Metal 1) on a mirror ground, seen
close with a low sun.

A color swatch opens a color wheel with hue, saturation and brightness. One drag, one typed value or
one set button is one undo step.

**Roughness and Metal per color** (checkbox under Material, default off):

- Switched on, every color starts at the surface's Roughness and Metal, so the picture doesn't
  change. Each plane, gradient and top color swatch's pop-up then has its own **Roughness** and
  **Metal** bars under the color, and a color with a shine of its own shows a small sparkle on
  its swatch. One drag or typed value is one undo step.
- The surface's own Roughness and Metal rows then set only the banding's (Planes with Fold
  color below 1) and are greyed out otherwise. Coat, Coat roughness and Glitter smoothing stay
  one for the whole surface.
- Choosing a Material preset switches it off: a preset is for the whole surface. Switching it
  on again starts every color from the preset's values.
- Gradient coloring works on every shape. With Planes, a material shows only where its plane's
  color does, and on many shapes one plane covers nearly everything (Known limits).

## How it works

While the formula folds a point (see [Shape](shape.md)), it keeps a record of what happened, and
the surface color is read from that record at the point where a ray hits:

- **Banding** uses the orbit trap: the closest the point came to the origin while iterating. It
  blends Banding dark → light.
- **Planes** keeps, for each fold plane, a weighted count of the iterations in which that plane
  actually mirrored the point. Iteration i counts falloff^i, and Fold detail sets the falloff from ½
  (early folds weigh most) to 2 (late folds weigh most). At **Plane blend** 0 the plane with the
  largest count gives its color (`sources.weights[strongest] = 1`), scaled to the banding's
  brightness so the terraces still show. Above 0, planes that mirrored the point share weights by
  `exp((reflections[j] / most − 1) / (0.35 · foldBlend))` (normalized), softening seams where
  competing planes nearly tie while suppressing weak distant planes so the color stays clean.
- **Gradient** reads one of three structural values in `ColourSources`:
  - **Orbit** (default): the average distance from the origin over the iterations, iteration i
    weighted ½^i, so the first, biggest copies set broad bands and later ones add ripples.
  - **Cavity**: `log(1 + trap) · 0.85` from the orbit trap, placing deep cavities/cores near 0 and
    outer tips toward 1.
  - **Creases**: `1 − exp(−20 · min_i(1.5^i · min_j |p · n_j − d_j|))`, measuring proximity to the
    nearest fold plane right after each iteration's folds sort `p` into the symmetry wedge (0 on
    every symmetry seam, tapering cleanly on deeper iterations and rising toward 1 on open faces).
  That value times Repeat, plus Offset, picks a place on the looping ramp. Neighbouring colors are
  blended in **Oklab**, a color space where equal steps look equal, so teal to magenta stays bright
  halfway instead of passing through grey. During a Mixer or Timeline blend between two different
  sources, `gradientSourceWeights` crossfades the finished gradient outputs smoothly (color,
  per-color finish, and emission).
- **Emission** is carried alongside reflectance (`planeEmissions`, `gradientEmissions`): in Planes
  mode, `palette[j] · paletteEmission[j]` weighted by the plane weights and `foldAmount` (not
  dimmed by dark trap banding, so crevices glow cleanly); in Gradient mode, linear emitted radiance
  is eased between neighbouring stops by the same smoothstep `f`; top color masks emission by
  `slopeAmount · slope`. In `radiance()`, emitted light is added as `throughput · emission` right
  after camera-ray fog and on every bounce, so glowing pockets illuminate surrounding matte faces
  and reflect in shiny surfaces. When `hasEmission == 0`, the emission path is skipped completely
  so non-emissive scenes keep every bit.
- **Top color** is blended in by how much the surface faces up, starting at the slope angle.

The ray marcher stops up to a pixel's width short of the surface, and every iteration multiplies that
gap by the scale. So before reading the gradient driver (Orbit, Cavity, or Creases), the hit point is first stepped onto the surface
(three distance estimates along the normal); without that the gradient's colors changed with the
render size. This costs about 1 ms per sample with Gradient on; Planes doesn't need it.

Colors are stored as linear reflectance (0–1: the share of light reflected) but edited as screen
colors, so equal slider steps look equal. Most defaults reflect 0.2–0.6 of the light, like real
materials: light that bounces n times is scaled by the reflectance n times, and at 0.86 crevices
filled with light.

The path tracer only sees `ColourSources` (a trap value, orbit/cavity/crease drivers, and one
weight per palette color): it never learns what a fold plane is, so another formula could fill the
same slots.

**The shine** is the usual "metal and roughness" model of film and game renderers (GGX
microfacets). The surface is treated as made of mirror facets too small to see, tilted at random;
Roughness says how much they tilt (the spread α is Roughness squared, which makes equal steps on
the bar look equal). Each facet mirrors a share of the light: 4 % seen head on for a non-metal,
the surface color for a metal, and everything at a grazing angle for both. What a non-metal's
facet doesn't mirror goes in and comes back out as the matte color; a metal absorbs it.

Each sample picks one facet among those the viewer can see. That facet decides where a bounce
goes (mirrored off the facet, or scattered evenly as by a matte surface, chosen by how much light
each carries), how much of the matte color is left, and how much light is caught between facets.
Each light's highlight is worked out separately, from the facets that mirror that light to the
viewer. On a rough surface some mirrored light can't get out past
the other facets; it is treated as bouncing on between facets until it gets out, losing
color at each bounce as a real metal's does, and then leaving evenly in all directions. It is
not dropped. So a white surface sends on exactly the light it receives at every Roughness and
Metal: the sliders change where light goes, never how much there is.

These are particular to Foldscape:

- **Matte has its own code.** At Roughness 1, Metal 0 and Coat 0 the path tracer runs the lines it had
  before the shine existed, so matte scenes kept every bit of their pictures.
- **A non-metal's shine fades out between Roughness 0.7 and 1,** so the picture doesn't jump when
  the slider leaves 1.
- **A light's highlight is never sharper than α = 0.03** (Roughness 0.17). Lights are found by
  aiming at them, which only works while the highlight is wider than the light looks. So a
  polished surface mirrors the sky and the shape sharply, and shows the sun as a small soft
  highlight, not as a hard-edged disc.
- **A highlight met after a matte bounce is made wider:** at least α = 0.4 (Roughness 0.63).
  A matte bounce lands anywhere, so it finds the narrow spot from which a shiny surface mirrors
  the sun to it only by chance, and then with all that spot's brightness in one sample: bright
  speckles that take thousands of samples to average out. Spreading that highlight spreads the
  same light over many samples. A path that has only made mirror bounces gets a floor of 0.4 ×
  the largest α among them, which is below the usual 0.03 for a mirror under about Roughness
  0.27: what shows in a polished mirror stays as sharp as it was (unless Glitter smoothing
  is up and the mirror bounce was off a spot that bends: next point). What the camera sees directly
  is not changed at all. The ground's shine goes through the same code ([Ground](ground.md)).
- **Glitter smoothing widens a highlight where the surface bends within the pixel.** Four
  distance readings round the hit, one pixel apart (the same four the normal is made from),
  agree on a flat face, and their sum has a known length; across a crease, or over detail
  smaller than the pixel, they pull different ways and the sum is shorter. That shortfall is
  the "bend" (`surfaceBend()`). The slider turns bend into extra highlight
  width, as if the surface were that much rougher there, for every light's highlight on the
  fractal (the ground is flat, or has its ripples' own roughening). A mirror
  bounce off such a spot also counts as blurred by that much, so the glitter seen in a
  reflection (in a mirror ground, say) is calmed too. The bounce itself keeps the surface's
  own sharpness, so reflections of the sky and the shape don't change. At 0 the bend is not
  read at all, and every picture keeps every bit.

- **A clear coat is a second, colorless shine on top.** Each sample picks one facet of the
  coat. It mirrors Coat × (4 % head on, everything at a grazing angle) of the light, and the
  rest goes through to the surface below, which then reflects as it would bare (matte, or with
  its own shine). So the coat splits the light and adds none: a white surface under any coat
  still sends on exactly what it receives. The bounce goes off the coat's facet as often as
  its share, and otherwise off the surface below. Each light adds the coat's highlight plus
  what the surface below shows of it through the coat. The coat's highlight is widened by the
  rules above (after a matte bounce, and by Glitter smoothing), as the surface's own is.
- **The color under a coat is darkened.** Light leaving the surface inside the coat meets the
  coat's top from within, where much of it is mirrored back down to be tinted again. With i
  the share sent back, a color c shows as c (1 − i) / (1 − c i): white stays white, a mid grey
  of 0.5 shows as 0.29. i is 0.6 over a non-metal; over a metal it runs from 0.09 at Roughness 0
  to 0.6 at Roughness 1, since a polished metal's light leaves in one direction and mostly gets out. Coat below 1
  applies that much of the darkening.

**Roughness and Metal per color** (step 33b) are read from the same record as the color, with
the same weights: the strongest plane's own finish laid over the banding's by Fold color, two
gradient colors' eased into each other along the bands, the top color's blended in by slope,
and Planes and Gradient crossfaded in a blend. Each point then reflects with its own Roughness
and Metal, and a point that comes out matte takes the matte code. Switched off, the shader
reads the surface's two numbers as before and every picture keeps every bit.

The denoiser is told about the shine: its guide images carry each pixel's mirror color and
roughness ([Rendering](rendering.md)). Under a full coat a matte surface is written with the
coat's 4 % as its mirror color. The roughness written is the sharper of the two, the coat's
counted as at most 0.7, blended in by Coat, and a non-metal's mirror color fades with that
roughness as a bare shine's does: a coat over matte is written with 4 % × Coat, or less once
that roughness passes 0.7 (Coat below about ⅓ at the default Coat roughness).

Maths: [math.md, "Colour"](../math.md#colour) and ["A surface with a shine"](../math.md#a-surface-with-a-shine).

## Files

- Model: `Foldscape/Model/Material.swift` (settings, ranges, defaults), `Finish.swift` (one
  color's Roughness and Metal, switching per color on, the finishes each color uses, what counts as shiny), `GradientSet.swift` (the
  named sets), `MaterialPreset.swift` (the named materials, `quickChips`/`chipName`, `Material.applying(_:)` and `Material.matches(_:)`), `GradientRamp.swift` (the ramp on the CPU, for the strip and tests), `Oklab.swift`,
  `ScreenColour.swift`; blending in `Blend.swift`.
- Renderer: `MaterialUniforms+Material.swift` (sends the gradient colors in Oklab, per-color
  finishes, emissions, `foldBlend`, and `gradientSourceWeights`).
- Shaders: `colourSources()` in `Foldscape/Shaders/DistanceEstimate.h` (the record);
  `surfaceColour()`, `foldColour()`, `gradientColour()`, `gradientSample()` in `PathTracer.h`; `onSurface()` in
  `Marcher.h`; the shine in `Gloss.h` (`glossAt()`, `reflected()`, `glossBounce()`; the coat's
  `coatAt()` and `underCoat()`), used by
  `radiance()` in `PathTracer.h` for the fractal and for a shiny ground.
- Interface: `Foldscape/UI/Inspector+Colour.swift` (the Color section, Source picker, Plane blend,
  and the swatches' own Emission, Roughness and Metal), `Inspector+Finish.swift` (the Finish section), `GradientStrip.swift`, `ColourSwatch.swift`,
  `ColourWheel.swift`, `HSBColour.swift`.

## How it was checked

- `ColourSourcesTests` (on the GPU): a point behind one plane gets that plane's weight; an unmirrored
  point gets none; a tie goes to the first plane; crease proximity is 0 on a fold plane and rises
  away from it; `foldBlend > 0` splits an equal-reflection tie evenly.
- `EmissionTests` (on the GPU + model): emissive plane colors and gradient stops glow in total
  darkness while non-emissive twins stay black; a glowing box casts real multi-bounce illumination
  onto a matte white ground (black at 1 bounce, brightly lit at 4 bounces); older files default to
  non-emissive Orbit with `foldBlend = 0`; clamping, padding, gradient stop resampling, and Color
  vs Finish reset separation hold; Orbit, Cavity and Creases render distinctly on the GPU and
  crossfade symmetrically under Swap A and B.
- `GradientTests`: Oklab round trip; the ramp passes through every color and loops; lightness stays
  between neighbouring colors; the sets are valid; From planes uses the planes in use; ramps of
  different lengths blend without colors popping; a blend crossfades the two colorings.
- `GradientAgreementTests` (on the GPU): the shader's `gradientColour()` and `GradientRamp` (the
  inspector's strip) agree within 10⁻⁴ at 201 points from −0.5 to 1.5 (the ramp wraps; the strip's color
  clamped to 0…1 as the shader's is), for every named set at 2 to 5 colors and for every gradient
  source (Orbit, Cavity, Creases). Removing the shader's easing made it fail (one-off, step 40c-1).
- Emission bar (`0…12`, curved), structural gradient sources (Orbit, Cavity, Creases), showcase
  target previews (Obsidian Geode, Kintsugi Basalt, Bioluminescent Cavern + smooth Cavity → Creases
  morph), and `Plane blend` (`0…1`) were judged on `RangeSheets` and `StructuralColorSheets`
  (step 50). With Emission 0, Orbit source, and Plane blend 0, `gallery-contact-sheet.png` and
  73 of 75 pictures of `scripts/docs-pictures.sh` stayed byte for byte identical (the other 2,
  `feature-placement-placed.jpg` and `feature-mixer-octahedron-50.jpg`, stayed within 1–2 of 255
  in a single 8×8 block from Metal fast-math scheduling; one-off, step 50).
- `GradientSizeTests`: the same scene at 240 × 150 and 960 × 600 gives the same average colors.
- `HSBColourTests`: screen ↔ linear round trips; the defaults show as written.
- `FurnaceTests`: an all-white surface (and a grey gradient) in a white sky reflects what it should;
  a white box with a shine (five pairs of Roughness and Metal, from a matte metal to a mirror)
  still disappears (no pixel brighter; at most 1 in 200, at edges, darker), and a polished white
  metal fractal creates no light.
- `EverySettingTests.theColorAndFinishResetsSplitEveryMaterialSetting`: every material setting
  is put back by exactly one of the two Resets, Color's or Finish's (`Material.withDefaultColours()`,
  `withDefaultFinish()`). Leaving Glitter smoothing out of both lists made it fail (one-off,
  step 34a).
- `EverySettingTests`: Glitter smoothing survives a save and load, clamping, undo and Swap,
  and blends straight. `EverySettingTests` and `SceneFileTests`: Roughness and Metal survive a save and load, clamping,
  undo and Swap, blend in the mixer and timeline (straight, like the other amounts), clamp to
  0–1, and read as matte from an older file.
- `GlossTests` (on the GPU, no picture): a white surface never multiplies a path's light by more
  than 1 and on average by exactly 1; a white sky reaches the viewer in the same amount by
  bouncing as when summed as a light from every direction (within 0.01, at Roughness 0.5 to 1).
  A metal reflecting 0.4 head on reflects within 0.02 of reference values at Roughness 1
  (three angles) and 0.71.
- `GlossRenderTests`: a polished metal face shows a small sun within 2 pixels of where a mirror
  would, over 20 times brighter than the matte face there; a rougher face gives a dimmer, wider
  highlight; at Roughness 0.99 the reference scene is within 2 % of the matte picture's brightness.
- `GlossRenderTests.aShortRenderOfAShinyGroundHasFewSpeckles`: the default shape on a brushed
  metal ground (Roughness 0.2, Metal 1) at 32 samples has under 0.2 % of its pixels far above
  what they settle to at 1024 (measured: 1 pixel of 19 200; 135 with the widening switched off).
- The widening was chosen on a sheet of four scenes (brushed metal ground, mirror ground,
  rippled water, gold) at strengths 0, 0.1, 0.2 and 0.4, at 64, 256 and 4096 samples. At 256
  samples the share of pixels off by more than 8 of 255 from the 4096-sample picture fell from
  4.9 to 0.6 % (brushed metal), 3.9 to 0.5 % (mirror) and 1.1 to 0.2 % (water); gold stayed at
  3.0 % (one-off, step 31b).
- Before and after the widening, all 55 matte pictures of these docs came out byte for byte the
  same; the nine with a shine changed (one-off, step 31b).
- On screen: the default shape on a ground dragged to Roughness 0.2 and Metal 1 showed no
  speckles round its foot or in its reflection at 53 and at 120 samples (step 31b).
- `GlossRenderTests.glitterSmoothingCalmsAPolishedShape`: a polished metal shape on a mirror
  ground, seen close with a low sun, at 32 samples against 1024: with the slider at 0.5 fewer
  than a third as many pixels stand far above what they settle to (measured: 11 of 19 200,
  against 374 at 0). `glitterSmoothingLeavesAFlatFaceAlone`: the sun's highlight on a flat
  metal face (Roughness 0.2) differs by under 0.1 % of its peak between 0 and 1 (measured: not at all).
- Glitter smoothing was tried at four strengths (slider 0, 0.27, 0.5 and 0.87) on three scenes at
  1000 × 700: the share of pixels off by more than 8 of 255 at 256 samples, against 4096,
  fell from 16.6 to 6.6, 3.2 and 1.5 % (the glittering view above), from 2.9 to 1.0, 0.8 and
  0.7 % (gold at Roughness 0.3) and from 1.9 to 0.4, 0.3 and 0.2 % (the default shape at
  Roughness 0, Metal 1) (one-off, step 31c).
- The same three scenes were rendered at 2, 4 and 8 times the size and shrunk back, to see
  what a pixel should hold once its detail is resolved. Without smoothing the glittering view
  is 9, 18 and 25 % darker than at window size, so part of the glitter's brightness comes
  from the pixel size. The slider at 0.27 gives the brightness of the 4× render within 6 %,
  at 0.5 that of the 8× render within 2 % (the glittering view; within 4 % for the other
  two). A matte scene at 4× differs by 3 % (one-off, step 31c).
- With the slider at 0, renders of those three scenes at 256 and 4096 samples came out byte
  for byte the same before and after, and so did every picture of these docs (one-off, step 31c).
- Speed at 1600 × 1000, best of 5, old and new shader run in turn: with the slider at 0 the
  default scene, gold and the glittering view took the same time per sample as before
  (within 0.5 %); at 0.5 gold took 15 % longer (7.8 to 9.0 ms) and the glittering view 11 %
  (28.4 to 31.5 ms) (one-off, step 31c).
- On screen: in the glittering view, dragging Glitter smoothing to 0.53 restarted the picture
  and it settled visibly calmer; Undo put the slider back to 0; with Roughness 1 and Metal 0
  the row was greyed out (step 31c).
- `GlossTests.aCoatSplitsTheLightAndAddsNone` (on the GPU, no picture): a white surface under
  a coat (over matte, satin and a rough metal) never multiplies a path's light by more than 1
  and on average by exactly 1, and lights and bounces agree within 0.01 for coats of
  Roughness 0.5 and 0.8. `aGreyUnderACoatIsDarker`: a grey of 0.5 under a full coat shows as
  0.314 head on (the coat's 4 % plus 0.96 × 0.286).
- Lights and bounces were compared once for a polished coat (Coat roughness 0.2, nine cases,
  8 million samples each): within 0.008 (one-off, step 32).
- `FurnaceTests.aWhiteBoxUnderACoatDisappears`: a white box under a full coat (over matte,
  satin and a rough metal) in a white sky still disappears.
- `GlossRenderTests.aCoatAddsASharpHighlightOverAWideOne`: on a rough metal face (Roughness
  0.6) a coat of Roughness 0.2 more than doubles the brightness where a mirror would show the
  sun, and adds under a fifth 20 pixels aside. `coatRoughnessDoesNothingWithoutACoat`: at
  Coat 0, changing Coat roughness changes no bit of the picture.
- `GuideImageTests.aCoatIsWrittenForTheDenoiser`: a coated matte surface is written with the
  coat's 4 % as its mirror color and the coat's roughness (0.7 for a duller coat).
- `EverySettingTests` and `SceneFileTests`: Coat and Coat roughness survive a save and load,
  clamping, undo and Swap, move with a blend (straight: `Blend.swift`), clamp to 0–1, and read as no coat from an older file.
- With Coat at 0, every picture of these docs came out byte for byte the same before and
  after the coat was added (one-off, step 32).
- Speed at 1600 × 1000, best of 5, old and new shader run in turn: at Coat 0 the default
  scene and a gold one took the same time per sample as before (within 1 %); a full coat cost
  2 to 3 % on the matte default scene (9.0 to 9.2–9.3 ms) and 1 to 2 % on gold (one-off, step 32).
- The starting Coat roughness was chosen on `MaterialSheets.coatRoughness` (six surfaces
  down; Coat roughness 0, 0.1, 0.2, 0.4 and 0.7 across under a full coat);
  `MaterialSheets.coat` shows Coat 0, 0.5 and 1. The darkening was chosen on a third sheet
  of the same six surfaces, a full coat with none, half and all of the darkening across
  (one-off, step 32).
- On screen: dragging Coat to 0.9 restarted the picture, which came out darker and glossier,
  and un-greyed Coat roughness and Glitter smoothing; dragging Coat roughness changed it
  again; Undo twice put both back (step 32).
- `FinishTests`: one finish on every color renders the same as that finish on the whole
  surface (Planes and Gradient); one metal color changes the picture from both all-matte and
  all-metal; the top color has its own; switching on starts every color at the surface's
  values; what counts as shiny for Glitter smoothing; the switch and a color's finish are one
  undo step each. `EverySettingTests` covers loading, clamping and blending of the new settings.
- With per-color finishes off, all 69 pictures of these docs came out byte for byte the same,
  and the default scene took the same time per sample as before (8.76 against 8.74 ms at
  1600 × 1000, best of 5, three runs alternating); switched on, about 1 % more (one-off, step 33b).
- Chosen to build from `FinishSheets.trial` (gold rims and bands on the default shape; a gold
  tracery on Cathedral, gold wedges on Fractal Football, metal parts on Megastructure);
  `FinishSheets.planeCoverage` showed which plane colors each preset shows (step 33b).
- On screen: switching it on left the picture as it was and greyed out Roughness and Metal (a
  Gradient scene); in the green gradient swatch, a gold color with Roughness 0.2 and Metal 1
  turned the rims into gold metal and put a sparkle on the swatch; Undo took back each edit
  in turn, then the switch (step 33b).
- `SceneModelTests.settingAPlaneColourTopsUpAShortList`: a short plane color list shows the
  defaults, and setting one tops it up without changing the colors before it.
- `MaterialPresetTests`: every preset's values are inside their ranges and the names are
  unique; a finish changes only Roughness, Metal, Coat and Coat roughness, and switches per-color
  finishes off; a metal gives one plain color (Planes, Fold color 0, Slope amount 0); applying one
  is one undo step; the mixer half-way between the matte default and a gold lacquer gives half-way
  numbers and colors; `Material.matches(_:)` highlights applied quick chips and clears when values
  diverge or per-color finishes turn on.
- The presets were chosen on `MaterialSheets.presets` (every preset across; a sphere, a rounded
  cube and the default seen close down). The metal colors were chosen on a one-off sheet of
  three depths per metal (one-off, step 33a).
- On screen: Material → Choose → Gold turned the default shape gold (Planes, Roughness 0.2,
  Metal 1) and restarted the picture; one Undo put every row back (step 33a).
- How many samples a shine needs was measured with the opt-in `SampleSheets`
  ([Rendering](rendering.md), Decisions, "Sample numbers").
- `GuideImageTests`: the denoiser's guides carry a metal's mirror color and roughness, none for a
  matte surface or the sky, and none where fog hides the surface.
- Matte scenes were compared before and after the shine was added: the gallery's contact sheet
  and all 55 pictures of these docs came out byte for byte the same, and the default and reference
  scenes rendered within 2 % of their earlier speed (one-off, step 30a).
- On screen: dragging Roughness and Metal changed the picture, and Undo put each back.
- `GalleryTests` and `ReferenceImageTests` cover every preset's colors and one gradient scene;
  `UndoTests` a color drag and a set button; `SceneFileTests` older files and clamping.
- Speed: Planes, Gradient and a crossfade measured within 0.1 ms of each other before `onSurface()`
  was added; with it, Gradient is about 1 ms per sample slower.
- Looks were chosen from render sheets: the fold-color rule, the default colors, the four featured
  gradient sets and the default (Deep Pastels at Repeat 1). Roughness against Metal was looked at
  on `MaterialSheets` (opt-in): five scenes, seven Roughness values across, three Metal values down.
- Checked by hand (`v2.0`, 2026-12-16): structural gradient sources (`Orbit`, `Cavity`, `Creases`),
  per-swatch Emission with real bounce illumination and sun badge (cleared by Color Reset, kept by
  Material finish presets), and soft `Plane blend` in Planes mode all worked as described.

## Not checked

- No test checks that the Fold detail slider's looks (patches → veins) stay as described; only the
  gallery pictures would catch a change.
- The twelve sets adapted from FractalSet (under More sets) were made by a recipe (lightness and
  color limits in Oklab, in the comment on `GradientSet.aurora`), not chosen from pictures.
- The shine is not compared with another renderer's pictures. The tests hold its energy, where a
  highlight falls and that lights and bounces agree; that a given Roughness looks like the same
  number elsewhere (Blender, say) is not checked.
- What MetalFX expects in its roughness image (the slider's value, as written, or its square)
  is not documented in its header; the slider's value is a guess.
- The widened highlight was not looked at on a scene where a shiny surface throws a sharp patch
  of sunlight onto a matte one (a caustic); there it must be blurred.
- Glitter smoothing has no physical calibration: the bend is a measure of disagreement, not
  a measured spread of facet angles, and the strength per unit of bend was set by eye and by
  the brightness of larger renders (above). The numbers are from the default shape; Megastructure was only
  looked at on the slider's range sheet (it hardly changes: its faces are flat). Not tried
  with fog or the extra lights, or in the deepest zooms, where rounding in the readings
  is allowed for but was not looked at.
- A bounce ray's normal is measured at the camera ray's pixel width, not at the width the
  path has spread to by then, so glitter seen in a reflection is smoothed by less than the
  same glitter seen directly.
- A highlight from the headlight or an extra light has no test of its own: they go through the
  same `reflected()` as the sun's.
- The presets were judged by eye at 256 samples under the default light and sky only; no
  other preset scene or lighting was looked at.
- Per-color finishes were looked at on one sheet at 512 samples: the default scene under its
  own light, three presets under theirs, without fog or extra lights, and a coat on one tile; how many samples a mix of metal and
  matte needs was not measured (a guess: as many as its metal parts alone).
- The coat is not compared with another renderer's pictures, and how many samples a coated
  surface needs was not measured on `SampleSheets` (a non-metal's shine, which a coat is, cost
  almost nothing there). The darkening's two numbers (0.6 and 0.09) are worked out for a coat
  like glass or lacquer, not measured. Coat below 1 was looked at only at 0.5, on a sheet.
- The Coat roughness bar's steps could not be told apart on its range sheet's 240 × 160-pixel tiles.

## Known limits

- Emissive crevices and veins are found by path-tracer bounce rays without direct next-event
  estimation, so very small bright emissive veins settle slower than the sun or extra lights.
- The metals mirror their surroundings, so under a pale sky they look paler; a preset is not
  adjusted to the scene's light. The coated presets (Glazed Ceramic, Lacquer, Car Paint) are
  grainier than the others at the same sample count (the coat's reflection settles slowly, below).
- With Planes, only two or three plane colors show in a typical view: some planes rarely win.
- At low iteration counts the gradient can come out speckled (3 iterations in the pictures on
  [Shape](shape.md)); not investigated.
- **Roughness and Metal per color with Planes:** one plane color covers nearly all of the
  default shape and Travertine at any Fold detail, so a material per plane shows little there;
  Cathedral Vault, Brain Coral, Redrock Strata and the Megastructure fixture mix their planes
  (`FinishSheets.planeCoverage`). Gradient coloring has no such limit.
- With per-color finishes on, a point that no fold plane mirrored keeps the surface's own
  Roughness and Metal, even at Fold color 1, where those rows are greyed out.
- Flat faces under a plain sky look much the same matte or polished, having little to
  mirror: a metal color shows most where it reflects the shape itself (Megastructure on the
  trial sheet).
- One coat for the whole surface, and one Glitter smoothing.
- A polished surface doesn't show the sun as a sharp disc: its highlight is no sharper than
  α = 0.03 (above), and reflections of the sky show no halo.
- Light caught between the facets of a rough surface leaves evenly in all directions. A real rough
  metal sends it more towards the mirror direction, so ours looks a little flatter at high
  Roughness than a renderer that scales the highlight up (Blender's "multiscatter GGX").
- A colored metal gets darker and more saturated as Roughness rises: at Roughness 1 it reflects
  about half of what it does polished. That is what light bouncing between facets does; ours is
  1 to 8 % darker still than the reference values it was tested against.
- Reflections end with the bounce limit (Light tab, Bounces): deep hollows of a polished shape
  show black where a mirror would go on reflecting. (Only a mirror bounce off the
  [ground](ground.md) isn't counted.)
- A metal settles slower than a matte surface: about three to four times the samples for the
  same grain ([Rendering](rendering.md), Decisions). A non-metal's shine costs almost nothing.
- Glitter smoothing above 0 costs 11 to 15 % more time per sample on a shiny shape: four more
  distance readings at every hit on the shape.
- The coat is on the fractal only (the [ground](ground.md) has its own Roughness and Metal),
  is colorless, and is always like glass or lacquer: 4 % head on at Coat 1.
- A coat over a polished non-metal (Roughness under 0.7, Metal 0) shows two colorless
  reflections, the coat's and the surface's own under it: about 8 % head on. Under real
  lacquer the lower one would nearly vanish.
- The light a coat lets in is worked out from the viewer's side only: light arriving at a
  grazing angle should be turned away by the coat more than it is, so coated surfaces lit
  from the side are a little brighter than they should be.
- A coat's reflection of the sky and the shape is found by 4 % of the samples seen head on
  (more towards grazing angles), so it settles slower than the highlights do.
- A polished shape with detail finer than a pixel glitters and settles slowly, and is
  brighter the smaller the picture is rendered, unless Glitter smoothing is raised (default
  0). Raised, the picture is darker than at 0: by 26 % for the glittering view above at 0.5,
  by 19 % for gold at Roughness 0.3. Even then a picture rendered larger comes out a little
  darker.
- Sunlight that a shiny surface throws onto a matte one is blurred (a highlight met after a
  matte bounce is widened, above), and a little is lost: measured in linear light, the lower
  part of a picture of the shape on a mirror or brushed metal ground came out 3 % darker
  (2 % on rippled water).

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
- **Matte keeps its own code path.** Roughness 1 with Metal 0 (and Coat 0, since step 32) runs the path tracer's lines from
  before the shine, behind one test of two uniforms (`hasGloss()`). Reason: every stored reference
  and gallery picture, every preset and every older file stays bit for bit as it was, with nothing
  to re-approve. Measured: default scene 8.7–8.8 → 8.9 ms per sample, reference scene 15.1–15.2 →
  15.2–15.3 (1600 × 1000, M4 Max), so no function constant. The matte and the shiny statements
  are written apart (`if (glossy) … else …`) and must stay so: as one expression choosing between
  the two, 4 of the 55 docs pictures changed in a few pixels (step 30a).
- **Older files and new scenes are matte.** A missing `roughness` or `metal` reads as 1 and 0; the
  default look was chosen as matte and stays so (step 30a).
- **One sampled facet decides bounce, matte share and what is caught between facets.** Reason:
  every sample then multiplies a path's light by at most what a white surface would, so the furnace
  test stays exact (no pixel above the sky's 1) instead of right only on average. The textbook
  layering (highlight plus a matte layer weighted by 1 − Fresnel at the light's angle) came out
  above 1 at grazing angles when worked through; it was not built (step 30a).
- **Light caught between facets is sent on evenly, not dropped and not scaled back in.** Dropping
  it (the plain model) made a white metal at Roughness 1 reflect 31 % seen head on, and a
  non-metal 7 % darker than matte there. The published corrections (Kulla and Conty 2017, Turquin
  2019) scale the highlight up from a table, so single samples carry up to 3.3 times the light
  they received and the furnace test turns statistical. Ours needs no table and keeps white
  exactly white; its cost is the flatter look under Known limits. Blender, Filament and MaterialX
  use the table method; the comparison is in
  [rough-metal-energy.md](../research/rough-metal-energy.md) (step 30a).
- **The caught light is tinted by all its further bounces** (`caught()` in `Gloss.h`): the
  series from the appendix of Kulla and Conty's notes, with their fit for the average share that
  escapes per bounce, and the matte layer as a second way out for a non-metal. Step 30a first
  tinted it by the surface color just once more, which was too bright for colored rough metals:
  a metal reflecting 0.4 head on gave 0.234 at Roughness 1, where a full simulation of the
  bounces gives about 0.20 (the research above, its own computation). Now 0.194, and 0.238 /
  0.344 / 0.321 against 0.257 / 0.361 / 0.325 at three more angles and roughnesses
  (`GlossTests.aRoughGreyMetalIsAsDarkAsItShouldBe`, margin 0.02). White is unchanged, exactly 1
  (after step 30a; owner chose this over leaving it or the table method, 2026-12-02).
- **A non-metal's shine fades out from Roughness 0.7 to 1.** With a full 4 % shine at Roughness
  0.99 the reference scene came out 8 % brighter than at 1 (a shine reflects white light off a
  colored surface that chalk would absorb), a visible jump as the slider left its end. With the
  fade it is within 2 % (`GlossRenderTests.justBelowMatteLooksNearlyMatte`). 0.7 is a first
  choice, not picked from a sheet (step 30a).
- **A highlight met after a matte bounce is at least α = 0.4 wide, times the path's blur**
  (`highlightAlphaAfterMatte` in `Gloss.h`; `blur` in `PathTracer.h` is 0 from the camera, 1 once the path has
  made a matte bounce, otherwise the largest spread of its mirror bounces: their α, widened by Glitter smoothing). Without it a shiny ground showed
  bright speckles round the shape's foot and in its reflection: on a brushed metal ground
  1.4 % of pixels were still off by more than 8 of 255 at 4096 samples, against 16384. 0.4 was
  chosen from a sheet of 0, 0.1, 0.2 and 0.4: at 0.2 some speckles were left at 256 samples,
  and at 4096 samples the four looked alike. It is the usual cure (Blender's "Filter Glossy";
  Jendersie and Grosch 2019, [references.md](../references.md)). Clamping bright samples
  instead would lose light everywhere; this loses 2 to 3 % of the light reflected onto the
  shape (Known limits). Only `lightAlpha` is widened: the bounce keeps the true α, so mirror
  images stay sharp and no sample carries on more light than before (step 31b).
- **Glitter smoothing is a slider, default 0, and files without it open at 0** (owner,
  2026-12-03). How much sparkle looks right is a matter of taste, and at 0 every earlier
  scene looks as it did. The slider's value s gives the strength 4 s² per unit of bend
  (`MaterialUniforms.glitterSpread`), so the low end is fine: strengths 0.3, 1 and 3 (the three tried, under "How it was
  checked") are the slider at 0.27, 0.5 and 0.87. The bend is read from four distance readings like the normal's
  (the idea of Toksvig 2005, [references.md](../references.md)). Taking it from the normal's
  own readings, at no cost, was built first, but it changed the last bits of one matte
  picture (a placed shape) even with the slider at 0, so `surfaceBend()` takes its own, only
  when the slider is up. Widening only what the camera sees directly
  left 10.7 % of pixels off at 256 samples in the glittering view; counting the bend into
  the path's blur as well (31b's `blur`) brought that to 3.2 %, because half that view is a
  reflection. Only highlights are widened: widening the bounce too would blur the mirror
  images (step 31c).
- **A coat's sampled facet splits the light; the surface below gets all the rest.** The same
  rule as for the shine itself (above): every sample then carries on at most what a white
  surface would, and the furnace test stays exact. The bounce is chosen by the coat's share
  itself, so neither choice needs a weight. Mirrored light that can't get out past the coat's
  other facets goes to the surface below too, not into a "caught" term of its own. Adding the
  coat's highlight on top of the bare surface (the plain layering) would create light at
  grazing angles (step 32).
- **The color under a coat is darkened, by the full worked-out amount** (owner chose it from
  a sheet of none, half and all, 2026-12-03). Without it a coated matte surface came out
  paler than the bare one (the coat adds the sky's reflection and takes nothing away), and a
  coat over matte looked like Roughness 0 with Metal 0. The formula and its 0.6 are OpenPBR
  Surface's "coat darkening" ([references.md](../references.md)); it leaves white white, so
  the furnace tests hold. No slider for it: it follows Coat (step 32).
- **Coat roughness starts at 0.1, and a new scene and older files have Coat 0** (owner, from
  `MaterialSheets.coatRoughness`, 2026-12-03). At Coat 0 none of the coat's code runs
  (`coated` in `radiance()`), so every earlier picture keeps every bit (step 32).
- **A coat doesn't fade out towards Coat roughness 1,** as a non-metal's shine does towards
  Roughness 1: that fade is there so the Roughness slider's end meets chalk without a jump,
  and Coat has its own 0. In the denoiser's guides a dull coat is written no rougher than
  0.7, or the fade there would write it as no shine (step 32).
- **The coat is on the fractal only, and a surface's own shine stays under it.** The ground
  already has a mirror, brushed metal and water. Keeping the lower shine is what gives a
  crisp highlight inside a soft one on a satin surface; its cost is under Known limits
  (step 32).
- **The Coat and Coat roughness bars are plain 0–1.** On their `RangeSheets` rows Coat
  darkens and gains its sheen in even steps; Coat roughness could not be judged at that size
  and takes the Roughness bar's travel, with the same α = roughness² behind it (step 32).
- **Highlights of lights use α of at least 0.03; bounces go down to 0.001.** A bounce ray can't
  find the sun (the sky it sees has no sun in it, so that sunlight isn't counted twice), so the
  sun reaches a shiny surface only by aiming at it, and a highlight narrower than the sun's disc
  would be a few blinding pixels. Letting bounce rays see the sun, weighted against the aimed
  rays (multiple importance sampling), would give a true mirror image of it; not built (step 30a).
- **The bounce is chosen by each share's strongest channel, not its brightness.** Brightness
  counts blue at 7 %, so a blue matte layer under a bright reflection was chosen rarely and then
  weighted up to about 14 times: blue speckles. By strongest channel no weight passes 2, and
  white's is exactly 1 (step 30a's review).
- **The Roughness and Metal bars are plain 0–1.** On `MaterialSheets` the steps from Roughness
  0.8 down to 0 looked about evenly different with α = Roughness². The bars are also rows of
  `RangeSheets` (Roughness, Roughness of a metal, Metal); those sheets were not looked at (step 30a).
- **The Glitter smoothing bar is plain 0–1,** with the square in the strength (above). On its
  `RangeSheets` row (the default shape and Megastructure as polished metal, seven steps) the
  default shape calms in even steps and Megastructure, with its flat faces, hardly changes
  (step 31c).
- **Material presets are finishes or metals, and fill in values, not a name** (step 33a). A
  metal's reflection is its color, so gold over a gradient wouldn't read as gold: a metal
  preset replaces the coloring (one undo brings it back); a finish keeps it. Like the gradient
  sets, files store the numbers, so older files and blends need nothing new. Glitter smoothing
  is left alone: it is about the picture's size, not the material.
- **Two sections, Color and Finish, each resetting its own half** (step 34a). Every material
  setting is listed in exactly one half (`Material.takeColours`, `takeFinish`), so a new
  setting left out of both fails `EverySettingTests`. The per-color Roughness and Metal are the
  Finish half's, though they are edited in the color swatches. A metal preset, chosen in Finish,
  also changes Color settings; Finish's Reset leaves those, Color's puts them back.
- **A material per color is two numbers per color, and the coat stays one** (step 33b). Each
  plane, gradient and top color has its own Roughness and Metal, picked by the weights that
  pick the color, so it costs about 1 % and needs no new shader structure (a uniform, not a
  function constant). A coat is one layer over everything, as lacquer over an inlay is.
  Tried first on a sheet (`FinishSheets.trial`) before any controls were built.
- **Per color is a switch, off by default; switching on copies the surface's values** (step
  33b). Off, the shader reads the surface's two numbers as before, so older files and every
  picture keep every bit. Copying means switching on changes nothing until a color is edited.
  A blend with a scene without per-color finishes counts each of its colors as its surface's
  finish, so it keeps its look part-way. A Material preset switches it off: it is a material
  for the whole surface.
- **The controls are in each color's swatch** (step 33b): the color and how it reflects are
  edited together, and no new rows are added while the switch is off.
- **The presets are judged on a sphere first** (step 33a). On the fractal, its fine detail,
  colors and hollows hid the differences (Chalk and Satin looked alike); a sphere and a
  rounded cube on a grey ground show the highlight's size, the rim and the reflections plainly.
- **The metal colors are the commonly quoted ones made deeper** (owner chose from a sheet,
  2026-12-04). As quoted for real-time renderers (gold 1.00, 0.71, 0.29 in linear light; steel
  starts from iron's; not checked against a primary source) a polished metal under the default sky
  read as cream once the tone map had squeezed it. Gold and copper are the measured values to
  the power 2.2, steel to 1.6 (`MaterialPreset.swift`).
- **Coloring is a uniform, not a function constant.** Measured on the then default scene at
  1600 × 1000, 2026-11-30: 15.3 ms per sample with Planes, Gradient or a crossfade, 15.4 before the
  gradient existed. Fold colors cost 2 % or less over plain banding at 2304 × 1800 on an M4 Max
  (steps 7, 13b).
- **Emission lives in each plane and gradient swatch, always on (not behind per-color finish)**
  (step 50). A matte stone or glazed geode shouldn't need per-color Roughness/Metal turned on just
  to make a core glow, and choosing a Finish preset keeps the colors and glow intact while Color's
  Reset clears both. Curved bar `0…12` (typed up to `100`) chosen on `RangeSheets` (owner,
  2026-12-16). Non-emissive scenes skip the emission path via `hasEmission == 0` so matte and
  non-emissive renders stay byte-identical and `FurnaceTests` energy conservation holds.
- **Structural gradient sources (Orbit, Cavity, Creases) with smooth crossfade** (step 50).
  `cavity = log(1 + trap) · 0.85` and `crease = 1 − exp(−20 · min_i(1.5^i · min_j |p·n_j − d_j|))`
  stay inside `DistanceEstimate.h` so `PathTracer.h` remains formula-agnostic; the scaling and
  1.5^i taper were chosen on `StructuralColorSheets` (owner, 2026-12-16) so Cavity spans core to
  outer tips and Creases draws crisp symmetry veins on matte stone without flooding open facets.
  Pure Orbit runs the original single-sample path untouched. Crossfading between different sources
  blends `(orbit, cavity, crease)` weights linearly and stores the two heaviest canonically
  (`gradientSource` + optional `gradientSourceMorph`), keeping Swap A and B exact and preventing
  50 % pops during Mixer/Timeline morphs (owner, 2026-12-16).
- **Optional `Plane blend` (`0…1`, linear) in Planes mode** (step 50). At 0, exact winner-take-all
  runs untouched; above 0, `exp((reflections[j] / most − 1) / (0.35 · foldBlend))` feathers
  competing-plane seams without weak distant planes muddying the tint (chosen to keep from
  `StructuralColorSheets` and `RangeSheets`, owner, 2026-12-16).
- **The default is Deep Pastels at Repeat 1.** Pastels as written came out nearly white under the
  exposure of the time, so Deep Pastels is Pastels with Oklab lightness × 0.72 and chroma × 2.2.
  Repeat was picked again after the size fix, because the small render sheets had not matched the
  window (step 17b).
