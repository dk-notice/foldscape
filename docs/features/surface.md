# Surface

## What it does

The Color and Surface tabs set what the fractal is made of: its color, which comes from how the formula
built each point, and how it reflects, from matte like chalk to polished, and from stone to metal.

| Gradient (the default) | Gradient, Repeat 4 |
|---|---|
| ![Gradient coloring](../images/feature-surface-gradient.jpg) | ![Gradient repeated four times as often](../images/feature-surface-gradient-repeat-4.jpg) |

- **Gradient:** a ramp of 2–8 colors with movable stop positions, per-segment midpoints, and a
  **Smooth / Linear / Step** transition curve laid along the form (looping seamlessly in **Wrap**
  mode, or pinned to a **Min**–**Max** window in **Clamp** mode), driven by one of eight structural
  and spatial **Source** modes: **Orbit** (smooth bands following the form's layers, the default),
  **Cavity** (deep hollows/cores to outer tips), **Creases** (crisp veins along symmetry fold
  planes), **Curvature** (concave crevices through flat faces to convex worn edges), **Rim**
  (Fresnel grazing-angle iridescence), **Strata** (3D geological height layers with subtle noise
  warp), **Radial** (distance from fractal core to tips), or **Veining** (3D procedural mineral marbling).

A **top color** can blend onto surfaces that face up, like snow or moss. Any gradient stop
can also **emit light** (**Emission** inside its swatch), turning crevices, veins or cores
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
  color. (The third picture changes the coloring too: a 2-color gradient from a gold at 0.7 of
  its brightness to the same gold, and Slope amount 0.)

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

The **Material** section sets the finish in one click, from seven named materials:

- **The seven** keep the scene's colors and set how it reflects and what light passes through:
  Chalk, Glazed Ceramic, Velvet, Metal, Coated Metal, Wax, and Glass (Clear or Frosted).
- **Metal Colors** (a menu: Gold, Copper, Brushed Steel) also give the whole surface a 2-stop
  metallic gradient in their own color (with Slope amount 0), since a metal's reflection is its color.

A **Material Mask** gives the surface a second, accent finish inside a band of a pattern: the
Finish section sets Roughness, Metal, Coat and Micro-bump everywhere, and where one of the eight
structural drivers (`Curvature`, `Creases`, `Cavity`…) falls inside the band, the surface takes
the accent's own values and, optionally, a tint. A band can polish the flat faces to metal while
hollows and ridges both stay matte, or run gold along the creases of a stone.

Drivers still decouple single values from base Color. **Roughness**, **Metal** and **Coat** can
each leave the mask for a pattern and range of its own (**Own Pattern**, in the Material Mask
section), and **Emission** has a driver in its own section: each reads any of the eight
structural drivers with its own clamped `Min`–`Max` window (invertible by setting `Max` below
`Min`) and `Low`–`High` output range, plus a separate **Glow color** for driven emission.

**Micro-bump** (the Texture section), **Sheen**, **Backlight**, **Glass**, and **Subsurface** add physical
surface realism and volumetric light transport on top of the base finish without changing the
marched geometry: **Micro-bump** perturbs the shading normal with procedural stone grain, coral
pores, carved strata, or orbit grooves; **Sheen** adds an energy-conserving grazing-angle velvet
or powdery mineral bloom; **Backlight** (the saved `translucency`) lights thin edges (coral fins, jade ridges, wax)
from behind through two fast distance-estimate thickness probes; **Glass** (the saved `transmission`) turns the fractal into
refractive glass or crystal with Snell/Fresnel internal ray marching and Beer–Lambert color
absorption; and **Subsurface** runs a multi-bounce volumetric random walk inside the solid for
wax, marble, jade, or milky crystal. Its **Directionality** makes that light keep its
direction, so thin parts glow when a light is behind them:

| Subsurface, Directionality 0 | Directionality 0.75 |
|---|---|
| ![Thin plates lit from straight behind, scattering evenly](../images/feature-surface-directionality-0.jpg) | ![The same view with Directionality 0.75: the plates in front of the sun glow](../images/feature-surface-directionality-075.jpg) |

(The Megastructure test scene with the sun straight behind it, a dim sky, and Subsurface 1
at Depth 0.4: the default scene's parts are too thick for the effect to show.)

**Cut Face** turns [Transform → Cutout](shape.md) into true geodes and banded agates: whenever a ray
hits the exposed Slice or Sphere cross-section, it can override the cut face's color (with
**Color mix** `0` keeping the fractal's interior bands for polished banded agates and `1`
painting a solid geode core), **Roughness**, **Metal**, **Coat**, and **Emission**.

## How to use it

Inspector → Color tab (⌥⌘3): four full-width sections fitting the narrowest inspector width
(`265 pt` with always-on scroll bars): **Palette** (direct-manipulation 2–8 stop gradient ramp
with movable pins, midpoint diamonds, **Smooth / Linear / Step** curve, **Reverse**, and inline
**Tune**), **Palette Library** (inline collapsible **3 × 8** grid of 24 built-in
palettes with **Harmonize**, **From Photo…** and **Colors only**), **Color Mapping** (**Source**, **Wrap / Clamp**,
and paired **Repeat / Offset** or **Min / Max** number tiles), and **Upward Tint** (collapsible,
defaulting closed with **Slope amount** `0`, showing an active status pill when raised).
Inspector → Surface tab (⌥⌘4), on number tiles: **Material** and **Finish** (open at first),
then **Texture**, **Light Through**, **Material Mask**, **Emission**, and **Cut Face** (off by default,
with a header switch while there is a cutout), which start collapsed and show a summary of what is on in their
headings. Each setting section's **Reset** puts back only its own settings (**Palette**, **Color
Mapping**, **Upward Tint**, **Finish**, **Texture**, **Light Through**, **Material Mask**,
**Emission**, and **Cut Face** while it is switched on); Material has none, since a material only writes values into the
other sections (Undo reverses a pick). Every row: [controls.md, Color tab](../controls.md#color-tab)
and [Surface tab](../controls.md#surface-tab).

- **Palette:** the full-width interactive gradient ramp shows one loop of the ramp (or end-to-end
  in Clamp mode) and doubles as a **Photo Palette Drop** target (drop any `.png`, `.jpg`, `.heic`,
  `.tiff`, or `.webp` image onto it to extract an Oklab-balanced 3D palette via Apple's ImageIO).
  The image is read in the background; if another scene or preset is opened, the timeline's
  cursor moves to another moment, an edit is undone or redone, or a second photo is chosen
  before it has been read, its colors are not applied. Choosing a photo stops a playing clip,
  as an edit does.
  **Click anywhere on the bar** to insert a stop (up to 8, initialized to the ramp's color and
  emission there); **drag a stop pin sideways** to move it along `0–100%` (Option-drag for 10×
  fine control; pins cross neighbors cleanly while keeping paired `Emission` attached); **drag a
  pin downward off the bar** to remove it (down to 2 stops). **Click a pin** to open its popover
  for color, exact **Position** (`0–100%`), **Emission**, swap left/right (`←`/`→`), duplicate, or
  remove (right-click a pin for the same actions, or right-click the bar to **Distribute Stops
  Evenly**, **Reset Midpoints**, or **Reverse Gradient**). **Midpoint diamonds** above the bar
  widen or narrow each band (`5–95%`, Option-drag for fine control, double-click to reset to
  `50%`); in **Wrap** mode, an extra diamond governs the wrap segment from the last stop back to
  the first. Below the ramp sit the **Curve** selector (**Smooth**, **Linear**, or **Step**, where
  the midpoint sets the sharp cut between bands), **Reverse** (flips active stops, positions,
  midpoints, and paired emissions in one undo step), the stop count (`5/8`), and **Tune** (toggles
  inline **Hue**, **Sat**, and **Light** Oklab LCH tiles right below the ramp so you can watch
  both the ramp and the fractal live without a popover covering the canvas).
- **Seeing where the colors land** (step 70b-2). Three aids tie the ramp to the picture:
  - The **histogram** over the ramp shows how much of the fractal in view each part of the ramp
    colors: a peak stands over the stops that color the most. It follows the picture as the
    camera, the shape or the mapping changes. In **Clamp** mode an orange bar at an end counts
    the surface below Min or above Max, which the first or last stop colors flat.
  - **Rest the pointer on a stop's pin** (or drag it) and the picture lights up the part that
    stop colors: that part keeps its color and brightness, everything else goes dim and nearly
    gray. Nothing is rendered again, and saved images never show it. When a drag that carried
    a pin past a neighbor ends, the lit stop is the dragged pin's if the pointer is still on
    it, else none (`GradientRampEditor.pinFrame`). A Position typed in a stop's editor without
    Return lands before the editor's Move, Duplicate or Remove acts, and may carry the stop
    past a neighbor: the button still acts on that stop
    (`GradientRampEditor.index(_:afterEditedStopMovedFrom:to:)`).
  - The **eyedropper** button under the ramp turns the pointer over the picture into a probe: a
    tick on the ramp and histogram shows where the surface under it gets its color. **Click**
    to add a stop there, in the color the ramp already has at that place (the blend to either
    side shifts a little, as when a stop is added by clicking the bar); a click within 2 % of
    the ramp of an existing stop finds that stop instead (a Wrap ramp's two ends are
    neighbors). **Shift-click** always adds. Either way the stop is lit up on the fractal
    until the pointer moves, and a note in the picture names it. Where the gradient gives less
    than half the color (the sky, the ground, a face mostly under Upward Tint, a cut face in
    its own color) there is nothing to pick. Drags and scrolling still move the camera; a
    double-click doesn't focus the lens or set the orbit point while it is on. **Escape**
    (with the keyboard in the picture), or the button again, switches it off; so does leaving
    the Palette section.
- **Palette Library:** collapsible **3 × 8** grid of 24 curated 3D-native Oklab palettes in
  family order — **Essentials** (`Graphite`, `Blue Hour`, `Carmine`), *Mineral & Stone*,
  *Ceramic & Patina*, *Organic & Reef*, *Luminous / Emissive*, and *Vivid* — with **Harmonize**,
  **From Photo…** and the **Colors only** checkbox in its header. With **Colors only** on, a
  tile, Harmonize or a photo replaces the colors alone: stop glow, the color Source, the Curve
  and the Material Mask stay as they are (try Verdigris over a scene whose mask
  is already tuned), the stops stay where you put them when the palette has as many stops
  (with another number they are spaced evenly), and the tiles lose their marks, since a click then sets nothing else. Off, a
  palette also sets or clears those: a palette with metallic veins (`✦`: Basalt & Gold,
  Kintsugi, Verdigris) sets the color Source and a Material Mask for the metal (the accent
  only: the surface around the veins keeps your Finish), and a plain palette takes such veins
  away again but leaves a mask or an own pattern you made yourself. The switch is remembered between launches. Each tile shows a live mini ramp and its name, carries a
  top-left mark when it also sets glow (`☀`) or metallic veins (`✦`), and highlights
  with an accent outline and top-right checkmark while its colors match the scene (clearing once
  any stop is edited). After clicking a tile, arrow keys (`←`/`→`/`↑`/`↓`) step through
  neighbors and apply each one as one undo step. A fixed-height name strip under the grid shows
  the full name, family, and any extra settings on hover without restarting the render.
- **My Palettes** (in the Palette Library): the **My Palettes** menu beside **Colors only**
  has **Save Current Gradient…**, which asks for a name and saves the gradient as it is: its
  colors, the stops' places, the midpoints, the Curve and each stop's glow. Not the color
  Source, the Wrap or Clamp range, or the Material Mask, which stay the scene's
  own (a preset keeps those). In the name, a slash or colon becomes a dash and dots and spaces
  at the ends go, since it is the file's name. If the name is already taken, whatever its
  capitals, Save asks before replacing that palette. Saved palettes appear in every scene in rows of their own above
  the built-in grid (then headed **Built In**), sorted by name, each tile drawing the ramp as
  it was saved, with the glow mark (`☀`) when a stop glows.
  A click applies one as one undo step; **Colors only** governs it like any tile. Stops that
  were evenly spaced are spaced evenly for the scene's own Wrap or Clamp; moved stops keep
  their places. The arrow keys step from the saved rows into the built-in grid and back. Each
  saved palette has a submenu in the menu, and the same items on a right-click of its tile:
  **Rename…** (a name another palette has is refused), **Replace with Current Gradient…**
  (asks first: a file has no Undo) and **Move to Trash…** (asks first; Finder can put it
  back). **Show Palettes Folder** opens
  `~/Library/Application Support/Foldscape/Palettes/`: each palette is a small `.json` file
  named after it, so copying a file in or out shares one. A file added in Finder shows when
  Foldscape next comes to the front; one that isn't a palette is passed over without a word.
- **Color Mapping:** **Source** chooses what drives the ramp from the eight modes above
  (**Mixed** appears part-way through a Mixer or Timeline crossfade between two different
  sources). **Range** switches between **Wrap** (the default: loops seamlessly using **Repeat**
  `0.1–10` and **Offset** `0–1`, where 1 is a whole loop) and **Clamp** (pins the first stop at
  or below **Min** and the last stop at or above **Max**, bar `0–1.5` / typed `−2…4`, so outer
  faces can hold pure chalk-white without wrapping around; setting **Max** below **Min** inverts
  the ramp, and the preview strip updates to non-looping).
- **Emission** (inside each gradient stop's swatch popover, default 0, curved bar 0–12,
  typed up to 100): makes that stop emit real path-traced light (`color × emission`), illuminating
  nearby matte surfaces and reflecting in glossy ones. A glowing swatch shows a
  small sun icon in its bottom-right corner. Palette's Reset clears emissions; the Surface tab's Resets and
  the seven materials keep them (a Metal Color switches to a 2-stop metallic gradient and clears stop emissions).
- **Upward Tint:** **Slope amount** (default `0`, so a new scene shows its chosen gradient
  without an upward tint); once above 0, **Top color** and **Slope angle** (the tilt from
  straight up where it starts) appear underneath, and the collapsed section heading shows a
  status pill (e.g. `45%`).
- **Material:** click one of the seven (**Chalk**, **Glazed Ceramic**, **Velvet**, **Metal**,
  **Coated Metal**, **Wax**, and **Glass** as **Clear** or **Frosted**; the one your settings
  match is highlighted), as one undo step. A material fills in the numbers and the file stores
  the numbers, so they can be changed afterwards. Each sets Roughness, Metal, Coat, Coat
  roughness, Sheen (with its width and color when on), Glass (with IOR and Absorption depth when
  on), and Subsurface (with its Depth when on), clears Backlight, and switches the Material
  Mask and any Roughness, Metal or Coat pattern of its own off. Texture, the colors and Emission are kept. The **Metal Colors**
  menu (Gold, Copper, Brushed Steel) also sets a 2-stop
  `Orbit` gradient from 0.7 of its color to its color with Slope amount 0.
  Glitter smoothing is never changed.
- **Roughness** (0–1; 1 is matte) and **Metal** (0–1). Gold, copper or steel is Metal 1 with that
  metal's color as the surface color. A metal takes about three to four times the samples of a matte surface to settle; a non-metal's shine costs almost nothing.
  The [ground](ground.md) has its own Roughness and Metal (World tab).
- **Coat** (0–1, default 0): how much of a clear coat lies over the surface. **Coat roughness**
  (0–1, default 0.1; greyed out while nothing has a coat): 0 is a polished coat. A coat costs 1 to 3 %
  more time per sample. How many samples it needs was not measured (a guess: about as many
  as the surface below, since a non-metal's shine cost almost nothing).
- **Texture** is Micro-bump on one row: **Pattern** (**Grain**, **Pores**, **Strata**, or
  **Grooves**), **Amount** (0–2, default 0: procedural micro-surface normal perturbation; above 1
  the texture is exaggerated) and **Size** (logarithmic `0.005–2.0` fractal units). Each pattern
  has a starting Size (Grain `0.025`, Pores `0.05`, Strata `0.08`, Grooves `0.5`): choosing
  another pattern moves Size to that pattern's starting size while Size is still the old
  pattern's, and keeps any other Size. Option-click on Size goes to the current pattern's
  starting size. All three stay in view, and the pattern and
  size are kept while Amount is 0. Fades out smoothly as the pixel footprint nears
  the feature size so distant views stay clean, and shows in the Normals debug view (`⌘2`).
- **Sheen** (0–1, default 0): soft grazing-angle velvet or powdery mineral sheen. Once above 0,
  **Sheen width** (the saved `sheenRoughness`; `0–1`, default `0.5`: tight velvet rim toward 0, broader mineral bloom
  toward 1) and **Sheen color** appear underneath.
- **Light Through** holds three effects, each an amount whose own tiles appear beneath it once it
  is above 0; they combine freely (Glass with Subsurface gives cloudy crystal or sea glass).
  - **Backlight** (the saved `translucency`; 0–1 on a curved bar, default 0): thin-edge backlighting from direct
    lights behind the shape. Beneath it: **Depth** (logarithmic `0.01–1.0` fractal units: how
    thick an edge can still transmit backlight) and **Color** (subsurface tint).
  - **Glass** (the saved `transmission`; 0–1, default 0): dielectric glass / crystal refraction
    through the solid (Roughness smoothly controls clear crystal → frosted glass). It acts on
    the non-metal part of the surface: at Metal 0.5, Glass 1 makes the surface half glass and
    half metal, and it does nothing on full metal. Beneath it: **IOR** (`1.0–2.5`, default `1.5`: water
    `1.33`, glass `1.5`, sapphire `1.77`, diamond `2.42`) and **Absorption depth** (logarithmic
    `0.02–5.0` fractal units, default `1.0`: Beer–Lambert absorption thickness tinted by the
    surface color).
  - **Subsurface** (0–1, default 0): multi-bounce volumetric subsurface scattering inside the
    solid for wax, marble, jade, or opal. It acts on the non-metal part of the surface: at
    Metal 0.5 half as much light goes under as at Metal 0, and none on full metal. Beneath it: **Depth**
    (logarithmic `0.01–1.0` fractal units, default `0.15`: mean free path inside the volume),
    **Directionality** (the saved `subsurfaceAnisotropy`; `0–0.9`, default `0`: how straight
    light keeps going inside the solid) and **Color** (subsurface scatter tint).
    With Directionality up, a thin part with a light behind it glows towards the camera, like
    a leaf held against the sun, while thick parts stay as they were; seen with the light
    well off to one side the same thin part is a little darker, since that light now goes on
    past the camera. In cloudy glass (Glass with Subsurface) it makes the haze scatter
    forward, so what is behind shows through more. No material button raises it: Wax
    puts it back to 0 (and is lit only at 0); the others leave it alone.
- **Material Mask** (a section, collapsed at first; its heading shows the mask's Source):
  - **Source**: `Off`, or the pattern the band selects along, one of the eight structural
    drivers. The Color tab's gradient keeps a source of its own.
  - **Show mask** (beside Source while the mask is on): shows where the mask lands instead of
    the picture, the base finish black, the accent white and the feather gray; what isn't the
    fractal is dark blue. It is the **Material Mask** view of View → and the Viewport Quality
    popover (`⌘8`), so it is never saved with a scene and never in a final render or a video.
    Switching the mask off or resetting the section goes back to the picture.
  - **Band**: **Position** (the middle of the band, as a value of the pattern), **Band width**
    (edge to edge) and **Feather** (how far in from each edge the accent fades up, in a
    straight line; `0` is a sharp edge). The bars run `0–1` (Feather `0–0.5`); most patterns'
    values lie in `0–1`. Put Position near 0 or 1 to pick out that end of the pattern. Try
    Curvature at Position `0.83`, Band width `0.1`, Feather `0`: a strip along the ridges.
  - **The band bar** (above the three tiles while the mask is on; hidden, with its
    eyedropper, while Show Only Animated Settings filters the inspector): a histogram of the
    pattern's values in the picture, with the band drawn on it, as tall at each value as the
    accent is strong there (sloping over the feather). A peak is a value much of the fractal
    in view has. **Drag the band** to slide it, **drag an edge** to move that edge alone
    (Position and Band width change together), or **press off the band** to bring its middle
    to the pointer. An edge moves by as much as the pointer does, so a press alone moves
    nothing. One drag is one undo step. The numbers under the bar's ends are the
    pattern values there: `0` and `1` for Creases, Curvature, Rim and Veining; for Orbit,
    Cavity, Strata and Radial the values in view, which a new view may change (never during a
    drag). A band that reaches past an end is cut off there, with an arrow beside the bar.
  - **The eyedropper** (the button in the Band heading): while on, the pointer over the
    picture shows as a tick on the bar which value the pattern has under it, and a **click
    centers the band** on that value, so every point with a like value joins it (one undo
    step; the width stays). Drags still move the camera. The button switches it off, and
    so does Escape with the keyboard in the picture, or the bar leaving the screen (another
    tab, the section closed, Source `Off`). It and the gradient ramp's eyedropper are never
    on together. The bar and the eyedropper work with **Show mask** on as well, and read
    nothing in the other debug views (Normals, Depth…): the bar is then empty.
  - **Accent**: **Roughness**, **Metal** and **Coat** inside the band (each grayed out while
    that value has a pattern of its own); **Micro-bump**, the amount inside the band, so a
    polished vein can be smooth in grainy stone (Texture's Pattern and Size serve both); and
    **Tint** with its **Tint color**: how much of that color replaces the surface's own inside
    the band (`0`: the band keeps your palette).
  - **Own Pattern** (a group, closed at first; its heading names the values that have one):
    three menus (**Roughness**, **Metal**, **Coat**), each `Off` or one of the eight
    structural drivers. Turning one on shows **Min** / **Max** beside it (`0–1.5` bar / `−2…4`
    typed; `Max < Min` inverts) and **Low** / **High** (`0–1`) beneath. That value then follows
    its own pattern everywhere: the mask and its Finish tile (dimmed) no longer set it.
  - Applying a material switches the mask and the own patterns off. **Mutate Surface** nudges
    the accent's Roughness, Metal and Coat while the mask is on.
  - A scene saved before the mask opens looking as it did: see "Decisions".
- **Emission** (a section, collapsed at first): the Emission driver's **Source** and **Glow
  color**, then **Where** (**Min** / **Max**, as above) and **Brightness** (**Low** / **High**,
  curved `0–12` / typed `0–100`, with the first 30% of the scrub for 0–0.1; High starts at
  `0.025`). Applying a material keeps it. With a source chosen, while
  Light → Global's Emissive multiplier is 0, or Emissive is switched off in the Light Stack, the section says the glow is muted, and its collapsed
  heading reads `Muted`.
- **Cut Face** (the last section of the Surface tab, off by default): the finish of the
  cross-section that **Transform → Cutout** exposes. While Cutout is Off the section is one row
  with a **Set Up Cutout** link to Transform → Cutout, and the saved finish is kept. With Slice
  or Sphere on, the heading carries the switch (off: the cut stays and shows the fractal's own
  finish, and the section is a note and the link) and, switched on, the section has three rows: **Color** and **Color mix** (`0`: banded agate
  keeping interior fractal bands, with the swatch dimmed; `1`: solid core in the Cut Face
  color); **Roughness** (default `0.15`), **Metal** and **Coat** (uses Finish's Coat
  roughness); and **Emission** (curved `0–12` / typed `0–100`). Beneath them, the kind of cut
  beside **Edit Cutout in Transform**; Transform → Cutout's **Edit Cut Face in Surface** leads
  back. Neither link changes the scene.
- **Glitter smoothing** (the last tile of **Finish**; 0–1 on a curved bar, default 0; grayed out while nothing in use shines and there is no coat; the mask's accent, active finish drivers and shiny Cut Faces count too). A polished shape whose
  detail is finer than a pixel glitters: each pixel holds many tiny facets, a few of which flash
  the sun at the camera, and the picture takes thousands of samples to settle. Raising the
  slider calms that, and the picture comes out a little darker and softer. Flat polished faces
  keep their sharp highlights at any setting.

| Glitter smoothing 0 | 0.5 |
|---|---|
| ![A polished metal shape on a mirror ground, glittering](../images/feature-surface-glitter-smoothing-0.jpg) | ![The same view with Glitter smoothing 0.5](../images/feature-surface-glitter-smoothing-05.jpg) |

Both at 256 samples: a polished metal shape (Roughness 0, Metal 1) on a mirror ground, seen
close with a low sun.

A color swatch opens a color wheel with hue, saturation and brightness. One drag, one typed value or
one set button is one undo step.

## How it works

While the formula folds a point (see [Shape](shape.md)), it keeps a record of what happened, and
the surface color is read from that record at the point where a ray hits:

- **Gradient** reads one of eight structural or spatial drivers in `evaluateDriver()` (`PathTracer.h`),
  using `ColourSources` only when a formula driver is active:
  - **Orbit** (default): the average distance from the origin over the iterations, iteration i
    weighted ½^i, so the first, biggest copies set broad bands and later ones add ripples.
  - **Cavity**: `log(1 + trap) · 0.85` from the orbit trap, placing deep cavities/cores near 0 and
    outer tips toward 1.
  - **Creases**: `1 − exp(−20 · min_i(1.5^i · min_j |p · n_j − d_j|))`, measuring proximity to the
    nearest fold plane right after each iteration's folds sort `p` into the symmetry wedge (0 on
    every symmetry seam, tapering cleanly on deeper iterations and rising toward 1 on open faces).
  - **Curvature**: a 4-tap regular tetrahedron SDF Laplacian in fractal space (`sum(d(q + h·e_i)) − 4·d(q)`
    at a fixed fractal-space probe step `h = clamp(0.015 · unwarpedBoundingRadius, 0.005, 0.045)`),
    independent of pixel-width normals and residual marching distance, mapping concave crevices
    toward 0, flat faces to 0.5, and convex edges toward 1.
  - **Rim**: Fresnel grazing angle `1 − |normal · viewDir|` (0 facing the viewer, 1 on silhouettes).
  - **Strata**: normalized fractal-space height `(q.y / (2 · R) + 0.5)` plus a 2-octave 3D lattice
    value-noise warp.
  - **Radial**: normalized fractal-space radius `|q| / max(R, 0.5)` from core (0) to tips (~1).
  - **Veining**: 3D domain-warped 4-octave FBM lattice noise in fractal space, independent of fold
    symmetry.
  In **Wrap** mode (`gradientClamp == 0`), `fract(driver · Repeat + Offset)` runs around the
  circle `[0, 1)` through the active stops and across the wrap segment from the last stop back to
  the first; in **Clamp** mode (`gradientClamp != 0`), `(driver − Min) / (Max − Min)` is clamped
  to `0…1` and holds the first stop below its position and the last stop above its position. Each
  segment shapes its progress `t` through its midpoint bias (`pow(t, log(0.5) / log(m))`) and
  curve (**Smooth**: smoothstep, **Linear**: straight, **Step**: hard cut at `m`), then blends
  neighbouring colors in **Oklab**, a color space where equal steps look equal, so teal to magenta
  stays bright halfway instead of passing through grey. When stops are evenly spaced with `0.5`
  midpoints and **Smooth** curve (`gradientIsUniform == 1`), the shader takes the exact original
  fast path so existing scenes and presets keep every bit. During a Mixer or Timeline blend
  between two different sources, `gradientSourceA`, `gradientSourceB`, and `gradientSourceMix`
  crossfade the finished gradient outputs smoothly (color and emission).
- **The driver image** (step 70b-2). `surfaceColour()` also hands out the driver's raw value
  (before Wrap or Clamp) and the gradient's share of the color, 0…1: less under Upward Tint and
  on a cut face with a color of its own; during a blend between two sources, the one that counts
  for more. The window's first sample of a picture writes both for each pixel into the driver
  image (`DriverImage`, zero on the sky and the ground). Beside them it holds the raw value of
  the Material Mask's pattern there and a 1 where the first hit is the fractal (step 70e-2):
  four 32-bit floats a pixel in all. It is written in the Shaded and Material Mask views; the
  gradient's three readers answer in the Shaded view only.
  Three readers for the gradient, and the mask's band bar:
  - the **histogram** (`DriverHistogram`): the CPU reads about 24,000 pixels spread over the
    image, puts each through the material's mapping (`GradientRamp.barPosition`) and counts it,
    by its share, in one of 128 bins along the ramp; heights are drawn as square roots, so a
    thin crease still shows beside a broad face. Worked out only while the ramp is on screen,
    at most about 8 times a second while the picture moves;
  - the **eyedropper**: one read of the pixel under the pointer, or the nearest of the 5 × 5
    around it where the gradient gives at least half the color (`DriverImage.leastShare`), as
    the surface probe looks around a lacy shape's gaps; the pointer's place is first bent as
    the present pass bends the picture for lens distortion;
  - the **band highlight** in the present pass (`bandWeight()` in `Present.metal`): each pixel's
    value goes through the mapping to a place along a 1024-entry table of the hovered stop's
    weight (`BandHighlight`, built from the CPU's `GradientRamp`), and the pixel is dimmed by
    what is missing from a full weight. It runs after the tone curve, grade and grain (before
    the HDR stretch) and never restarts the picture ([Rendering](rendering.md));
  - the **mask's band bar** (step 70e-2): the same spread of pixels, counted in 128 bins
    along the bar's span of the pattern's raw values (`MaskHistogram`), every fractal pixel
    alike, and one read under the pointer for the mask's eyedropper, looked for around it as
    the ramp's is but wherever the fractal is (the mask reads under a tint and on a cut face,
    where the gradient's share is small). The span is `0…1` for a pattern that never leaves
    it; for the others it is the values in view without the outermost half percent at each
    end, widened to round numbers. A moving picture keeps the last span and a settled one
    fits anew, and the bar holds its span for the length of a drag.
- **Emission** is carried alongside reflectance (`gradientEmissions`): linear emitted radiance
  is eased between neighbouring stops by the same shaped factor `f`; top color masks emission by
  `slopeAmount · slope`. In `radiance()`, emitted light is added as `throughput · emission` right
  after camera-ray fog and on every bounce, so glowing pockets illuminate surrounding matte faces
  and reflect in shiny surfaces. When `hasEmission == 0`, the emission path is skipped completely
  so non-emissive scenes keep every bit.
- **Top color** is blended in by how much the surface faces up, starting at the slope angle.

The ray marcher stops up to a pixel's width short of the surface, and every iteration multiplies that
gap by the scale. So before reading the gradient driver (Orbit, Cavity, or Creases), the hit point is first stepped onto the surface
(up to three distance estimates along the normal, exiting early once `|d|` is already inside the
float32 precision floor `10⁻⁷ × (1 + |p|)`); without that the gradient's colors changed with the
render size. This costs about 1 ms per sample.

Colors are stored as linear reflectance (0–1: the share of light reflected) but edited as screen
colors, so equal slider steps look equal. Most defaults reflect 0.2–0.6 of the light, like real
materials: light that bounces n times is scaled by the reflectance n times, and at 0.86 crevices
filled with light.

The path tracer only sees `ColourSources` (the orbit, cavity and crease values): it never learns
what a fold plane is, so another formula could fill the same slots.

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
  distance readings round the hit, one pixel apart (`surfaceGradient()`, shared with the normal so
  no extra distance evaluations are taken),
  agree on a flat face, and their sum has a known length; across a crease, or over detail
  smaller than the pixel, they pull different ways and the sum is shorter. That shortfall is
  the "bend" (`bendFromGradient()`). The slider turns bend into extra highlight
  width, as if the surface were that much rougher there, for every light's highlight on the
  fractal (the ground is flat, or has its ripples' own roughening). A mirror
  bounce off such a spot also counts as blurred by that much, so the glitter seen in a
  reflection (in a mirror ground, say) is calmed too. The bounce itself keeps the surface's
  own sharpness, so reflections of the sky and the shape don't change. At 0 the bend is not
  used, and the highlight width is unchanged.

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
- **Micro-surface bump tilts only the shading normal** (`microBumpNormal()` in `PathTracer.h`,
  also called by `normalsView()` in `DebugViews.h`). Evaluated in fractal space after `onSurface()`
  using analytic 3D noise/Worley/strata derivatives or 4-tap orbit-trap differences (`Grooves`),
  projected onto the geometric tangent plane and faded by the fractal-space pixel footprint
  (`(tolerance / placement.size) / bumpSize`). Size sets a pattern's spacing and Amount alone
  its depth, for all four patterns.
  Ray lift-off still uses the geometric normal and bounces that dip below it are reflected back
  into the geometric hemisphere, so zero ray-marching overshoot or self-shadowing occurs.
- **Velvet / mineral sheen splits energy below the coat** (`sheenShare()` and `sheenReflected()`
  in `Gloss.h`): uses Estevez & Kulla's Charlie microfacet distribution for direct lights and an
  analytical grazing reflectance share that splits bounce probability with the layer below, so a
  white surface still returns exactly 1 in the furnace on every sample.
- **Thin-edge translucency uses two fast DE probes** (`translucencyLight()` in `PathTracer.h`):
  for each direct light (sun and extra/local lights), probes `placedDistance()` at `0.35×` and
  `1.0×` `translucencyDepth` along the inward-bent light direction. Thick solid cores yield zero
  transmission while thin edges and fins glow with a forward-peaked subsurface phase tinted by
  `translucencyColour`. A light the ground hides gives none (`groundLetsBy()` in `Ground.h`). Where
  deep bounces pick one light and leave out those behind the surface, a translucent surface keeps
  them in the pick at a small weight, so its backlight is the same with or without extra lights.
- **Refractive glass / crystal marches inside the signed distance field** (`march(..., sign = -1.0)`
  in `Marcher.h`, `dielectricFresnel()` / `sampleGGXFacet()` / `dielectricReflected()` in
  `Gloss.h`, and `radiance()` in `PathTracer.h`): entering air → glass splits energy by exact
  unpolarized dielectric Fresnel at the sampled GGX microfacet (`eta = 1 / ior`), steps slightly
  inside along `-geomNormal`, marches through the interior (`placedDistance < 0`) to the exit wall, applies
  Beer–Lambert absorption (`exp(-sigmaA * t)` using `sqrt(albedo)` over `absorptionDepth`; a ray
  that finds no far wall within Max Distance, in an endless shape, shows the sky through that
  much glass), and
  handles total internal reflection (TIR) or refraction back into air, with the roughness found
  where the path entered (the Roughness driver's or Cut Face's value there when one is on, not the slider's). Internal glass steps get
  extra bounce headroom up to `2 × MaxBounces` so multi-strut crystals stay luminous at default
  bounce counts.
- **Multi-bounce volumetric subsurface scattering runs an interior random walk**
  (`subsurfaceRandomWalk()` and `sssExitDirectLight()` in `PathTracer.h`, `sssSingleScatterAlbedo()`
  in `Gloss.h`): replaces the chosen fraction of diffuse bounces with exponential free-flight
  steps (`-log(u) * mfp`) inside `march(..., sign = -1.0)` using Chiang et al.'s multi-scatter
  albedo mapping (`sqrt(subsurfaceColour)` entry tint so thin struts never exit untinted white),
  gathers direct light at the exit surface, and continues into the scene for sky and indirect GI.
  When both `transmission` and `subsurface` are `0`, none of the volume code runs and existing
  renders stay bit-identical.
- **Directionality** (step 89; `subsurfaceAnisotropy`, the Henyey–Greenstein `g`) changes three
  things in that walk, none of them at `0`, where the lines from before the step run:
  - *Inside*, each scatter turns the light by a Henyey–Greenstein draw about its heading
    (`henyeyGreensteinDirection()`) instead of sending it anywhere. The steps are made
    `(1 − g)` times as long and each absorbs `(1 − g)` times as much, so the absorption
    along a path is what it was and Depth and Color keep their meaning; a walk may take
    `24 / (1 − g)` steps instead of 24.
  - *On the way in*, the ray that met the surface (the camera's, or a bounce's) goes straight
    on with the chance `g ×` the cosine it met the surface at, and otherwise enters as matte
    light, as before.
  - *On the way out* (`sssExitDirection()`, `sssExitShare()`), a walk keeps near its heading
    with the chance `g × (heading · normal)`, spread by a lobe of sharpness `0.5 + 4g/9`
    and mirrored back at the surface; otherwise it leaves as matte light. A light's share at
    the exit is that same spread, so a lamp and the sky are taken alike. On a path that was
    already spread when it met the surface the chance is less by the path's blur
    (`g × (1 − blur)`; none after a matte bounce), so only light seen directly, or in a
    mirror, gets the sharp exit.
  The cloudy-glass scatter in `radiance()` uses the same draw about the ray's direction,
  with nothing made up for it.
- **Subsurface's share of a part-metal surface is worked out per sample, not as
  `subsurface × (1 − metal)`** (outside review of 2026-12-30, T2 #1). Metal blends two
  materials, and a bounce that isn't a mirror one has the chance `1 − max3(mirrored)`, which
  on a bright surface is already smaller by the metal's part; multiplying by `(1 − metal)`
  again counted Metal twice, and a white satin half-metal sent under the surface about half
  of what it should. The light that goes under is now `subsurface × (1 − metal)` of
  everything but the non-metal's own mirror reflection, whatever the surface color: half of
  Metal 0's at Metal 0.5, none at Metal 1. `nonMetalPartOfUnmirrored()` in `Gloss.h` gives
  that as a share of the sample's unmirrored chance, and the bounce and the direct light use
  the same share, so a white surface still creates no light. Two simpler fixes were wrong:
  dropping the factor alone (the review's) lets Subsurface act on a rough full metal, whose
  caught light leaves as matte light too; and a share measured on a white surface (tried
  first, caught in code review) sends nearly all of a dark half-metal's light under, since
  what a dark metal absorbs is unmirrored as well.
  `FurnaceTests.subsurfaceTakesTheWholeNonMetalHalfOfAHalfMetal` holds it on a white and on
  a black surface. Pictures with Metal at 0 or 1, or without Subsurface, did not change; a
  scene with both set between scatters more than before, most on a bright surface and hardly
  at all on a dark one.
- **Glass takes the non-metal part of a part-metal surface, and what it leaves is blended by
  Metal over what is left, not by Metal** (bug fix, 2027-01-01; a cousin of T2 #1 above).
  Glass's share of a sample's light is `transmission × (1 − metal)`. The rest is the metal,
  whole, and the non-metal's part Glass didn't take, so the surface under the glass share is
  built with Metal `metal / (1 − transmission × (1 − metal))` (`metalBelowGlass` in
  `radiance()`): at Metal 0.5 that is a full metal under Glass 1 (half glass, half metal) and
  Metal ⅔ under Glass 0.5 (half metal, a quarter glass, a quarter plain non-metal). Before,
  the rest was blended by Metal itself, which counted Metal twice: Glass 1 at Metal 0.5 gave
  half glass, a quarter metal and a quarter plain non-metal, lit like a surface without Glass.
  The change is to the one `Gloss` that lights and bounces both read, so the two copies of
  the surface's answer to a light stay in step, and Subsurface takes its share of the same
  rest: on a part-metal surface with Glass it scatters `subsurface` of the non-metal part
  Glass left, none under Glass 1. Without Glass or without Metal the lines don't run.
  `RefractionAndSSSTests.glassTakesTheWholeNonMetalPartOfAHalfMetal` holds the shares;
  `FurnaceTests.aWhiteGlassBoxCreatesNoLight` has two part-metal cases. Only a surface with
  Glass above 0 and Metal between 0 and 1 (by the slider, the Material Mask, a driver or a
  Cut Face) changed its picture: less plain surface, more mirror.

**The Material Mask and the material drivers** are read at the same surface point as the color
(`surfaceColour()`), reusing the gradient's driver value when they read the same source.
- The mask's weight at a point is 1 where its source's value lies inside the band, falling in
  a straight line to 0 over the feather at each edge (`maskWeight()`; `MaterialMask.weight(at:)`
  is the same sum on the CPU). Roughness, Metal and Coat are mixed from the base value to the
  accent's by that weight, and the color towards the tint by weight × Tint.
- Each driver that is on then maps its own source through its Min–Max window onto Low–High
  (`sampleMaterialDriver()`) and replaces that value, the mask's included.
- On the cut face, the Cut Face's own values are laid over the result. Each point then reflects
  with its own Roughness, Metal and Coat, and a point that comes out matte takes the matte code.
- **Micro-bump in the band.** The bump's pattern is worked out once per hit
  (`microBumpSlope()`), without the amount. The normal is tilted by the base amount
  (`bumpedNormal()`) before `surfaceColour()`, which reads it for Rim and Upward Tint; when the
  accent's amount differs from the base's, the normal is tilted again afterwards by the amount
  mixed with the mask's weight, and the light sees that one.
- **Show mask** is a debug view (`DebugViewMask`): `radiance()` stops after the first hit, as
  for the Albedo view, and the kernel writes the weight `surfaceColour()` found there.
- **The band bar** reads the value that weight was found from: `surfaceColour()` hands it out
  beside the weight, and the first sample writes it into the driver image ("The driver
  image", above). The bar's arithmetic (which part a press takes hold of, what a drag does to
  Position and Band width, the band's outline) is `MaskBandBar`; `MaskBandBarView` draws it
  and runs the drag.

With the mask, every driver and the Cut Face off, the shader reads the surface's own numbers
and every picture keeps every bit.

The denoiser is told about the shine: its guide images carry each pixel's mirror color and
roughness ([Rendering](rendering.md)). Under a full coat a matte surface is written with the
coat's 4 % as its mirror color. The roughness written is the sharper of the two, the coat's
counted as at most 0.7, blended in by Coat, and a non-metal's mirror color fades with that
roughness as a bare shine's does: a coat over matte is written with 4 % × Coat, or less once
that roughness passes 0.7 (Coat below about ⅓ at the default Coat roughness).

Maths: [math.md, "Colour"](../math.md#colour) and ["A surface with a shine"](../math.md#a-surface-with-a-shine).

## Files

- Model: `Foldscape/Model/Material.swift` (settings, ranges, defaults, what counts as shiny, Surface section resets), `CutFace.swift` (Cutout cross-section material override), `MaterialMask.swift` (the mask, its band, and how a scene saved with drivers opens), `MaterialDriver.swift` (decoupled Roughness/Metal/Coat/Emission drivers), `GradientSet.swift` (curated 3D-native palettes by mood and optional emissions), `GradientTools.swift` (Reverse, individual stop move/remove with paired emission, Oklab LCH `GradientTune`, `harmonizedGradient`), `PhotoPaletteExtractor.swift` (ImageIO downsampled thumbnail + deterministic Oklab k-means extraction), `MaterialPreset.swift` (the seven materials and the metal colors, `Material.applying(_:)` and `Material.matches(_:)`), `GradientRamp.swift` (the ramp on the CPU: the strip, where a driver value lands on the bar, a stop's weight along the ramp, and tests), `Oklab.swift`,
  `ScreenColour.swift`; blending in `Blend.swift`.
- Renderer: `DriverImage.swift`, `DriverHistogram.swift`, `DriverReadout.swift` and
  `BandHighlight.swift` (step 70b-2: the driver image and its three readers),
  `MaskHistogram.swift` (step 70e-2: the mask's histogram and the bar's span);
  `MaterialUniforms+Material.swift` (sends the gradient colors in Oklab, emissions,
  `gradientSourceA`/`B`/`Mix`, `gradientClamp`/`Min`/`Max`,
  `cutFace*`, and `roughnessDriver`/`metalDriver`/`coatDriver`/`emissionDriver`).
- Shaders: `colourSources()`, `cutoutDistance()`, and `isCutoutFace()` in `Foldscape/Shaders/DistanceEstimate.h` (the record and cut-face test, forwarded by `placedIsCutoutFace()` in `Placement.h`);
  `surfaceColour()`, `gradientBlend()`, `gradientSample()`, `evaluateDriver()`,
  `sampleMaterialDriver()`, `surfaceCurvature()` in `PathTracer.h`; `onSurface()` in
  `Marcher.h`; the shine in `Gloss.h` (`glossAt()`, `reflected()`, `glossBounce()`; the coat's
  `coatAt()` and `underCoat()`), used by
  `radiance()` in `PathTracer.h` for the fractal and for a shiny ground.
- Interface: `Foldscape/UI/Inspector+Colour.swift` (the Palette, Color Mapping, and Upward Tint
  sections and Photo Palette Drop), `GradientRampEditor.swift` (direct-manipulation 2–8 stop ramp,
  midpoint diamonds, bar click to add, pin drag/tear-off, and stop color/position/emission
  popover), `GradientHistogramView.swift` (the histogram and the eyedropper's tick),
  `MaskBandBar.swift` and `MaskBandBarView.swift` (the Material Mask's band bar),
  `AppState+Eyedropper.swift` (what each eyedropper's click does; the mouse itself is read in
  `ViewportView`), `GradientTuneView.swift` (inline Oklab LCH `Hue` / `Sat` / `Light` tiles),
  `Inspector+PaletteLibrary.swift` (the inline 3 × 8 Palette Library grid, the My Palettes rows
  and menu, hover name strip, and arrow-key stepping), `Inspector+SavedPalettes.swift` (what the
  menu's items do and ask), `SavedPalette.swift` (a saved palette and its file),
  `PaletteLibrary.swift` (the Palettes folder), `SavedPalettesState.swift` (the list the window
  shows), `Inspector+Finish.swift`
  (the Material and Finish sections), `Inspector+LightThrough.swift` (Texture and Light Through),
  `Inspector+MaterialMask.swift` (Material Mask and Emission), `Inspector+CutFace.swift` (the Cut Face
  section), `GradientStrip.swift` (mini ramps in Palette Library tiles), `ColourSwatch.swift`
  (`ColourSwatch` and shared `ColourEditorPopover`), `ColourWheel.swift`, `HSBColour.swift`.
- Tests: `SavedPaletteTests` (what a palette file keeps and leaves out, Colors only, even stops respaced for Wrap or Clamp, a file from outside clamped or refused, the folder's save, list, rename, replace and trash, and the arrow keys across both grids), `ColourSourcesTests` (orbit/cavity/creases), `EmissionTests` (glow and bounce light),
  `GeodeAndMaterialDriverTests` (solid/agate/emissive Cut Face, all four decoupled drivers, white-furnace energy conservation, blending & preset rules),
  `MaterialMaskTests` (the band's shape, every kind of driver ramp as a band with the same weights, old scenes opening, blending, materials, shine and Mutate), `MaskBandBarTests` (the band bar: what a press takes hold of, what a drag does, the band's outline, the histogram and its span) and `MaterialMaskRenderTests` (Show mask against the surface's color, a mask made from drivers giving their picture, the accent's Micro-bump, no light created),
  `SurfaceRealismTests` (all four micro-bump patterns in Normals view, Grooves as deep at a fine Size as a broad one, velvet/mineral sheen brightening, and backlit thin-slab vs. thick-box translucency, no backlight from a sun under the ground, a near-black extra light not darkening translucency seen through glass),
  `RefractionAndSSSTests` (glass light transmission and Beer–Lambert depth absorption, higher-IOR Fresnel reflection, glass polished by its Roughness driver matching glass polished by the slider, Glass 1 on a half-metal being half glass and half metal, backlit volumetric SSS transmission, and Directionality lighting a thin backlit slab far more than a thick one and dimming it under a sun to one side),
  `SubsurfaceExitTests` (with Directionality, a light's share at a walk's exit adds up to all of it and has the same average direction as the directions the path goes on in; its kernel is `SubsurfaceExitCheck.metal`),
  `GradientTests`, `GradientAgreementTests` (shader and strip ramp agree), `GradientSizeTests`
  (same colors at any size), `GradientDriverModelTests`, `GradientDriverImageTests`,
  `GradientDriverViewportTests` and `EyedropperTests` (the driver image, histogram, band
  highlight and eyedropper, and for the mask's band bar the value the image holds, the mask
  view's readouts and the mask eyedropper's click), `HSBColourTests`, `FurnaceTests` (energy), `EverySettingTests`,
  `SceneFileTests`, `SceneModelTests`, `UndoTests`, `GlossTests` and `GlossRenderTests` (shine energy,
  highlights, speckles, Glitter smoothing, coat), `GuideImageTests` (denoiser guides), `FinishTests`
  (what counts as shiny for Glitter smoothing), `MaterialPresetTests`, `GalleryTests` and `ReferenceImageTests` (every preset's
  colors). Opt-in sheets: `RangeSheets`, `StructuralColorSheets`, `MaterialSheets`,
  `SampleSheets` (opt-in).

## Known limits

- **Directionality shows only where the solid is thin for its Depth and a light is nearly
  behind it.** On a slab lit from straight behind, at Depth `0.35` and Directionality `0.9`,
  one `0.1` thick came out `3.9` times as bright as at `0`, one `0.5` thick `1.7` times; with
  the sun `60°` off that line the thin one was half as bright as at `0` (measured once, step
  89; the test holds the relations, not these numbers). A shape whose parts are all thick
  for the Depth hardly changes.
- **The glow is for light seen directly.** In a matte surface's bounce light a walk's exit
  is matte, as without Directionality ("How it works").
- **Its correction for depth is approximate.** Absorption along a path is kept exactly; the
  scattering left after the correction is a little too strong in a color's dark channels, so
  a deep color can come out slightly more saturated. A front-lit thick slab changed by at
  most `6 %` in brightness across the bar.
- **A thick, nearly white solid at a small Depth renders slower with it.** Its walks are
  hardly ever ended early, and take up to ten times the steps at `0.9`: a solid white box at
  Depth `0.01` took `2.5` times as long as at `0`. The default scene with Subsurface on took
  the same time at `0` and `0.9`.
- **Directionality is not a refracting surface.** Light goes straight in and out; nothing
  bends at the boundary. Glass with Subsurface is the refracting kind.
- **The Material Mask is one band of one pattern.** Two patterns combined, an edge broken into
  flecks and an animated spread are parked ([ideas.md](../ideas.md), Surface weathering).
- **A band converted from a driver has numbers past the bar's ends.** A driver's ramp is one
  feathered edge, so its band's other edge sits beyond the pattern's values (a ramp on Creases
  from `0.2` down to `0.04` opens as Position `−0.06`, Band width `0.52`, Feather `0.16`).
  The picture is the driver's; the tiles show the numbers and clamp a drag to their bars. On
  the band bar that edge is past the end and can't be taken hold of: slide the band, drag
  the edge that is on the bar, or type the numbers.
- **The band bar's drag has no fine mode and doesn't move Feather.** Option does nothing
  there; the three tiles have the fine scrub and exact entry.
- **The band bar's span follows the view** for Orbit, Cavity, Strata and Radial: the same
  band sits elsewhere on the bar after the camera moves, and a value only a few stray pixels
  have (the outermost half percent) lies past the bar's ends.
- **The mask's histogram and eyedropper read what the gradient's do**: the camera ray's first
  hit of the picture's first sample (not what shows in a reflection or through glass), and
  during a Mixer or Timeline blend the blended picture's values, while the band drawn on the
  bar is the scene's own.
- **Patterns with values outside what the conversion allows for** (Orbit, Cavity or Radial
  above `4`, Strata below `−2` or above `4`) would show the far edge's fade. None was found in
  the built-in presets; a scene is not checked for it when it opens.
- **The accent's values are its own, not "same as the base".** After a scene saved with a
  single driver opens as a mask, or a vein palette is applied, the accent holds a copy of the
  base's other values (Coat, Micro-bump, and Roughness or Metal where no driver set them) as
  they were at that moment. Changing Finish or Texture afterwards changes the surface outside
  the band only; set the accent's tile to match.
- **A file saved before the mask whose materials can't all become masks that blend keeps
  its drivers**, as own patterns with the mask off, in the scene, Mixer B and every timeline
  key ("Decisions", below). It looks and plays as it did; to use a mask there, set one up by
  hand.
- **Two separate files saved before the mask are each decided by themselves.** A preset whose
  drivers became a mask, crossfaded in the Mixer with one from another old file that kept an
  own pattern for the same value, steps as the next limit says; with one that became a mask
  on another pattern, the band changes pattern at 50 % ([Mixer](mixer.md)).
- **In a blend between a mask at one end and an own pattern for the same value at the other**,
  that value steps at the masked end: the own pattern takes the value over for the whole
  blend, starting from the base finish, not from the accent's.
- **The Normals view shows the base Micro-bump everywhere**, not the accent's amount: it
  doesn't run `surfaceColour()`, where the mask's weight is found.
- **With an accent Micro-bump of its own, Rim and Upward Tint read the normal tilted by the
  base amount**, not the band's: the mask's weight is known only after the color.
- A saved palette's tile is checked while the scene's colors match it, as a built-in one's is:
  moving a stop or changing the Curve doesn't clear the check, and a saved copy of a built-in
  palette checks both tiles.
- A palette file dropped into the Palettes folder while Foldscape is in front shows only after
  switching away and back (the folder is read when the app comes to the front, not watched).
- No test draws the My Palettes rows or works the right-click menu and the arrow keys: they were checked
  by hand (`owner`, 2026-12-30).
- Emissive crevices and veins are found by path-tracer bounce rays without direct next-event
  estimation, so very small bright emissive veins settle slower than the sun or extra lights.
- The metals mirror their surroundings, so under a pale sky they look paler; a preset is not
  adjusted to the scene's light. The coated materials (Glazed Ceramic, Coated Metal) are
  grainier than the others at the same sample count (the coat's reflection settles slowly, below).
- The histogram, eyedropper and band highlight read the camera ray's first hit of the picture's
  first sample. Where depth of field blurs the picture, neighboring pixels' rays land far apart,
  so a highlighted band looks grainy there; and what shows only in a reflection or through
  glass isn't counted.
- During a Mixer or Timeline blend between two gradient sources they follow the source that
  counts for more, though the picture mixes both sources' colors. The ramp shown is the
  scene's own, not the blend's: the histogram and the band highlight use the blended picture's
  mapping and stops, the eyedropper the scene's, so the three can disagree until the blend is
  over.
- A surface that fog hides still counts in full.
- The band highlight's edge is placed to within a thousandth of the ramp's length (its table has
  1024 entries): at Repeat 10 a hard `Step` edge can sit a hair off where the color changes.
- At low iteration counts the gradient can come out speckled (3 iterations in the pictures on
  [Shape](shape.md)); not investigated.
- Flat faces under a plain sky look much the same matte or polished, having little to
  mirror: a metal color shows most where it reflects the shape itself.
- One Coat roughness for the whole surface, and one Glitter smoothing.
- Backlight is shadowed only by the ground. Another part of the shape between
  the light and a thin edge doesn't block it: only the edge's own thickness is probed.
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
- Glitter smoothing above 0 shares the normal's four-tap tetrahedron gradient (`surfaceGradient()`
  / `bendFromGradient()`, step 61a), removing the four duplicate distance readings that previously
  added 11 to 15 % per sample.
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
- Stepping each hit onto the surface before reading its color (`onSurface()`) costs about 1 ms per sample.

Not verified:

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
- The coat is not compared with another renderer's pictures, and how many samples a coated
  surface needs was not measured on `SampleSheets` (a non-metal's shine, which a coat is, cost
  almost nothing there). The darkening's two numbers (0.6 and 0.09) are worked out for a coat
  like glass or lacquer, not measured. Coat below 1 was looked at only at 0.5, on a sheet.
- The Coat roughness bar's steps could not be told apart on its range sheet's 240 × 160-pixel tiles.

## Decisions

- **Directionality keeps the light's direction at the surface too, not only inside the walk**
  (step 89; recommended, owner OK'd, 2027-01-01, after second opinions from Gemini and
  ChatGPT). The plan's line was a Henyey–Greenstein direction inside the walk. Measured on a
  slab lit from behind, that did nothing that could be told from a setting already there:
  with the depth correction the picture moved by under `3 %`, because a walk that enters and
  leaves as matte light forgets its direction at both ends; without the correction it acted
  as a larger Depth (a `0.22` slab at Depth `0.05`, g `0.8` gave `1.41`, at Depth `0.15`, g
  `0` `1.48`) and brightened thick parts most. With the two ends kept, a thin slab rises
  steadily with g and a thick one much less (Known limits has the numbers).
  - The exit's chance hangs on the heading and the normal only, so the light's share is
    exactly π × the chance of the direction drawn. The first trial mixed by `g` alone and
    left the mirrored half out of the light's share: it lost up to `45 %` of a light, which
    the furnace (sun off) can't see. `SubsurfaceExitTests` holds it.
  - The exit lobe's sharpness is `0.5 + 4g/9`, not `g`: with `g` itself a thin backlit slab
    got darker up to about `0.3` before it brightened (`3.00`, `2.82`, `3.16` at `0`, `0.3`,
    `0.5`), since a wide lobe sends less straight on than matte light does.
  - The way in is the ray itself, not a lobe about it: a second scatter there widened the
    light again.
  - The depth correction is one step length for all three colors (`× (1 − g)`, with each
    step's absorption `× (1 − g)`), which keeps absorption per distance exact. The exact
    relation needs a step length per color.
  - The step cap rises to `24 / (1 − g)`. A white box in the furnace is held to the same
    floor with it as at `0` (no light created, mean at least `0.90`: `FurnaceTests`); measured
    once, it lost no more (`0.974` against `0.972` at Depth `0.2`).
  - The sharp exit fades with the path's blur (found by the code review): at `0.9` a light
    straight ahead of a walk counts up to about 43 times a matte exit's share, and on a path
    that had already bounced off something matte that is a speckle, the fault
    `Gloss.lightAlpha` guards the shine against.
  - Range `0–0.9`, no backward scattering: a negative value has no look here that a lower
    Depth doesn't give. No material button raises it; Wax puts it back to 0.

- **Always eight gradient stop slots stored (step 70b-1; was five in step 13b; recommended, owner
  OK'd, 2026-12-26).** Whatever the number in use (`2–8`), `gradientColours`, `gradientEmissions`,
  `gradientPositions`, and `gradientMidpoints` each store eight slots (tail slots kept when stops
  are removed; lists of other lengths in older files are topped up from defaults). Eight stops give
  room for fine accent bands while fitting the `265 pt` minimum inspector width without crowding
  pins.
- **Direct-manipulation gradient ramp editor, uniform fast path, and inline Tune (step 70b-1;
  recommended, owner OK'd, 2026-12-26).** Replaced the passive strip and swatch row/stepper with
  `GradientRampEditor` (click bar to add, drag pins to reposition or tear off downward to remove,
  midpoint diamonds above the bar, `Smooth` / `Linear` / `Step` curve, exact `Position (%)` inside
  the stop popover) and folded Oklab LCH `Tune` inline beneath the ramp (`GradientTuneView`) so
  whole-palette adjustments never cover the viewport. Switching Wrap ↔ Clamp re-spaces stops when
  they are still at the old mode's even spacing and preserves custom positions otherwise. When
  stops are evenly spaced, midpoints are `0.5`, and the curve is `Smooth`, `MaterialUniforms.gradientIsUniform`
  routes `gradientSample()` through the exact original arithmetic so every existing preset and
  reference image stays bit-identical.
- **One driver image, three readers (step 70b-2; recommended, owner OK'd, 2026-12-26), and
  the mask's band bar a fourth (step 70e-2).** The
  histogram, the eyedropper and the band highlight all read one per-pixel image of the
  gradient driver, written by the picture's own first sample, instead of each measuring for
  itself. What it holds and why:
  - **Raw driver values, not ramp positions**, in 32-bit floats: a later feature with a mapping
    of its own (the Material Mask of the [Surface review](../research/surface-review.md),
    UI-033) can read the same image, and a half float's steps would show as stairs on a thin
    band at Repeat 10.
  - **Owned by the window's renderer, not the denoiser's guide images**: those are freed with
    Denoise off and past 128 samples, and the three readers must go on working.
  - **Taken out of `surfaceColour()`**, not worked out again beside it: a second evaluation put
    another copy of the formula's color sources into every kernel (compile time, step 67c-1;
    [Rendering](rendering.md)). With the output added, the gallery sheet and every docs picture
    are byte-identical to before, and 8 first samples at 1600 × 1000 take the same time with
    and without the image (within the run's noise).
  - **Shared with the CPU** (Apple Silicon's memory is one): the histogram and the eyedropper
    are plain reads, with no GPU pass, kernel or wait of their own.
  - **The mask's pattern has two numbers of its own in the same image** (step 70e-2), not an
    image of its own: its value, and whether the first hit is the fractal. The gradient's
    value can't serve (the mask may select along another pattern), nor its share (the mask
    reads under a tint and on a cut face). One image keeps one write and one set of sample
    reads for both histograms, at twice the bytes a pixel ([Rendering](rendering.md), Known
    limits).
- **The mask's band bar (step 70e-2; recommended, owner OK'd, 2026-12-27).**
  - **On the pattern's raw values, not on a ramp.** Position, Band width and Feather are
    values of the pattern, so the bar is that axis, with the pattern values at its ends
    written under it.
  - **The span fits the view for patterns without fixed ends** (Orbit, Cavity, Strata,
    Radial): a fixed `0…1` would leave Radial's outer values off the bar on one shape and
    squeeze another's into a corner. It is held while a drag is on and while the picture
    moves, so the bar's ends don't slide under the pointer; Creases, Curvature, Rim and
    Veining keep `0…1` always.
  - **An edge moves alone.** Dragging one edge leaves the other where it is, changing Position
    and Band width together, which is what widening a band towards a peak asks for; a
    symmetric widening about the middle is the Band width tile. An edge is held from 5
    points outside the band to 5 points inside it, or a quarter of the band's width where
    that is less, so a hairline band can still be slid; it moves by how far the pointer
    goes, not to the pointer, so a click near an edge changes nothing.
  - **A band past the bar's end is cut off with an arrow**, and that edge can't be held. The
    other choice, stretching the bar to the band, would shrink every pattern's values into a
    sliver for a band converted from a driver (its far edge can sit at `12`).
  - **It works in the Material Mask view**: the driver image is written there too, since the
    band is most often placed with Show mask on. That view isn't bent for lens distortion,
    so the pointer is read unbent there. The gradient ramp's histogram and eyedropper still
    answer in the Shaded view only: a click on the black-and-white mask adds no stop.
  - **One eyedropper at a time.** The mask's and the gradient ramp's share the pointer over
    the picture; switching one on switches the other off.
- **The histogram sits on the ramp's own axis, with Clamp's overflow apart.** Each value is drawn
  where it lands on the bar, so a peak stands over the pins that color it and one tick can mark
  the pointer's value on both. Below Min and above Max are counted in two end caps: piled into
  the end bins they would flatten everything between. A histogram of raw values beside the
  Min/Max tiles was the other option; it would not line up with the pins.
- **The band highlight dims the surround; it doesn't tint the band.** The stop's part keeps its
  true color and brightness, so it can still be judged while it is being found; the rest keeps
  `0.4` of its light and `0.3` of its colorfulness (`bandSurround…` in `Present.metal`, chosen
  on the default scene and not yet tuned on others). A colored overlay on the band was the
  other option. The stop's weight comes from a table built by the CPU's `GradientRamp`, which
  `GradientAgreementTests` holds to the shader's ramp, so the present pass has no second copy
  of the ramp's maths to drift.
- **The eyedropper is a switch, a click is a click, and a drag is still the camera.** A button
  under the ramp, not a modifier key (owner OK'd, 2026-12-26), in the tool row so the bar keeps
  its full width for eight pins, and an icon without a word, so the row still fits the
  inspector's narrowest width beside Reverse, Tune and the stop count. It stays on until switched off, so several stops can be placed
  in a row. A press and release within 3 points is its click; anything further moves the
  camera as ever, so the view can be turned without leaving the tool. A click within 2 % of the
  ramp of an existing stop lights that stop up instead of stacking a second one on it;
  Shift-click adds anyway. With it on, a double-click doesn't focus the lens.
- **Our own color popover, not the system color picker.** The system picker sends a stream of
  changes with no start or end, so a drag could not be one undo step. The popover keeps its own hue
  while open: worked out again from the color each time, the hue is lost whenever saturation or
  brightness touches 0 (step 7).
- **Defaults are written as screen colors and converted** (`ScreenColour.linear`). Before, screen
  numbers sat in the linear fields and came out pale: terracotta (0.70, 0.25, 0.14) showed as
  salmon (step 13a).
- **A field missing from a file takes today's default** (`Material.init(from:)`); anything the
  app saved has every field
  ([Files and presets](files-and-presets.md), Decisions).
- **The gradient reads the orbit average, not the trap.** The trap is a minimum and sits on one
  value over whole surfaces. The weight is ½ per iteration (`orbitFalloff`): versions weighting
  later iterations more came out noisy, then flat (step 13b).
- **Sets fill in colors; files store the colors, not the set's name.** So a set can be changed
  afterwards, and two scenes blend color by color (step 13b).
- **When two ramps blend, stops pair in sorted order; different counts pad the shorter ramp
  with copies of its own stops (step 70b-1; the padding: recommended, owner OK'd, 2026-12-31, on a sheet).**
  Pairing stops in sorted order lets an animated band glide smoothly across the fractal instead
  of crossfading in place. When stop counts differ, the shorter ramp gets extra copies of its
  stops until both counts match (`Material.expandedGradientStops`): a copy sits on its stop in
  its color, so the padded ramp is the original exactly and the blend starts from the picture
  it had. Which stops get a copy: the one nearest the middle of the ramp's widest gap, again
  and again, so copies spread along the ramp; it depends on that ramp alone, which keeps Swap
  A ↔ B symmetric. Until then the widest segment was split in two with midpoints of 0.5, and
  the picture jumped at the blend's first instant (a Step ramp's band edge by a quarter of the
  segment; `GradientTests`, `aRampPaddedForABlendIsTheSameRamp`). Rejected on the same sheet:
  keeping the split and fitting each half's midpoint, which left the middle of a blend as
  pale as before. With copies, the middle keeps more contrast and shows the other palette's
  bands earlier; a glowing stop's copy glows in full until it fades, so a blend from a glowing
  ramp glows over more of the shape midway than it did. `gradientCurve` switches at 50 %.
- **Curated 3D-native Oklab palettes in an inline 3 × 8 Palette Library (steps 63, 70-1).**
  `GradientSet` holds 24 palettes across six families (**Essentials**: `Graphite`, `Blue Hour`,
  `Carmine`; *Mineral & Stone*; *Ceramic & Patina*; *Organic & Reef*; *Luminous / Emissive*;
  *Vivid*) with restrained 3D reflectance, keeping `Deep Pastels` exact for
  `Material.defaultGradientColours`. Step 70-1 replaced step 63's `Palettes…` popover with the
  inline collapsible **Palette Library** section (named by owner, 2026-12-26) on the Color tab:
  3 × 8 tiles with active checkmark/outline (`Material.matchesGradient`), top-left glow/driver
  badges, keyboard arrow stepping after clicking a tile, **Harmonize**, **From Photo…** and (step 70c) **Colors only** in
  the header, and a fixed-height hover name strip below without restarting renders on hover.
  Applying any palette writes its emissions (clearing stray glow on plain palettes); palettes with
  metallic veins or a patina (Basalt & Gold, Kintsugi, Verdigris) also set the gradient Source and
  a Material Mask for the metal (two drivers until step 70e-1), while plain palettes take a
  palette's mask away again so veins never leak across palettes. Photo Palette
  Drop downsamples images to a 64 px thumbnail via Apple's ImageIO and clusters deterministically
  in Oklab, clamping reflectance to `0.01…0.82`. An image that doesn't say its size is
  refused, like one too big. Each read is numbered (`AppState+PhotoPalette.swift`) and its
  colors are applied only while its number is the current one; the number moves on at the
  places a ground probe is cancelled (another scene, another moment, an undo).
- **Default `Slope amount` is 0 (step 70-1; recommended, owner OK'd, 2026-12-26).** Was `0.45`,
  which washed a pale sandstone tint onto upward-facing facets of every new scene. At `0`, a new
  scene shows its chosen gradient cleanly and **Upward Tint** starts collapsed (showing a status
  pill like `45%` when raised). All 20 built-in presets store `slopeAmount` explicitly so none
  changed; `Fly-around clip`'s gallery reference was re-approved after showing the owner before
  and after renders.
- **Individual stop Move Left / Move Right and Remove in the swatch popover and context menu (step
  63).** Moving, removing, or reversing gradient stops keeps each stop's paired
  `Emission` attached as one undo step; removing tucks the removed stop at the end of the
  fixed-length array and stops at the 2-color minimum.
- **Expanded 3D coloring drivers and Clamp range windowing (step 64a).** Added the five
  spatial and surface drivers (Curvature, Rim, Strata, Radial, Veining) to `GradientSource` in a
  menu picker and replaced `gradientSourceWeights` (`simd_float3`) with
  `(gradientSourceA, gradientSourceB, gradientSourceMix)` plus `(gradientClamp, gradientMin,
  gradientMax)` in the exact same 496-byte `MaterialUniforms` footprint, keeping existing
  Wrap-mode Orbit/Cavity/Creases renders bit-identical and skipping `placedColourSources()` when a
  spatial/surface driver alone is active. **Curvature** uses a 4-tap regular tetrahedron Laplacian
  minus `4·d(q)` at a fixed fractal-space step so it is independent of pixel-width normals and
  passes `GradientSizeTests`. **Clamp** mode hides `Repeat`/`Offset` and shows `Min`/`Max` bars
  (`0–1.5`, typed `−2…4`, allowing `Max < Min` to invert) so there are no inert sliders.
- **True Geode Cutout (`CutFace`) and decoupled material drivers (`MaterialDriver`) (step 64b).**
  `CutFace` lives on `Material` (Surface track) with its own collapsible section on the Surface tab,
  keeping geometry in `Fractal.cutout` and surface appearance in `Material`. `isCutoutFace()` in
  `DistanceEstimate.h` compiles away when `FunctionConstantCutout` is off and rejects exterior hits
  with a single `cutoutDistance()` check before comparing `dCut > distanceEstimateCore()`, avoiding
  extra iterations away from the cut seam. Adding **Color mix** (`0…1`) lets one control cover both
  polished banded agates (`0`, preserving interior fractal bands) and solid/emissive geode cores
  (`1`), while `amount` fades On↔Off blends smoothly without popping. The four decoupled
  `MaterialDriver` channels (`Roughness`, `Metal`, `Coat`, `Emission` + `Glow color`) share one
  `onSurface()` and `placedColourSources()` pass across Gradient color and all four drivers, blend
  On↔Off smoothly from the off end's single value ([Mixer](mixer.md)), and grew
  `MaterialUniforms` from 496 to 672 bytes with no new function constants. A driver that lacks Low
  or High in a file takes its own channel's defaults.
- **Refractive glass / crystal and volumetric random-walk SSS (step 67b).** Kept Step 66b's fast
  2-probe `Translucency` untouched alongside the new `Transmission` (IOR + Glass depth) and
  `Subsurface` (Scatter depth + Scatter color) controls so existing translucent renders stay
  bit-identical and users can choose between noise-free thin-edge backlighting and full volumetric
  random-walk scattering. Unified outside and inside SDF marching in `Marcher.h`'s single `march()`
  loop via a `sign` parameter (`+1` outside, `-1` inside) to avoid duplicating `placedDistance()`
  and keep shader compile time low. Used `sqrt(albedo)` for Beer–Lambert crystal tint and
  `sqrt(subsurfaceColour)` entry tint + Chiang et al. single-scatter albedo in
  `subsurfaceRandomWalk()` so colored crystal stays luminous and thin fractal struts stay warmly
  tinted while white glass and white SSS remain strictly energy-conserving in `FurnaceTests`.
  Added **Glass**, **Frosted Glass**, and **Wax** to `MaterialPreset.finishes`; chromatic
  dispersion stays out for now to keep refraction fast to converge.
- **Physical surface realism: micro-bump, Charlie sheen, and 2-probe translucency (step 66b).**
  Micro-bump perturbs only the shading normal after `onSurface()` (never `distanceEstimate()`;
  `surfaceColour()` finds its own point on the surface along the untilted normal and reads the
  tilted one only for Rim and Upward Tint, so the bump doesn't move the gradient: bug fix,
  2026-12-31, `GradientSizeTests`),
  keeping ray lift-off along `geomNormal` and fading by pixel footprint so there is zero marching
  overshoot or distant glitter. Sheen uses an analytical grazing share + Charlie direct-light lobe
  splitting energy below the coat (no 2D LUT texture), keeping `FurnaceTests` exact on every sample.
  Translucency evaluates two `placedDistance()` probes with cubic solid-thickness falloff on direct
  lights so thick fractal cores stay dark while thin edges glow, leaving full volumetric SSS to
  Step 67. All three use progressive disclosure in Finish (revealing sub-controls only when > 0),
  keep Finish Reset inclusive, and leave default renders bit-identical.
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
  (`MaterialUniforms.glitterSpread`), so the low end is fine: strengths 0.3, 1 and 3 (the three tried, under "Widening and Glitter
  smoothing were set from measured shares", below) are the slider at 0.27, 0.5 and 0.87. The bend is read from the same four-tap tetrahedron gradient as the normal
  (`surfaceGradient()` → `normalFromGradient()` + `bendFromGradient()` in `Marcher.h`; the idea of
  Toksvig 2005, [references.md](../references.md)). Step 31c initially took four separate readings
  (`surfaceBend()`) to avoid moving the last bit of one matte placed-shape picture at slider 0; Step
  61a unified both onto `surfaceGradient()` while re-approving references, cutting `Glitter (0.5)`
  time by 15.5 % (`10.76 → 9.09 ms/sample` at `1600 × 1000`). Widening only what the camera sees directly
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
- **Per-section Material Resets: Palette, Color Mapping, Upward Tint, Finish, Texture, Light
  Through, Material Mask (Material Drivers until step 70e-1), Emission, and Cut Face**
  (steps 34a, 64b, 70-1, 70-2a; recommended, owner OK'd, 2026-12-26). Every material setting is listed in
  exactly one reset (`Material.withDefaultPalette()` to `withDefaultCutFace()`), checked by
  `EverySettingTests`, so resetting Color Mapping keeps a tuned palette, resetting Finish keeps
  the texture and the glow, and `withDefaultColours()` stays the union of the three Color tab
  resets. A Metal Color, chosen in Material, also changes Palette, Color Mapping, and Upward Tint
  settings; the Surface tab's Resets leave those.
- **Grooves are as deep at any Size** (step 70-2b; owner, 2026-12-26). Grooves' tilt was
  multiplied by `Size × 1.5`, so at Size 0.08 it was a sixth of what Size 0.5 gave and looked
  like Off; the other three patterns never scaled with Size. It is now a fixed 0.75, what Size
  0.5 gave. A scene saved with Grooves at a smaller Size shows deeper grooves than before
  (lower Amount to match): keeping the old look needed a saved flag in every scene, and no
  built-in preset uses Grooves (`SurfaceRealismTests.groovesAreAsDeepFineAsBroad`).
- **A pattern's starting Size is followed, not saved** (step 70-2b; the Surface review,
  "Texture ranges"; owner, 2026-12-26). `Material.withBumpPattern(_:)` moves Size to the new
  pattern's starting size only while it equals the old pattern's; nothing in the file says
  "automatic", so there is no new setting to blend or key. A scene saved before this step holds
  the old default `0.08`, which counts as chosen unless the pattern is Strata. Amount's top is
  2 for Micro-bump alone (`Material.bumpRange`; `FurnaceTests` renders each pattern at 2), and
  0–1 behaves as before.
- **The Emission driver's High starts at 0.025, not 3** (step 70-2b; the Surface review,
  "Strength and placement"; recommended, owner OK'd, 2026-12-26): at 3 every source washed the
  surface out. Saved scenes keep their stored value, so a driver first switched on in an
  older scene still starts at 3 (Option-click High for 0.025); the built-in presets that held
  the old default, their drivers off, store the new one. Vary's lowest emission went from 0.2
  to 0.005 with it, so a glow at the new default can dim as well as brighten
  (`MutationTests.surfaceMutationMovesActiveDrivers`). A collapsed heading's "Modified" ignores
  an off driver's Low and High, and Size while Amount is 0, which older scenes hold at the old
  defaults (`InspectorStatus`). Gradient stops' and the Cut Face's emission were left alone.
- **Cut Face follows the cutout** (step 70-2b; the Surface review, "Cut Face"; recommended,
  owner OK'd, 2026-12-26). With Cutout off there is no face, so the section has no switch and
  no Reset, only the way to Transform → Cutout, and the saved finish waits. The exception:
  while the clip has keys or the Mixer holds a scene B, the switch and tiles stay, because
  another key or scene may be cut and this one's values shape the frames between. Its tiles are in
  Finish's order (Roughness, Metal, Coat).
- **Seven materials, as text buttons** (step 70-2a; the [Surface review](../research/surface-review.md),
  UI-032; recommended, owner OK'd, 2026-12-26). Fourteen presets became Chalk, Glazed Ceramic,
  Velvet, Metal, Coated Metal, Wax and Glass (Clear or Frosted): on a fractal at 12–16 iterations
  many finishes looked alike, and Satin and Polished Stone are Chalk at Roughness 0.5 and 0.2,
  Lacquer was hard to tell from Glazed Ceramic, and Polished Metal is Metal at Roughness 0.15.
  Metal was Brushed Metal and Coated Metal was Car Paint, with the same values. Velvet is new
  (the owner's recipe: Roughness 0.9, Sheen 0.48, Sheen width 0.29, a sheen color of `#FFF1ED`).
  A browser of rendered sphere pictures was proposed and not built (owner, 2026-12-26): a sphere
  shows each finish at its most distinct, which the fractal doesn't. Gold, Copper and Brushed
  Steel sit apart in a Metal Colors menu and replace the palette, which is what they are for:
  without its color Brushed Steel is Metal, and Gold and Copper are Metal at Roughness 0.2 and
  0.25, so Step 70c gave them no "keep my colors" switch (recommended, owner OK'd, 2026-12-26).
- **A saved palette is the ramp and its glow, in a file of the scene file's own keys** (step
  70d; recommended, owner OK'd, 2026-12-26). It keeps colors, stop places, midpoints, Curve and
  stop glow, the things the ramp editor edits. It leaves out the color Source and the Roughness
  and Metal drivers, which were about to become the Material Mask (step 70e-1); the mask is
  left out as they were, the scene's own. The file holds `gradientColours`, `gradientPositions` and the rest
  under a `"format": "foldscape-palette"` marker, only the stops in use, and whether it was
  saved in Wrap or Clamp (`gradientClamp`: read only to tell evenly spaced stops, never
  applied to a scene). It is read by
  `Material`'s own decoder and clamped (`SavedPalette`), so there is no second format to keep
  in step and no decoder of our own. A file over 64 KB or without the marker is not a palette,
  and a link or anything else that isn't an ordinary file is not read.
  **Replace** writes the palette's own file under its name as it is (`PaletteLibrary.replace`):
  through Save, a name Finder allowed but Save cleans ("Misc.") would get a twin instead.
- **Saved palettes are files in a folder, shareable by copying** (step 70d; recommended, owner
  OK'd, 2026-12-26; `PaletteLibrary`): `~/Library/Application Support/Foldscape/Palettes/`,
  beside the Presets folder and by its file-name rules. The alternative, the app's preferences,
  was hidden, unshareable and harder to back up. Reading a file someone else made is exposure,
  listed in `AGENTS.md`. The folder is read on launch, after each change and when the app comes
  to the front, not watched as the Presets folder is: a second watcher wasn't worth it for a
  folder rarely edited by hand. A `--control` or benchmark launch keeps its palettes in a
  temporary folder, removed on quit, never among the user's; its Move to Trash deletes the
  file there and puts nothing in the user's Trash.
- **Save, Rename, Replace and Move to Trash are a menu as well as a right-click** (step 70d):
  the control channel can't open a right-click menu, and a menu registers its items
  ([control channel](control-channel.md)). Save is the menu's first item and not a third
  header button: three buttons don't fit the header at the panel's narrowest.
- **Colors Only is a remembered switch that governs the whole Palette Library** (step 70c; the
  Surface review, UI-030; recommended, owner OK'd, 2026-12-26): tiles, Harmonize and From
  Photo alike (`Material.applyGradientSet(_:coloursOnly:)`, `WorkspaceState.appliesColoursOnly`).
  One switch for all three, or a photo would clear a glow the tile beside it kept. It keeps the
  color Source too, which a vein palette would otherwise change: the Source is where colors
  land, not which colors. For the same reason it keeps the Curve, and the stops' positions and
  midpoints when the palette has as many stops as the scene (`Material.recolourGradient(_:)`): a
  red band narrowed on Carmine stays narrow under another three colors. With another number of
  stops there is no placement to keep, and they are spaced evenly. It sits on
  a line of its own because Harmonize, From Photo… and it don't fit one row at 265 points.
- **The Material Mask: one band, a base and an accent** (step 70e-1; the
  [Surface review](../research/surface-review.md), UI-033; recommended by two reviewers, owner
  OK'd, 2026-12-26). It replaced the Material Drivers section.
  - **A band, not a ramp or a multi-stop gradient.** A driver runs from Low to High across one
    range, and reversing it only swaps the ends; a band can pick the middle (flat faces) and
    leave both ends alone. A material gradient with several stops was passed on: each stop
    would hide several settings and complicate blending and animation.
  - **The feather is a straight line, inward from each edge.** Inward, so Band width is the
    whole span. Straight, not an S-curve, because a driver's ramp is straight: only then is a
    driver's ramp exactly a band, which is what lets old scenes open with the same picture.
  - **Unlinking is the old drivers, kept** (owner, 2026-12-26). Roughness, Metal and Coat can
    each have a pattern of its own (Own Pattern), which is `MaterialDriver` under the same
    file keys as before, and wins over the mask for that value. The simpler choice, one mask
    and the nearest match for scenes whose drivers disagree, was offered and passed on: a look
    that needs two patterns could no longer be made.
  - **A scene saved with drivers opens as it looked.** A file with no `mask` key is from
    before the mask (`Material.replaceSharedDriversWithMask()`): Roughness, Metal and Coat
    drivers that share a pattern and range become the mask, as does a driver that is the only
    one on; each driver's Low becomes the base value (a driven value never showed its Finish
    tile's own) and its High the accent's. A driver that disagrees with the others stays an
    own pattern, and with no two alike all stay. The drivers' numbers are brought inside their
    ranges before any of this is decided, so a damaged file converts as the scene it would
    have shown. A scene saved since holds a `mask` key and
    is never converted again.
    **The file is decided as a whole** (recommended, owner OK'd, 2026-12-27): the scene, Mixer
    B and every timeline key are converted only if the results blend into each other without
    a step the drivers didn't have (`Material.blendWithoutAStep(_:)`, asked by
    `SceneFile.contents(from:)`).
    Otherwise every material in the file keeps its drivers. Drivers blend one value at a
    time, a mask as one band, so two things added a one-frame step to an old clip when each
    material was converted by itself: a value the mask sets at one key with an own pattern
    at the next (the own pattern wins from the first frame, starting from the base finish),
    and two keys whose masks are on different patterns (the band changes pattern halfway). `MaterialMaskRenderTests.aMaskMadeFromDriversGivesTheirPicture`
    holds the pictures to within one 8-bit step: the band's edge reaches the GPU by another
    sum than the driver's Min did, so the last bit of a float can differ.
  - **The accent has a Micro-bump amount only** (recommended, owner OK'd, 2026-12-26): a
    second pattern and size would mean a second texture at every hit.
  - **Tint is an amount, not a switch,** so it fades in a blend instead of popping, as Cut
    Face's Color mix does.
  - **Show mask is a debug view** (`DebugViewMask`), not a setting of the scene: it is a
    viewing choice like the others, so it can't be saved or reach a final render or a video,
    and the View menu and `view mask` on the control channel reach it too.
  - **No function constant.** With the mask off the shader skips it on one flag. Measured at
    1600 × 1000, 16 samples, best of 5, two runs each of the old and new shaders on five
    scenes (the default, the default with Micro-bump, Gossamer Cage, Fossil Reliquary, Spiral
    Oculus): every scene within `1 %`, which is what two runs of one shader differ by.
  - **The built-ins.** Fossil Reliquary and Porcelain 4D convert exactly (Fossil Reliquary is
    stored the natural way round, stone as the base and metal in the creases as the accent,
    the same picture). Shakudo Carapace and Spiral Oculus each had a Roughness and a Metal
    driver with slightly different ranges and are stored as one mask at the Metal driver's
    range (owner chose from a before/after sheet, 2026-12-26). The vein palettes (Basalt &
    Gold, Kintsugi, Verdigris) each had a
    Roughness and a Metal driver with slightly different ranges and are now one mask at the
    Metal driver's range. The mask sets the accent only. The drivers' Lows had also overridden
    the surface around the veins (Roughness 0.88, or 0.48 for Kintsugi, and Metal 0) without
    touching the Finish tiles; a mask can't, and writing those into Finish would have left
    them there after a plain palette took the veins away, so the surface around the veins is
    now the scene's own finish (owner chose from the sheet, 2026-12-26: Kintsugi's stone
    is a little more matte for it). A plain palette takes a palette's veins away again
    (`Material.removePaletteVeins()`: its mask, or in a scene saved before the mask its two
    drivers) and leaves a mask or an own pattern made by hand.
- **Every material writes Sheen and clears Backlight; none touches Micro-bump** (step 70-2a;
  recommended, owner OK'd, 2026-12-26). Before Velvet no preset set Sheen, so Chalk after Velvet
  would have kept the velvet rim. Backlight is cleared as Glass and Subsurface already were, so
  all of Light Through behaves one way. A texture chosen in Texture survives a change of
  material. Sheen width and color are written only by a material with Sheen.
- **Texture, Light Through, Material Drivers and Emission are sections of their own** (step
  70-2a; the Surface review, UI-030; recommended, owner OK'd, 2026-12-26). One Finish section
  held about thirty rows. Split, a material can be chosen, the browser closed, and the
  reflections refined without the rest in view. Emission's four numbers are grouped as **Where**
  (Min, Max) and **Brightness** (Low, High). The Material Mask replaced Material Drivers in
  step 70e-1 (below). The labels Backlight, Glass, Sheen
  width, Depth and Color are over the saved keys `translucency`, `transmission`,
  `sheenRoughness` and the rest: files, tracks and the scene's JSON names did not change.
- **Glass and Subsurface say they do nothing on full metal, and stay live there** (step 70-2a;
  the Surface review's trial, UI-031): at Metal 1 neither changed the picture. The tiles are not
  dimmed, since a Metal driver can leave part of the surface less than full metal.
- **Pruning Planes coloring, `finishPerColour`, `Plane Trap`, and `Iteration` (2026-12-22).**
  Gradient coloring with the 8 structural/spatial drivers (`Orbit`, `Cavity`, `Creases`,
  `Curvature`, `Rim`, `Strata`, `Radial`, `Veining`) and decoupled `MaterialDriver` channels
  superseded Planes mode and per-swatch finishes, shrinking `MaterialUniforms` from 672 to 352 bytes
  and removing fold-reflection tracking from `DistanceEstimate.h`. `Fossil Reliquary` and `Kintsugi
  Basalt` converted to `metalDriver`/`roughnessDriver` on `Creases`.
- **The presets are judged on a sphere first** (step 33a). On the fractal, its fine detail,
  colors and hollows hid the differences (Chalk and Satin looked alike); a sphere and a
  rounded cube on a grey ground show the highlight's size, the rim and the reflections plainly.
- **The metal colors are the commonly quoted ones made deeper** (owner chose from a sheet,
  2026-12-04). As quoted for real-time renderers (gold 1.00, 0.71, 0.29 in linear light; steel
  starts from iron's; not checked against a primary source) a polished metal under the default sky
  read as cream once the tone map had squeezed it. Gold and copper are the measured values to
  the power 2.2, steel to 1.6 (`MaterialPreset.swift`).
- **Emission lives in each gradient swatch** (step 50), so any finish can have a glowing core;
  choosing a finish preset keeps the colors and glow intact while Palette's Reset clears both.
  Curved bar `0…12` (typed up to `100`) chosen on `RangeSheets` (owner,
  2026-12-16). Non-emissive scenes skip the emission path via `hasEmission == 0` so matte and
  non-emissive renders stay byte-identical and `FurnaceTests` energy conservation holds.
- **Structural gradient sources (Orbit, Cavity, Creases) with smooth crossfade** (step 50).
  `cavity = log(1 + trap) · 0.85` and `crease = 1 − exp(−20 · min_i(1.5^i · min_j |p·n_j − d_j|))`
  stay inside `DistanceEstimate.h` so `PathTracer.h` remains formula-agnostic; the scaling and
  1.5^i taper were chosen on `StructuralColorSheets` (owner, 2026-12-16) so Cavity spans core to
  outer tips and Creases draws crisp symmetry veins on matte stone without flooding open facets.
  Pure Orbit runs the original single-sample path untouched. Crossfading between different sources
  blends the sources' weights linearly and stores the two heaviest canonically
  (`gradientSource` + optional `gradientSourceMorph`), keeping Swap A and B exact and preventing
  50 % pops during Mixer/Timeline morphs (owner, 2026-12-16).
- **The default is Deep Pastels at Repeat 1.** Pastels as written came out nearly white under the
  exposure of the time, so Deep Pastels is Pastels with Oklab lightness × 0.72 and chroma × 2.2.
  Repeat was picked again after the size fix, because the small render sheets had not matched the
  window (step 17b).
- **Widening and Glitter smoothing were set from measured shares.** Widening (strength chosen from 0, 0.1, 0.2, 0.4): at 256 samples the share of pixels off by more than 8 of 255 from the 4096-sample picture fell from 4.9 to 0.6 % (brushed metal), 3.9 to 0.5 % (mirror) and 1.1 to 0.2 % (water); gold stayed at 3.0 %. A brushed metal ground at 32 samples then had 1 of 19 200 pixels far above its settled value (135 without it; `GlossRenderTests.aShortRenderOfAShinyGroundHasFewSpeckles`). Glitter smoothing at slider 0, 0.27, 0.5, 0.87, same measure at 256 samples: glittering view 16.6 to 6.6, 3.2, 1.5 %; gold at Roughness 0.3 2.9 to 1.0, 0.8, 0.7 %; default shape at Roughness 0, Metal 1 1.9 to 0.4, 0.3, 0.2 %. Without smoothing the glittering view is 9, 18 and 25 % darker than its 2×, 4× and 8× renders shrunk back; 0.27 matches the 4× brightness within 6 %, 0.5 the 8× within 2 %. Cost at 1600 × 1000: none at 0; at 0.5 gold took 15 % longer (7.8 to 9.0 ms) and the glittering view 11 % (28.4 to 31.5 ms).
