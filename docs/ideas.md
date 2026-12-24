# Parked ideas

<!-- template:start intro -->
One line each, with what it relates to. Not part of the plan until promoted into `plan.md`
(`AGENTS.md`, "How we work"). Bugs are in [bugs.md](bugs.md) and tiny changes in [tweaks.md](tweaks.md), not here.
An idea promoted into the plan moves there: its details (measurements, sources, the owner's
words) go into the step's section of `plan.md`, and its line here is deleted. "Not taken" and
"Not wanted" hold one line each: what, a few words why, and the decision's tag. Longer reasoning
worth keeping goes in the feature page's "Decisions".
<!-- template:end intro -->

## Ideas from the galleries

Codex proposals (2026-12-22) after making *The Glass Tide* (294 studies) and *Meridian*
(436) with Foldscape's control channel. The owner asked to park these for discussion.
Codex's top picks are selective symmetry breaking and camera discovery.
[Scripted rendering](#scripted-stills-and-headless-rendering) would make it easier to
explore and compare hundreds of studies.

- **Selective symmetry breaking.** Light a single room in *House of Windows* while its
  hundreds of twins stay dark. Let a click on the surface place one spherical mask with
  radius and feather controls. Store its center in object space, before repetition and
  folding, so the accent stays on the specimen as it turns and appears only once. Blend
  color, finish or emission inside the mask, leaving geometry alone. Later, try selecting
  a whole branch by the first few fold decisions at the picked point. Check whether that
  selection stays meaningful as the shape morphs.
- **Camera discovery in [Vary](features/studio.md).** Many of *Meridian*'s best views were
  inside the form. Add Camera alongside Shape, Surface and Light. Keep the current view in
  the center and show eight different framings of the same scene. Try a grazing macro,
  a view through a gap, a chamber interior and a distant narrow-angle view. Use the existing
  surface and visibility probes to reject views inside solid material or facing empty sky.
  Let the user pin a view or adopt just its camera. Judge the grid by how different the
  compositions are, even when all eight pass the probes.
- **Photographic framing and focus.** Start with an aspect ratio lock shared by the
  [camera](features/camera.md) preview and [final render](features/final-render.md).
  A 4:5 portrait should keep its edges when a panel opens or the window changes size.
  Add roll for diagonals, lens shift to frame a tall facade with a level camera, and
  orthographic projection for architectural plates. For macros, try tilting the plane
  of focus across a specimen, then focus stacking between two picked depths to keep
  both the nearest ridges and the far side sharp. Check for halos around fine edges.
- **Independent light mixing.** Once a still settles, let the artist rebalance the key,
  fill and rim lights instantly. Try caching each light's contribution in linear light,
  including its bounces, and recombining before tone mapping. Keep sky and surface emission
  in the result. Start with intensity alone. Moving a lamp or changing geometry, materials
  or camera requires a fresh render. Compare with a full rerender at the new intensities
  and measure memory at 4K before extending this to more lights or color changes.
- **Surface weathering.** Combine existing [material drivers](features/surface.md) into
  an animatable wear mask. On a copper specimen, let patina gather in cavities while
  convex edges stay polished. Try dust on sheltered upward faces, lichen in recesses,
  worn gold leaf or a salt line near water level. One Age slider could spread the mask
  across a fixed pattern, changing color and roughness together without flicker.
- **Studio flags and black cards.** Give glossy black objects a readable outline against
  black. Place a rectangular flag between a lamp and the subject to cut part of its beam,
  or position a black card to draw a dark stripe in a reflection. Keep the card out of
  the camera's direct view. Test with a softbox reflected in polished gold. Both effects
  come from blocking light, so the renderer needs no negative light intensity.
- **Multiple independent fractals.** Suspend a small gold sphere inside a dark lattice,
  each with its own fold stack, placement and material. The parked shape editor combines
  parts *before* folding. Here two complete specimens share one camera and lighting rig,
  cast shadows on each other and appear in each other's reflections. Prototype two bounded
  objects first. Check nearest-hit material selection, picking and render cost before
  tackling unbounded repetition, a third object or animation.

### Pictures to try as the tools become available

Use these gallery concepts to judge the ideas above alongside the planned
[lighting and materials work](plan.md).

- *The Last Cathedral* — let one amber lamp pick out a distant chamber behind shafts of daylight.
- *The Museum of Extinct Life* — backlight a porous ivory skeleton so the thin edges glow while the core stays opaque.
- *The Mineral Kingdom* — hide a tiny light inside a crystal and see where it appears through the facets.
- *Black Gold* — separate polished gold, etched obsidian and rough basalt with one softbox and a black card.
- *The Deep* — keep a luminous reef legible through moving water as a second silhouette fades into the haze.
- *Bloom* — photograph a translucent branching fern with its nearest curl and farthest tendril both in focus.

## Exploring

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
  - Value strips on lane rows (After Effects' color strip, Live's curve over a closed track): the
    colors fading on Surface, a line of the distance on Camera. Parked from step 40 (owner agreed
    2026-12-05): a Surface key holds up to six plane colors, a gradient and a finish, so a strip
    has no one color to show, and the hover list already says what a key changes.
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
- **Mixes between unrelated symmetries vanish** (seen in 27c-3, rendering the Mixer page's pictures): the
  default scene mixed towards Sierpinski Octahedron shows nothing from about 25 % to 75 % (also from 40
  units away), towards Cathedral or Carved Cube nothing at 50 %; towards Coral and Sierpinski
  Icosahedron the halfway shape shows. Averaging fold-plane normals in list order doesn't give a
  symmetry, and the fold set loses its shape. Things to try: pair each plane with its nearest one on the
  other end instead of by list position; or blend the two fractals' distances, as the base-shape morph
  does (two fold stacks per sample, slower). Recorded as a known limit in `docs/features/mixer.md` →
  with Batch 5 (shape review): it is about how shapes blend, not about weights (moved from step 39,
  owner agreed 2026-12-05).
- **Quick look lighting mode** (owner asked, 2026-11-29): a non-path-traced shaded view for fast exploring,
  like the reference shader's preview lighting (soft shadows + ambient occlusion, or the cheaper step-count
  "fake AO"; one sample, no denoiser). Today's nearest: Bounces 1, Samples 16, or the Normals view. Only if
  exploring feels slow; measure against Bounces 1 first. A plain uniform beside the debug views, not a
  function constant → any step, if needed. Not built in 18; would go with the parked quality modes (Rendering speed).
- Morph slider in Base Shape: fine-tune or remove a morph that Keep Mix left (today only a note) → with
  the shape editor.
- **A one-line description under each section heading** of the inspector (ray, 2026-11-30). Not
  planned. (The same idea's hover text on every row was built in steps 34c and 34c-2.)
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
  redraws all key marks and ticks on every inspector edit. Step 40c-2's efficiency review (read
  from the code, not profiled) added: (4) each mark's hover text (`changeSummary`) is rebuilt on
  every ruler redraw, and the inspector's marks (`animatedPaths`, then `SettingMarks.covers` per
  row) on every inspector redraw: keep both per timeline; (5) the strip and the inspector each
  keep a `KeyChangeCache`, and a slider edit on a key misses both, so the JSON comparison runs
  about 8 times per mouse event: share one cache and keep each key's saved values; (6)
  `Timeline.moments(in:)` is built ~40 times per scrub event; (7) between keys each track blends
  the whole scene and copies only its part, and the lights' camera yaws are worked out even when
  no light follows the camera (an `@autoclosure` in `Blend.swift` would skip them). Step 40c-2
  took only the identical-result ones that add no state (the camera at the frame's own time
  worked out once, fewer rebuilds, cached track lookups).

- **Frames on a network share** (20b): `VideoFolder.finishedFrames` checks each frame's file one by one,
  2–3 times per start, on the main thread. Microseconds on the Mac's own disk; on a NAS share about a
  millisecond each, so a few seconds' freeze with thousands of frames. Fix: one folder listing, as
  `contents(comparedWith:)` already does → if videos ever go to the NAS.
- **Faster Making movie** (20b): decode 2–4 PNG frames ahead in parallel (decoding a 4K PNG probably costs
  more than the hardware encode). Not measured; the movie step is short next to rendering.
- **Final render tiles side by side** (20b, speculative): one job's tiles go in separate GPU passes, so each
  tile's slowest rays leave cores idle; one concurrent pass for all of a job's tiles might gain a few
  percent, same picture. Measure first.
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

## Look

- Soft fold-colour edges (blend the top two planes near a tie) if the hard patch edges ever look harsh → materials pass.
- A football with dark pentagons (colour by which face a point lands on, not by fold plane) → materials pass.
- Guide images averaged over many lens samples (they're one lens sample today), if wide-aperture grain in
  the denoised still ever bothers → lens. Step 15: with aperture 0.04 the denoised error rises from 4 to
  8 samples, likely because sharp guides meet a blurred picture; and the window's fade is ~4 % worse than
  raw between ~48 and 128 samples there. Ending the fade sooner for wide apertures was dropped from step
  16 (owner, 2026-11-30): a few seconds while settling. Measure with `SampleSheets` if it comes back.
- **HDR video** (Claude suggested, owner agreed to park, 2026-11-30): HEVC 10-bit with the HDR highlights,
  as the HEIC stills have (HLG or PQ). Needs 16-bit frames and the HDR stretch per frame → any time (video is built).
- **Headlight off to one side** (parked with step 29's beam): a headlight held to one side of the
  view or aimed away from it (step 29b carries it straight ahead only) → if wanted.
- **Click to light a spot** (product renderers such as KeyShot; Claude suggested, owner parked
  2026-12-01): click the surface and the selected light swings so that spot is lit (or its shadow falls
  there). The focus probe already finds the clicked point. Left out of step 23 (owner agreed 2026-12-01): a later option for 23b's selected light.
- **Finer gradient bands**: weighting later iterations more in the orbit average turned the colour
  noisy, then flat (13b); understand why before offering a "band size" slider → materials pass.
- **External HDRI environment maps (`.hdr`/`.exr`), procedural studio dome, and local studio softboxes** (dropped/deferred from Step
  65, owner 2026-12-22): external HDRI files add 2D importance-sampling CDF/MIS complexity, a new
  `AGENTS.md` Exposure boundary, external file-path management, and poor Mixer/Timeline morphing,
  and NEE-only large local softboxes add highlight noise on mirrors without BSDF-to-light MIS.
  Revisit only if refractive glass (Step 67) or chrome specimens want sharp studio reflections—a
  lightweight procedural studio dome (math softbox panels in `sky()`, zero external files, smoothly
  blendable) is the cleaner mechanism since mirror bounce rays already sample `sky()` cleanly.

## Shapes and formulas

- **Shape editor** (owner asked, 2026-11-29): build the base shape from several parts instead of picking one.
  A list of parts (box, bevelled box, sphere, cylinder, capsule, ring, cone, octahedron, prisms, slab), each
  with size, position and rotation, combined by join, cut, intersect or smooth blend; shell (hollow with a
  wall thickness) and rounding on any part; a material per part. Saved in the scene, undoable. Shader side: a
  fixed maximum part count read from uniforms (a loop, not a function constant, unless measured otherwise);
  the bounding radius from the parts' extents. Gives the megastructure's two-part tiles (slab + ring).
  Reference: Inigo Quilez's 3D distance functions and operators. **Batch 9 candidate** (Architecture).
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
- Formula families: Mandelbox, pseudo-Kleinian (porous, sponge-like) and Mandelbulb (power q, default 8;
  optional Julia mode). Own settings panel; only `distanceEstimate()` changes. The first real test of the
  formula boundary → after the planned steps.
- Hybrid formulas: alternate KIFS and Mandelbulb (or Mandelbox) iterations, as Mandelbulber does → after a second formula family exists.
- **Detail that grows as you zoom** (ray, 2026-11-30): add iterations where pixels can resolve them (up to
  ~24), larger copies unchanged. Iterations are a function constant here, so this needs a uniform loop or a
  per-distance choice: measure first. **Planned: Batch 7.**
- **Architectural formulas** (ray's "originals", 2026-11-30): Octet Truss of Trusses (a space frame whose
  struts are finer space frames), Quasicrystal Rooms (icosahedral rooms, five-fold rose-window walls),
  Möbius Cathedral, Labyrinth Sponge, Screw Sponge, Nil Staircase. Each is its own formula with a derived
  distance estimate on its ray page → after the second formula family; meanwhile inspiration for presets.
- **Sphere fold and box fold in the fold stack** (Syntopia part VI; reading list, 2026-11-30): optional steps
  beside the plane mirrors: box fold `clamp(p, −L, L)·2 − p` and sphere fold (inversion inside a radius). They
  aren't mirrors, so the DE needs Buddhi's running derivative (`dr = dr·|scale| + 1`). Reaches Mandelbox,
  Kali-like and pseudo-Kleinian shapes as **options on the one formula** (as 11b did for the megastructure), so
  the mixer blends into them: a cheaper first step than separate formula families. Likely a function-constant
  question: measure. (47a done; 47b optional in step 49.)
- **Twist that grows per iteration** (2026-12-05, for organic shapes): add a small extra turn on each
  iteration (iteration n turns n × angle), or one that depends on the distance from the centre, so
  straight struts curl like vines. A turn per iteration is still a rotation, so the DE stays safe; a
  position-dependent one needs a step factor (measure for holes) → any time, with smooth folding.
- **Noise warp before the folds** (2026-12-05, for organic shapes): push space by a slow, smooth 3D
  noise before the fold stack, so the symmetry bends gently and the shape looks grown, not machined.
  Unlike "twist and bend" it has no axis. Not an isometry: a step factor, slower renders (measure)
  → after smooth folding.
- **Fold-and-cut base shapes** (Knighty, Fragmentarium "Knighty Collection"; reading list): cut the base shape
  with the same mirror planes the stack folds by, giving a polyhedron that matches the chosen symmetry (and,
  with the free centre, its truncations). Pairs with "free centre" and ray's roundness → with the symmetry
  picker or the shape editor. **Candidate for step 44b.**
- Shape inversions (Gregg Helt, Bridges 2018; reading list): replace the sphere fold's inversion with a cube or
  blended shape → after the sphere fold.
- **Non-symmetric Branching (Similarity) IFS** (owner asked, 2026-12-22): 2–4 independent child
  similarity transforms (position, rotation, uniform scale—no shear, so distance bounds stay tight)
  evaluated inside `distanceEstimate()` via a small thread-local stack with bounding-sphere
  branch-and-bound pruning (practical depth ~6–8). Unlocks truly asymmetric branching trees, ferns,
  shells, and coiled bone curls (like Tamas Melykuti's `lLbvV` / `NERng`) while keeping every
  existing renderer, material, cutout, DoF, and probe feature intact; expect ~3–8× slower GPU time
  from thread divergence and a dedicated Inspector UI for per-branch transforms → future batch after
  Batch E (full unconstrained affine IFS with shear/BVH stays out of scope).


## From gpucaster-mac

The owner's earlier port of Ryan Geiss's Gpucaster (https://github.com/dk-notice/gpucaster-mac;
Objective-C++ / AppKit, so ideas to rebuild in SwiftUI, not code to copy). Its sidebar UI was not in the
Windows original: Claude designed these elements in that port on its own initiative, without discussing
them with the owner (owner, 2026-11-30). So they are Claude's suggestions, not owner requests; treat them
as proposals to show the owner. Owner agreed to park these, 2026-11-30. The light ball and the lights named in plain words are built
(steps 21b and 23b).

- **Speed number beside the speed switches**: its Experimental section shows passes per second right next
  to the toggles, so each one's gain is visible. Foldscape's corner key already shows ms per sample →
  with the parked quality modes (Rendering speed), shown beside the choice.

## Working on Foldscape

### Scripted stills and headless rendering

The owner OK'd parking `--render` and render reports on 2026-12-22. Codex recommends the
following order after making the [two galleries](#ideas-from-the-galleries). All new
commands below are proposals. Step 65a-2 supplies `probe-center` and `patch`, and Step 65d
supplies exact-size `render`.

The [control channel](features/control-channel.md) can run
hundreds of studies at exact pixel sizes today. The payoff below is unattended batch runs and
automated screening. GPU speed gains are unmeasured.

1. **Batch jobs in one running instance.** Start with an external script reading a JSON
   list of jobs and sending commands sequentially. Give each job a fresh base (preset,
   file or default scene), optional sparse `patch` and separate camera settings, output
   path, dimensions and samples. Record each result so a failed job can be retried.
   Reuse the renderer and compiled pipelines across jobs. Check that one job's edits
   never leak into the next. Try a real gallery run here before deciding on stage 2.
2. **Add a windowless launch path if keeping a window open still gets in the way.**
   `Foldscape --render scene.foldscape --out pic.png --size 1680x2100 --samples 512`
   or a batch manifest would run the same export without opening a window, starting a
   socket or touching interactive preferences and recovery files. Settle who creates
   the renderer outside `MetalViewport`, how Metal startup errors reach stderr and how
   cancellation and exit status work. Keep one renderer per batch. Check output parity
   with `scripts/control.sh render` and measure cold startup and total batch time separately.
3. **Optional render reports.** Flag empty frames, cameras inside solid material, clipped
   whites and crushed blacks. Report shape, ground and sky coverage, mean brightness
   and estimated noise beside the image. These problems accounted for about a third of
   the 2026-12-22 preset showcase fix rounds. Keep flags advisory so a deliberately dark
   image such as *Night Arcade* survives. Reports can also run with stage 1 alone.
4. **Tools for exploring variations.** Try `--sheet` for captioned grids,
   `--sweep <setting>=<from>:<to>:<steps>` for one changing value (see `RangeSheets`),
   and `--vary N --seed S` for repeatable Mutate/Vary searches with visibility checks.
   Label each cell with its job ID so a favorite can be rendered full-size from the
   saved scene. Try `--auto-frame`, `--focus-center` and `--touch-ground` as opt-ins.

Parked beside Step 65c-2 ([plan.md](plan.md)), for when they are missed: pointer drags, clicks and
scrolls in the picture (orbit, a light drag, double-click focus), and a surface probe at any
pixel, not only the middle (owner OK'd parking, 2026-12-22).

**Only some pictures from `scripts/docs-pictures.sh`** (Gemini, after Step 65b, 2026-12-22): it
reported about 3.5 minutes to add two feature pictures, because the script renders every preset
at 512 samples each time. An option naming the pictures to render would suit a step that only
adds some. A step that changes the path tracer still needs the full run: that run is the check
that no existing picture changed.

Other parked conveniences include a model-generated setting list with ranges, defaults
and descriptions, warnings for clamped edits, denoised low-sample drafts and a canonical
preset writer (see `writePresetsOut`). Keep scene decoding and clamping in `SceneFile`,
apply edits through `ScenePatch` and write only to destinations the caller chooses.
If a client needs MCP, wrap the existing tools externally.

### Profiling and code cleanup

- **Kernels take long to compile, the 4D slice's above all** (measured 2026-12-24; baseline and
  what was tried and dropped: `docs/features/rendering.md`, "The window never compiles a kernel
  itself"): `1.4 s` plain, `3.7`–`7.1 s` for Menger fold with mid-fold split planes, `72.5 s` for
  the slowest 4D combination timed. The window no longer hangs meanwhile, but the old picture
  stays that long, and it sets the length of a cold test run. The cause: the distance function
  and the marcher are copied into every place the path tracer uses them. Tried on scratch copies,
  compile time only (render speed and bit-identical pictures not checked):
  - 4D kernels carry the 3D loop too: `evaluateDistance()` and `colourSources()` test
    `hasSlice4D && fractal.sliceParams4D.w != 0.0`, and both come from the same Boolean. Testing
    the function constant alone: `72.5 → 40.0 s`.
  - `noinline` on four functions that run at most once per hit (`subsurfaceRandomWalk`,
    `volumetricFogLight`, `surfaceCurvature`, `microBumpNormal`): plain `1.4 → 1.0 s`, Menger with
    split planes `3.7 → 1.9 s`, with fold repeats `7.1 → 2.8 s`.
  - Both together: the slowest 4D kernel `72.5 → 7.9 s`.

  Not tried: `noinline` on `iterate4D()` alone and on the other once-per-hit code (the glass
  interior march, the debug views, `translucencyLight`), and not unrolling the fold-pass loop
  (`MaxFoldPasses`), which may be why fold repeats double the compile. Each needs a timing run
  (`docs/howto.md`, "Timing a shader change") and the check that no picture changes. Smaller
  kernels would also shrink the binary archive.
- **A fallback kernel with every option on, drawn while the exact one compiles** (2026-12-24, not
  taken up): any edit would show at once. It needs the plane count as a uniform (it is only a
  function constant), a run-time off switch for every option, and it is the slowest kernel to
  compile, once per build. Worth a look only if waits stay long after the kernels are slimmed.
- **Two generations of the binary archive** (2026-12-24, not taken up): a full archive is deleted
  whole at the next launch. Reading from a current and a previous file and rotating them would
  keep the kernels in use. Unneeded while the `512 MB` ceiling is out of reach.
- **More of a cold test run could overlap the kernel compiles** (2026-12-23, test warm-up; not
  taken up): a test that renders still waits on the main thread for its kernel, so the other
  tests wait with it until the compiles end. The other GPU tests in `Slice4DTests` and
  `SafeDistanceTests/random4DSlicesNeverOvershoot` were seen waiting this way; they could compile
  first without blocking, as the unfold-loop test does (`docs/howto.md`, "Writing a test"). The
  test-only check kernels are not warmed at all. Guess: `10`–`20 s` of a `90 s` cold run.
- **`Slice4DTests`' unfold loop over every built-in preset costs about ten of the slowest
  kernels** (2026-12-23; the owner's call, nothing changed): it checks that each preset stays
  solid at 12 angles with the 4D slice on, a combination no preset ships with. Checking a few
  presets chosen for their different options instead would cut the compile work of a cold test
  run by roughly a third, at the cost of that coverage.

- **Profile the GPU, not only time it** (2026-12-02): so far speed work (18a) timed whole frames.
  Apple's command-line tools, installed with Xcode, show where the time goes: `metalperftrace`
  (performance traces and summaries), `gpucapture` (capture a running app's frame) and `gpudebug`
  (inspect a capture: resources, shader cost). Unlike the Xcode window, Claude can run these
  itself → use them in any speed step (Batch 3's noise and speed checks, Batch 7's double-float
  cost), then write how in `docs/howto.md`, "Timing a shader change", from real use.

**Checks between the model and the GPU** (the fresh-eyes review at the end of Batch 3, step 34d).
Four were built in step 40c-1 (`SettingReachesGPUTests`, `ExtendedStackTests`, one
`PipelineKey(for:)` for the renderer and the test kernels, `GradientAgreementTests`;
`docs/testing.md`). Two were looked at and left, so they aren't raised again without a new reason:
- **The aspect ratio has two sources** (`generateRay` uses the resolution, the motion guide
  `camera.aspect`): every caller keeps them equal, and deriving one from the other could change a
  float's last bit, which a cleanup leaves alone (`docs/howto.md`, "Checking a cleanup").
- **`SharedTypesTests` compares Swift's layout with numbers written by hand** rather than Metal's
  own `sizeof`/`offsetof`: both sides compile `SharedTypes.h`, so a mismatch is unlikely.

**A guard from step 40d's fresh-eyes review** (parked; not a bug today; its partner, a test for
a new `SceneDocument` part, is built: `EveryDocumentPartTests`):
- **`SettingReachesGPUTests` copies the renderer's uniform building by hand** (`sent`), held only
  by a rule in `state.md`: one function both `Renderer.encodeSample` and the test call would end
  the copy.
- **`MetalViewport.updateNSView` keeps a hand-maintained tuple of observed render inputs** (Batch A fresh-eyes review, 2026-12-20): adding a new observed viewing property to `AppState` without adding it to `MetalViewport.updateNSView` would fail to wake a converged, paused `MTKView`. A grouped viewing-options snapshot (keeping `OrbitBenchmark` flat) would eliminate the manual list.
- **Shader & pipeline cleanups** (Batch B focused + unsteered reviews, 2026-12-20; `Foldscape/Shaders/DistanceEstimate.h`, `Foldscape/Renderer/Renderer.swift`):
  1. **Compile-time unified `iterate<bool is4D, bool trackCrease>`:** merge the ~130-line duplicated 3D/4D KIFS loop via Metal template specialization (zero runtime branch cost; benchmark and verify bit-identity).
  2. **Shader register pressure & `setBytes` headroom:** measure `renderSample` register pressure from `trackCrease` double-inlining, `foldThroughDetailPlanes`'s unconditional `MaxFoldPasses` loop, and `preRotations[i]` indexing, and keep an eye on the 4 KB `setBytes` ceiling as Batch D grows `MaterialUniforms`. (`FunctionConstantIterations` was re-measured and dropped in Step 62, cutting pipeline combinations 21× and capping `PipelineCache` on disk (now 512 MB) and at 512 new entries per launch.)
- **CPU/GPU bounding-formula duplication & tautological echo tests** (Batch C fresh-eyes review, 2026-12-21; `Foldscape/Model/Fractal.swift:211`, `FoldscapeTests/MengerAndScheduleTests.swift:262`, `FoldscapeTests/SpaceWarpTests.swift:197,227`): `Fractal.unwarpedEstimatedBoundingRadius` mirrors `DistanceEstimate.h` internals (`k/3` fillet, 4D fold-pass counts, 4D box-fold radius) by hand, while three GPU tests only check that `DistanceEstimate.h`'s `boundingRadius()` echoes back `FractalUniforms.boundingRadius` (real geometric conservatism is checked by `BoundingBallTests`); consider replacing the echo tests (with owner OK) with a direct `isUnbounded` ↔ `hasSpaceWarp` function-constant gating test and cross-checking shared formula constants.
- **Cross-layer types between `Renderer/` and `UI/`** (Batch C fresh-eyes review, 2026-12-21; `Foldscape/Renderer/PreviewSize.swift`, `OrbitBenchmark.swift`, `Renderer+CameraProbes.swift`, `UI/VideoRender.swift`): move plain preference/value types (`PreviewResolution`, `PreviewFrameRateFloor`, thumbnail constants) into `Model/`, keep `OrbitBenchmark` env/file/quit orchestration and `Mutation` retry policy out of `Renderer/`, and route `VideoRender` frame encoding through `FinalRender` or a `MetalViewport` closure (fits alongside Step 68a or the Polish batch).
- **Standardize discrete-feature blend policy in `Blend.swift`** (Batch B focused review, 2026-12-20; `Foldscape/Model/Blend.swift`): decide whether discrete topology toggles without a neutral parameter (`boxFold`, `mengerFold`, `midFoldSplit > 0`, one-sided non-`.same` `IterationSchedule`) should switch once at 50 % via `Blend.choice` (matching `SpaceWarp` and both-enabled `IterationSchedule`) instead of popping on at 0.1 % / off at 99.9 %, and check `Cutout.blend`'s retraction radius under unbounded `SpaceWarp` repetition.

**From an outside code review** (a fresh Claude session reading the GitHub repository, 2026-12-02;
checked against the code the same day). Claude's view on each is in brackets.

- **Step numbers in code comments** (~200 mention "step N" or "owner asked"): the why and the maths are
  worth keeping; the history goes stale and belongs in git → a later cleanup step,
  one area at a time. Done in step 40c-2 for Batch 4's own timeline, lane, mark and mixer-weight files
  ("files from before step 37a" stays: it names a file format); `AppState`, the `Inspector` files,
  `MixLabel`, `CameraPath` and the rest of the code still have them.
- **`MovieWriter` in `UI/`**: AVFoundation encoding, no Metal, no timeline; could move out of the UI
  layer. `VideoRender` stays in `UI/` because it holds the timeline, which the renderer must never see.
  Left in step 40c-1 (Claude's view): the three layer folders are fixed, and neither Model (no
  frameworks) nor Renderer (the Metal objects) fits a video encoder better.

## Not taken

Points from code reviews and cleanups that were looked at and left; kept so they aren't raised
again without a new reason. One line each.

- Drop the older-file fallbacks and add a format version: files already carry `"version": 1`, and the three `forOlderFiles` stay (owner, 2026-11-30).
- A protocol for the renderer closures `MetalViewport` hands to `AppState`: that is the fixed architecture in `AGENTS.md` (outside review, 2026-12-02).
- A decode helper for the many `decodeIfPresent … ?? d.x` lines in the model: churn for little gain (steps 20, 26).
- Moving the 128-sample cap during a final render out of `ViewportRenderer`: sharing the GPU is a renderer decision (steps 20, 26).
- Removing `MovieWriter.Codec.fileType` / `fileExtension`: the writer needs its own answer for AVFoundation (steps 20, 26).
- Batching Get Out's 26 probe directions into one GPU job: each backs off on its own, and it is a one-off action (steps 20, 26).
- Renaming `DebugViewFocusProbe` and `ExtraLightUniforms.direction`: churn in a CPU/GPU struct; both are explained in comments (steps 20, 26).
- Moving `contentType` and bytes per pixel off the render `Format` types: `UniformTypeIdentifiers` is neither Metal nor SwiftUI, and both other layers use them (steps 20, 26).
- Replacing the per-frame main-actor hop, `MovieWriter`'s 5 ms polling and its per-frame progress call: a review found all three sound (steps 20, 26).
- Moving `onSurface()` out of `Marcher.h`: it only calls the distance estimate, so the formula boundary holds (steps 20, 26).
- Crossfading a material driver's source between two blended ends: two source evaluations a hit; it switches at 50 % (`features/mixer.md`; review 2026-12-21, owner not yet asked).
- One shared `warpPoint()` for the Space Warp chain of the distance and the colors: the two differ, and merging could change a float's last bit (`ColourSourcesTests` holds them in step; recommended, owner OK'd, 2026-12-22).
- Separate sphere-fold radii for main and detail iterations: two more uniforms read every iteration; the shared radii blend (`features/mixer.md`; review 2026-12-21, owner not yet asked).

## Not wanted

Kept so they aren't suggested again; the owner decided against them.

- Over-relaxed sphere tracing, MetalFX frame interpolation and two frames in flight: measured in
  18a, little or no gain for a frame of lag (owner, 2026-12-01; `features/rendering.md`, Decisions).

- Motion blur (dropped as 14c, owner 2026-11-30: dislikes it in games, renders mostly at 60 fps): each
  sample at a moment within the shutter, per-sample scene on the CPU, no shader change. Only if a fast
  clip at 24/30 fps ever strobes → video.
- Denoised video drafts (dropped as 14d): quicker but smeared and can flicker; raw 12–16 samples
  already look finished (owner, 2026-11-30; `features/rendering.md`, Decisions).
- Thermal / Low Power governor: the window already idles and shrinks its moving picture, and a
  silent sample cap would look like a bug (owner, 2026-12-01; `features/rendering.md`, Decisions).
- A mixer with more than two channels: averaging several fractals tends to mush; step 39 added a
  weight per track (owner, 2026-12-06).
- Floating tool windows: left out of 12c's one-window layout (owner, 2026-12-06).
- A patterned headlight beam (a stencil or "gobo" in front of the light, as stage lights have)
  (owner, 2026-12-06).
