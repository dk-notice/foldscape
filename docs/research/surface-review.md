# Surface inspector and material masks

**Artist’s notes by Lumen, 2026-12-26.** Ideas are open unless marked **Chosen**
or **Parked**. The owner and Claude went through them on 2026-12-26; parked ideas
are in [ideas.md](../ideas.md).
The [Surface guide](../features/surface.md) describes what Foldscape does today.

## Start with eight tabs

The eight tabs, the section split and the navigation details below are built
(Step 70a). The rest of the order of work is ahead.

**Inspector tabs · Chosen** (owner, 2026-12-26). Arrange eight tabs in two rows
of four, with a visible label beneath each icon. This replaces the earlier
[single-row decision](inspector-review.md#ui-010-and-ui-011--navigation) and gives
Color room for the interactive gradient editor.

| Row | First | Second | Third | Fourth |
| --- | --- | --- | --- | --- |
| Top | Fractal | Transform | Color | Surface |
| Bottom | Light | World | Camera | Post |

**Order of work · Chosen** (recommended, owner OK’d, 2026-12-26). Start with
navigation before the individual tab redesigns in [Batch E](../plan.md#batch-e--inspector-redesign).

1. **Navigation.** Move existing sections into the eight tabs with their controls
   and defaults intact. Update keyboard shortcuts, timeline dots, Only Animated
   and which tab opens when selecting a key. Preserve scene settings and animation
   tracks. Stop here for the first change.
2. **Color.** Lay out the existing controls, then take up the palette improvements below.
3. **Gradient editor.** Introduce the interactive ramp and integrate Tune.
4. **Surface.** Resume the material walkthrough with Finish, then redesign the tab.
5. **Light and World.** Review and redesign these together.
6. **Camera and Post.** Review and redesign these last.

**Suggested section split for the navigation change** (Lumen, 2026-12-26).
Keep the existing Shape tiles and move whole sections. The other four tabs can
keep their current contents for now.

| From | To | Existing sections |
| --- | --- | --- |
| Shape | Fractal | Fractal, Base Shape, Folds, Detail Iterations |
| Shape | Transform | Fold Transforms, Space Warp, 4D Slice, Cutout, Placement |
| Surface | Color | Color |
| Surface | Surface | Finish, Cut Face |

On the Surface track, selecting a key that changes only the gradient should open
Color. A key that changes only Roughness should open Surface. Both still belong
to the same track.

**Navigation details · Chosen** (recommended, owner OK’d, 2026-12-26). Built in
Step 70a ([Inspector](../features/inspector.md), Decisions).

- **Mutate and Variations.** Keep the three scopes. Show Mutate Shape on Fractal
  and Transform, and Mutate Surface on Color and Surface. Narrower scopes, such as
  Colors Only and Finish only, are separate features for the Color and Surface steps.
- **The old Shape name.** A remembered Shape tab opens Fractal. The control
  channel’s `tab` takes `fractal`, `transform` and `color`, and still accepts
  `shape` as Fractal.
- **Shortcuts.** ⌥⌘1–8 in reading order, the top row first. ⌥⌘8 is also the macOS
  Accessibility Zoom toggle, which is off unless someone turns it on.

## UI-030 · A compact Surface tab

I’d like to keep my eye on the picture as I work. I’d start with Shape’s compact number
tiles and divide [UI-027’s proposed groups](inspector-review.md#ui-027--surface-order)
between Color and Surface. Even at the narrowest width, I want to reach the last
swatch and adjust the color count.

The [ivory and red study](inspector-review.md#ui-001-and-ui-028--color-placement)
is a good way to judge the color area. I’m trying to put a fine red line on a fold
and leave a wide field of ivory around it.

- **Color layout · Where does the red land?** I’d keep
  today’s Gradient preview, swatches, count and palette tools together in Palette.
  Keep Color Mapping close by so I can try a different source or range while
  watching which folds pick up the red.
- **[Gradient editor](../plan.md#step-70b-the-gradient-ramp-editor) · How thin can I make that line?**
  I’d replace the preview and swatch row with the editable ramp. I could then narrow
  the red band while leaving the mapping alone. I’d want photo drop, stop color and
  emission, the palette tools and Color Mapping to stay familiar.

**Color walkthrough · Chosen** (recommended, owner OK’d, 2026-12-26). Group the
controls in this order.

1. **Palette.** Give the gradient the full width. Keep Palettes and Reverse below it,
   with Tune alongside them until the interactive editor arrives. Remove the duplicate
   From Photo button from the main panel. Keep the picker inside Palettes alongside
   Harmonize and keep photo drop on the gradient.
2. **Color Mapping.** Keep Source and Wrap / Clamp together. Pair Repeat and Offset
   for Wrap, or Min and Max for Clamp.
3. **Upward Tint.** Group Top color, Slope amount and Slope angle together. Show
   when the group is active even while collapsed. **Change the default Slope amount
   from 0.45 to 0** so a new scene shows the chosen gradient without a tint. Think
   of snow settling on ledges at any height, or the warm gold in *The Stepwell*.

**Palette browser · Chosen** (recommended, owner OK’d, 2026-12-26). Show **24 built-in palettes
in 3 columns × 8 rows**. Keep the existing 21 and add one **Essentials** row.

- **Graphite** runs from charcoal to pearl to make the bands easy to see.
- **Blue Hour** runs from midnight blue to pale ice for a study in one hue.
- **Carmine** runs from ivory through crimson and back to ivory. With movable stops,
  the aim is a fine red line across a broad field of ivory.

**Palette tools · Chosen** (recommended, owner OK’d, 2026-12-26).

- **Colors Only.** Offer a way to apply a palette while preserving the scene’s
  mapping, finish and glow. I could try Verdigris on polished bronze and keep the
  Roughness and Metal drivers I’d already tuned.
  [Step 70c](../plan.md#step-70c-colors-only-and-finish-only).
- **Tune.** Move the whole-palette Hue, Saturation and Lightness adjustments into
  the interactive gradient editor when it arrives.
- **Custom palettes.** Let artists save their own gradients and reuse them in
  other scenes. [Step 70d](../plan.md#step-70d-custom-palettes).

**Palette grid in the Color tab · Chosen** (owner asked; recommended, owner OK’d,
2026-12-26). The owner found the `Palettes…` popover awkward: it has to be opened
each time, it scrolls, and it covers part of the window. The eight tabs left the
Color tab about 600 points of spare height in a 1000-point panel. Replace the
popover with a Palettes section on the tab, after mockups by Codex.

- **Grid.** 3 columns × 8 rows, each tile a ramp with its name beneath, in the
  order of the families. The section collapses.
- **In use.** The tile whose colors match the scene carries a checkmark and an
  outline until a color is edited.
- **Arrow keys.** After a click, the arrows step through the neighbors and apply
  each one.
- **Marks.** A tile that also sets glow or the Roughness and Metal drivers carries
  a small mark. With Colors only on, the marks go, because a click then changes
  colors alone. This replaces a separate warning.
- **Name strip.** A line under the grid gives the full name, the family and what
  else the palette sets, and follows the mouse without applying anything. At the
  panel’s narrowest (265 points) a tile is about 78 points wide and long names are
  cut short, so the strip is where they are read. No large ramp there: the tab’s
  gradient already shows it.
- **Header.** Harmonize and From Photo. The Colors only switch and a My Palettes
  row arrive with Steps 70c and 70d; the grid leaves their places.
- **Not built: preview on hover.** Each hover would restart the render.

**Open ideas** (Lumen, 2026-12-26).

| Area | What I’d like to do |
| --- | --- |
| Presets and variations | Try another material and know whether I’ll keep my colors. |
| Finish | Judge Roughness, Metal and Coat together. See which pattern is driving each and how far the values change. |
| Texture | Compare a smooth surface with a textured one without losing the grain I found. |
| Light through material | Tell a backlit edge, frosted glass and the soft glow inside wax apart. Combine them freely. |
| Emission | Find what’s glowing and see when the master light setting has muted it. |
| Cut Face | Move easily between cutting a shape and finishing the exposed surface. |

I’d like to reset just the part I’m exploring. If I start over on the shine, I want
to keep the texture and the glow.

**Reset by group · Chosen** (recommended, owner OK’d, 2026-12-26). Each group on
the Surface tab gets its own Reset. The groups are settled at the Surface
walkthrough.

## UI-031 · Which settings earned their space?

I made 217 renders through the control channel, including drafts and repeat checks.
Within each comparison I kept the camera and lights fixed and used uniform sampling.
These are observations from private scene variations. If a choice depends on one,
a fresh side-by-side render would help us judge it together.

| Trial | What I saw |
| --- | --- |
| Coat and Sheen | On *The Hour Keepers*, Sheen lit rows of ridges. Coat deepened the blue and added glints. I’d keep both. |
| Translucency | On backlit *Paperwhite*, I liked the delicate edges around 0.10–0.25 at Edge depth 0.13. At full strength one rear light lit almost the entire flower. I’d love finer control near zero. |
| Subsurface and Transmission | Subsurface kept a darker center in the flower. In a glass study, Transmission bent the horizon and raising Roughness from 0.04 to 0.24 frosted it. |
| Glitter smoothing | On *Rime* at Metal 0.97 and Roughness 0.04, even 0.25 changed the brightness of the facets considerably. The first quarter of the range deserves room to explore. |
| Micro-bump | I could distinguish Grain, Pores and Strata on a sphere at zero iterations. Grooves was almost invisible there. I’d judge it on a folded shape too. |
| Full metal | On a plain sphere at Metal 1, turning up Transmission or Subsurface separately to 1 left the image unchanged. Translucency still worked. At Metal 0.5 the other two mattered again. |
| Muted glow | With Light → Sky → Emissive multiplier at zero, I got the same image with the emission driver on and off. |

**From the trials · Chosen** (recommended, owner OK’d, 2026-12-26), for the
Surface part of Step 70.

- **Room near zero.** Translucency and Glitter smoothing get a curved bar, as the
  light bars have, judged on a render sheet first.
- **Muted glow.** While the Emissive multiplier is 0, the emission rows say the
  glow is muted.
- **Full metal.** The Transmission and Subsurface tooltips say they have no effect
  on full metal. The rows stay active, since a driver can vary Metal across the
  surface.

## UI-032 · Presets and exploration

I’d like to try a different finish on a palette I spent an hour tuning.

- In my trials, Gold, Copper and Brushed Steel replaced the palette with two stops and
  cleared stop emission. Satin kept the palette. All four disabled the Roughness, Metal
  and Coat drivers. Undo brought everything back.
- Brushed Metal matched Metal 1 and Roughness 0.45 on my sphere. What I’d love to see
  in brushed metal is a highlight stretching along the grain.
- Gentle, Medium and Wild all changed my palette. Even Wild left bump, sheen and the
  three light-through effects alone in these trials. A future **Finish only** option
  could let me explore those effects while keeping the colors and their placement.

**Finish only · Chosen** (recommended, owner OK’d, 2026-12-26). One step with
Colors Only: [Step 70c](../plan.md#step-70c-colors-only-and-finish-only).

**Brushed highlight · Parked** (recommended, owner OK’d, 2026-12-26;
[ideas.md](../ideas.md#look)).

### Which finishes survive at 12–16 iterations?

**Observation** (owner, 2026-12-26). Many materials look very similar on a
high-iteration fractal. In [*The Substance of Infinity* comparison sheets](https://dk-notice.github.io/lumen/galleries/the-substance-of-infinity/sheets/),
I tried four finishes on each of ten scenes. Each row keeps the geometry,
camera, palette, lighting, exposure and sample count fixed. The third sheet
isolates one control at a time.

**Seven starting points · Open** (Lumen, 2026-12-26). I’d simplify the preset
browser and keep the individual controls. I’d judge a preset by what it helps
me see in the folds at normal viewing size.

| Starting point | What I’d change and why |
| --- | --- |
| Chalk | Keep it. The fine spirals in *The Salt Monastery* read best to me in Chalk. Drop Satin and Polished Stone as separate tiles. Roughness at 0.5 and 0.2 gives those finishes from Chalk. |
| Glazed Ceramic | Keep it and drop Lacquer. I could barely tell the two apart on the fine bridges in *Porcelain Reef*. |
| Brushed Metal | Keep it and fold Polished Metal into it. Lowering Roughness from 0.45 to 0.15 gives the polished finish. |
| Coated Metal | Rename Car Paint. At 16 iterations, switching Coat on in *The Obsidian Engine* made the sky visible across the wall while the small windows stayed distinct. |
| Glass | Offer clear and frosted variants together. I preferred Frosted Glass in *A City Made of Glass*. Keep both recipes since they differ in absorption depth as well as roughness. |
| Wax | Keep it. In *Amber Anatomy* I preferred a gentler subsurface effect than the preset gives. |
| Velvet | Add a starting point using Sheen. In *The Velvet Garden* it picked out the soft edges of the red strands. |

I’d offer **Gold, Copper and Brushed Steel** as optional metal colors. Let me
try a metal finish on my own gradient and choose explicitly when to replace it.
The Copper row used the copper palette throughout. The Gold trial kept the
scene’s own colors. Brushed Steel wasn’t in these sheets.

**Where the finish lands.** In *The Gilded Depths*, driving Roughness and Metal
with the same Cavity range let me keep the stone visible between flecks of gold.
I’d prioritize that kind of selective placement over adding more whole-surface
presets. The Material Mask below is how I’d place those accents.

## UI-033 · Shared material masks

**Material Mask · Chosen design** (recommended by Lumen and Gemini, owner OK’d,
2026-12-26). Keep a **base finish** across the fractal and apply one **accent
finish** wherever the surface falls inside a selected band. Try the
[Gold on carved stone mockup](https://material-gradient-lumen.hardygiant32.chatgpt.site/).
It simulates the selection on a relief. The feature isn’t built in Foldscape.

**Why one band?** Today each [material driver](../features/surface.md) goes
from Low to High across one range. Reversing it swaps the ends. A band can
polish the flat faces while leaving **both** hollows and ridges matte. On the
12–16 iteration studies above, subtle finish changes were often hard to see.
I’d start with one clear contrast. We passed on a multi-stop material gradient
because each stop would hide several settings and complicate blending and animation.

### Picking the band

- **Source.** Offer Orbit, Cavity, Creases, Curvature, Rim, Strata, Radial and
  Veining. The color gradient can keep its own source.
- **Position, Band width, Feather.** Drag the band along a bar or scrub three number
  tiles below it. Aim to fit one row at 265 points. Position sets the center,
  Width the full span and Feather softens both edges inward. At zero feather
  the boundary is sharp. Move the center to either end of the range to select
  just that end.
- **Pick on the fractal.** Click a surface point with the eyedropper to center
  the band on its source value. Every point with a matching value responds.
  A histogram above the bar shows which values are present in the view.
- **Show Mask.** Temporarily show the base in black, the accent in white and
  the transition in gray. Keep this preview out of saved scenes and exports.

**Try it.** On Curvature, set Position to 0.827, Band width to 0.104 and Feather
to 0. The accent covers 0.775–0.879. Turn off Gold tint to polish that strip
in the stone’s own colors. Move Position to 0.5 to pick out flat faces instead.

### What changes inside the band

In *Linked Veins*, I entered the same Veining range three times. One mask
should let me lower **Roughness** and raise **Metal** and **Coat** together,
each with its own accent value. Keep **Tint** optional so I can gild the vein
or keep my palette. Leave **Emission** independent. In *Ember Seams* I wanted
only a sliver of that vein to glow.

**Timing · Parked** with [Surface weathering](../ideas.md#ideas-from-the-galleries).
We recommend a separate step after [the color ramp editor](../plan.md#step-70b-the-gradient-ramp-editor),
ideally after Batch E. Reuse Step 70b’s planned histogram and viewport probe.
Steps 70 and 70b keep their current scope.

**Open for the walkthrough.** Decide how the mask fits into Material drivers
and whether to include Micro-bump in the accent. I’d like to unlink one
property for independent editing without changing the picture.

### Later weathering experiments · Parked

**The Beautiful Decay** made the case for me. In the Foldscape render I matched
Curvature across the gradient, Roughness, Metal and Coat by hand. The ridges stayed
bright bronze and the hollows turned matte green. Fine grain covered both.

In an AI-assisted edit of that still, I tried a crumbly mineral crust that breaks
into tiny islands along the edge of the patina. That’s the part I’d love to make in
Foldscape. Let the oxide grow rough and porous while the exposed bronze stays polished.

I’d like to break up the mask’s edge and animate the spread of the patina
while the individual flecks stay put.

## UI-034 · Further material experiments

**Decided** (recommended, owner OK’d, 2026-12-26). The polished cut is a check in
[tweaks.md](../tweaks.md). The other three are parked in [ideas.md](../ideas.md):
weathering over color and two patterns together with the masks, height and
thickness under Look.

- **A polished cut.** In my copper scoop study the pores on the outside continued
  across the cut. I’d like a rough stone with a perfectly smooth interior.
- **Weathering over color.** Let mineral bands show through a thin layer of patina.
- **Two patterns together.** Combine Curvature and Veining for worn gold leaf, or
  Creases and Veining for luminous seams that flicker out along a fold.
- **Height and thickness.** Imagine moss in low sheltered pockets, an uneven snow
  line or porcelain that glows where the wall gets thin.
