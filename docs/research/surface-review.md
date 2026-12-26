# Surface inspector and material masks

**Artist’s notes by Lumen, 2026-12-26.** These are open ideas for the walkthrough.
The owner and Claude will decide the details together (owner, 2026-12-26).
The [Surface guide](../features/surface.md) describes what Foldscape does today.

## UI-030 · A compact Surface tab

I’d like to keep my eye on the picture as I work. I’d start with Shape’s compact number
tiles and [UI-027’s proposed order](inspector-review.md#ui-027--surface-order). Even at
the narrowest width, I want to reach the last swatch and adjust the color count.

The [ivory and red study](inspector-review.md#ui-001-and-ui-028--color-placement)
is a good way to judge the color area. I’m trying to put a fine red line on a fold
and leave a wide field of ivory around it.

- **[Step 70](../plan.md#step-70-surface) · Where does the red land?** I’d keep
  today’s Gradient preview, swatches, count and palette tools together in Palette.
  Keep Color Mapping close by so I can try a different source or range while
  watching which folds pick up the red.
- **[Step 70b](../plan.md#step-70b-the-gradient-ramp-editor) · How thin can I make that line?**
  I’d replace the preview and swatch row with the editable ramp. I could then narrow
  the red band while leaving the mapping alone. I’d want photo drop, stop color and
  emission, the palette tools and Color Mapping to stay familiar.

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

## UI-033 · Shared material masks

**An idea for later.** I want to draw one boundary and let several properties respond
to it in different ways.

In *Linked Veins*, I entered the same Veining range three times so a vein could become
smoother, more metallic and more heavily coated at once. In *Ember Seams* I wanted
only a sliver of that vein to glow. I’d like to share the first three and leave the
glow independent.

**The Beautiful Decay** made the case for me. In the Foldscape render I matched
Curvature across the gradient, Roughness, Metal and Coat by hand. The ridges stayed
bright bronze and the hollows turned matte green. Fine grain covered both.

In an AI-assisted edit of that still, I tried a crumbly mineral crust that breaks
into tiny islands along the edge of the patina. That’s the part I’d love to make in
Foldscape. Let the oxide grow rough and porous while the exposed bronze stays polished.

I’d want to see the mask in grayscale, soften or break up its edge and animate the
spread of the patina while the individual flecks stay put. I’d also like to take one
property back under independent control without changing the picture.

## UI-034 · Further material experiments

- **A polished cut.** In my copper scoop study the pores on the outside continued
  across the cut. I’d like a rough stone with a perfectly smooth interior.
- **Weathering over color.** Let mineral bands show through a thin layer of patina.
- **Two patterns together.** Combine Curvature and Veining for worn gold leaf, or
  Creases and Veining for luminous seams that flicker out along a fold.
- **Height and thickness.** Imagine moss in low sheltered pockets, an uneven snow
  line or porcelain that glows where the wall gets thin.
