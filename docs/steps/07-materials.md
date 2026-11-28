# Step 7 — Materials

## What was built

- **7a, fold-history colours.** The formula records, per fold plane, a weighted count of the
  iterations in which that plane mirrored the point (`FoldHistory` in `DistanceEstimate.h`), and
  hands the path tracer a trap value plus one weight per palette colour (`colourSources()`).
  `surfaceColour()` layers trap banding, the chosen plane colour, and the slope tint
  (`docs/math.md`, "Colour"). `Material` gained seven plane colours, Fold colour, Fold detail,
  Slope amount and Slope angle.
- **7b, Material section.** Plane colour swatches (one per plane in use), Fold colour, Fold detail,
  Banding dark/light, Top colour, Slope amount, Slope angle, Reset. A swatch opens a popover with
  Hue, Saturation and Brightness (`ColourSwatch`, `HSBColour`). Coral, Lichen and Cathedral got
  their own palettes.
- **7c, measurements, review fixes, docs.**

## Key decisions

- **Strongest plane wins**, picked by the owner from comparison renders (bold test palette, three
  scenes): the average of all mirroring planes came out one muddy tint (most planes mirror most
  points); the last plane to mirror the point was mostly one colour with veins, nearly what
  strongest gives at Fold detail 1. One rule plus the detail slider covers both looks.
- **Fold detail** sets how much each iteration counts relative to the one before:
  falloff = 2^(2·detail − 1), ½…2. 0 gives big wedges with straight edges (the symmetry planes),
  ~0.35 blotchy camouflage (least liked), 0.65–1 one main colour with fine veins. Default 0.1.
- **The banding stays under the fold colour:** the plane colour is scaled by the banding's
  brightness over its middle, so terraces still read through.
- **Formula boundary.** The path tracer sees only `ColourSources` (trap + weights); it never learns
  what a plane is. `MaxPaletteColours` (7) ≥ `MaxFoldPlanes` (static assert). `distanceEstimate()`
  shares `iterate()`, and the compiler drops the unused history there.
- **No new function constant.** Measured per full-size sample (2304×1800, M4 Max) against step 6:
  default 44.6 vs 43.7 ms (+2%), 20 iterations / 7 planes 87.1 vs 86.5 ms (+0.7%).
- **Colour editing and undo.** The system colour picker sends a stream of changes with no start or
  end. The popover's three sliders are ordinary `SliderRow`s: one drag or one typed value is one
  undo step. Sliders work in screen (sRGB) values so equal steps look equal; the popover keeps its
  own hue so it survives saturation or brightness touching 0. Closing the popover ends any drag.
- **Plane colours are always seven**, whatever the plane count, so removing and re-adding a plane
  keeps its colour. Only the planes in use show a swatch.
- **Files:** new fields decode with defaults, so older files open with fold colouring on (Fold
  colour 0.8). Clamping pads or cuts the colour list to seven.
- **Albedo guide** is `surfaceColour()` at the first hit, so it follows the new colours: checked in
  the Albedo view (⌘6) and while orbiting Coral with Denoise on (clean, patches hold).

## Tests

- `ColourSourcesTests` (GPU, `ColourSourcesCheck.metal`): with one iteration and the x and y
  planes, the plane a point is behind gets weight 1, an unmirrored point gets none, a tie goes to
  plane 1.
- `HSBColourTests`: linear ↔ HSB round trip, primary hues, brightness in screen values, full
  sliders stay ≤ 1.
- `UndoTests.colourDragIsOneUndoStep`; layout (`MaterialUniforms`, 192 bytes) and palette-count
  checks in `SharedTypesTests`; clamping of bad material values in `SceneFileTests`.
- Furnace tests set every colour white (plane colours too). Shaded reference re-approved.

## Gotchas

- Only 2–3 plane colours appear in a typical view: some planes rarely win. Not a bug.
- Background automation can't close a popover with Escape; Edit → Undo still works.

## Try in the app

- Presets → Sierpinski Tetrahedron: each corner a different plane colour.
- Drag Fold detail from 0 to 1: big wedges → blotches → one colour with fine veins.
- Click a plane swatch, drag Hue; Edit → Undo takes the whole drag back.
- Presets → Coral, Lichen, Cathedral: their own palettes.
- Fold colour 0 gives step 6's plain sandstone.
