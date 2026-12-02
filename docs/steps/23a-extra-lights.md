# Step 23a — Extra lights (2026-12-01)

Up to three lights beside the sun, added and removed in the Light tab. Each is a **directional**
light (far away, like the sun) or a **headlight** (a point at the camera, for crevices and insides).
Step 23 was split with the owner: 23b puts the lights on the light ball, names them, adds a solo
button and turns the Move picker into Camera / Light; fractal placement became 23c.

## What was built

- **Model:** `Light` (kind, azimuth, elevation, size, brightness, colour, follows camera) and
  `Lighting.lights`, at most `Lighting.maxExtraLights` = 3. Saved as `lights` in the scene's
  lighting; older files have none, so they look exactly as before (gallery test unchanged). A light
  with missing fields, or an unknown kind, keeps the defaults. Loading clamps to the sun's ranges
  and drops lights past the third. `Lighting.sun` presents the sun as a `Light`, so the sun and the
  extras share one blend rule and one "follows camera" conversion.
- **New lights:** + adds a **fill light**: opposite the sun's azimuth, elevation at least 15°, a
  third of the sun's brightness (1 when the sun is off), white, as soft as the sun, following the
  camera if the sun does. The flashlight button adds a **headlight** at brightness 0.5 (1.5 washed
  the default shape nearly white on screen; 0.5 opens the crevices and keeps the colours).
- **Headlight brightness:** what a surface facing it receives at the camera's orbit distance,
  falling with the square of the distance (owner chose). Zooming in keeps what you look at equally
  lit; nearer surfaces are brighter, farther darker. Capped at 100× for surfaces almost touching the
  lens. The distance is measured from the hit point, not from the shadow ray's start a few pixel
  widths off the surface (that made it 7% too bright; found by the test).
- **Shader:** `ExtraLightUniforms` × `MaxExtraLights` in `LightingUniforms`, plus `lightCount`. A
  plain loop in `radiance()`: each light gets next event estimation like the sun (one shadow ray per
  light per bounce). A directional light aims at a random point of its disc (`towardsLight`, shared
  with the sun); a headlight's shadow ray marches towards the camera and counts as lit if nothing is
  hit before it (`reachesPoint`). Extra lights don't show in the sky: no glow, like studio lights.
  A light at brightness 0 is skipped and draws no random numbers.
- **Light tab, Extra Lights section:** numbered buttons pick the light shown (`AppState.selectedLight`,
  a viewing choice), + / flashlight add, − removes the one shown. Its rows: Kind, then for a
  directional light Azimuth, Elevation (number boxes), Follows camera, Size; for both Brightness and
  Color. Reset removes all extra lights. Every change is one undo step ("Add Light", "Add Headlight",
  "Remove Light", "Change Light Brightness", …).

## Blending (mixer and timeline)

Lights pair up by place in the list. Same kind: setting by setting, as the sun (azimuth the short way,
different "follows camera" blended in the world, switching at halfway). A light on one end only fades
in from brightness 0. Different kinds in one place: the first dims to 0 at the halfway point, then the
second rises from 0, so no light pops. On a smooth camera path the timeline re-aims every light with
mixed "follows camera", as it did the sun (`Timeline.reaimed`).

## Cost (measured, M4 Max, 1600×1000, 32 samples, best of 5)

| Scene | none | 1 directional | 2 | 3 | headlight |
|---|---|---|---|---|---|
| Default (ms per sample) | 8.94 | 11.40 | 14.18 | 16.63 | 11.60 |
| Megastructure | 5.84 | 7.32 | 8.74 | 9.98 | 7.66 |

`main` without the feature: 8.90 and 5.77, so a scene with no extra lights costs the same. Each light
adds about 25–28%: three lights make a sample about 1.8× as long. The standard way out, if that
becomes a problem, is to pick one light at random per bounce (today's speed, a little more grain
early on). Not done: the window already adapts its preview size, and most scenes will use one or two.

## Known limits

- The light ball shows only the sun; extra lights are placed with the number boxes until 23b.
- Keep Mix halfway between two different kinds keeps a light at (near) brightness 0, as Keep Mix
  keeps whatever the blend is.
- Headlight shadows fall straight away from the viewer, so it never shows shadows of its own.

## Tests

`ExtraLightTests` (12): saved and older files; clamping and the three-light limit; missing fields and
unknown kinds; the fill light's side and brightness (also with the sun off); blending (fade in, kinds
swapping in the dark, same kinds setting by setting, mixer ends exact); add/remove undo and the limit;
**an extra directional light draws exactly as the sun** (same picture within 1e-4); **a headlight
alone gives 0.5 × brightness × (5 / d)²** in the middle of a box face, d measured by the surface probe;
**two coloured lights show at once** (red and blue, no green). `SharedTypesTests` checks the new
layout and that `MaxExtraLights` matches. All reference and gallery images unchanged.

Checked on screen (background control): + added a fill light that lifted the default shape's shadow
side; the flashlight added a headlight (1.5 too strong, 0.5 right); inside Megastructure a headlight
lit the dark slabs; Undo removed it in one step. The color swatch popover was not driven: the owner
checks a colored light by hand.

## Try in the app

- Light tab → Extra Lights → +: a soft fill light opposite the sun. Change its Color to a warm or
  cool tint for two-colored lighting.
- The flashlight button: a headlight. Zoom into a crevice or fly into Megastructure; the insides are lit.
- Mix towards a scene with different lights: they fade in and out instead of popping.
