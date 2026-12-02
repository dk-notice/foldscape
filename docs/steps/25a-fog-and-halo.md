# Step 25a — Fog and sun halo

The first half of step 25 (split with the owner 2026-12-01: 25b is glow; the mirror or water
ground moved to step 27). Distance fog that makes an endless ground melt into the sky at the
horizon, and the sun's halo as two settings.

## What was built

- `Model/Fog.swift`, inside the light as `Lighting.fog`: `isShown` (off by default), `distance`
  (world units at which a surface is half hidden, 0.1–1000, default 40), `hug` (how fast it thins
  above the ground, 0–10, default 0 = even), and a hidden `amount` (as `Ground.amount`: below 1 only
  while a blend thins a one-ended fog in). `density` = ln 2 / distance × amount. Older files: no fog.
- `Lighting.haloStrength` (× the reference's 0.08, 0–20, default 1) and `Lighting.haloSize` (degrees
  from the sun where the halo is half as bright, 1–60, default acos(0.5^(1/24)) ≈ 13.7°, which is
  exactly the old cos^24 halo). `haloPower` turns the size into the power of cos θ.
- GPU: `FogUniforms` (density, falloff, height) and `haloStrength`, `haloPower` at the end of
  `LightingUniforms` (stride 272 → 304). The fog's height is `scene.ground.height`, set in
  `Renderer.encodeSample`.
- `Shaders/Fog.h`, `fogClearance()`: how much of a surface `t` along a camera ray shows through,
  the closed-form integral of an exponential height fog (Inigo Quilez, "Better fog"); even fog is the
  falloff-0 case. Exponents are capped at 60 so fast maths never meets an infinity.
- `PathTracer.h`: at the camera ray's first surface, `light += (1 − clearance) × sky(direction, halo)`
  and `throughput *= clearance`, so the fog hides the surface and everything bouncing off it. The
  denoiser's albedo guide blends towards the fog colour the same way. `sky()` takes the halo's
  strength and power from the uniforms.
- Light tab: a **Fog** section between Sky and Ground (`UI/Inspector+Fog.swift`): Show fog, Distance
  (log slider 1–200), Hug ground (0–4). Reset keeps whether it shows. **Halo** and **Halo size** rows in
  the Sky section; Reset Sky resets them too. `AppState.setFogShown` (`UI/AppState+Fog.swift`) makes a
  half-thinned fog whole again, as Show ground does.
- Solo (step 23b) turns the fog off: the fog takes the sky's colour, and Solo darkens the sky.

## Decisions and why

- **No horizon setting.** With the fog coloured like the sky in each direction, the far ground
  becomes exactly the sky just above the horizon, so the hard line disappears by itself.
- **Fog colour = the sky, halo included,** so looking towards the sun the haze glows (the "orange
  horizon with a halo" idea), and a white world stays white (furnace test).
- **Picture fog, camera rays only.** Bounce and shadow rays pass clear: no light shafts, sunlight not
  dimmed. True fog is volume path tracing, slow and noisy: parked as "Light shafts" in `docs/ideas.md`.
- **The sky itself is never fogged:** mixing the sky with its own colour would change nothing.
- **Part of `Lighting`, not a new scene part:** undo, the mixer's B and timeline keys already carry
  the light, so no new wiring. Blends: distance on a log scale, hug straight, a one-ended fog thins in.
- **Hug ground measures from the ground's height, even when the ground is hidden** (default −1).
  The help text says so.
- **Default distance 40**, not the planned 15: on screen 15 washed the default scene out (camera ~6
  away). At 40 the shape is barely veiled and the horizon still melts.
- **Halo defaults reproduce the old halo**, so the gallery's reference images stayed unchanged.

## Tests

- `FogModelTests`: older files (no fog, halo power 24), clamping on load, density, blends (log
  distance, one-ended fog thins in, halo straight), uniforms.
- `FogRenderTests`: a ground point through fog matches its clear value × clearance + white sky ×
  (1 − clearance), with clearance integrated numerically on the CPU, for even fog and hug 0.3 (within
  0.02); a level view of an endless ground under a white-to-grey sky: without fog the sky just above
  the horizon is > 0.2 brighter than the ground just below, with fog within 0.05, and sky pixels are
  unchanged; furnace with fog (min ≥ 0.999, max ≤ 1.0001); halo strength 0 removes it, size 30° is
  > 5× brighter 30° from the sun.
- `FogUndoTests`: Show fog is one undo step; showing again makes a thinned fog whole.
- `LightHandlingTests`: Solo turns the fog off. `SharedTypesTests`: the new layout. Gallery unchanged.
- On screen (computer use): ground and fog on, camera level at distance 14: no horizon line, the
  shape hazed; fog off: a hard horizon line. Halo 6 at 35° with the sun just left of straight ahead:
  a big glow, the fog brightest on the sun's side.

## What to try in the app

Light tab → Ground → Show ground; Fog → Show fog. Camera tab → Pitch about 8, Distance 14: the
ground fades into the sky. Try Distance 10–200 and Hug ground 1–2 (a low mist; lift the camera
above it). Sky → Halo and Halo size, with the sun low in front (Follows camera, Azimuth ~165).
