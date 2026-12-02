# Step 25b — Glow

The second half of step 25: an artistic glow round the shape's edges, a post setting.

## What was built

- `Model/Glow.swift`, inside the post settings as `Post.glow`: `isShown` (off by default),
  `strength` (0–10, default 0.15), `size` (a share of the shape's bounding-ball radius,
  0.1–5 %, default 2 %), `colour` (default warm orange [1, 0.62, 0.32]). Older files: no glow.
- Renderer: the camera ray's march adds up the glow (`glowAlong` in `Shaders/Marcher.h`, formula in
  `docs/math.md`, "Post") and `accumulate` sums it in the accumulation's alpha channel (unused
  before), so no new texture. `FrameUniforms.glowSize` (0 = not gathered); shaded view only;
  stops at the ground (`groundSeen`).
- Present pass: `PresentUniforms.glowLight` (strength × colour) × the pixel's average glow, added
  to the light after exposure, before vignette and the tone curve. Final renders, EXR and video
  get it through the same pass.
- `Post.forSamples`: what of the post settings the window's restart check sees: only whether the
  glow is gathered and its size. Strength and colour re-present like the rest of post.
- Camera tab: a **Glow** section under Post (`UI/Inspector+Glow.swift`): Show glow, Strength,
  Size (%), Color. Its Reset keeps whether it shows; Reset Post now keeps the glow.
- Blends (timeline keys): strength and colour straight, size on a log scale; a glow on one key only
  fades its strength in. The mixer leaves post alone (as before), so it doesn't carry glow.

## Decisions and why

- **Glow along the ray, not closest approach** (owner chose from an option sheet of both).
  Closest approach coats the whole shape in one flat colour (a ray that hits came within 0);
  along-the-ray lights edges, rims and crevice mouths and leaves faces seen head-on alone.
  The cost: Size (and showing the glow) restart the picture, since the samples gather at that
  size. Strength and colour don't.
- **Size relative to the shape** (owner): in world units, 0.03 glowed on the default scene and
  barely showed on Megastructure (a much bigger shape). As a share of the bounding radius one
  setting looks alike on every preset (sheet: default, dark sky, Megastructure, Cathedral,
  Sierpinski Tetrahedron, Coral, Box Dust).
- **Gaussian falloff**: with e^(−d/size) the first sheet showed the bounding ball's edge as a hard
  circle at large sizes; with e^(−(d/size)²) none shows up to the 5 % maximum.
- **After exposure**: the glow keeps its strength when exposure changes.
- **Default 2 %, strength 0.15**: 1 % barely showed on the light default sky.
- **No function constant**: glow on costs nothing measurable (1600×1000, 64 samples, best of 5:
  default 8.79 → 8.71 ms per sample, Megastructure 6.22 → 6.23). Still 126 pipelines.

## Tests

- `GlowModelTests`: older files, clamping, save and load, blends, `forSamples` (only size and
  showing reach the samples; strength 0 gathers nothing), present uniforms.
- `GlowRenderTests` (box in the dark): the light gathered is identical with glow on and off and
  alpha is 0 when off; glow is ~0 in the far corner, brightest along the outline, under ⅕ of that on
  the face seen head-on; a bigger size glows over more pixels; no glow through a ground above the
  box; debug views gather none; present adds exactly the glow's colour (red alone in the dark),
  strength 0 matches no glow.
- `SharedTypesTests`: the new layouts (FrameUniforms 48 bytes, PresentUniforms 128). Gallery
  unchanged (glow off).
- On screen (computer use): Camera tab → Show glow: the default shape's edges glow orange; Strength
  0.15 → 0.6 while refining kept counting (183 → 195 samples); Size 2 → 4 % restarted (0 / 256).
  The color picker wasn't tried (a popover).
- `GlowSheets` (opt-in) renders the size sheet again (`docs/howto.md`).

## Known limits

- Strength from 0 to above restarts once (at 0 nothing is gathered).
- While moving, the denoised picture gets the raw one-sample glow, which may shimmer a little.
- Fog doesn't veil the glow; a far shape lost in fog still glows.
- During a blend that dissolves a ground in, the glow is cut by the ground only from half way.
- The denoiser now gets the glow sum in its input's alpha (always 1 before); its alpha output is
  never read.

## What to try in the app

Camera tab → Glow → Show glow. Try Strength 0.3–1, Size 0.5–5 %, a cyan or white color, and a
dark sky (Light tab → Sky brightness 0.05). Megastructure and Cathedral glow along every ledge.
