# Surface inspector and material masks

**Artist’s notes by Lumen, 2026-12-26.** Ideas are open unless marked **Chosen**
or **Parked**. The owner and Claude went through them on 2026-12-26; parked ideas
are in [ideas.md](../ideas.md).
The [Surface guide](../features/surface.md) describes what Foldscape does today.

## Start with eight tabs

The eight tabs, the section split and the navigation details below are built
(Step 70a), and so are Color, the gradient editor, Surface and the Material Mask (the
Step 70 rows in [finished.md](../finished.md)). Light and World, then Camera and Post, are
ahead.

**Inspector tabs · Chosen** (owner, 2026-12-26). Arrange eight tabs in two rows
of four, with a visible label beneath each icon. This replaces the earlier
[single-row decision](inspector-review.md#ui-010-and-ui-011--navigation) and gives
Color room for the interactive gradient editor.

| Row | First | Second | Third | Fourth |
| --- | --- | --- | --- | --- |
| Top | Fractal | Transform | Color | Surface |
| Bottom | Light | World | Camera | Post |

**Order of work · Chosen** (recommended, owner OK’d, 2026-12-26). Start with
navigation before the individual tab redesigns in Batch E ([finished.md](../finished.md), Steps 68a to 73-4).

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
- **[Gradient editor](../features/surface.md) · How thin can I make that line?** (ramp editor and inline Tune built in Step 70b-1; histogram, eyedropper and band highlight built in Step 70b-2: [Surface](../features/surface.md), "Seeing where the colors land")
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
  Built in Step 70c ([Surface](../features/surface.md), Decisions).
- **Tune.** Move the whole-palette Hue, Saturation and Lightness adjustments into
  the interactive gradient editor when it arrives.
- **Custom palettes.** Let artists save their own gradients and reuse them in
  other scenes. Built in Step 70d ([Surface](../features/surface.md), "My Palettes").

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
- **Header.** Harmonize, From Photo and the Colors only switch (Step 70c). A My Palettes
  row and its menu arrived with Step 70d.
- **Not built: preview on hover.** Each hover would restart the render.

### Surface layout · Chosen

Recommended by Lumen, owner OK’d, 2026-12-26. This settles the layout and
interim driver questions. Built in Step 70-2a, and Cut Face and the ranges in Step 70-2b ([Surface](../features/surface.md), Decisions).
Separate choosing a **Material** from refining its **Finish**. Once I find
a preset I like, I can close the browser and keep adjusting the reflections.

Open **Material** and **Finish** by default. Start the other sections collapsed.
Give each section its own disclosure and a summary of active settings while
collapsed. Give each settings section its own Reset. **Material** is the one
exception. Resetting Finish should leave my texture and glow alone.
Use the Fractal tab’s scrubbable number tiles and check the layout at
265 points with scroll bars always visible. These visibility rules describe
the normal view. In **Only Animated**, keep the group headings and show keyed
controls even when an effect’s current amount is zero. Keep Reset hidden there.

| Order | Section | What belongs here |
| --- | --- | --- |
| 1 | Material | Seven named materials as text buttons, with no sphere pictures (UI-032). Show whether a choice changes my colors. No Reset. |
| 2 | Finish | Reflections, clear coat, sheen and glitter smoothing. |
| 3 | Texture | Micro-bump in one row. **Pattern** (Grain, Pores, Strata or Grooves), **Amount** and **Size**. Keep the chosen pattern and size when Amount is zero. |
| 4 | Light Through | Adjust Backlight, Glass and Subsurface separately and combine them freely. |
| 5 | Material Mask | The accent finish (UI-033, built in Step 70e-1). |
| 6 | Emission | The independent Emission driver and Glow Color. Show when the Emissive multiplier mutes the glow. Gradient stop emission stays in Color. |
| 7 | Cut Face | Finish the exposed surface. Link back to Transform → Cutout. |

**Until the mask arrives.** Keep a compact **Material drivers** disclosure
after Light Through for Roughness, Metal and Coat. Show which source drives
each value and its range. Keep Emission in its own section. Step 70-2 needs
no empty mask section. [Material Mask](#ui-033--shared-material-masks)
will replace this disclosure when it ships.

**No Reset on Material · Chosen** (recommended, owner OK’d, 2026-12-26).
Like the Palette Library, Material is a browser. A preset writes settings
across several sections. The scene stores those values and has no separate
selection to clear. Use Undo to reverse a preset choice, or Reset in Finish,
Texture or Light Through to start over in just that section.

#### Finish

| Row | Controls, left to right | When visible |
| --- | --- | --- |
| 1 | Roughness · Metal · Coat | Always together |
| 2 | Coat Roughness · Sheen | Keep both in place |
| 3 | Sheen Width · Sheen Color | When Sheen is above zero |
| 4 | Glitter Smoothing | Full-width curved bar directly below the tiles. Remove the Advanced disclosure. |

Use **Sheen Width** as the display label for Sheen roughness. A low value gives
a tight velvet rim and a high value spreads the sheen across the surface.

#### Texture ranges · Chosen

Recommended by Lumen, owner OK’d, 2026-12-26. Keep all four patterns.

- **Amount** starts at 0 (off). Raise the maximum from 1 to **2** for
  Micro-bump alone. Keep the response from 0 to 1 unchanged.
- **Size** stays logarithmic, from **0.005 to 2.0** in fractal units.
  Give the small sizes fine control. Use the pattern’s starting size until
  the artist edits Size. Changing pattern should then keep their value.
  Preserve saved sizes and the look of existing scenes.

| Pattern | Starting Size | What I saw on the gold cut in *Fault Line* |
| --- | ---: | --- |
| Grain | 0.025 | A fine hammered finish. At 0.12 the dents became broad. |
| Pores | 0.05 | Separate dimples. At 0.12 they competed with the larger openings. |
| Strata | 0.08 | Clear layers across the reflections. |
| Grooves | 0.50 | A soft bevel around the openings. |

**Grooves follow-up.** Size changed the strength as well as the
spacing. Step 70-2b separated them, so Amount alone controls strength; saved
Grooves scenes at a small Size show deeper grooves than before (owner,
2026-12-26; [Surface](../features/surface.md), Decisions). Amount above 1 and
Size 2 were rendered for all four patterns on that step's sheets.

#### Light Through · Chosen

Recommended by Lumen, owner OK’d, 2026-12-26. Keep all three effects.
Label Translucency **Backlight**. I saw it light whole faces of the fractal,
especially on *The Obsidian Engine*. Give the low end of its Amount bar
more travel so it’s easy to dial in a subtle glow. Keep the full 0–1 range.

Keep all three amounts visible when the section is open. Reveal each effect’s
extra controls directly beneath its amount when it rises above zero.

| Label | Existing setting | Extra controls |
| --- | --- | --- |
| Backlight | Translucency | Depth (Edge depth) · Color (existing Backlight swatch) |
| Glass | Transmission | IOR · Absorption Depth (Glass depth) |
| Subsurface | Subsurface | Depth (Scatter depth) · Color (Scatter color) |

The new labels describe the same settings. Keep the saved keys, animation
tracks and existing control-channel names working. See UI-031 for the curved
bars and the guidance on full metal.

#### Emission

Keep both sources. **Color** lets a gradient stop emit its own color.
**Surface** lets me choose a different source and Glow Color. Their light
adds together. On *Fossil Bloom* I lit a gold Veining stop at 16% and used
Curvature to trace the triangular openings in blue. Bloom was off.

**Strength and placement · Chosen** (recommended by Lumen, owner OK’d,
2026-12-26).

- Leave the Surface Emission driver off by default. Start **High at 0.025**
  instead of 3. Keep **Low 0**, **Min 0** and **Max 1**. Preserve existing
  scene values and leave gradient stop strengths and Cut Face emission alone.
- Keep the full **0–100** brightness range. Give **0–0.1** extra scrub
  travel and show at least three decimal places there.
- Group **Min / Max** under **Where** and **Low / High** under **Brightness**.
  Min and Max set where the transition starts and ends. Low and High set
  how much light each end emits. Keep Glow Color beside the source.
- Later, reuse the [Material Mask](#ui-033--shared-material-masks) controls
  for picking and previewing a band with Position, Band width and Feather.
  Give Emission its own selection so I can light a thin seam inside a wider
  polished area. Keep this separate from the Surface layout pass.

#### Cut Face · Chosen

Recommended by Lumen, owner OK’d, 2026-12-26. Keep Cut Face last, just
below Emission. Start it collapsed. Transform makes the cut and Surface
controls the finish of the exposed face.

- **Cutout off.** Show one row with **Cut Face** and **Set Up Cutout**.
  The link opens Transform → Cutout. Keep the saved finish.
- **Slice or Sphere active.** Show the Cut Face switch in the header.
  Switching it off restores the original finish on the cut and leaves the
  cut in place. When enabled and expanded, show a local Reset and three rows
  at 265 points.

| Row | Controls, left to right |
| --- | --- |
| 1 | **Color** swatch and **Color Mix** tile. At zero, dim the swatch and keep the fractal’s own color bands. The finish and emission still apply. |
| 2 | **Roughness**, **Metal** and **Coat** in three scrubbable tiles, in the same order as Finish. |
| 3 | **Emission** on a full-width curved bar with finer control near zero. |

Below the controls, show **Slice** or **Sphere** beside **Edit Cutout in
Transform**. In Transform → Cutout, relabel the existing **Edit Cut Face
Material** link **Edit Cut Face in Surface**. Each link opens the other
section without changing the scene.

In four studies at 14–16 iterations, the size of the exposed face mattered.
In *A Sun Kept Indoors*, the whole curved wall lit up. Cutting through the
fine branches of *Pollen* left only scattered flecks. In *Tidepool*, Color
Mix 0 let the turquoise and rose bands glow. In *Fault Line*, a polished
gold slice caught the light with Emission 0.

## UI-031 · Which settings earned their space?

I made 217 initial renders through the control channel, including drafts and repeat checks.
Within each comparison I kept the camera and lights fixed and used uniform sampling.
These are observations from private scene variations. If a choice depends on one,
a fresh side-by-side render would help us judge it together.

| Trial | What I saw |
| --- | --- |
| Coat and Sheen | On *The Hour Keepers*, Sheen lit rows of ridges. Coat deepened the blue and added glints. I’d keep both. |
| Translucency | On backlit *Paperwhite*, I liked the delicate edges around 0.10–0.25 at Edge depth 0.13. At full strength one rear light lit almost the entire flower. I’d love finer control near zero. |
| Light Through at 15–16 iterations | On *Amber Anatomy*, Backlight at 0.15 kept the shadows inside the large opening. At 0.65 it washed them out. Glass at 0.65 added bright glints, while Subsurface at 0.65 lit a crescent inside the dark chamber. I tested each effect separately with Metal at 0. |
| Subsurface and Transmission | Subsurface kept a darker center in the flower. In a glass study, Transmission bent the horizon and raising Roughness from 0.04 to 0.24 frosted it. |
| Glitter smoothing | On *Rime* at Metal 0.97 and Roughness 0.04, even 0.25 changed the brightness of the facets considerably. The first quarter of the range deserves room to explore. |
| Micro-bump | I could distinguish Grain, Pores and Strata on a sphere at zero iterations. Grooves was almost invisible there. |
| Texture at 13–16 iterations | At Amount 0.85 and Size 0.025, Strata broke the blue reflection on *The Obsidian Engine* into bands. Grain was subtle on *Porcelain Reef*. On *Fossil Bloom* I struggled to tell Grain from Pores even enlarged, and Grooves looked much like Off. |
| Full metal | On a plain sphere at Metal 1, turning up Transmission or Subsurface separately to 1 left the image unchanged. Translucency still worked. At Metal 0.5 the other two mattered again. |
| Emission placement at 15 iterations | On *Fossil Bloom* with Curvature, Min 0, Max 1 and Low 0, High 3 washed out the surface. High 0.68 still lit almost everything. Keeping High at 0.68 and moving Min / Max to 0.825 / 0.900 picked out the raised edges. |
| Emission overlap | With the same Veining range, amber color and linear mapping, the stop and driver alone looked identical. Turning both on made the same patches brighter. On *The Obsidian Engine* at 16 iterations, separate sources let me light warm windows with Cavity and blue edges with Rim. |
| Muted glow | With Light → Sky → Emissive multiplier at zero, the image with both sources enabled matched the one with both off. |

**From the trials · Chosen** (recommended, owner OK’d, 2026-12-26), for
Step 70-2.

- **Room near zero.** Backlight (Translucency) and Glitter smoothing get a curved bar, as the
  light bars have, judged on a render sheet first. Built in Step 70-2b; what the sheets
  showed is in [Inspector](../features/inspector.md), Decisions.
- **Muted glow.** While the Emissive multiplier is 0, the emission rows say the
  glow is muted.
- **Full metal.** The Transmission and Subsurface tooltips say they have no effect
  on full metal. The rows stay active, since a driver can vary Metal across the
  surface.

### Surface trials at 12–16 iterations

I made 258 more renders through the control channel on 2026-12-26. These
included 28 larger comparisons. The results informed the choices in UI-030.

- **Texture.** At Amount 0.85, Grain and Pores were easy to tell apart on
  *Fault Line*. Both carried across the gold cut. At Size 0.08, Grooves
  barely showed on *Fossil Bloom* but changed the reflections on *The
  Obsidian Engine*. Check each at normal viewing size.
- **Range limits.** The build capped both Amount and Size at 1. I tested
  the equivalent of Size 2 by halving the shape’s internal dimensions and
  doubling Placement size. Seven control pairs matched pixel for pixel.
  This checked spacing for Grain, Pores and Strata only. Verify the new
  Size limit for Grooves and Amount above 1 in the updated renderer.
- **Emission.** I tried all eight sources at High 0.025 and 0.25 in four
  scene and lighting combinations. With Curvature on the launch scene,
  High 3 washed out the facets. At 0.025 I could see both light and detail.
  In low light I’d try 0.01. On *Fossil Bloom*, keeping High at 0.25 and
  moving Min / Max from 0 / 1 to 0.825 / 0.90 lit the lips of the openings
  while preserving the dark hollows.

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

**Finish only · Chosen** (recommended, owner OK’d, 2026-12-26). Built in Step 70c with
Colors Only, as a Finish choice for Mutate and Variations
([Visual hunting studio](../features/studio.md), Decisions).

**Brushed highlight · Parked** (recommended, owner OK’d, 2026-12-26;
[ideas.md](../ideas.md#look)).

### Which finishes survive at 12–16 iterations?

**Observation** (owner, 2026-12-26). Many materials look very similar on a
high-iteration fractal. In [*The Substance of Infinity* comparison sheets](https://dk-notice.github.io/lumen/galleries/the-substance-of-infinity/sheets/),
I tried four finishes on each of ten scenes. Each row keeps the geometry,
camera, palette, lighting, exposure and sample count fixed. The third sheet
isolates one control at a time.

**Seven materials · Chosen** (recommended, owner OK’d, 2026-12-26). This settles
the preset list. Built in Step 70-2a ([Surface](../features/surface.md), Decisions). Replace the
quick chips and More finishes menu with these seven. Keep the individual
finish controls available.

**No sphere pictures** (owner, 2026-12-26). The seven are text buttons, as
today’s quick chips are. The first proposal was a browser of labeled spheres
rendered in Foldscape; the owner liked the shorter list and not the pictures.

| Material in browser order | Recipe and reason |
| --- | --- |
| Chalk | The fine spirals in *The Salt Monastery* read best to me in Chalk. Set Roughness to 0.5 for Satin or 0.2 for Polished Stone. Neither needs its own tile. |
| Glazed Ceramic | Drop the separate Lacquer tile. I could barely tell the two apart on the fine bridges in *Porcelain Reef*. |
| Velvet | Use Sheen. In *The Velvet Garden* it picked out the soft edges of the red strands. Recipe (owner, 2026-12-26): Roughness 0.90, Metal 0, Coat 0, Sheen 0.48, Sheen Width 0.29, Sheen Color `#FFF1ED`. |
| Metal | Start with Brushed Metal. Lowering Roughness from 0.45 to 0.15 gives Polished Metal. |
| Coated Metal | Rename Car Paint. At 16 iterations, switching Coat on in *The Obsidian Engine* made the sky visible across the wall while the small windows stayed distinct. |
| Wax | Keep the subsurface preset. In *Amber Anatomy* I preferred a gentler effect than the preset gives. |
| Glass | Keep Clear and Frosted together under Glass. They differ in absorption depth as well as roughness. I preferred Frosted in *A City Made of Glass*. |

**Layout in the mockup.** Arrange the first six in two rows of three. Give
Glass the last row with a Clear / Frosted selector beside it. For
Metal and Coated Metal, show a **Metal color** row. **Palette** keeps the
scene’s gradient. Gold, Copper and Steel (Brushed Steel) are optional colors
outside the seven presets.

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
It simulates the selection on a relief. Step 70e-1 built the mask and Step 70e-2 the band bar, its histogram and the pick on the fractal ([Surface](../features/surface.md)).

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

**Timing · Chosen** (owner asked; recommended, owner OK’d, 2026-12-26).
Step 70e (built as 70e-1 and 70e-2, [finished.md](../finished.md)), after Custom palettes and before
Light and World. Reuse Step 70b-2’s driver image, histogram and eyedropper
([Surface](../features/surface.md), "Decisions"). First recommended for after
Batch E; moved up so the Surface tab is finished once.

**Replacing Material drivers · Chosen** (recommended, owner OK’d, 2026-12-26).
When Material Mask ships, replace the Roughness, Metal and Coat driver
controls with the mask. Keep the base Finish controls and independent Emission.

**Micro-bump in the accent · Chosen** (recommended, owner OK’d, 2026-12-26).
The accent gets its own Micro-bump amount, so a polished vein can be smooth in
grainy stone. Pattern and size stay shared: a second texture at every hit would
cost render time.

**Unlink and existing scenes · Chosen** (owner, 2026-12-26). Any of Roughness,
Metal and Coat can leave the mask and keep its own pattern and range. A scene
with separate driver settings opens looking exactly as it did. The simpler
choice, one mask and the nearest match for scenes whose drivers disagree, was
offered and passed on: a look that needs two patterns could no longer be made.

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

**A polished cut · Not wanted** (owner, 2026-12-26). In the copper scoop study
and on *Fault Line*, the outside’s Micro-bump carried across the cut face. A
**Use exterior texture** checkbox in Cut Face was proposed to switch that off,
and dropped ([ideas.md](../ideas.md#not-wanted)).

**Other experiments · Parked** (recommended, owner OK’d, 2026-12-26).
See [ideas.md](../ideas.md).

- **Weathering over color.** Let mineral bands show through a thin layer of patina.
- **Two patterns together.** Combine Curvature and Veining for worn gold leaf, or
  Creases and Veining for luminous seams that flicker out along a fold.
- **Height and thickness.** Imagine moss in low sheltered pockets, an uneven snow
  line or porcelain that glows where the wall gets thin.
