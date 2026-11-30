# Step 13a — Colour defaults (the pastel look fixed)

## What was built

- **Default colours written as screen colours** and converted to linear light (`Model/ScreenColour.swift`,
  moved out of `HSBColour` so the model can use it). Before, screen numbers sat in linear fields:
  terracotta (0.70, 0.25, 0.14) showed as salmon. Banding light and top are also a little darker
  (screen 0.82/0.70/0.54 and 0.80/0.77/0.71), so albedos land around 0.2–0.6.
- **Fold color 1** by default: plane colours keep the banding's light and dark but not its beige.
- **Light → Colors: Warm / Neutral** buttons set sun and sky colours in one undo step
  (`Lighting.Colours`). Neutral is the default; Warm is the reference's light. Not a saved setting,
  so nothing new to blend or decode.
- **Post default AgX at +2 EV** (was ACES at +0.14). The darker colours need the light: the default view is
  mostly in shade, lit by sky and bounces, and bounced light falls off as albedo^bounces.
- **Every built-in preset stores its whole look** (a test checks), so default changes never leak into
  them. Then the owner's retune: Box Dust, Carved Cube, Sandstone, Sierpinski Tetrahedron, Twisted
  Tetrahedron take the new defaults; Cathedral, Coral, Lichen keep their colours and exposure with
  neutral light and AgX; Megastructure and the rest unchanged.

## Key decisions

- **Chosen from renders** (owner, 2026-11-30): a sheet of four whole looks (Today, Recommended,
  Bolder, Softer) on the default scene, Coral and Megastructure; Recommended picked. Judging whole
  looks first, not one job at a time, because light, tone map and albedo interact.
- **Brightness through exposure, not the sun:** raising the sun barely lit the default view (it's in
  shade); exposure did, and the default view shows no sky to blow out.
- **Older files open unchanged:** a field missing from a file falls back to its pre-13a value
  (`Material/Lighting/Post.forOlderFiles`, also for a mixer B), not today's default. Without that a
  pre-step-9 file would open at AgX +2 EV with pale colours and blow out. Files the app saved since
  have every field, so they're unaffected either way.
- **Reference shader's colours are no longer the target** (`CLAUDE.md`); its shape and camera still are.
- **No shader change.** `surfaceColour()` and `DistanceEstimate.h` untouched; no new function constant
  or uniform. The Shaded reference image uses its own fixed scene (now with post pinned to ACES ×1.1),
  so it didn't change and wasn't re-approved. `PostTests` start from that same fixed post.
- A short plane-colour list (damaged or hand-edited file) is still topped up from the new defaults.

## Tests

- `HSBColourTests.defaultsShowAsWritten`, `LightColoursTests`, `SceneFileTests.presetsStoreTheirWholeLook`,
  older-file fallbacks in `SceneFileTests` and `MixerTests`.

## Try in the app

- The default scene: deeper terracotta, ochre, moss and slate; darker crevices.
- Look → Light → Warm, then Neutral; Edit → Undo takes each back in one step.
- Look → Post → Tone map: switch AgX ↔ ACES (by hand: the pop-up can't be driven in the background),
  and with HDR highlights on, check that sunlit edges glow without going neon.
- Presets → Carved Cube, Coral, Megastructure.
