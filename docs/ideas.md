# Parked ideas

One line each, with what it relates to. Not part of the plan until promoted into `plan.md`
(`CLAUDE.md`, "Nothing outside the step gets built").
Bugs are in [bugs.md](bugs.md) and tiny changes in [tweaks.md](tweaks.md), not here.
Ideas promoted into Part 2 are marked **Planned: step N**; built ideas are deleted from here (the
feature page says what was built).

## Exploring

- Randomize and Mutate buttons, within sensible parameter ranges → pairs well with the step 12a mixer
  ("fill B with a variation of A"). **Planned: step 45.**
- Mixer: more than two channels, or a separate weight per group (shape, colour, light, …) →
  if the A↔B crossfader leaves the owner wanting more. Two-way was chosen first (owner, 12a): averaging
  several fractals tends to mush, and the timeline blends two keys at a time anyway. **Planned: step 39** (weight per track, reusing the timeline's tracks).
- **Full turns between keys** (owner asked, 2026-12-04): a perfect spin of the shape (or the camera's
  orbit) in a video. Today two keys always turn the short way round, so a key at 0° and one at 360°
  don't move at all (0° and 360° face the same way), and a range of 0–360 or ±360 wouldn't change
  that. What works now, and the owner checked plays perfectly: four keys, evenly spaced, Steady
  easing, Turn about y = 0, 120, −120, 0. It is cumbersome to set up. Options: a "full turns"
  number on a key (extra whole turns about one axis on the way to the next key), or a Spin button
  that writes the keys for one turn over a chosen length → the full-turns number, **Planned: step 38** (with
  timeline lanes, when keys and the file format are reworked anyway; owner agreed, 2026-12-04).
- Timeline ruler zoom (12d): key marks are small targets on a narrow strip → **Planned: step 40**.
- **Timeline lanes, later** (from step 36's research, [research/timeline-lanes.md](research/timeline-lanes.md),
  where each has its source; not part of Batch 4):
  - Behaviors on a lane: Spin, Sway, Breathe as bars with a speed and an amount, added on top of the
    keyed value (Apple Motion, Cavalry, EffectCraft's behavior presets, Cinema 4D's Vibrate tag). A
    Spin adds on top of full turns without clashing.
  - Modulation on top of keyed values: a relative wobble (Live's clip modulation; Massive and FM8 show
    it as a ring round the knob).
  - A track that repeats its own keys on its own cycle (Blender's Cycles modifier).
  - Record a camera flight: fly the camera during playback and keep it as keys, thinned with
    Ramer–Douglas–Peucker plus a minimum gap, one undo step, Touch mode easing back over 1 s
    (FilmCraft's recipe; Logic, Procreate Dreams, Google Earth Pro tours).
  - Even camera speed: keys between the first and last retimed in proportion to path length
    (EffectCraft's roving keys, about 60 lines), a switch on the Camera lane.
  - Assistants that write plain keys, each one undo step: Wiggle (random keys from a seed, so renders
    repeat), Smooth (fewest keys within a tolerance) (EffectCraft).
  - Muted keys: switched off, skipped by playback, kept in place (EffectCraft).
  - Stretch or reverse a group of keys on the All keys row ("whole clip 20 % slower", "play
    backwards"; EffectCraft).
  - Named easing presets with one intensity knob instead of a curve editor (Keynote, Jitter, After
    Effects' easing plugins).
  - A smooth path for tracks other than the camera (Placement's turn needs spherical spline
    interpolation, not the camera's per-value curve).
  - A lane per light: give each light an id (a missing id comes from the light's place in the
    list, so old files need no conversion), then split the Lights track on load.
- Iterations step one level of detail at a time in an animation (12a's blend rules: whole numbers
  are rounded); fading between levels needs a shader change → only if it shows in a clip.
- Floating tool windows (left out of 12c's layout) → only if the one-window layout gets crowded.
- **Mixes between unrelated symmetries vanish** (seen in 27c-3, rendering the Mixer page's pictures): the
  default scene mixed towards Sierpinski Octahedron shows nothing from about 25 % to 75 % (also from 40
  units away), towards Cathedral or Carved Cube nothing at 50 %; towards Coral and Sierpinski
  Icosahedron the halfway shape shows. Averaging fold-plane normals in list order doesn't give a
  symmetry, and the fold set loses its shape. Things to try: pair each plane with its nearest one on the
  other end instead of by list position; or blend the two fractals' distances, as the base-shape morph
  does (two fold stacks per sample, slower). Recorded as a known limit in `docs/features/mixer.md` →
  with step 39 (mixer weights per group), or sooner if mixing gets used.
- **Quick look lighting mode** (owner asked, 2026-11-29): a non-path-traced shaded view for fast exploring,
  like the reference shader's preview lighting (soft shadows + ambient occlusion, or the cheaper step-count
  "fake AO"; one sample, no denoiser). Today's nearest: Bounces 1, Samples 16, or the Normals view. Only if
  exploring feels slow; measure against Bounces 1 first. A plain uniform beside the debug views, not a
  function constant → any step, if needed. Not built in 18; would go with the parked quality modes (Rendering speed).
- Morph slider in Base Shape: fine-tune or remove a morph that Keep Mix left (today only a note) → with
  the shape editor. **Planned: step 42.**
- Small rendered thumbnails in the Symmetry menu (the renderer can draw offscreen) → any time. **Planned: step 43a.**
- Preset browser with small rendered thumbnails instead of the text menu, also for filling mixer B → any time (12c settled the layout).
  Pattern from ray (`docs/references.md`): render them on a background queue, small (~112 px, ~12 samples),
  the one being edited first, kept by key. **Planned: step 43b.**
- **A description on every setting** (ray, 2026-11-30): hover text on each inspector row, and a one-line
  description under each section heading. Today the Shape tab has only a few →
  **Planned: step 34c-2** (the Shape tab's; the other tabs got theirs in step 34c). The
  one-line description under each section heading is not planned.
- **More for the inspector's slider** (built in step 28a: the one-strip bar with fine control and fill from
  zero; `docs/features/inspector.md`). Left out, parked:
  1. **Scroll to nudge** while hovering. Must not fight scrolling the inspector (a modifier key, or only
     after resting on the bar). SwiftUI's scroll events are limited on the Mac: may need a small AppKit
     piece, as the viewport already has. Technique: CompactSlider's `+ScrollWheel.swift`
     (https://github.com/buh/CompactSlider, MIT).
  2. A dial-style slider (scale moves under a fixed handle) for looping values (angles, sun azimuth,
     Gradient Offset); two handles for the video dialog's seconds from/to.
  3. The same bar for the mixer's A–B slider and the color popover's brightness (system sliders today).
  4. Keyboard focus and arrow keys on the bar.

## Camera

- Fly camera mode (WASD + mouse-look), speed scaled by the distance estimate so it slows near surfaces
  → any time. ray does this (slows to at most 3× the distance ahead per
  second, stops short) and it's its main way into crevices. **Batch 9 candidate** (Architecture).
- Fly-through path with a tunnel carved along it so the camera never hits geometry (the megastructure's
  fly-through) → with the fly camera.
- Deep-zoom precision: past about 14 iterations at scale 2.75 (more at lower scales) `float` runs out:
  the formula magnifies a point's rounding by the scale every iteration, and from 10⁻⁵ away the
  close-up turns flat and blocky (measured, `docs/features/shape.md`). Camera-relative
  positions alone don't help, since the folds need the absolute point.
  **Planned: Batches 7 and 8** (owner, 2026-12-01: zoom forever). Full research, sources and a check against
  the code: `docs/research/deep-zoom-precision.md`. In short, in order:
  - *Ray-march basics first (Batch 7):* iteration count that follows the zoom (today a function constant, max
    20; joins "Detail that grows as you zoom" below), analytic normals, safe bounce offsets. The hit
    test is already pixel-sized with a float floor (22d).
  - *Double-float (df64) hybrid (Batch 7):* each number as two floats, about 14 digits; only
    the first k ≈ log_scale(1/distance) iterations in df64, the rest in float. Reaches about 10⁻¹².
    Metal's fast maths silently undoes the tricks: compile those functions strict and test on the GPU
    against Swift `Double`. Cost unmeasured on Apple GPUs: guess 2–5× near 10⁻⁵, up to ~10× near 10⁻¹⁰.
    Camera, rotations, surface probe become float pairs; lighting, materials, lens, post, denoiser,
    timeline and files untouched.
  - *Perturbation (Batch 8, for zooms past 10⁻¹²):* a reference point in high precision on the CPU, each
    pixel iterates its small offset in float. Every Foldscape step is a similarity, so the offset follows
    exactly, and a fold where pixel and reference disagree has an exact four-case rule. The old open
    question, rebasing, has an answer: once the offset grows to about 1, add it to the reference and
    carry on in plain float. No 3D version is published anywhere: research-grade, use the df64 hybrid
    as its ground truth.
  - *Either way:* a 10⁻⁵⁰ zoom at scale 2.75 needs about 115 iterations.

## Rendering speed

- **The window while scrubbing or dragging with keys** (20c's efficiency reviews; not measured): measure
  first (Time Profiler while scrubbing between keys and while dragging an inspector slider on a key), then
  only if it shows: (1) `AppState.scene` is worked out again by every inspector row's getter, ~50–100
  times per redraw, and between keys each is a full blend: cache it, cleared when the timeline or cursor
  changes; (2) the Mixer and Timeline menus read `timeline` and `mixer` in the App body, so every menu
  rebuilds per mouse event while scrubbing: move them into `Commands` structs reading a few stored
  facts (has keys, key at cursor, can keep mix …) that change only when a fact flips; (3) the ruler
  redraws all key marks and ticks on every inspector edit.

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
  Weighed in step 31 (noise check) and not chosen: what slowed shiny scenes was speckles, which
  step 31b cured at their source; what is left is even grain on metals, which more samples
  everywhere handle as well.
- **A widened highlight that narrows as samples build up** (2026-12-03, after step 31b): a
  highlight met after a matte bounce is widened to α = 0.4 to stop speckles
  (`docs/features/surface.md`, Decisions), which blurs sunlight a shiny surface throws onto a
  matte one and loses 2 to 3 % of it. Shrinking the widening with the sample count would keep
  the window clean at 256 samples and let a long final render come out nearly exact. The idea is
  from the abstract of Jendersie and Grosch 2019 (`docs/references.md`); the paper was not read,
  so how fast to shrink it is not known. Needs care: the picture would depend on the sample
  target, and renders must still repeat exactly. → only if the blur or the lost light ever shows.
- **Quality modes Fast / Normal / High Quality** (was step 19; parked by the owner 2026-12-01): a toolbar
  choice for the moving preview, a viewing choice in `AppState`; final renders and movies never affected.
  Parked because 18b already orbits a full-size window at 60 fps and the owner finds the moving picture
  good. Measured gains (18a): 2 bounces while moving +20 % (slightly darker crevices while moving); ⅓ size
  + 2 bounces reached 94 fps, not a steady 120 (needs ≤ 8.3 ms frames); full size while moving ≈ 30 ms a
  frame, so High Quality would orbit at ~30 fps. A slim version: Fast = 2 bounces and down to ⅓ size,
  aiming at 120 fps; Normal = today; High Quality = full size while moving; fps shown beside the choice
  (`OrbitBenchmark` to measure). → if a bigger screen or battery makes the window slow. (Weighed
  in step 31 and not chosen: it is about the moving preview, not about how a still settles.)
- **Keep compiled shaders between launches** (2026-12-02): Metal can save compiled pipelines to a
  file (`MTLBinaryArchive`) and load them at the next launch instead of compiling again. Today
  the 126 plain pipelines are compiled in the background at every launch, and any other
  combination of function constants compiles its 21 iteration counts on first use
  (`docs/how-it-works.md`, Function constants). Not measured: how long a first-use compile makes
  the picture wait, so the gain is a guess. The archive must be thrown away when the shaders
  change (a new build) → measure the wait first; build it only if it is noticeable.

## Look

- Soft fold-colour edges (blend the top two planes near a tie) if the hard patch edges ever look harsh → materials pass.
- Textures that follow the folds (triplanar on folded coordinates, a 2D pattern as colour/bump) → materials pass.
- A football with dark pentagons (colour by which face a point lands on, not by fold plane) → materials pass.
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
  as the HEIC stills have (HLG or PQ). Needs 16-bit frames and the HDR stretch per frame → any time (video is built).
- **Patterned headlight beam** (parked with step 29's beam): a stencil or "gobo" in front of the
  light, as stage lights have → if wanted. Also parked there: a headlight held to one side of the view or
  aimed away from it (step 29b carries it straight ahead only).
- **Click to light a spot** (product renderers such as KeyShot; Claude suggested, owner parked
  2026-12-01): click the surface and the selected light swings so that spot is lit (or its shadow falls
  there). The focus probe already finds the clicked point. Left out of step 23 (owner agreed 2026-12-01): a later option for 23b's selected light.
- **Slice** (ray, 2026-11-30): a cutting plane (normal, offset, optional slab thickness) through the whole
  fractal, to see inside. A `max()` on the final distance, so a uniform; the marcher and colours don't change
  → any time. **Planned: step 44a.**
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
- **Moving ripples** (step 30c): the ground's ripples stand still. A Drift setting (a phase the
  timeline blends) would move them in a video; a Wind direction would turn the Waves pattern,
  which always runs along x. Both are small → if wanted.
- **Light shafts** (step 25a): fog that the sun lights and the shape shadows (god rays), and sunlight
  dimmed by the fog. Needs volume path tracing (scattering inside the fog): slow and noisy → after Batch 3.
- **Translucent materials** (owner asked about materials, 2026-11-30): jade, wax, marble; light enters
  and comes back out (subsurface scattering). Slow and noisy → after the materials batch (Batch 3).
- **Sheen** (2026-12-05, for organic shapes): the soft glow velvet and peach skin show at grazing
  angles, a cheap hint of fuzz without simulating fibres. A new layer must split one facet's light
  (`GlossTests`, `FurnaceTests`) → with the next materials work. Real fur (a hazy volume near the
  surface) was weighed and not parked: slow and noisy for what it adds.
- **Glass and crystal**: light passes through and bends; rays would travel inside the fractal, which the
  marcher doesn't do today. Large → after the materials batch.

## Shapes and formulas

- **Shape editor** (owner asked, 2026-11-29): build the base shape from several parts instead of picking one.
  A list of parts (box, bevelled box, sphere, cylinder, capsule, ring, cone, octahedron, prisms, slab), each
  with size, position and rotation, combined by join, cut, intersect or smooth blend; shell (hollow with a
  wall thickness) and rounding on any part; a material per part. Saved in the scene, undoable. Shader side: a
  fixed maximum part count read from uniforms (a loop, not a function constant, unless measured otherwise);
  the bounding radius from the parts' extents. Gives the megastructure's two-part tiles (slab + ring).
  Reference: Inigo Quilez's 3D distance functions and operators. **Batch 9 candidate** (Architecture).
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
  Pairs with the shape editor (outlines are joined/cut boxes); a fractal-city fly-through suits step 14.
  **Batch 9 candidate** (Architecture).
- Leys's conditional-z Menger (scale about the centre only where z > 1: a formula change, not a preset)
  and a rotated "strange object" preset → any time. It's Knighty's original "Menger3" (first post of the KIFS
  thread, reading list).
- Formula families: Mandelbox, pseudo-Kleinian (porous, sponge-like) and Mandelbulb (power q, default 8;
  optional Julia mode). Own settings panel; only `distanceEstimate()` changes. The first real test of the
  formula boundary → after the planned steps.
- Hybrid formulas: alternate KIFS and Mandelbulb (or Mandelbox) iterations, as Mandelbulber does → after a second formula family exists.
- 4D KIFS: fold in 4D (hyperoctahedral symmetry), render a 3D slice, animate the slice → after the planned batches.
  Sources: Syntopia "Distance Estimated Polychora" (2012), Knighty's `polychora*.frag` (reading list).
- **Free centre in the symmetry wedge** (ray's `polyhedral`, 2026-11-30): today the centre goes to one of four
  places (vertex, edge, face, truncated). Instead, weights on the wedge's three corners put it anywhere,
  giving every in-between truncation; UI: a small triangle with a draggable dot. ray adds a roundness
  (each copy's polyhedron blended towards a ball) and a twist about the centre's axis. Best fit for the
  Leys direction → any time (Symmetry is model + UI; roundness touches the base shape). **Candidate for step 44b.**
- **Detail that grows as you zoom** (ray, 2026-11-30): add iterations where pixels can resolve them (up to
  ~24), larger copies unchanged. Iterations are a function constant here, so this needs a uniform loop or a
  per-distance choice: measure first. **Planned: Batch 7.**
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
  question: measure. **Planned: Batch 6** (outlined in `docs/plan.md`; Claude suggested, 2026-11-30;
  placed after the shape review, 2026-12-04): the rule that only `distanceEstimate()` knows the
  formula has never been tested, and this is the cheapest real test of it.
- **Per-iteration fold recipes** (dom767's hybrid KIFS 2015, Syntopia part VIII; reading list): choose which fold
  set (our planes, Menger, tetrahedral, later box/sphere) runs on which iterations, e.g. "CTT". Model: a short
  list of iteration ranges. KIFS-only hybrids need nothing new in the DE → any time; more with the box/sphere fold.
- **Smooth folding** (2026-12-01): replace each fold's sharp mirror with a smooth one (fold by
  `sqrt(x² + ε)` instead of `abs(x)`, or Quilez's smooth min/max), so every crease rounds off: a melted,
  organic look, ε as a slider (0 = today's sharp folds). Cheap; the DE stays nearly safe (check for holes).
  An organic look, so an option beside today's sharp folds, not a new default → any time. **Candidate for step 44b.**
- **Surface patterns** (2026-12-01): after the loop, carve a small 3D pattern into the surface (gyroid,
  cells, layered noise): `d − amplitude × pattern(p × frequency)`. Keeps the shape, adds texture or greebles.
  Small amplitudes only, or the DE overshoots (needs a step factor, measure for holes) → with materials.
- **Orbit-trap grooves** (2026-12-01): feed the orbit trap the colouring already records back into the
  distance (`d −= strength × trap`), carving grooves and ridges that follow the fractal's own structure.
  Same DE caveat as surface patterns → any time, after smooth folding.
- **Twist that grows per iteration** (2026-12-05, for organic shapes): add a small extra turn on each
  iteration (iteration n turns n × angle), or one that depends on the distance from the centre, so
  straight struts curl like vines. A turn per iteration is still a rotation, so the DE stays safe; a
  position-dependent one needs a step factor (measure for holes) → any time, with smooth folding.
- **Noise warp before the folds** (2026-12-05, for organic shapes): push space by a slow, smooth 3D
  noise before the fold stack, so the symmetry bends gently and the shape looks grown, not machined.
  Unlike "twist and bend" it has no axis. Not an isometry: a step factor, slower renders (measure)
  → after smooth folding.
- **Uneven scale per iteration** (2026-12-05, for organic shapes): scale slightly differently on each
  iteration (a small ramp or wobble around Scale), so copies stop being exact miniatures of each other.
  The DE needs the running product of the scales instead of `scale^n` → any time.
- **Plane offsets** (Mandelbulber's `kaleidoscopic_ifs`; reading list): each fold plane gets a distance from
  the centre (Mandelbulber also has a rotation and strength per plane). Off-centre mirrors are still mirrors,
  so the DE stays safe (Hart, Appendix E); exact symmetry breaks, giving lopsided, more architectural forms.
  Model + uniforms → any time. **Candidate for step 44b.**
- **Fold-and-cut base shapes** (Knighty, Fragmentarium "Knighty Collection"; reading list): cut the base shape
  with the same mirror planes the stack folds by, giving a polyhedron that matches the chosen symmetry (and,
  with the free centre, its truncations). Pairs with "free centre" and ray's roundness → with the symmetry
  picker or the shape editor. **Candidate for step 44b.**
- Shape inversions (Gregg Helt, Bridges 2018; reading list): replace the sphere fold's inversion with a cube or
  blended shape → after the sphere fold.


## From gpucaster-mac

The owner's earlier port of Ryan Geiss's Gpucaster (https://github.com/dk-notice/gpucaster-mac;
Objective-C++ / AppKit, so ideas to rebuild in SwiftUI, not code to copy). Its sidebar UI was not in the
Windows original: Claude designed these elements in that port on its own initiative, without discussing
them with the owner (owner, 2026-11-30). So they are Claude's suggestions, not owner requests; treat them
as proposals to show the owner. Owner agreed to park these, 2026-11-30. The light ball and the lights named in plain words are built
(steps 21b and 23b).

- **Random lighting with a history strip**: one key (L) makes a random lighting; the last twelve stay as
  small pictures (4 × 3) in the sidebar, click one to go back, "Keep current" pins it. Makes randomizing
  safe, since a good result is never lost. Same pattern for Randomize / Mutate of the whole scene; the
  pictures need step 43's thumbnail renderer → **Planned: step 45.**
- **Speed number beside the speed switches**: its Experimental section shows passes per second right next
  to the toggles, so each one's gain is visible. Foldscape's corner key already shows ms per sample →
  with the parked quality modes (Rendering speed), shown beside the choice.

## Working on Foldscape

- **A control channel for Claude** (ray's MCP server, 2026-11-30): a small local socket or MCP server through
  which Claude sets values, runs menu commands and takes screenshots of the running app. Would cover what
  background computer use can't (pop-up menus, ⌘-shortcuts, slider drags; `docs/howto.md`), so fewer
  checks fall to the owner. Bigger job; testing benefit only → when on-screen checks get painful.

- **Profile the GPU, not only time it** (2026-12-02): so far speed work (18a) timed whole frames.
  Apple's command-line tools, installed with Xcode, show where the time goes: `metalperftrace`
  (performance traces and summaries), `gpucapture` (capture a running app's frame) and `gpudebug`
  (inspect a capture: resources, shader cost). Unlike the Xcode window, Claude can run these
  itself → use them in any speed step (Batch 3's noise and speed checks, Batch 7's double-float
  cost), then write how in `docs/howto.md`, "Timing a shader change", from real use.

**Checks between the model and the GPU** (the fresh-eyes review at the end of Batch 3, step 34d;
each point checked against the code). `EverySettingTests` guards the model (save, blend, clamp,
undo, resets), but nothing checks that a setting reaches the shader, so a forgotten line there
makes a slider that silently does nothing. Six points, all real, none a fault today:
- **Every setting reaches the uniforms:** for each path `EverySettingTests.settings(of:)` lists,
  change it alone and expect the uniforms' bytes or the `PipelineKey` to change, with an
  allow-list for settings that legitimately don't (the `*Uniforms+*.swift` initializers).
- **`Fractal.usesExtendedStack` is a hand-kept list** of the settings `DistanceEstimate.h` reads
  only under the `extendedStack` constant: a new megastructure option left off it does nothing on
  a plain shape. A GPU test: change each fractal setting alone and compare the distance estimate
  with the extended pipeline and the one the renderer picks.
- **The function-constant setup is copied** into `BoundingBallTests` and `ColourSourcesTests`
  (which never sets `foldsRepeat` or `extendedStack`): one `PipelineKey(for: Fractal)` and its
  constant values, used by the renderer and the test kernels.
- **The aspect ratio has two sources:** `generateRay` uses the resolution, the motion guide
  (`Guides.h`) `camera.aspect`. Every caller keeps them equal today; derive one from the other.
- **`SharedTypesTests` compares Swift's layout with numbers written by hand:** a test kernel could
  write Metal's `sizeof`/`offsetof` to compare instead (both sides compile `SharedTypes.h`, so a
  mismatch is unlikely).
- **The gradient is computed twice:** `GradientRamp` (the inspector's strip, blends) mirrors
  `gradientColour()` in `PathTracer.h`, and nothing checks that the two agree (the GPU one is only
  pinned by pictures).
→ **Planned: step 40** (the lanes batch's cleanup), the first two first.

**From an outside code review** (a fresh Claude session reading the GitHub repository, 2026-12-02;
checked against the code the same day). Claude's view on each is in brackets.

- **Inspector buttons that forget `FileMenu.afterEditing`** (41 calls): a new button without it loses a
  half-typed number. The review's fix (number boxes that send every change) is the bug step 3 found
  (one undo step per keystroke, the shape drawn at 0 while typing "0.6"), so not that. The buttons
  that forgot it were fixed (commit `8af14a2`); a source check in `InspectorCheckboxTests` for
  buttons is still to do → `docs/tweaks.md`.
- **Step numbers in code comments** (~200 mention "step N" or "owner asked"): the why and the maths are
  worth keeping; the history goes stale and belongs in git → a later cleanup step,
  one area at a time.
- **`MovieWriter` in `UI/`**: AVFoundation encoding, no Metal, no timeline; could move out of the UI
  layer. `VideoRender` stays in `UI/` because it holds the timeline, which the renderer must never see →
  with the next cleanup.
- **Not taken** (Claude disagrees; kept so they aren't raised again without new reasons):
  - Drop the older-file fallbacks and add a format version: the file already has `"version": 1` and
    refuses newer files, and there are three fallbacks (`forOlderFiles` on material, lighting, post),
    not 25; the owner decided 2026-11-30 that those stay.
  - A protocol for the renderer closures `MetalViewport` hands to `AppState`: that is the fixed
    architecture in `CLAUDE.md`; tests that need them supply their own.
  - Deep zoom before more features: placed after the formula settles (Batches 7–8), so the precision
    work is done once.
- **Looked at in the cleanup steps and left** (steps 20, 26), so they aren't raised again without a
  new reason:
  - A decode helper for the many `decodeIfPresent … ?? d.x` lines in the model: churn for little gain.
  - Moving the 128-sample cap during a final render out of `ViewportRenderer` into `MetalViewport`:
    stopping there to share the GPU is a renderer decision.
  - Removing `MovieWriter.Codec.fileType` / `fileExtension` now that
    `VideoRenderSettings.Format.movieContentType` picks mov or mp4 for the save panel: the writer
    needs its own answer for AVFoundation.
  - Batching Get Out's 26 probe directions into one GPU job: each direction backs off on its own,
    and it is a one-off action.
  - Renaming `DebugViewFocusProbe` and `ExtraLightUniforms.direction` (which holds a headlight's
    position): churn in a CPU/GPU struct; both are explained in comments.
  - Moving the file type (`contentType`, a `UTType`) and the GPU bytes per pixel off
    `FinalRenderSettings.Format` and `VideoRenderSettings.Format`: the Model rule forbids Metal and
    SwiftUI, and `UniformTypeIdentifiers` is neither; they are facts about the format, used by both
    other layers.
  - Replacing three concurrency patterns a review found sound: the GPU completion handler's hop to
    the main actor each frame (that hop is how "one frame in flight" is cleared), `MovieWriter`'s
    5 ms polling of `isReadyForMoreMediaData`, and its progress call per encoded frame.
  - Moving `onSurface()` out of `Marcher.h`: it only calls the distance estimate, so it doesn't
    break the formula boundary.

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
