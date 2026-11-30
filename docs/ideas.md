# Parked ideas

One line each, with what it relates to. Not part of the plan until promoted into `plan.md`.
Built ideas are deleted from here (their step note says what was built).

## Exploring

- Randomize and Mutate buttons, within sensible parameter ranges → pairs well with the step 12a mixer
  ("fill B with a variation of A").
- Mixer: more than two channels, or a separate weight per group (folds, base shape, colour, light) →
  if the A↔B crossfader leaves the owner wanting more.
- **Quick look lighting mode** (owner asked, 2026-11-29): a non-path-traced shaded view for fast exploring,
  like the reference shader's preview lighting (soft shadows + ambient occlusion, or the cheaper step-count
  "fake AO"; one sample, no denoiser). Today's nearest: Bounces 1, Samples 16, or the Normals view. Only if
  exploring feels slow; measure against Bounces 1 first. A plain uniform beside the debug views, not a
  function constant → any step, if needed.
- Morph slider in Base Shape: fine-tune or remove a morph that Keep Mix left (today only a note) → with
  the shape editor.
- Small rendered thumbnails in the Symmetry menu (the renderer can draw offscreen) → any time.
- Preset browser with small rendered thumbnails instead of the text menu, also for filling mixer B → any time (12c settled the layout).
- Autosave / crash recovery: a document app (`DocumentGroup`) would give it, but means one window per
  file. A plain timed save of the scene to Application Support, offered back after a crash → any time.

## Camera

- Fly camera mode (WASD + mouse-look), speed scaled by the distance estimate so it slows near surfaces
  → with step 12 camera animation, or any time.
- Fly-through path with a tunnel carved along it so the camera never hits geometry (the megastructure's
  fly-through) → with the fly camera / steps 12–13.
- Orbit around a clicked point: a separate control (a modifier + double-click, or a menu item) that moves
  the orbit target to the surface under the cursor. Kept off plain double-click so a focus click never
  moves the camera → any time.
- Deep-zoom precision: send the GPU positions relative to the camera (or split doubles) once `float` runs out → when needed.

## Rendering speed

- Adaptive sampling: more samples where pixels are still noisy → any time.
- **Revisit MetalFX for camera moves** (owner asked, 2026-11-29). The preview already renders ½ size and the
  MetalFX denoiser enlarges it 2×. To try, measured against today's preview: render ⅓ or ¼ size while moving (MetalFX
  allows up to 3×; measure the step-6 enlargement's quality limit first); MetalFX frame interpolation
  (`MTLFXFrameInterpolator`, macOS 26) to draw an in-between frame from two rendered ones and the motion guide, doubling the
  frame rate while orbiting; a resolution that adapts to keep a target frame rate. Not for final renders: they'd lose detail.
  → if step 12 playback feels slow.

## Look

- Fresnel / "wet" glossy coat over the matte base → materials pass.
- Soft fold-colour edges (blend the top two planes near a tie) if the hard patch edges ever look harsh → materials pass.
- Textures that follow the folds (triplanar on folded coordinates, a 2D pattern as colour/bump) → materials pass.
- A football with dark pentagons (colour by which face a point lands on, not by fold plane) → materials pass.
- Orange horizon sky with a glowing halo, distance fog → sky settings (not post: fog needs depth, the sky
  is in the path tracer).
- Spectral chromatic aberration (Kaleo-style) instead of the simple RGB version → post.
- Curve editor with draggable points per channel (Photoshop-style) instead of / beside lift, gamma, gain → post.
- Bokeh shapes: polygonal aperture (blade count, rotation) instead of a perfect disc, maybe cat's-eye toward the edges → lens.
- Focus aid: a debug view or overlay that tints the plane of sharp focus, for setting focus by slider → lens.
- Guide images averaged over many lens samples (they're one lens sample today), if wide-aperture grain in
  the denoised still ever bothers → lens.
- Motion blur → step 13 (video).

## Shapes and formulas

- **Shape editor** (owner asked, 2026-11-29): build the base shape from several parts instead of picking one.
  A list of parts (box, bevelled box, sphere, cylinder, capsule, ring, cone, octahedron, prisms, slab), each
  with size, position and rotation, combined by join, cut, intersect or smooth blend; shell (hollow with a
  wall thickness) and rounding on any part; a material per part. Saved in the scene, undoable. Shader side: a
  fixed maximum part count read from uniforms (a loop, not a function constant, unless measured otherwise);
  the bounding radius from the parts' extents. Gives the megastructure's two-part tiles (slab + ring).
  Reference: Inigo Quilez's 3D distance functions and operators → after step 12.
- Endless repetition (`mod` on x/z, the megastructure's endless city): conflicts with the bounding ball,
  needs a different ray limit → any time.
- Leys's conditional-z Menger (scale about the centre only where z > 1: a formula change, not a preset)
  and a rotated "strange object" preset → any time.
- Formula families: Mandelbox, pseudo-Kleinian (porous, sponge-like) and Mandelbulb (power q, default 8;
  optional Julia mode). Own settings panel; only `distanceEstimate()` changes. The first real test of the
  formula boundary → after the planned steps.
- Hybrid formulas: alternate KIFS and Mandelbulb (or Mandelbox) iterations, as Mandelbulber does → after a second formula family exists.
- 4D KIFS: fold in 4D (hyperoctahedral symmetry), render a 3D slice, animate the slice → after step 12.
