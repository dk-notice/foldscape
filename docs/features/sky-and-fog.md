# Sky and fog

## What it does

The **sky** surrounds the scene: a fade from a horizon color to a zenith color overhead. It is a
light in its own right (soft light from every direction, filling the shadows) and, by default, the
background of the picture. With **Separate backdrop** on, camera rays and fog see an independent
backdrop color and brightness while bounced light and reflections still use the sky above — so a
pure-black or tinted studio backdrop can sit behind a brightly sky-lit specimen. Around the sun the
sky has a **halo**, a glow you see when looking towards the sun. **Fog** makes far things fade into
the visible background's color, so an endless ground melts into the horizon. **Emissive multiplier**
scales all glowing surfaces together from one master control.

| Cool (the default) | Warm |
|---|---|
| ![The default scene under the Cool sky](../images/feature-lights-sun.jpg) | ![The same scene under the Warm sky](../images/feature-sky-warm.jpg) |

| Ground, no fog: a hard horizon line | Fog on (distance 40): the horizon melts |
|---|---|
| ![A ground seen from a low camera without fog](../images/feature-fog-off.jpg) | ![The same view with fog](../images/feature-fog-on.jpg) |

Both fog pictures show the ground on and the camera lowered (pitch 8°, distance 14), so the horizon
is in view.

| Fog view, sun low ahead, default halo | Halo 6, Halo size 35° |
|---|---|
| ![The foggy view backlit by a low sun](../images/feature-sky-halo-default.jpg) | ![The same with a strong, wide halo](../images/feature-sky-halo-big.jpg) |

The halo pictures add a low sun ahead of the camera and to the right (Follows camera, azimuth 160°,
elevation 6°): the fog glows brightest on the sun's side. In the default view the sun is far off to
the side, outside the picture, so the halo doesn't show.

## How to use it

Inspector → Light tab. Every row: [controls.md, Light tab](../controls.md#light-tab).

- **Sky** section: **Warm / Neutral / Cool** set the sun's color and both sky colors together (one
  undo step). Sky brightness, the horizon and zenith colors, **Separate backdrop** (off by default;
  when on, reveals **Backdrop brightness** and **Backdrop** horizon/zenith swatches so the visible
  background is independent of sky illumination; applying a Mood turns it off), **Emissive
  multiplier** (curved bar 0–8, typed 0–20, default 1: scales all per-color, Emission driver, and
  Cut Face emission together; 0 mutes all surface emission), **Halo** (strength; 0 is off) and
  **Halo size** (shown while Halo is above 0; degrees from the sun where it is half as bright), and
  **Bounces** (1–8: how many surfaces a light path may touch; 1 is direct light only, each step up
  adds one more bounce off other surfaces; more fills crevices, and costs time; a mirror bounce off
  a shiny [ground](ground.md) isn't counted). Its Reset puts back sky brightness, the sky colors,
  the separate backdrop, Emissive multiplier, the halo and Bounces; the sun's color (set by Warm /
  Neutral / Cool too) is the Lights section's Reset.
- **Fog** section: inline header switch to show or hide fog, **Distance** (how far away a surface is half hidden, at the ground's height when Hug ground is above 0; default 40, a
  log slider 1–1000, typed down to 0.1), **Hug ground** (0: even everywhere; higher: thick at the ground's height,
  thinning above it and thicker still below, a low mist). Hug ground measures from the ground's height even while the
  ground is hidden. Its Reset keeps whether fog shows, and makes a fog left half-thinned by a blend whole.

Sky, halo and fog are part of the light, so they are saved, undone, carried by the mixer's B and
blended by the timeline: fog distance on a log scale, Hug ground and the halo straight, a fog on one
end only thins in.

## How it works

**The sky** in a direction is a blend from the horizon color (looking about 56° down or more) to the
zenith color (about 56° up or more), halfway at the horizon itself. Rays that bounce off the shape and escape
pick up the sky's light; that is what lights the shadows. When **Separate backdrop** is on
(`LightingUniforms.separateBackground != 0`), camera rays that miss the shape and ground — and
camera-ray fog — sample `backgroundHorizon` / `backgroundZenith` instead, while every bounced ray
still samples `skyHorizon` / `skyZenith`. The denoiser's albedo guide for missed pixels uses the
same visible backdrop.

**Emissive multiplier** scales all emitted surface radiance in `radiance()` (`emission *
lighting.emissiveMultiplier`), skipped when `hasEmission == 0` and bit-identical at `1.0`. Solo
([Lights](lights.md)) zeros `skyBrightness`, `backgroundBrightness`, and `emissiveMultiplier` and
turns fog off so only the soloed light shows.

**The halo** is added only to rays straight from the camera: 0.08 × the sun's light × Halo ×
cos(angle to the sun)^power (0.08 is the reference shader's), where the power is worked out from Halo size. Rays that bounce don't see
it: the sun's light already arrives through its shadow rays ([Lights](lights.md)), and seeing it again
in the sky would count it twice. The default (strength 1, size about 13.7°) is exactly the cos²⁴ glow
of the reference shader, so older scenes kept their look.

**Fog** is a picture fog, not a lit medium. Only the camera ray is fogged: where it first meets a
surface `t` away, the share of that surface still showing (the clearance) is worked out exactly from
the fog's thickness along the ray. The rest is replaced by the sky's color in the ray's direction,
halo included. Everything bouncing off that surface is dimmed by the same share. Bounce and shadow
rays pass clear, so sunlight is not dimmed and there are no light shafts.

- Density is ln 2 / Distance, so a surface at that distance is half hidden.
- With Hug ground, the fog is thickest at the ground's height and thins exponentially above it. The
  thickness along a ray then has a closed form (Inigo Quilez, "Better fog"), so it costs one formula
  per pixel, no marching. It is worked out from the ray's lower end, so it holds at any camera height
  (`FogClearanceTests`).
- Because the fog is the sky's own color in each direction, the far ground becomes exactly the sky
  just above the horizon, and the hard line disappears without a horizon setting. Looking towards
  the sun, the haze glows. And a white world stays white (the furnace test below).
- The sky itself is never fogged: mixing it with its own color would change nothing.

Solo ([Lights](lights.md)) darkens the sky and switches the fog off, which would otherwise turn black.

Path tracing, bounces and the sun's shadow rays: [math.md, "Path tracing, briefly"](../math.md#path-tracing-briefly).

## Files

- Model: `Foldscape/Model/Lighting.swift` (sky colors, brightness, halo, bounces, the Warm / Neutral /
  Cool sets), `Fog.swift` (distance, hug, density); blending in `Blend.swift`.
- Renderer: `LightingUniforms+Lighting.swift` (the fog's height is the ground's).
- Shaders: `sky()` and the fog step in `radiance()` in `Foldscape/Shaders/PathTracer.h`;
  `fogClearance()` in `Fog.h`.
- Interface: `Foldscape/UI/Inspector+Sky.swift`, `Inspector+Fog.swift`, `AppState+Fog.swift`.
- Tests: `FogModelTests` (defaults, clamping, blends), `FogClearanceTests` (thickness along a ray against the integral), `FogRenderTests` (fog against a numeric
  reference, horizon, furnace, halo), `FogUndoTests`, `DecoupledBackdropTests` (one-sided backdrop
  blending, Mood/Solo interaction, GPU sky vs. backdrop decoupling, fog into backdrop, linear
  emissive scaling and mute at 0), `LightHandlingTests` (Solo turns fog off),
  `FurnaceTests` (white world stays white), `LightColoursTests` (Warm / Neutral / Cool); the gallery
  and reference pictures cover the default sky and halo.

## Known limits

- No light shafts: bounce and shadow rays ignore the fog. True fog would be volume path tracing,
  slow and noisy (parked in [ideas.md](../ideas.md)).
- Extra lights have no halo and don't show in the sky.
- The glow (Camera tab, Glow section; [controls.md](../controls.md#camera-tab)) is not fogged.

Not verified:

- Bounces: no test checks what a given count looks like; the gallery pictures fix the default (3).
- Hug ground with the camera inside the mist was not looked at on screen.

## Decisions

- **Warm / Neutral / Cool are buttons, not a saved setting.** They write the sun's color and the two
  sky colors (`Lighting.Colours`), so there is nothing extra to save or blend. Warm is the
  reference shader's light; Neutral keeps the hue of blues and greens; Cool was chosen with the
  default gradient from a sheet of six whole looks (steps 13a, 17b).
- **A light field missing from a file means the Warm colors** (`Lighting.forOlderFiles`), not
  today's default: those files were saved under the reference's warm light and must open as they
  looked (step 13a).
- **Brightness comes from exposure, not a brighter sun.** The default view is mostly in shade, lit
  by the sky and by bounces, so raising the sun barely lit it; exposure did
  ([Lens and post](lens-and-post.md)) (step 13a).
- **No horizon setting.** The fog takes the sky's color in each direction, so the far ground
  becomes the sky just above the horizon and the line goes by itself (step 25a).
- **Fog is part of `Lighting`, not a scene part of its own.** Undo, the mixer's B and timeline keys
  already carry the light, so it needed no new wiring (step 25a).
- **Default fog distance 40, not 15.** At 15 the default scene (camera about 6 away) was washed
  out on screen; at 40 the shape is barely veiled and the horizon still melts (step 25a).
- **The fog's amount is saved,** like the ground's: Keep Mix part-way through a blend keeps a
  half-thinned fog, and Show fog makes it whole (step 25a).
- **The halo's defaults reproduce the old fixed halo exactly.** Halo size is stored as the angle of
  half brightness and turned into the power of the cosine (`haloPower`); the default,
  acos(0.5^(1/24)), gives power 24, so no gallery or reference picture changed (step 25a).
- **Exponents in `fogClearance()` are capped at 60.** Metal's fast maths may assume there are no
  infinities, and past e⁻⁶⁰ nothing shows anyway (step 25a).
- **The denoiser's albedo guide is fogged the same way** (blended towards the fog's color by the
  clearance), so the guide matches the picture it cleans (step 25a).
- **Separate backdrop defaults to pure black and blends from the sky end's visible sky on a
  one-sided mix** (step 65a). Defaulting `backgroundBrightness = 0` and `[0, 0, 0]` colors makes
  ticking **Separate backdrop** drop any lit scene straight onto a pure-black studio backdrop while
  keeping its sky illumination; blending a coupled end against a decoupled end interpolates from the
  coupled end's sky color and brightness into the backdrop so neither end pops and Swap A/B stays
  symmetric.
- **Emissive multiplier lives on `Lighting` (Light → Sky) rather than `Material`** (step 65a). It
  balances self-emission alongside sun, extra lights, and sky fill in one place, scales every
  emissive source uniformly (per-color, Emission driver, and Cut Face), and lets Solo mute surface
  emission cleanly.
