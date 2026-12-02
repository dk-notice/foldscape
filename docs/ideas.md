# Parked ideas

One line each, with what it relates to. Not part of the plan until promoted into `plan.md`.
Ideas promoted into Part 2 are marked **Planned: step N**; built ideas are deleted from here (their
step note says what was built).

## Small tweaks

Tiny changes (a default, a label, a slider range) noticed while using the app; done together in one
housekeeping session (`docs/plan.md`, Part 2).

- "Centre x / y / z" in the Fractal section (and its undo names) should read "Center" (US spelling on
  screen; found in 20c). Code names stay.
- Render each built-in preset with Gradient coloring beside its Planes look, so the owner can decide
  whether any should switch (presets were left untouched in 13b). Better after step 17.
- Suggested file names with the date and time, macOS screenshot style ("Megastructure 2026-11-30 at
  19.42.07.png"), so repeated renders never ask "Replace?". Today a final render suggests the scene's name
  or "Foldscape.png" (`FinalRenderDialog.chooseFileAndRender`, `AppState+FinalRender`); videos likewise.
  From the owner's gpucaster-mac (`uniqueNameStemForShape` in its `main.mm`).
- The inspector tab tooltips are out of date (`InspectorTab.contents`): Light says "Sun, sky" (now lights,
  sky, fog, ground), Camera says "Camera, lens, post" (glow missing). Found in 26.
- VoiceOver on the light ball says "Light 1" for a headlight; the inspector says "Headlight 1"
  (`LightBall.accessibilityText` vs `Inspector+Lights.name(of:)`). Found in 26.

## Bugs (each a short session with a test)

- The **Fold twice** checkbox (`Inspector+FoldPlanes`) doesn't send a half-typed number first, unlike every
  other checkbox (they use `Inspector.toggleRow`, which goes through `FileMenu.afterEditing`). Found in 26.

## Exploring

- Randomize and Mutate buttons, within sensible parameter ranges → pairs well with the step 12a mixer
  ("fill B with a variation of A"). **Planned: step 39.**
- Mixer: more than two channels, or a separate weight per group (folds, base shape, colour, light) →
  if the A↔B crossfader leaves the owner wanting more. **Planned: step 45** (weight per group, reusing the timeline lanes' groups).
- **Quick look lighting mode** (owner asked, 2026-11-29): a non-path-traced shaded view for fast exploring,
  like the reference shader's preview lighting (soft shadows + ambient occlusion, or the cheaper step-count
  "fake AO"; one sample, no denoiser). Today's nearest: Bounces 1, Samples 16, or the Normals view. Only if
  exploring feels slow; measure against Bounces 1 first. A plain uniform beside the debug views, not a
  function constant → any step, if needed. Not built in 18; would go with the parked quality modes (Rendering speed).
- Morph slider in Base Shape: fine-tune or remove a morph that Keep Mix left (today only a note) → with
  the shape editor. **Planned: step 37.**
- Small rendered thumbnails in the Symmetry menu (the renderer can draw offscreen) → any time. **Planned: step 35a.**
- Preset browser with small rendered thumbnails instead of the text menu, also for filling mixer B → any time (12c settled the layout).
  Pattern from ray (`docs/references.md`): render them on a background queue, small (~112 px, ~12 samples),
  the one being edited first, kept by key. **Planned: step 35b.**
- **A description on every setting** (ray, 2026-11-30): hover text on each inspector row, and a one-line
  description under each section heading. Today only the toolbar, mixer and a few rows have `.help` →
  housekeeping, any step. **Planned: step 37.**
- **Our own Photos-style slider** (owner asked, 2026-11-30): **built ourselves, no package** (owner prefers
  no dependencies). Ideas and techniques from https://github.com/buh/CompactSlider (MIT; read its
  `CompactSlider+Dragging.swift`, `+ScrollWheel.swift`, `CompactSliderOption.swift`); it's ~60 files
  because it's general, we need one style in `SliderRow` (every slider goes through it). Features, most
  useful first:
  1. **Fine control:** while dragging, moving the mouse away from the slider slows the value down (fold
     angles and scale are touchy; today only typing is precise).
  2. **Fill from the middle** for values that go both ways (rotations, offsets, exposure, lift/gamma/gain):
     the bar grows from zero, so its sign shows at a glance.
  3. **Compact row:** label, value and bar in one slim strip instead of two lines; could roughly halve the
     inspector's height, most on the Shape tab. Double-click the value to type an exact number.
  4. **Scroll to nudge** while hovering. Must not fight scrolling the inspector (a modifier key, or only
     after resting on the slider). SwiftUI's scroll events are limited on the Mac: may need a small AppKit
     piece, as the viewport already has.
  Later, where it fits: a dial-style slider (scale moves under a fixed handle) for looping values (angles,
  sun azimuth, Gradient Offset); two handles for the video dialog's seconds from/to.
  Keep one undo step per drag. Start with a visual trial (the Look tab today vs the new rows, screenshots),
  because 12c chose the Xcode look on purpose → **Planned: step 28a** (a screenshot trial first).
- Autosave / crash recovery: a document app (`DocumentGroup`) would give it, but means one window per
  file. A plain timed save of the scene to Application Support, offered back after a crash → any time.
  **Planned: step 27b** (owner, 2026-12-01): long tweaking sessions have no safety net; video renders
  already resume, scene edits don't.

## Camera

- Fly camera mode (WASD + mouse-look), speed scaled by the distance estimate so it slows near surfaces
  → with step 12 camera animation, or any time. ray does this (slows to at most 3× the distance ahead per
  second, stops short) and it's its main way into crevices.
- **Scroll towards the point under the pointer** (ray, 2026-11-30): each notch takes 15 % off the distance to
  the surface under the cursor (finer when close, never through it), instead of dollying to the orbit
  centre. Needs the focus probe's hit point → pairs with "orbit around a clicked point", any time. **Done: step 22a.**
- **Get out and Frame** (ray, 2026-11-30): one command moves the camera from inside the shape to the nearest
  open space (12a: from the default view the camera ends up inside Megastructure, dark red); another fits
  the view to the shape from its bounding radius → any time. **Done: step 22b** (Frame fits the shape seen, not the bounding radius).
- Fly-through path with a tunnel carved along it so the camera never hits geometry (the megastructure's
  fly-through) → with the fly camera / steps 12–14.
- Orbit around a clicked point: a separate control (a modifier + double-click, or a menu item) that moves
  the orbit target to the surface under the cursor. Kept off plain double-click so a focus click never
  moves the camera → any time. **Done: step 22a** (⌘-double-click).
- Deep-zoom precision: past about 14 iterations at scale 2.75 (more at lower scales) `float` runs out:
  the formula magnifies a point's rounding by the scale every iteration, and from 10⁻⁵ away the
  close-up turns flat and blocky (measured, `docs/steps/22d-iteration-detail.md`). Camera-relative positions
  alone don't help, since the folds need the absolute point; it would take double-float arithmetic
  ("df64", two floats per number) in `iterate()`, several times slower, perhaps only when zoomed in.
  **Wanted by the owner, when it's time** (2026-12-01). Two ways, compared:
  - *Double-float (recommended):* each number as two floats, about 14 digits (Apple GPUs have no
    64-bit floats; even an RTX 4090 runs native 64-bit at 1/64 speed, so PC fractal programs use this
    too). Reaches about 10⁻¹² (≈ 30 iterations at scale 2.75). Formula 4–10× slower, so only when
    zoomed in (a function constant). Medium, well documented. Sub-steps: (a) the arithmetic and tests
    proving 14 digits (Metal's fast maths silently undoes the error-recovery tricks: compile strict);
    (b) `iterate()`, ray positions, normal offsets and the surface probe (it reads back a float point
    today) in double-float behind the switch; (c) automatic switching, timing, camera minimum distance
    10⁻⁶ → about 10⁻¹². Lighting, materials, lens, post, denoiser, timeline and files untouched.
  - *Perturbation (from 2D Mandelbrot deep zooms):* one reference orbit in high precision on the CPU per
    frame; each pixel iterates only its small offset from it in float. Rotate, shift and scale are
    linear, so the offset follows exactly (offset → scale × rotation × offset), near today's speed and in
    principle far deeper. But where a point and the reference fall on opposite sides of a fold plane the
    offset jumps (3D's version of a Mandelbrot "glitch"; 2D programs fix theirs by rebasing, 2021), and
    deep detail lives at those crossings. Close to research for KIFS: only if zooms far past 10⁻¹² are wanted.
    Notes from a second look (2026-12-01): a crossing is less of a precision problem than it seems: the
    offset is then at least the reference's distance from the plane, so folding the actual point along
    the plane's normal (new offset = |ref + offset| − |ref|) loses almost nothing; the hard part is
    the branch decisions. The reference orbit must be stored as float pairs, not cut to float, or its
    own 10⁻⁷ rounding swamps the early offsets and points near a plane take the wrong branch. Needs
    camera-relative space scaled by the zoom. While no ray in view crosses a plane, the first k
    iterations collapse into one matrix and shift on the CPU (only pays at extreme depths). Rebasing
    has no clear KIFS equivalent (Mandelbrot rebases onto its one critical point): unsolved. Much of
    the double-float work (float pairs, camera-relative positions) carries over.
  - *Either way:* N iterations only show detail down to about scaleᴺ smaller; below that the base
    boxes are smooth. A 10⁻⁵⁰ zoom at scale 2.75 needs about 115 iterations (today's maximum is 20, a
    function constant), so a deep-zoom step must make the iteration count follow the zoom.
  → when needed.

## Rendering speed

- **The window while scrubbing or dragging with keys** (20c's efficiency reviews; not measured): measure
  first (Time Profiler while scrubbing between keys and while dragging an inspector slider on a key), then
  only if it shows: (1) `AppState.scene` is worked out again by every inspector row's getter, ~50–100
  times per redraw, and between keys each is a full blend: cache it, cleared when the timeline or cursor
  changes; (2) the Mixer and Timeline menus read `timeline` and `mixer` in the App body, so every menu
  rebuilds per mouse event while scrubbing: move them into `Commands` structs reading a few stored
  facts (has keys, key at cursor, can keep mix …) that change only when a fact flips; (3) the ruler
  redraws all key marks and ticks on every inspector edit.

- **Faster draft videos** (20b's efficiency review): start rendering frame n + 1 while frame n's PNG is
  still being written. At low samples writing takes about as long as rendering, so drafts could take
  nearly half the time; at 1024 samples it makes no difference. Needs care: Stop and Stop Now must wait
  for, or drop, the pending save, and a 4K 16-bit frame's pixels (66 MB) stay in memory meanwhile.
- **Frames on a network share** (20b): `VideoFolder.finishedFrames` checks each frame's file one by one,
  2–3 times per start, on the main thread. Microseconds on the Mac's own disk; on a NAS share about a
  millisecond each, so a few seconds' freeze with thousands of frames. Fix: one folder listing, as
  `contents(comparedWith:)` already does → if videos ever go to the NAS.
- **Faster Making movie** (20b): decode 2–4 PNG frames ahead in parallel (decoding a 4K PNG probably costs
  more than the hardware encode). Not measured; the movie step is short next to rendering.
- **Final render tiles side by side** (20b, speculative): one job's tiles go in separate GPU passes, so each
  tile's slowest rays leave cores idle; one concurrent pass for all of a job's tiles might gain a few
  percent, same picture. Measure first.
- Adaptive sampling: more samples where pixels are still noisy → any time. Speeds settling, not orbiting (18a).
  Weighed in step 31 (noise check).
- **Quality modes Fast / Normal / High Quality** (was step 19; parked by the owner 2026-12-01): a toolbar
  choice for the moving preview, a viewing choice in `AppState`; final renders and movies never affected.
  Parked because 18b already orbits a full-size window at 60 fps and the owner finds the moving picture
  good. Measured gains (18a): 2 bounces while moving +20 % (slightly darker crevices while moving); ⅓ size
  + 2 bounces reached 94 fps, not a steady 120 (needs ≤ 8.3 ms frames); full size while moving ≈ 30 ms a
  frame, so High Quality would orbit at ~30 fps. A slim version: Fast = 2 bounces and down to ⅓ size,
  aiming at 120 fps; Normal = today; High Quality = full size while moving; fps shown beside the choice
  (`OrbitBenchmark` to measure). → weighed in step 31 (noise check with shiny materials), or if a
  bigger screen or battery makes the window slow.

## Look

- Fresnel / "wet" glossy coat over the matte base → materials pass. **Planned: step 32** (GGX roughness and metal in 30a).
- Soft fold-colour edges (blend the top two planes near a tie) if the hard patch edges ever look harsh → materials pass.
- Textures that follow the folds (triplanar on folded coordinates, a 2D pattern as colour/bump) → materials pass.
- A football with dark pentagons (colour by which face a point lands on, not by fold plane) → materials pass.
- Orange horizon sky with a glowing halo, distance fog → sky settings (not post: fog needs depth, the sky
  is in the path tracer). **Planned: step 25a.**
- Spectral chromatic aberration (Kaleo-style) instead of the simple RGB version → post.
- Curve editor with draggable points per channel (Photoshop-style) instead of / beside lift, gamma, gain → post.
- Bokeh shapes: polygonal aperture (blade count, rotation) instead of a perfect disc, maybe cat's-eye toward the edges → lens.
- Focus aid: a debug view or overlay that tints the plane of sharp focus, for setting focus by slider → lens.
- Guide images averaged over many lens samples (they're one lens sample today), if wide-aperture grain in
  the denoised still ever bothers → lens. Step 15: with aperture 0.04 the denoised error rises from 4 to
  8 samples, likely because sharp guides meet a blurred picture; and the window's fade is ~4 % worse than
  raw between ~48 and 128 samples there. Ending the fade sooner for wide apertures was dropped from step
  16 (owner, 2026-11-30): a few seconds while settling. Measure with `SampleSheets` if it comes back.
- **HDR video** (Claude suggested, owner agreed to park, 2026-11-30): HEVC 10-bit with the HDR highlights,
  as the HEIC stills have (HLG or PQ). Needs 16-bit frames and the HDR stretch per frame → after step 14.
- **Headlight** (ray, 2026-11-30): a light at the camera for crevices and interiors, which the sun and sky
  can't reach (the megastructure shader's camera light is the same idea). A second light for next event
  estimation → lighting pass. **Built in step 23a** (`docs/steps/23a-extra-lights.md`).
- **Headlight beam** (owner asked, 2026-12-01): cone width, soft edge and a bulb size. **Planned: step 29.**
  Beyond it, parked: a **patterned beam** (a stencil or "gobo" in front of the light, as stage lights
  have) → after step 29, if wanted.
- **Slider ranges** (owner, 2026-12-01): many sliders run far wider than anyone wants (the headlight's
  brightness is useful only in the bottom 6 %). **Planned: step 28b.**
- **Click to light a spot** (product renderers such as KeyShot; Claude suggested, owner parked
  2026-12-01): click the surface and the selected light swings so that spot is lit (or its shadow falls
  there). The focus probe already finds the clicked point. Left out of step 23 (owner agreed 2026-12-01): a later option for 23b's selected light.
- **Slice** (ray, 2026-11-30): a cutting plane (normal, offset, optional slab thickness) through the whole
  fractal, to see inside. A `max()` on the final distance, so a uniform; the marcher and colours don't change
  → any time. **Planned: step 38a.**
- **More orbit-trap shapes** (tried in 13b as plane/axis traps: soft, gentle blends of the plane colours; not built) (iq "3D orbit traps", Syntopia part VIII; reading list): today one point trap
  drives the banding. Add plane, cylinder and sine traps (closest approach to each along the orbit), chosen per
  scene → materials pass.
- **Kaliset colour and bump texture** (Kali, Fractal Forums 2011; reading list): run Kali's tiny formula
  (`p = abs(p)/dot(p,p) + c`) at the hit point for a fine colour and bump pattern over the surface. Pairs with
  "textures that follow the folds" → materials pass.
- **Colour by level** (13b sheet, column D/E): the iteration where the point came nearest the centre
  picks a plane colour (cycling) or a place on a ramp. Nested, enamel-like bands; busy. A second
  colouring method if the gradient ever isn't enough → materials pass.
- **Coloured crevice tint** (13b, from video 1's teal holes): two outside distance probes along the
  normal tint creases a colour. Darkening alone did little; untried as a colour → materials pass.
- **Finer gradient bands**: weighting later iterations more in the orbit average turned the colour
  noisy, then flat (13b); understand why before offering a "band size" slider → materials pass.
- **Reflective floor** (video 3, 2026-11-30): a water or mirror plane under the fractal with ripples
  → its own step (a second object for the marcher, reflections). **Planned: step 30b, after roughness and metal (moved from 25, owner 2026-12-01).**
- **Light shafts** (step 25a): fog that the sun lights and the shape shadows (god rays), and sunlight
  dimmed by the fog. Needs volume path tracing (scattering inside the fog): slow and noisy → after Batch 3.
- **Glow** (Syntopia part II): brighten pixels by marching steps or closest approach, an artistic layer in
  `Present.metal`, not physical light → post. **Done: step 25b** (along the ray, not closest approach).
- **Translucent materials** (owner asked about materials, 2026-11-30): jade, wax, marble; light enters
  and comes back out (subsurface scattering). Slow and noisy → after the materials batch (27–29).
- **Glass and crystal**: light passes through and bends; rays would travel inside the fractal, which the
  marcher doesn't do today. Large → after the materials batch.

## Shapes and formulas

- **Shape editor** (owner asked, 2026-11-29): build the base shape from several parts instead of picking one.
  A list of parts (box, bevelled box, sphere, cylinder, capsule, ring, cone, octahedron, prisms, slab), each
  with size, position and rotation, combined by join, cut, intersect or smooth blend; shell (hollow with a
  wall thickness) and rounding on any part; a material per part. Saved in the scene, undoable. Shader side: a
  fixed maximum part count read from uniforms (a loop, not a function constant, unless measured otherwise);
  the bounding radius from the parts' extents. Gives the megastructure's two-part tiles (slab + ring).
  Reference: Inigo Quilez's 3D distance functions and operators → after step 12.
- Endless repetition (`mod` on x/z, the megastructure's endless city): conflicts with the bounding ball,
  needs a different ray limit → any time. The building idea below solves this by clipping to an outline.
- **KIFS buildings** (owner asked, 2026-11-30; McGraw 2015, `docs/references.md`): wrap a slice of the fold
  stack onto a building outline. Before the folds, map building coordinates into fractal coordinates:
  floors = a horizontal slab repeated upward (`mod`, sawtooth); façade bays = mirrored repeats sideways
  (triangle wave), each bay numbered (corner / middle / edge) and given its own scale and offset so it
  shows a different part of the fractal; optional polar wrap for round towers and curved fronts. After
  the folds: `min(inner, max(outer, dKIFS))`, i.e. clip to an outer outline (T, H, boxes) and fill behind
  with an inner box so the hollow inside never shows. The outline bounds the shape (bounding ball fixed).
  Bay numbers can drive colour. Repeats and mirrors keep the distance estimate safe; the polar wrap
  stretches space, so it needs a step factor (measure for holes). Paper's own limits: no roofs, no distinct
  ground floor or entrances, floating blocks possible. ~13 settings (+4 curved), its own inspector section.
  Pairs with the shape editor (outlines are joined/cut boxes); a fractal-city fly-through suits step 14 →
  after the planned steps.
- Leys's conditional-z Menger (scale about the centre only where z > 1: a formula change, not a preset)
  and a rotated "strange object" preset → any time. It's Knighty's original "Menger3" (first post of the KIFS
  thread, reading list).
- Formula families: Mandelbox, pseudo-Kleinian (porous, sponge-like) and Mandelbulb (power q, default 8;
  optional Julia mode). Own settings panel; only `distanceEstimate()` changes. The first real test of the
  formula boundary → after the planned steps.
- Hybrid formulas: alternate KIFS and Mandelbulb (or Mandelbox) iterations, as Mandelbulber does → after a second formula family exists.
- 4D KIFS: fold in 4D (hyperoctahedral symmetry), render a 3D slice, animate the slice → after step 12.
  Sources: Syntopia "Distance Estimated Polychora" (2012), Knighty's `polychora*.frag` (reading list).
- **Free centre in the symmetry wedge** (ray's `polyhedral`, 2026-11-30): today the centre goes to one of four
  places (vertex, edge, face, truncated). Instead, weights on the wedge's three corners put it anywhere,
  giving every in-between truncation; UI: a small triangle with a draggable dot. ray adds a roundness
  (each copy's polyhedron blended towards a ball) and a twist about the centre's axis. Best fit for the
  Leys direction → any time (Symmetry is model + UI; roundness touches the base shape). **Candidate for step 38b.**
- **Detail that grows as you zoom** (ray, 2026-11-30): add iterations where pixels can resolve them (up to
  ~24), larger copies unchanged. Iterations are a function constant here, so this needs a uniform loop or a
  per-distance choice: measure first → with deep-zoom precision.
- **Twist and bend the whole fractal** (ray's modifier library, 2026-11-30): a domain warp before the fold
  stack (twist about an axis, bend). Not an isometry: needs a step factor in the marcher (measure for holes),
  like the KIFS buildings' polar wrap → any time.
- **Architectural formulas** (ray's "originals", 2026-11-30): Octet Truss of Trusses (a space frame whose
  struts are finer space frames), Quasicrystal Rooms (icosahedral rooms, five-fold rose-window walls),
  Möbius Cathedral, Labyrinth Sponge, Screw Sponge, Nil Staircase. Each is its own formula with a derived
  distance estimate on its ray page → after the second formula family; meanwhile inspiration for presets.
- **Sphere fold and box fold in the fold stack** (Syntopia part VI; reading list, 2026-11-30): optional steps
  beside the plane mirrors: box fold `clamp(p, −L, L)·2 − p` and sphere fold (inversion inside a radius). They
  aren't mirrors, so the DE needs Buddhi's running derivative (`dr = dr·|scale| + 1`). Reaches Mandelbox,
  Kali-like and pseudo-Kleinian shapes as **options on the one formula** (as 11b did for the megastructure), so
  the mixer blends into them: a cheaper first step than separate formula families. Likely a function-constant
  question: measure → after the planned steps. **Batch 6 candidate** (outlined in `docs/plan.md`; Claude suggested, 2026-11-30):
  no Part 2 batch adds new kinds of shape, and the rule that only `distanceEstimate()` knows the formula
  has never been tested. This is the cheapest real test of it. Chosen at the end of Batch 4 (step 40):
  Batch 6 before Batch 5 unless making clips has started to hurt.
- **Per-iteration fold recipes** (dom767's hybrid KIFS 2015, Syntopia part VIII; reading list): choose which fold
  set (our planes, Menger, tetrahedral, later box/sphere) runs on which iterations, e.g. "CTT". Model: a short
  list of iteration ranges. KIFS-only hybrids need nothing new in the DE → any time; more with the box/sphere fold.
- **Smooth folding** (2026-12-01): replace each fold's sharp mirror with a smooth one (fold by
  `sqrt(x² + ε)` instead of `abs(x)`, or Quilez's smooth min/max), so every crease rounds off: a melted,
  organic look, ε as a slider (0 = today's sharp folds). Cheap; the DE stays nearly safe (check for holes).
  Organic rather than architectural, so an option, not a new default → any time. **Candidate for step 38b.**
- **Surface patterns** (2026-12-01): after the loop, carve a small 3D pattern into the surface (gyroid,
  cells, layered noise): `d − amplitude × pattern(p × frequency)`. Keeps the shape, adds texture or greebles.
  Small amplitudes only, or the DE overshoots (needs a step factor, measure for holes) → with materials.
- **Orbit-trap grooves** (2026-12-01): feed the orbit trap the colouring already records back into the
  distance (`d −= strength × trap`), carving grooves and ridges that follow the fractal's own structure.
  Same DE caveat as surface patterns → any time, after smooth folding.
- **Plane offsets** (Mandelbulber's `kaleidoscopic_ifs`; reading list): each fold plane gets a distance from
  the centre (Mandelbulber also has a rotation and strength per plane). Off-centre mirrors are still mirrors,
  so the DE stays safe (Hart, Appendix E); exact symmetry breaks, giving lopsided, more architectural forms.
  Model + uniforms → any time. **Candidate for step 38b.**
- **Fold-and-cut base shapes** (Knighty, Fragmentarium "Knighty Collection"; reading list): cut the base shape
  with the same mirror planes the stack folds by, giving a polyhedron that matches the chosen symmetry (and,
  with the free centre, its truncations). Pairs with "free centre" and ray's roundness → with the symmetry
  picker or the shape editor. **Candidate for step 38b.**
- Shape inversions (Gregg Helt, Bridges 2018; reading list): replace the sphere fold's inversion with a cube or
  blended shape → after the sphere fold.


## From gpucaster-mac

The owner's earlier port of Ryan Geiss's Gpucaster (https://github.com/dk-notice/gpucaster-mac, private;
Objective-C++ / AppKit, so ideas to rebuild in SwiftUI, not code to copy). Its sidebar UI was not in the
Windows original: Claude designed these elements in that port on its own initiative, without discussing
them with the owner (owner, 2026-11-30). So they are Claude's suggestions, not owner requests; treat them
as proposals to show the owner. Owner agreed to park these, 2026-11-30. **The owner has used the light
ball and likes it** (2026-11-30): "a clever design", and they like that it shows where the lights are in
space. Build it as it is there.

- **Light direction ball** (`LightControls.mm`, `LightBallView`): a ball standing for the scene as the
  camera sees it, one dot per light; solid = lights the front, hollow = shines from behind. Drag a dot to
  move its light (it stays on its side while dragged), double-click to flip front/behind, click the ball
  to move the selected light. Directions are in the camera's terms (right, up, away), converted to world
  directions on the way in, so it pairs naturally with "Light follows camera". Clearer than azimuth and
  elevation sliders → **Built: the sun in step 21b (`LightBall`), every light in step 23b.**
- **Lights named in plain words** (`DescribeLightDirection`): "Upper left, in front", "Straight on",
  "Directly behind", from the camera's view, instead of "Light 2". Plus a **hold-down button that shows the
  selected light alone** (picture only, the scene unchanged) to see what one light adds → **Built in
  step 23b** (names under the ball, Solo).
- **Random lighting with a history strip**: one key (L) makes a random lighting; the last twelve stay as
  small pictures (4 × 3) in the sidebar, click one to go back, "Keep current" pins it. Makes randomizing
  safe, since a good result is never lost. Same pattern for Randomize / Mutate of the whole scene; the
  pictures need step 35's thumbnail renderer → **Planned: step 39.**
- **Speed number beside the speed switches**: its Experimental section shows passes per second right next
  to the toggles, so each one's gain is visible. Foldscape's corner key already shows ms per sample →
  with the parked quality modes (Rendering speed), shown beside the choice.

## Working on Foldscape

- **A control channel for Claude** (ray's MCP server, 2026-11-30): a small local socket or MCP server through
  which Claude sets values, runs menu commands and takes screenshots of the running app. Would cover what
  background computer use can't (pop-up menus, ⌘-shortcuts, slider drags; `docs/howto.md`), so fewer
  checks fall to the owner. Bigger job; testing benefit only → when on-screen checks get painful.

- **Model rules living in the UI** (20c's altitude reviews), for a later cleanup: where an edit at time t
  goes, the undoable state and "deleting the last key keeps its scene" could be a plain
  `SceneDocument` struct in Model, testable without an undo manager (biggest of these); the reset rules in
  `Inspector+BaseShape` / `+FoldPlanes` / `+Transforms` as `Fractal` methods; `Material.planeColour(at:)`
  instead of padding in the view; `Lens` setting the focus from a distance (`ViewportView`); previous /
  next key and `Playback.time(at:)` in Model. Also: clamping once in `AppState.edit` instead of per row
  would make typed yaw and sun azimuth wrap (270 → −90) instead of stopping at 180, which needs the
  owner's OK. **Planned: step 41** (before timeline lanes).

## Not wanted

Kept so they aren't suggested again; the owner decided against them.

- Over-relaxed sphere tracing (Keinert et al. 2014) and MetalFX frame interpolation (dropped in 18b,
  owner agreed 2026-12-01): measured in 18a, relaxation gave ≤ 10 % and nothing at 1.5 (fractal crevices
  make the big steps fail); interpolation costs 2.4 ms plus a frame of lag for what the adaptive preview
  size already gives. Two frames in flight: an extra frame of lag, no gain on Megastructure.

- Motion blur (dropped as 14c, owner 2026-11-30: dislikes it in games, renders mostly at 60 fps): each
  sample at a moment within the shutter, per-sample scene on the CPU, no shader change. Only if a fast
  clip at 24/30 fps ever strobes → video.
- Denoised video drafts (dropped as 14d, owner 2026-11-30): MetalFX on each draft frame at 2–4 samples,
  ~4× quicker drafts, but smears detail and can flicker; raw 12–16 samples already look finished. Step 15
  measured it: 4 denoised ≈ 8–12 raw on stills, detail smeared; stays not wanted (owner, 2026-11-30).
- Thermal / Low Power governor (owner, 2026-12-01): lowering resolution or capping samples when the Mac
  is hot or in Low Power Mode. The window already idles at its sample target, `PreviewSize` already
  shrinks the moving picture when frames slow, macOS throttles the chip itself, and a silent sample cap
  would look like a bug.
