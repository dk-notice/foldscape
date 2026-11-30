# Step 13b — Gradient coloring

## What was built

- **Look → Material → Coloring: Planes | Gradient.** Planes is today's strongest-plane colouring (the
  default). Gradient lays a looping ramp of 2–5 colours along the formula's orbit, so colours run in
  smooth bands that follow the form instead of blocks along the mirror planes.
- Gradient rows: a **preview strip** (one loop of the ramp, `GradientStrip`), the **colour swatches**
  and a stepper for how many, **sets** Geode / Kaleido / Orchid / Earth / From planes (each writes the
  colours, one undo step) plus a **More sets** menu of twelve sets adapted from FractalSet's palettes,
  **Repeat** (0.1–10, default 2) and **Offset** (0–1).
- Model: `Material.gradientAmount` (0 planes, 1 gradient), `gradientColours` (always 5),
  `gradientCount`, `gradientRepeat`, `gradientOffset`; `GradientSet`, `GradientRamp`, `Oklab`.
- Shader: a new `ColourSources.orbit` slot (`DistanceEstimate.h`); `surfaceColour()` split into
  `foldColour()` and `gradientColour()`, crossfaded by `gradientAmount`. Maths: `docs/math.md`, "Colour".

## Key decisions

- **Chosen from render sheets** (owner, 2026-11-30). First sheet: gradient palettes, axis and plane
  traps, colour by level, crevice tint. Then the owner showed three fractal videos; all coloured the
  same way, a smooth gradient driven by the orbit, repeated more or less often. Final sheet: the
  three videos' looks as sets plus Earth and each preset's own colours. Parked candidates: `docs/ideas.md`.
- **Orbit average, not the trap:** the trap is a minimum and sits on one value over whole surfaces.
  Weight ½ per iteration; later-weighted versions came out noisy, then flat.
- **Oklab blending:** halfway between two colours keeps their brightness and saturation.
- **Its own colours, not the plane swatches:** the swatch count follows the plane count (3 on Coral),
  and one swatch editing two colourings would surprise. From planes copies them over.
- **Smooth in the mixer and timeline:** the shader mixes the two finished colours, so Planes ↔ Gradient
  crossfades (Keep Mix part-way shows Mixed). Ramps of different lengths are resampled to the longer
  (review fix: rounding the count made colours pop in twice). Offset blends straight, so keying it 0 → 1
  runs the colours once round. Rules: `docs/plan.md`, step 12.
- **More sets (owner asked, after 13b merged):** twelve of FractalSet's built-in palettes (Aurora, Copper,
  Deep Sea, Fall, Gold, Ice, Jewelry, Pastels, Plasma, Sunset, Tropical, Twilight). They run near-black
  to white for 2D images; on a lit surface black reads as a hole and white floods crevices, so each was
  remapped in Oklab: lightness into 0.36–0.86, chroma kept relative to lightness (lifted darks stay deep
  colours), hue-less ends given the next colour's hue, channels ≤ 0.85, cut to five stops. The recipe is
  in the comment on `GradientSet.more`.
- **Sets fill in colours, files store colours:** a set can be tweaked; scenes blend colour by colour.
- **Uniform, no function constant:** measured 15.3 ms per sample (default, 1600×1000) with Planes,
  Gradient or a crossfade, against 15.4 on `main`.
- **Older files and presets unchanged:** a missing gradient field falls back to `Material.forOlderFiles`,
  whose 13b gradient is written out (review fix), so changing a default later won't reach them. Presets
  weren't touched; the Shaded reference image didn't change.

## Tests

- `GradientTests` (Oklab round trip, ramp passes every colour and loops, lightness kept, sets, From
  planes, resampling, blend), `FurnaceTests.greyGradientReflectsHalf`, `UndoTests.gradientSetIsOneUndoStep`,
  gradient fields in `SceneModelTests.edited`, clamping and `fileWithoutGradientUsesPlaneColours` in
  `SceneFileTests`, layout in `SharedTypesTests`.

## Try in the app

- Look → Material → Coloring: Gradient. Click Geode, Kaleido, Orchid, Earth, or pick from More sets; Edit → Undo takes each back.
- Drag Repeat from 0.5 to 6 (broad bands → fine stripes) and Offset (colours slide along the form).
- Presets → Coral or Carved Cube, Gradient, then From planes: the preset's own colours as a gradient.
- Mixer: B = the same scene with Gradient; drag the mix: blocks fade into bands.
- Timeline: two keys with Offset 0 and 1: the colours flow once round.
