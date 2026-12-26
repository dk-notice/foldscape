# Surface inspector and material masks

**Open proposals by Lumen, 2026-12-26.** The owner asked for this handoff on 2026-12-26.
Start the [Step 70 walkthrough](../plan.md#batch-e--inspector-redesign) with the layout.
Keep the [gradient ramp](../plan.md#batch-e--inspector-redesign) in Step 70b. Give any
new feature the owner chooses a separate step. The [current controls](../features/surface.md)
and [inspector gestures](../features/inspector.md) describe what works today.

## UI-030 · A compact Surface tab

Keep [UI-027’s order](inspector-review.md#ui-027--surface-order) and the six-tab strip.
Put the material picker beside Mutate Surface, with strength and Variations close by.
Use Shape’s number tiles. Drag to scrub, click to type, Option-drag for fine control and
Option-click to reset a value. Keep the main picture visible while working.

| Section | First view | Reveal when needed |
| --- | --- | --- |
| Palette | Gradient, colors and palette tools | Stop color and emission. Preserve photo import and Tune. |
| Color Mapping | Source, Wrap or Clamp | Repeat and Offset or Min and Max. Keep slope coloring here. |
| Finish | Roughness, Metal, Coat in one row | Coat Roughness when in use, Sheen with width and tint, Glitter Smoothing in Advanced |
| Texture | Pattern, Amount, Size | Try Off in Pattern. Preserve the previous size and amount when toggled off. |
| Light Through Material | Thin Edges, Glass, Subsurface | Edge depth and tint, IOR and Glass depth, Scatter depth and tint. Show which Roughness controls frosting. |
| Emission | Driver, intensity and glow color | Show emitting stops, cut face and the Light multiplier. Link to the controls that own them. |
| Cut Face | Enable switch, Color swatch, Color mix, Roughness, Metal, Coat, Emission | Link back to Shape → Cutout. Point to shared Coat Roughness when the cut alone uses it. |

“Thin Edges” and “Glass” are trial names for Translucency and Transmission. Keep all three
effects independently adjustable. Try “Sheen Width” for Sheen roughness. Retain the saved
keys and control-channel names or support aliases.

- Attach a pattern button to each property with a driver. Show the active output pair
  (e.g. 0.78 → 0.07) in place of the disabled uniform number. Open the source and input
  interval from that tile. Preserve the uniform value for switching the driver off.
- Let active collapsed sections summarize their values. Keep Reset local. Resetting Finish
  today can also clear texture, volume effects and driven emission.
- Test at 265 pt of content with always-visible scroll bars, then 310 and 420 pt panels.
  If three tiles would clip, move the longest to a second row. Try a reversed range,
  a large emission value, keyboard editing, Only Animated and one undo per drag.

## UI-031 · Which settings earned their space?

I made 217 renders through the control channel, including drafts, repeats and larger checks.
I held the camera and lights fixed within each comparison and used uniform sampling. Exact
matches below compare decoded RGB in individual trials. The suggested ranges are starting
points for the walkthrough. The named studies use private variations of gallery scenes.

| Trial | Observation and next check |
| --- | --- |
| Coat and Sheen | On *The Hour Keepers*, Sheen lit rows of ridges. Coat deepened blue and added glints. Keep both. On a sphere under broad lights compare Coat Roughness 0, 0.10, 0.35 and 0.60. The first two looked close. |
| Light through material | On backlit *Paperwhite*, try Translucency 0.10–0.25 at Edge depth 0.13. At full strength one rear light lit almost the entire flower. Try finer travel near zero. Subsurface kept a darker center. Glass bent a horizon and Roughness 0.04 → 0.24 frosted it. Keep logarithmic depths. |
| Glitter Smoothing | On *Rime* at Metal 0.97 and Roughness 0.04, compare 0, 0.10, 0.25 and 0.50. A quarter already changed facet brightness substantially. Try more travel below 0.25 while preserving the full range. |
| Micro-bump | Grain, Pores and Strata were easy to distinguish on a sphere at zero iterations. Grooves was almost invisible there. On four-iteration *Rime*, compare sizes 0.04 and 0.30. Try “Orbit Grooves” and explain the dependence on the shape. |
| Full metal | On a plain sphere at Metal 1, Transmission 1 and Subsurface 1 separately matched the baseline exactly. Translucency still worked. At Metal 0.5 both other effects mattered. Explain the interaction. Check driven metal and nonmetallic cut faces before dimming anything. |
| Muted glow | With Light → Sky → Emissive multiplier at zero, driven emission matched the driver-off image. Show “Muted in Light” with a jump to the multiplier. |

## UI-032 · Presets and exploration

Try five stops with emission, all four drivers, some bump, sheen, thin-edge light, glass
and scattering. Apply each preset separately, then undo.

- Gold, Copper and Brushed Steel replaced the palette with two stops, cleared stop emission,
  disabled the three reflection drivers and zeroed Transmission and Subsurface. Driven
  emission, bump, sheen and thin-edge light survived. Satin kept the palette and disabled
  the same three drivers. Undo restored the settings.
- Separate “Also replaces color” in the menu. Show affected settings before applying.
  Try Glass and Wax in the quick slots occupied by Gold and Copper. Brushed Metal matched
  Metal 1 and Roughness 0.45 exactly on my sphere. Consider “Satin Metal” until directional
  reflections can stretch the highlight along the grain.
- Gentle, Medium and Wild all changed my palette. Even Wild left bump, sheen and the three
  light-through effects alone in these runs. A future **Finish only** option could lock
  palette and mapping and let the existing Variations grid explore enabled effects.

## UI-033 · Shared material masks

**First experiment.** In *Linked Veins* I entered Veining 0.44–0.56 three times. Try a
single shared input with Roughness 0.78 → 0.07, Metal 0.03 → 0.93 and Coat 0 → 1.
Keep Emission independent at 0.54–0.65 with output 0 → 2.25, as in *Ember Seams*.
Those links are a proposal. Today the same numbers live in separate drivers.

**Interaction.** Try a small pattern button offering Off, New Mask and existing masks.
Once linked, show one summary such as “Patina · 4 linked” and a grayscale preview button.
Compare a popover with an editor that replaces the inspector contents under the tab strip.
The latter leaves the artwork clear at narrow widths. Back should restore the previous
section, scroll position and focus. A plain material should need no mask setup.

| In the mask editor | Behavior to try |
| --- | --- |
| Source | Orbit, Cavity, Creases, Curvature, Rim, Strata, Radial or Veining |
| Coverage | Move the threshold across a fixed pattern. A coverage value need not equal the visible area percentage. |
| Softness | Widen the transition. Zero gives a hard boundary. Keep precise Min and Max entry available. |
| Scale | Resize procedural detail where meaningful, such as Veining. Hide for Rim. |
| Invert | Swap black and white for all linked properties. Swap just one output pair to reverse that property. |
| Preview | Show the grayscale mask in the viewport. Restore the lit scene on release. Keep preview out of exports. |
| Linked properties | Show every affected property with its own black and white endpoints. Make Independent should copy the settings without changing the image. |

**Artist’s target · The Beautiful Decay.** Start with inverted Curvature. Animate Coverage
so patina grows out of hollows while the high ridges stay polished. Try these endpoints.

| Property | Black · exposed bronze | White · patina |
| --- | --- | --- |
| Color | Polished bronze | Green patina |
| Roughness | 0.12 | 0.85 |
| Metal | 1.00 | 0.15 |
| Coat | 0.40 | 0 |
| Micro-bump | 0.02 | 0.65 |
| Sheen | 0 | 0.30 |

**Order to consider.** These are effort estimates from reading the current implementation.

1. **Lower effort.** Start from the existing drivers in UI-030’s layout. A separate
   constant glow shortcut could set Low and High equal.
2. **Moderate.** Share source and input interval across existing drivers and the clamped
   gradient. Keep links explicit when saving. Old scenes with equal numbers should stay
   independent. Check undo, section resets, presets, mutation, Mixer, Timeline and control
   channel readback. Scrub one shared value and verify all linked outputs move together.
3. **Moderate to substantial.** Add grayscale preview and driven Micro-bump. In
   `PathTracer.h`, bump currently changes the normal before driver evaluation. Sample a
   shared mask on the original surface before applying bump so Rim cannot depend on its
   own result. Reuse that value across linked properties. Check Make Independent with
   Rim and visible bump. A copy should keep the shared mask’s sampling point and normal.
   Older scenes with independent Rim drivers should keep using the bumped normal.
4. **Substantial.** Consider Sheen, Coat Roughness and Translucency, then Transmission and
   Subsurface. Decide how a surface mask affects scattering inside the solid. Measure
   preview cost, especially with Curvature or thickness probes.

Check the first, middle and last frame of an animated coverage sweep in the viewport and
export. Hold source and scale fixed so the pattern stays put. Reopen, unlink one channel,
undo and compare. Check older scenes against their original renders.

## UI-034 · Further material experiments

- **Smooth cut.** On a sphere with a spherical scoop, give the cut a glossy copper coat.
  Set exterior Pores to amount 0.90 and size 0.10. Today the holes also appear in the
  copper. Try a **Use exterior texture** switch on Cut Face, initially on for older scenes.
  Check a flat Slice too.
- **Weathering.** First link Color, Roughness, Metal and Micro-bump. Later try masked
  tint over an independent gradient so mineral bands survive underneath the patina.
  Consider independent strength and spacing for Grooves and a direction for Strata.
- **Two sources.** Try Multiply for overlap and Max for either region inside the same
  editor. Curvature with Veining could wear gold leaf, Creases with Veining could break up
  luminous seams. New selectable Height and Noise sources could give moss in low cavities
  or uneven snow lines. A Thickness source could backlight thin porcelain. Keep patina
  tied to the object and offer world height for a waterline.
