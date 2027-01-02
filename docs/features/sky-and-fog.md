# Sky and fog

## What it does

The **sky** surrounds the scene: a fade from a horizon color to a zenith color overhead. It is a
light in its own right (soft light from every direction, filling the shadows) and, by default, the
background of the picture. Below the horizon the sky can be taken to a **Below** color of its own,
so less light comes from underneath and a floating shape's underside falls into shadow. With the **Backdrop** section switched on, camera rays and fog see an independent
backdrop color and brightness while bounced light and reflections still use the sky above — so a
pure-black or tinted studio backdrop can sit behind a brightly sky-lit specimen. That backdrop is
a fade from below to above, like the sky, or **Radial**: a soft pool of light behind the shape. Around the sun the
sky has a **halo**, a glow you see when looking towards the sun. **Fog** makes far things fade into
the visible background's color, so an endless ground melts into the horizon, and optional
volumetric **Light shafts** scatter direct sunlight and extra lights through the mist so crevices,
arches, and backlit silhouettes cast real 3D god rays. **Emissive multiplier**
scales all glowing surfaces together from one master control.

| Cool (the default) | Warm |
|---|---|
| ![The default scene under the Cool sky](../images/feature-lights-sun.jpg) | ![The same scene under the Warm sky](../images/feature-sky-warm.jpg) |

| Ground, no fog: a hard horizon line | Fog on (distance 40): the horizon melts |
|---|---|
| ![A ground seen from a low camera without fog](../images/feature-fog-off.jpg) | ![The same view with fog](../images/feature-fog-on.jpg) |

| Seen from below, Below amount 0 | Below amount 1, Below black |
|---|---|
| ![The default shape from below, lit from all round](../images/feature-sky-below-off.jpg) | ![The same with no light from under the horizon](../images/feature-sky-below-on.jpg) |

The two Below pictures lower the camera (pitch −20°) and use a plain gray separate backdrop, so
only the light on the shape changes.

| A radial backdrop: Center warm gray, Edge near black, Pool size 0.35 |
|---|
| ![The default shape in front of a pool of light on a dark backdrop](../images/feature-backdrop-pool.jpg) |

Both fog pictures show the ground on and the camera lowered (pitch 8°, distance 14), so the horizon
is in view.

| Fog view, sun low ahead, default halo | Halo 6, Halo size 35° |
|---|---|
| ![The foggy view backlit by a low sun](../images/feature-sky-halo-default.jpg) | ![The same with a strong, wide halo](../images/feature-sky-halo-big.jpg) |

The halo pictures add a low sun ahead of the camera and to the right (Follows camera, azimuth 160°,
elevation 6°): the fog glows brightest on the sun's side. In the default view the sun is far off to
the side, outside the picture, so the halo doesn't show.

## How to use it

Inspector → Light tab for the **Mood**, **Sky Light** and **Global** sections, World tab for **Backdrop** and **Fog**. Every row: [controls.md, Light tab](../controls.md#light-tab) and [World tab](../controls.md#world-tab).

- **Mood** section: **Warm / Neutral / Cool** set the sun's color and both sky colors together
  (one undo step); the four moods above them are on the [Lights](lights.md) page.
- **Sky Light** section: **Brightness**, the **Horizon** and **Zenith** colors, **Halo**
  (strength; 0 is off) and **Halo size** (dimmed while Halo is 0; degrees from the sun
  where it is half as bright). **Below amount** (0–1, default 0) takes the sky under the
  horizon to the **Below** color (black by default; dimmed while the amount is 0): at 1 the
  sky is all Below from about 6° under the horizon, and at 0 it is as it always was, the
  Horizon color all the way down. Black gives an underside in shadow; a dim tint reads as
  light bounced off a floor. The sky above the horizon doesn't change, and where the sky is
  the backdrop the Below color shows in the picture too. Its Reset puts those back; the sun's color (set by Warm /
  Neutral / Cool too) is the Lights section's Reset.
  The sky's **On** box is on its row of the Light Stack ([Lights](lights.md)): off is this
  Brightness at 0, with the number kept, and the collapsed heading reads `Off`. Sky Light's
  Reset switches the sky back on; Global's does the same for **Emissive**, whose collapsed
  heading reads `Emissive off`.
- **Global** section: **Bounces** (1–8: how many surfaces a light path may touch; 1 is direct
  light only, each step up adds one more bounce off other surfaces; more fills crevices, and
  costs time; a mirror bounce off a shiny [ground](ground.md) isn't counted) and **Emissive
  multiplier** (curved bar 0–8, typed 0–20, default 1: scales all per-color, Emission driver,
  and Cut Face emission together; 0 mutes all surface emission).
- **Backdrop** section (World): the switch in its heading (off by default) gives the visible
  background a **Brightness** and **Horizon** and **Zenith** colors of its own, independent of
  the sky's light. **Match Sky** copies the sky's brightness and two colors into the backdrop,
  a starting point to darken or tint, and makes a Radial backdrop Vertical, as the sky is; the backdrop stays separate, so a later change to the
  sky doesn't move it. **Shape** is **Vertical** (the fade from Horizon below to Zenith
  above) or **Radial**: a soft pool of the **Center** color behind the shape, falling off to
  the **Edge** color (the same two colors under other names), with **Pool size** (default
  0.35; bar 0.1–2, typed 0.05–4): how far from its middle the pool is half way to the Edge
  color, as a share of the picture's height. The pool keeps that size in the frame at any
  zoom or lens, and stays behind the shape wherever the shape is in the picture. A lighting mood switches a separate backdrop off (a notice on the
  picture says so) unless **Keep when applying a Mood** is ticked: the checkbox shows with the
  backdrop on or off, and the choice is remembered by the app, not saved in the scene. **Edit Sky Light →** opens Light → Sky Light. Its Reset
  puts the brightness, the colors, the shape and the pool's size back and leaves the switch.
- **Fog** section (World): inline header switch to show or hide fog, **Distance** (how far away a surface is half hidden, at the ground's height when Hug ground is above 0; default 40,
  0.01–1000, on a tile without a bar: a drag changes it by 1 % a point and an arrow key by 5 %, Option a tenth of that, so a close-up's 0.05 is set as easily as a landscape's 500), **Hug ground** (0: even everywhere; higher: thick at the ground's height,
  thinning above it and thicker still below, a low mist), **Light shafts** (0–1, default 0: volumetric single-scattering strength from the sun and extra lights through the fog), and **Directionality** (dimmed while Light shafts is 0; `−0.8…0.95`, default 0.6: Henyey–Greenstein phase asymmetry; higher values concentrate forward-scattered god rays toward the camera, 0 gives even isotropic mist, negative back-scatters). Hug ground measures from the ground's height even while the
  ground is hidden. Its Reset keeps whether fog shows, resets Distance, Hug ground, Light shafts and Directionality, and makes a fog left half-thinned by a blend whole.

Sky, halo and fog are part of the light, so they are saved, undone, carried by the mixer's B and
blended by the timeline: Below amount straight (its color is the end's that uses it), a pool
growing out of a backdrop without one at its own size, fog distance on a log scale, Hug ground, Light shafts and the halo straight
(Directionality keeps the active side when only one end has Light shafts, and the halo's
strength and size keep the lit end's when the sun is off at one end), and a fog on one
end only thins in.

## How it works

**The sky** in a direction is a blend from the horizon color (looking about 56° down or more) to the
zenith color (about 56° up or more), halfway at the horizon itself. Rays that bounce off the shape and escape
pick up the sky's light; that is what lights the shadows. When the separate backdrop is on
(`LightingUniforms.separateBackground != 0`), camera rays that miss the shape and ground — and
camera-ray fog — sample `backgroundHorizon` / `backgroundZenith` instead, while every bounced ray
still samples `skyHorizon` / `skyZenith`. The denoiser's albedo guide for missed pixels uses the
same visible backdrop.

**The Below color** is mixed in after that fade, for directions under the horizon only: by
Below amount × a smooth step that is 0 at the horizon and 1 once the direction's height is
−0.1 (about 6° down; `SkyBelowFade` in `PathTracer.h`). It is part of the sky, so bounced rays
see it (that is what darkens the underside) and so does the camera where the sky is the
backdrop; a separate backdrop doesn't take it. At amount 0 those lines don't run.

**A radial backdrop** replaces the fade's up-and-down weight with a pool's: 1 at the pool's
middle, which is the direction from the camera through the shape's placed middle (Transform's
Position; straight ahead for a camera standing in it), falling as 2^−(r / size)², where r is the
tangent of the angle from that middle and size is Pool size × the picture's height in the same
terms (2 × tan of half the field of view). So a pool in the middle of the picture is round, half way to its edge at Pool
size, and the same in the frame at any field of view; one well off the middle is stretched a
little, as anything round is towards the edge of a wide view (about a tenth at 17° off; worked out, not measured). The weight picks between the backdrop's
two colors as the fade's did. `backgroundRadial` is 0 or 1 from the inspector; a blend between
the two shapes passes through the values between, which mix the two weights.

**Emissive multiplier** scales all emitted surface radiance in `radiance()` (`emission *
lighting.emissiveMultiplier`), skipped when `hasEmission == 0` and bit-identical at `1.0`. Solo
([Lights](lights.md)) zeros `skyBrightness`, `backgroundBrightness`, and `emissiveMultiplier` and
turns fog off (which would otherwise turn black against a darkened sky) so only the soloed light
shows.

**The halo** is added only to rays straight from the camera: 0.08 × the sun's light × Halo ×
cos(angle to the sun)^power (0.08 is the reference shader's), where the power is worked out from Halo size. Rays that bounce don't see
it: the sun's light already arrives through its shadow rays ([Lights](lights.md)), and seeing it again
in the sky would count it twice. The default (strength 1, size about 13.7°) is exactly the cos²⁴ glow
of the reference shader, so older scenes kept their look.

**Fog** starts as picture fog: where the camera ray first meets a surface `t` away, the share of
that surface still showing (the clearance) is worked out exactly from the fog's optical depth along
the ray, and the rest is replaced by the visible background's color in the ray's direction, halo
included. Everything bouncing off that surface is dimmed by the same share. When **Light shafts**
is 0 (the default), bounce and shadow rays pass clear and existing fog renders keep every bit.

When **Light shafts** (`fog.scatter`) is above 0, `volumetricFogLight()` in `PathTracer.h` adds
unbiased single-scattering along the camera ray—on both surface hits (`[0, t]`) and sky misses
(capped at `min(max(8 / density, 100), 2000)` world units so shafts stream past fractal silhouettes
into empty sky or a pure-black decoupled backdrop):

- `sampleFogDistance()` (`Fog.h`) importance-samples one stratified scatter point along the ray
  using a dedicated Owen-scrambled Sobol dimension (`DimFogDistance` in `Random.h`) by inverting
  `fogOpticalDepth()` in closed form for both uniform and height fog. Because the PDF is
  proportional to `σ(t) · exp(−τ(t))`, density and transmittance cancel analytically to the
  bounded weight `scatter · (1 − T(tMax))`.
- From that scatter point, `volumetricFogLight()` draws per-light samples (`DimFogLight0` in
  `Random.h`) and traces a shadow ray (`reachesSky()` / `shadowUnoccluded()`) to the sun and
  every active extra light (directional, local sphere/point bulb, and headlight, each placed
  by `extraLightReach()` as at a surface: [Lights](lights.md); local and
  headlight power attenuated by `fogClearance()` along the shadow segment), weighted by the
  Henyey–Greenstein phase function (`henyeyGreenstein()`).
- Density is ln 2 / Distance, so a surface at that distance is half hidden.
- With Hug ground, the fog is thickest at the ground's height and thins exponentially above it. The
  thickness along a ray then has a closed form (Inigo Quilez, "Better fog"), so it costs one formula
  per pixel, no marching. It is worked out from the ray's lower end, so it holds at any camera height
  (`FogClearanceTests`).
- Because the picture fog takes the visible background's own color in each direction, the far ground
  melts into the horizon (or decoupled backdrop) without a separate horizon setting. Looking towards
  the sun, the haze glows. And a white world stays white (the furnace test below).
- The sky itself is never dimmed by picture fog: mixing it with its own color would change nothing.

Path tracing, bounces and the sun's shadow rays: [math.md, "Path tracing, briefly"](../math.md#path-tracing-briefly).

## Files

- Model: `Foldscape/Model/Lighting.swift` (sky colors, brightness, halo, bounces, the Warm / Neutral /
  Cool sets), `Fog.swift` (distance, hug, density, scatter, anisotropy); blending in `Blend.swift`.
- Renderer: `LightingUniforms+Lighting.swift` (the fog's height is the ground's).
- Shaders: `sky()`, `volumetricFogLight()` and the fog step in `radiance()` in `Foldscape/Shaders/PathTracer.h`;
  `fogOpticalDepth()`, `fogClearance()`, `henyeyGreenstein()`, and `sampleFogDistance()` in `Fog.h`.
- Interface: `Foldscape/UI/Inspector+Sky.swift` (Sky Light), `Inspector+Backdrop.swift`, `Inspector+GlobalLight.swift`, `Inspector+Mood.swift`, `Inspector+Fog.swift`, `AppState+Fog.swift`.
- Tests: `FogModelTests` (defaults, clamping, blends), `FogClearanceTests` (thickness along a ray against the integral and `sampleFogDistance()` optical-depth inversion), `FogRenderTests` (fog against a numeric
  reference, horizon, furnace, halo, volumetric sun shafts/shadows/anisotropy, and local/headlight scattering), `FogUndoTests`, `DecoupledBackdropTests` (one-sided backdrop
  blending, Mood/Solo interaction, GPU sky vs. backdrop decoupling, fog into backdrop, linear
  emissive scaling and mute at 0), `LightingMoodTests` (a mood keeps or relinks a separate backdrop; Match Sky), `LightHandlingTests` (Solo turns fog off),
  `SkyBelowAndBackdropPoolTests` (the Below color's and the pool's blends, a mood and Match Sky; on
  the GPU, the sky darkened under the horizon only and the pool behind the shape, half way to its edge at its size),
  `FurnaceTests` (white world stays white), `LightColoursTests` (Warm / Neutral / Cool); the gallery
  and reference pictures cover the default sky and halo.

## Known limits

- Volumetric fog is single-scattering on camera rays only: bounce rays, surface shadow rays, and
  fog shadow rays to distant directional lights (the sun and directional extra lights) are not
  attenuated by the fog, and there is no multi-bounce volume scattering.
- A separate backdrop has no Below color: Match Sky copies the sky's Horizon and Zenith only,
  and a blend between an end whose backdrop is the sky with a Below color showing and an end
  with a separate backdrop jumps by that color at the sky's end.
- The pool is centered on the shape's placed middle, not on what is in view: framed close on
  one corner of a large shape, its middle can be outside the picture. It has one falloff; its
  softness is not a setting.
- The sun's ball in the Light tab ([Lights](lights.md)) doesn't show the Below color.
- Extra lights have no sky halo and don't show as discs in the sky, though they do scatter in
  volumetric fog when Light shafts is above 0.

Not verified:

- Below amount and Pool size were set as numbers through the control channel; a real drag on
  their bars, and Undo from the menu after them, were not tried in the app.

- Bounces: no test checks what a given count looks like; the gallery pictures fix the default (3).
- Hug ground with the camera inside the mist was not looked at on screen.

## Decisions

- **Warm / Neutral / Cool are buttons, not a saved setting.** They write the sun's color and the two
  sky colors (`Lighting.Colours`), so there is nothing extra to save or blend. Warm is the
  reference shader's light; Neutral keeps the hue of blues and greens; Cool was chosen with the
  default gradient from a sheet of six whole looks (steps 13a, 17b).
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
  switching **Backdrop** on drop any lit scene straight onto a pure-black studio backdrop while
  keeping its sky illumination; blending a coupled end against a decoupled end interpolates from the
  coupled end's sky color and brightness into the backdrop so neither end pops and Swap A/B stays
  symmetric.
- **Match Sky copies; it doesn't relink** (step 71-2; recommended, owner OK'd, 2026-12-27).
  Switching Backdrop off already makes the backdrop the sky, so a button doing the same would
  be a second switch. `Lighting.withBackdropMatchingSky()` writes the sky's brightness and
  colors into the backdrop's three values and leaves it separate, one undo step.
- **Whether a mood keeps a separate backdrop is the app's choice, not the scene's** (step
  71-2; recommended, owner OK'd, 2026-12-27): `WorkspaceState.keepsBackdropWithMood`, off at
  first, remembered across launches like Colors Only. A saved setting would have needed a
  key, a track, a blend rule and every built-in preset rewritten for something that only says
  how a button behaves. Off, the mood relinks the backdrop as before and now shows a notice,
  since the switch it turned off is on another tab. Rejected: never touching a backdrop that
  is on, which leaves no way to get a mood's whole look in one click.
- **The sky's Below color is an amount and a color, not a switch** (step 85; recommended,
  owner OK'd, 2027-01-01). At amount 0 the shader's old lines run alone, so every earlier
  picture keeps every bit, and a blend fades the amount instead of popping a switch. The fade
  under the horizon is short (`SkyBelowFade` 0.1, about 6°), chosen by the owner on sheets
  against 0.35 and 0.8: with a long fade the light from just under the horizon still arrives
  and even amount 1 is faint, and a weaker shadow is what a lower amount is for. The sky above
  the horizon is left alone, so switching it on never changes the light from above. A mood
  sets the amount to 0 and is not matched while it is above 0: a mood is the sky's whole look.
- **A radial backdrop reuses the backdrop's two colors, and its pool is behind the shape**
  (step 85; the pool's place: owner, 2027-01-01, over the picture's middle; the rest
  recommended, owner OK'd). Zenith is the pool's Center and Horizon its Edge, under those
  names in the inspector: two new saved settings (`backgroundRadial`, `backgroundRadialSize`)
  instead of four, and a fade and a pool blend into each other. The pool follows the shape's
  placed middle, so a shape composed off-center keeps it behind it, as a subject in a studio
  does. Its size is a share of the picture's height (default 0.35, chosen by the owner on a
  sheet), not an angle, so a change of lens or zoom doesn't resize it in the frame. One
  Gaussian falloff; a softness setting waits for someone to miss it.
- **Emissive multiplier lives on `Lighting` (Light → Global) rather than `Material`** (step 65a). It
  balances self-emission alongside sun, extra lights, and sky fill in one place, scales every
  emissive source uniformly (per-color, Emission driver, and Cut Face), and lets Solo mute surface
  emission cleanly.
- **Volumetric light shafts are gated by `Fog.scatter` (default 0) and use single-sample closed-form
  optical-depth importance sampling** (step 67a). Gating behind `scatter > 0` keeps all existing
  picture-fog renders bit-identical with no new function constant and blends smoothly on the
  Mixer/Timeline (`anisotropy` uses `Blend.activeSide` so an off end doesn't drift directionality).
  Sampling one scatter point per camera ray from dedicated Sobol dimensions after the bounce slots
  avoids raymarch banding and keeps 1-light scenes to one extra shadow ray per sample.
