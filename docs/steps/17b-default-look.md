# Step 17b — New default look

## What was built

- **Default shape and camera** are the Fractal Dodecahedron preset's: icosahedral planes, 5 fold
  passes, centre (1/φ, 0, φ), scale 2.75, 12 iterations, box 0.45, no post-twist; camera 5.6 away
  (Reset Camera frames it). It renders faster than the old box (about 9.8 ms against 16.4 per
  sample at 1600×1000 with Gradient).
- **Default coloring: Gradient**, a new set **Deep Pastels** (Pastels darker and more colourful: Oklab
  lightness × 0.72, chroma × 2.2), Repeat 1. Added to More sets.
- **Cool light**, a third button beside Warm and Neutral, and the default.
- **Exposure +1.2** (AgX).
- The fly-around demo clip (`docs/clips/`) now stores the old box shape, so its camera path still
  flies around something instead of through the dodecahedron.
- Signing switched to the owner's Apple Development certificate (separate commit), so macOS keeps
  the Documents permission across rebuilds.

## Key decisions

- **Chosen from sheets** (owner, 2026-11-30): six whole looks around Pastels; Pastels as written
  came out nearly white (light colours at +2 EV), so the candidates used deeper colours and less
  exposure. Owner picked D (Deep Pastels, cool light, +1.2).
- **The on-screen check found a bug:** Gradient colours changed with render size, so the small
  sheets didn't match the window. Fixed in its own session (`docs/steps/13b-gradient.md`, "Fix"),
  then Repeat re-picked from a new sheet: 1 (blue-violet faces, green rims, rose hollows).
  Lesson: judge looks from sheets only after checking one candidate in the window.
- **Older files:** a file without a shape takes the new one (owner accepted). A fractal section that
  has planes but no fold passes still reads 1 pass (pre-11a files). A partial section that lists
  planes but leaves out centre or scale mixes them with the new defaults; only hand-made or very
  old files do that, and the owner accepted older files changing.
- **Presets, the reference images and the old-file gallery pictures are unchanged.** Only the
  gallery's frozen fly-around copy changed (no shape in it): re-approved after showing the owner.
- **Tests worked out on the old default** (six planes, scale 2, camera 2.3) start from
  `Fractal.reference` / `OrbitCamera.reference` / `SceneModel.reference`
  (`FoldscapeTests/ReferenceShape.swift`); the rest compare with whatever the default is.
  `ReferenceImageTests`' fixed scene pins Planes coloring; the furnace scene turns the gradient off.

## Tests

- All existing tests pass with the new default; `SymmetryTests.planesAreNamedBySymmetry` and
  `foldPassesLoadAndClamp` (file with planes but no passes → 1; no planes → today's passes),
  `LightColoursTests` (Cool default), the gallery (fly-around copy re-approved).

## Try in the app

- It opens on the dodecahedron in Deep Pastels under a cool light.
- Look → Light → Colors: Warm, Neutral, Cool.
- Look → Material → More sets: Deep Pastels. Try Repeat 0.5 (calm lilac) and 2 (more pattern).
- Change things, then the Reset links (Material, Light, Post, Shape) and View → Reset Camera: back to
  the default look and framing.
- Presets: each looks as before.
