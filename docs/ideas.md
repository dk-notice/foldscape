# Parked ideas

One line each, with the step it relates to. Not part of the plan until promoted into `plan.md`.

- Step-count "fake AO" as a cheap preview effect → step 1 debug view, step 5 preview.
- Randomize and Mutate buttons for exploration, within sensible parameter ranges → after step 4.
- Adaptive sampling: more samples where pixels are still noisy → after step 5.
- Fresnel / "wet" glossy coat over the matte base → after step 7.
- Sun and sky colour controls with the step 7 `ColourSwatch` (they're only editable in saved files) → after step 7.
- Soft fold-colour edges (blend the top two planes near a tie) if the hard patch edges ever look harsh → after step 7.
- Spectral chromatic aberration (Kaleo-style) instead of the simple RGB version → after step 9.
- Curve editor with draggable points per channel (Photoshop-style) instead of / beside lift, gamma, gain → after step 9.
- **Quick look lighting mode** (owner asked, 2026-11-29): a non-path-traced shaded view for fast exploring, like
  the reference shader's preview lighting before step 5 (soft shadows + ambient occlusion, one sample, no
  denoiser). Today's nearest: Bounces 1, Samples 16, or the Normals view. Only if exploring feels slow; measure
  against Bounces 1 first. A plain uniform beside the debug views, not a function constant → any step, if needed.
- **Revisit MetalFX for camera moves** (owner asked, 2026-11-29) → after step 10. The preview already renders ½ size and the
  MetalFX denoiser enlarges it 2×. To try, measured against today's preview: render ⅓ or ¼ size while moving (MetalFX
  allows up to 3×; measure the step-6 enlargement's quality limit first); MetalFX frame interpolation
  (`MTLFXFrameInterpolator`, macOS 26) to draw an in-between frame from two rendered ones and the motion guide, doubling the
  frame rate while orbiting; a resolution that adapts to keep a target frame rate. Not for final renders: they'd lose detail.
- Mandelbox and pseudo-Kleinian formula families (porous, sponge-like look) → after step 5.
- 4D KIFS: fold in 4D (hyperoctahedral symmetry), render a 3D slice, animate the slice → after step 12.
- Motion blur → with step 12.
- Fly camera mode (WASD + mouse-look), speed scaled by the distance estimate so it slows near surfaces → after step 4.
- Deep-zoom precision: send the GPU positions relative to the camera (or split doubles) once `float` runs out → after step 4.
- **Folded megastructure** (Shadertoy M3SGWK, saved as `reference/shadertoy/folded_megastructure_*.glsl`;
  owner wants all of it, 2026-11-28). Fold space around a hand-modelled object instead of shrinking it.
  Base shapes, scale 1 and growing rotation are now **step 11b** (`plan.md`); the rest stays here:
  - **Shape editor** (owner asked, 2026-11-29): build the base shape from several parts instead of picking one.
    A list of parts (box, bevelled box, sphere, cylinder, capsule, ring, cone, octahedron, prisms, slab), each
    with size, position and rotation, combined by join, cut, intersect or smooth blend; shell (hollow with a
    wall thickness) and rounding on any part; a material per part. Saved in the scene, undoable. Shader side: a
    fixed maximum part count read from uniforms (a loop, not a function constant, unless measured otherwise);
    the bounding radius from the parts' extents. Reference: Inigo Quilez's 3D distance functions and operators
    → after step 11b.
  - Endless repetition (`mod` on x/z): conflicts with the bounding ball, needs a different ray limit → after step 4.
  - Textures that follow the folds (triplanar on folded coordinates, a 2D pattern as colour/bump) → step 7.
  - Per-part materials (each base-shape part gets its own material) → with the shape editor.
  - Fly-through path with a tunnel carved along it so the camera never hits geometry → with the fly camera idea / step 13.
  - Fold parameters that glide between saved keyframes → step 12 (mixer) and 13 (video).
  - Orange horizon sky with a glowing halo, distance fog → sky settings (not post: fog needs depth, the sky is in the path tracer).
- Notes for **step 11a** (symmetry picker, now in `plan.md`): vertex / edge / face places the centre (cube vs
  octahedron vs truncated "football"). Octahedral numbers in the Jos Leys article (`docs/references.md`);
  icosahedral needs φ, derive them. Repeating the planes within an iteration (the article's footnote): one pass
  is enough for 90°/45° planes, maybe not for icosahedral 36° ones; workaround today is listing the 3 planes
  twice; test before building. Gallery presets: Sierpinski octahedron (s = 2), fractal dodecahedron
  (s ≈ 2.75), Sierpinski icosahedron, his conditional-z Menger, a rotated "strange object".
- Mandelbulb formula family (power q, default 8; optional Julia mode with a fixed c). Own settings panel; only
  `distanceEstimate()` changes. Slower per step, less exact distance estimate → after step 5, with Mandelbox.
- Hybrid formulas: alternate KIFS and Mandelbulb (or Mandelbox) iterations, as Mandelbulber does → after a second formula family exists.
- Orbit around a clicked point: a separate control (a modifier + double-click, or a menu item) that moves the orbit
  target to the surface under the cursor. Kept off plain double-click so a focus click never moves the camera → after step 8.
- Bokeh shapes: polygonal aperture (blade count, rotation) instead of a perfect disc, maybe cat's-eye toward the edges → after step 8.
- Focus aid: a debug view or overlay that tints the plane of sharp focus, for setting focus by slider → after step 8.
- Guide images averaged over many lens samples (they're one lens sample today), if wide-aperture grain in the
  denoised still ever bothers → after step 8.
