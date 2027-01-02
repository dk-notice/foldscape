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
- **Surface weathering.** Combine existing [material drivers](features/surface.md) into
  an animatable wear mask. On a copper specimen, let patina gather in cavities while
  convex edges stay polished. Try dust on sheltered upward faces, lichen in recesses,
  worn gold leaf or a salt line near water level. One Age slider could spread the mask
  across a fixed pattern, changing color and roughness together without flicker.
  - **Beyond the Material Mask** (the [Surface review](research/surface-review.md), UI-033
    and UI-034; recommended, owner OK'd, 2026-12-26). The mask itself, one band that
    Roughness, Metal and Coat follow, with a grayscale view, a soft edge and unlinking, is
    [Steps 70e-1 and 70e-2](finished.md) (built). Still parked: an edge broken into flecks,
    the gradient following the same boundary, mineral bands showing through a thin patina,
    and two patterns combined (Curvature with Veining for worn gold leaf).
- **Multiple independent fractals.** Suspend a small gold sphere inside a dark lattice,
  each with its own fold stack, placement and material. A shape editor (not wanted, below) would combine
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
  where each has its source; not part of Batch 4; weighed in Step 73-1's walkthrough and left
  parked, as new features and not part of the inspector redesign: recommended, owner OK'd,
  2026-12-28):
  - Behaviors on a lane: Spin, Sway, Breathe as bars with a speed and an amount, added on top of the
    keyed value (Apple Motion, Cavalry, EffectCraft's behavior presets, Cinema 4D's Vibrate tag). A
    Spin adds on top of full turns without clashing.
  - Modulation on top of keyed values: a relative wobble (Live's clip modulation; Massive and FM8 show
    it as a ring round the knob).
  - Oscillators on one parameter (asked for by a control-channel user, 2026-12-24; a concrete
    form of the two above): a wave shape, frequency, amplitude and phase, added to the keyed value
    after the tracks blend, written through `CurveParameter`'s per-setting get and set. A pure
    function of time, so renders repeat, and whole cycles per clip loop seamlessly. Guess: one step
    for the model, playback and control channel, a second for bars on the lanes.
  - Independent curves per parameter (same request, 2026-12-24): today a key holds its whole
    track, so keying the sun's height also pins its turn and color; the curve editor plots one
    parameter but edits the track's keys. Cheap way: a parameter split off from its track with a
    key list of its own that overrides the track's value, on the same after-blend layer as the
    oscillators (so build those first; guess: two to three steps with the curve editor and control
    channel). Full way, keys per parameter everywhere, rewrites the timeline model, the file
    format, Auto-Key, the lanes and the control channel's key commands: not worth it.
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
- Optional video denoising that keeps fine detail (asked for by a control-channel user,
  2026-12-24; reopens "Denoised video drafts" below, dropped as 14d because the MetalFX denoiser
  smeared and flickered). A better denoiser means a third-party library (not taken) or a
  frame-to-frame one of our own (research, result uncertain). The cheap trial: an optional
  part-denoised, part-raw blend on video frames, judged by eye on a real clip.
- Iterations step one level of detail at a time in an animation (12a's blend rules: whole numbers
  are rounded); fading between levels needs a shader change → only if it shows in a clip.
- **Mixes between unrelated symmetries vanish** (seen in 27c-3, rendering the Mixer page's pictures): the
  default scene mixed towards Sierpinski Octahedron shows nothing from about 25 % to 75 % (also from 40
  units away), towards Cathedral or Carved Cube nothing at 50 %; towards Coral and Sierpinski
  Icosahedron the halfway shape shows. Averaging fold-plane normals in list order doesn't give a
  symmetry, and the fold set loses its shape. Things to try: pair each plane with its nearest one on the
  other end instead of by list position; or blend the two fractals' distances, as the base-shape morph
  does (two fold stacks per sample, slower). Recorded as a known limit in `docs/features/mixer.md`.
  Parked (owner, 2026-12-24): it is about how shapes blend, not about weights.
- **Quick look lighting mode** (owner asked, 2026-11-29): a non-path-traced shaded view for fast exploring,
  like the reference shader's preview lighting (soft shadows + ambient occlusion, or the cheaper step-count
  "fake AO"; one sample, no denoiser). Today's nearest: Bounces 1, Samples 16, or the Normals view. Only if
  exploring feels slow; measure against Bounces 1 first. A plain uniform beside the debug views, not a
  function constant → any step, if needed. Not built in 18; would go with the parked quality modes (Rendering speed).
- **A one-line description under each section heading** of the inspector (ray, 2026-11-30).
  Weighed in Step 73-1's walkthrough and not built (recommended, owner OK'd, 2026-12-28):
  every row has hover text (steps 34c and 34c-2), and a line under each heading costs height
  at the inspector's narrowest, 280 pt.
- **More for the inspector's slider** (built in step 28a: the one-strip bar with fine control and fill from
  zero; `docs/features/inspector.md`). Left out, parked:
  0. Scroll to nudge a number tile while the pointer rests on it (left out of step 68b,
     recommended, owner OK'd, 2026-12-25: the tile has drag, Option, typing and arrow keys). It
     must not fight scrolling the inspector: only with Option held, or only after resting on the
     tile. SwiftUI's scroll events are limited on the Mac, so it needs a small AppKit piece, as
     the viewport has. Technique: CompactSlider's `+ScrollWheel.swift`
     (https://github.com/buh/CompactSlider, MIT).
  1. A dial-style slider (scale moves under a fixed handle) for looping values (angles, sun azimuth,
     Gradient Offset); two handles for the video dialog's seconds from/to.

## Camera

- A golden spiral among the composition guides (2026-12-31, left out of step 76): it has four orientations, so it needs a way to pick one (a second click cycling them, say) → only if missed ([Composition guides](features/composition-guides.md)).
- Fly camera mode (WASD + mouse-look), speed scaled by the distance estimate so it slows near surfaces.
  ray does this (slows to at most 3× the distance ahead per second, stops short) and it's its main
  way into crevices → only if deep interior presets like `Bioluminescent Cavern` feel cramped
  with orbit, Shift-pan, scroll-toward-pointer and `Get Out`.
- Fly-through path with a tunnel carved along it so the camera never hits geometry (the megastructure's
  fly-through) → with the fly camera.
- **Deep-zoom precision** (parked, owner, 2026-12-24): past about 14 iterations at scale 2.75 (more at
  lower scales) `float` runs out, and from 10⁻⁵ away the close-up turns flat and blocky (measured,
  `docs/features/shape.md`). The routes past it (ray-march basics, a double-float hybrid to about
  10⁻¹², perturbation beyond), their sources and a check against the code are in
  `docs/research/deep-zoom-precision.md`. The double-float route is built only if the 10⁻⁵
  wall gets in the way of making pictures; perturbation is dropped ("Zoom forever", Not wanted). A route that needs no extra precision: "Endless zoom from
  self-similarity" (below). New since that decision (owner found it, 2026-12-27): Fractal Lab, a
  browser app, zooms a Mandelbox and a Mandelbulb to ×10²⁰ with 3D perturbation, so it can be
  done in real time; what its script shows is in the research page, "What existing programs do".
  Not a reason by itself to reopen perturbation: the owner's call.
- **Endless zoom from self-similarity** (owner asked, 2026-12-26; untested: worked out by reading
  `DistanceEstimate.h` and the presets, nothing run or rendered): the fold stack repeats itself
  exactly at every level, each one Scale times smaller, so a zoom of one level can end on the
  picture it started from. A different and much simpler route than the ones under "Deep-zoom
  precision" (above): it needs no extra precision, and it doesn't reopen "Zoom forever" (Not wanted),
  which was perturbation.
  1. **A seamless zoom loop.** Probably needs no code.
     - With no rotation step, pre/post transform, sphere fold or Space Warp, the point every
       iteration shrinks towards is the Center setting, when it lies in the fold wedge, as the
       symmetry presets' centers do. For Fractal Dodecahedron that is (0.618, 0, 1.618) at
       Scale 2.75.
     - Two Camera keys with the target on that point, identical except Distance: d and d / Scale.
       Linear timing, Loop on. Camera distance already blends on a log scale
       ([camera.md](features/camera.md)), so the zoom rate is constant across the seam.
     - Expected limits: the far background and the silhouette don't match at the seam (start
       close, or use a dark backdrop); fog, depth of field, the ground and local lights have fixed
       sizes and must be off; the last frame is one level of detail short, so Iterations must be
       high enough that the finest level is under a pixel.
     - Other targets, or scenes with a rotation, need the similarity's fixed point and a matching
       turn per loop. The orbit camera has no roll, so the turn may have to go on Placement.
     - First step if promoted: try it by hand or through the
       [control channel](features/control-channel.md) (two `key add camera@…` commands) and judge
       the seam by eye.
  2. **An endless descent with changing scenery.** A real project; only worth planning if the
     loop looks good.
     - Re-basing: each time the camera has sunk one level, rescale it to ordinary size and shift
       the iteration window, so `float` precision never runs out. Fold settings could drift with
       depth so the scenery evolves.
     - Needs the fly camera (above), "Detail that grows as you zoom" (Shapes and formulas), and
       every sized setting (fog, lights, lens, ground) scaling with the camera. The far
       background becomes inexact after re-basing and needs fog or darkness. Not valid with the
       sphere fold or Space Warp.

## Rendering speed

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
- **A built-in preset that holds the whole Backlit Coral look** (Claude suggested, 2027-01-01,
  Step 90; the owner has not answered): the mood sets only the lights and the sky, so the
  close-up of thin parts, Subsurface with Directionality and any fog must come from the scene.
  Only a preset can hold those. A Lumen gallery scene with thin fins or petals is the likely
  start (`FoldscapeTests/MoodScenes/`) → with the softbox moods of Step 98, or any time.
- **HDR video** (Claude suggested, owner agreed to park, 2026-11-30): HEVC 10-bit with the HDR highlights,
  as the HEIC stills have (HLG or PQ). Needs 16-bit frames and the HDR stretch per frame → any time (video is built).
- **Finer gradient bands**: weighting later iterations more in the orbit average turned the colour
  noisy, then flat (13b); understand why before offering a "band size" slider → materials pass.
- **External HDRI environment maps (`.hdr`/`.exr`)** (dropped from Step 65, owner 2026-12-22;
  talked through again and kept parked with these notes, owner, 2026-12-27): image
  files add 2D importance-sampling CDF/MIS complexity, a new `AGENTS.md` Exposure boundary, external
  file-path management, and poor Mixer/Timeline morphing. The studio dome and softboxes deferred
  with them are now planned ([plan.md](plan.md), Steps 93–98 and 113–114).
  - **What it would add.** Mostly reflections: metal, polished, coated and glass surfaces look
    like what they reflect, which today is a horizon-to-zenith fade and a sun. Also a whole
    lighting rig in one pick (many sources of different color and size, relit by rotating the
    map), and a fractal standing in a real place, lit to match the backdrop behind it.
  - **Where it adds little.** Matte surfaces (diffuse light averages the map, so a photo and a
    three-color fade give nearly the same picture), and insides and deep crevices, which see
    almost none of the sky.
  - **What it costs.** A small bright sun in a map is rarely found by a random bounce, so every
    surface sparkles until the map is importance-sampled (a table of its bright parts, built when
    the map loads). Glitter smoothing doesn't stand in for that: it roughens the surface where
    detail is finer than a pixel, and here the surface isn't the cause. A scene lit by the user's
    own file looks different on a Mac without the file; built-in maps avoid that but add megabytes
    and need free-licence sources (Poly Haven's are CC0). **Guess, to check first:** Apple's
    ImageIO decodes both `.hdr` and `.exr`, so no decoder of our own.
  - **If it comes back:** after the softboxes and the studio dome, which give most of the
    reflection gain with no files and no new noise. The map's sampling would sit beside
    `extraLightReach()` (step 77), which places the extra lights. A first version: a few built-in maps with
    rotation and brightness; the user's own files later. Fractal Lab has both
    ([references.md](references.md)).
- **A brushed highlight** (the [Surface review](research/surface-review.md), UI-032; parked,
  recommended, owner OK'd, 2026-12-26): the Brushed Steel preset is Metal 1 with Roughness
  0.45, with no highlight stretched along a grain. That needs a grain direction at every
  point, which a fractal surface doesn't have, so one would have to be invented first → if
  wanted.
- **Height and thickness as material drivers** (the Surface review, UI-034; parked,
  recommended, owner OK'd, 2026-12-26): moss in low pockets or an uneven snow line (height,
  cheap), porcelain that glows where the wall is thin (thickness: a guess, an extra march
  through the shape at each hit, so slower) → materials pass.

- **Pull a placed light out by a drag** (2027-01-01, left out of step 82): with Place on,
  press on the surface and drag to draw the bulb out along the way the surface faces, release
  to leave it. Quicker by eye than the Distance tile, but it can't be typed and it takes
  the drag the Move picker owns → only if the tile proves slow in use
  ([Lights](features/lights.md)).

## Shapes and formulas

- **Detail that grows as you zoom** (ray, 2026-11-30): add iterations where pixels can resolve them (up to
  ~24), larger copies unchanged. Iterations are a function constant here, so this needs a uniform loop or a
  per-distance choice: measure first → with deep zoom (Camera, above).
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
  picker.
- Shape inversions (Gregg Helt, Bridges 2018; reading list): replace the sphere fold's inversion with a cube or
  blended shape → any time (the sphere fold is built).
- **Non-symmetric Branching (Similarity) IFS** (owner asked, 2026-12-22): 2–4 independent child
  similarity transforms (position, rotation, uniform scale—no shear, so distance bounds stay tight)
  evaluated inside `distanceEstimate()` via a small thread-local stack with bounding-sphere
  branch-and-bound pruning (practical depth ~6–8). Unlocks truly asymmetric branching trees, ferns,
  shells, and coiled bone curls (like Tamas Melykuti's `lLbvV` / `NERng`) while keeping every
  existing renderer, material, cutout, DoF, and probe feature intact; expect ~3–8× slower GPU time
  from thread divergence and a dedicated Inspector UI for per-branch transforms → a batch after the
  release (full unconstrained affine IFS with shear/BVH stays out of scope).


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

Other parked conveniences include a model-generated setting list with ranges, defaults
and descriptions, warnings for clamped edits, denoised low-sample drafts and a canonical
preset writer (see `writePresetsOut`). Keep scene decoding and clamping in `SceneFile`,
apply edits through `ScenePatch` and write only to destinations the caller chooses.
If a client needs MCP, wrap the existing tools externally.

- **A video folder that knows which build rendered it** (Batch D end review, 2026-12-24): the
  record holds size, rate, samples, format and noise rule but nothing about the renderer, so a
  video stopped before a shader change and resumed after it joins old and new frames with no
  warning. A picture-version number or the shader library's hash in `video-render.json`, and a
  question on a mismatch. Parked: it needs a decision on what counts as "the same look".

### Profiling and code cleanup

- **One call site each for the path tracer's big once-per-hit pieces** (2026-12-24, step 67c-1,
  suggested by a second reader, not tried): `subsurfaceRandomWalk()` is called from two places in
  `radiance()`, `volumetricFogLight()` from two and `evaluateLight()` from four, and each call is
  a copy of its marches in the kernel. Setting a flag in each branch and calling once after
  them would cut the copies with no real function call. Each needs the timing run, the speed
  run and the picture check of `docs/features/rendering.md`, "Fewer copies of the distance
  function"; the two changes kept there left the slowest kernels at `17.5` and `30 s`.
- **What the 2026-12-27 cleanup found and left** (six helpers, one per area; each needs
  something a no-behavior-change pass can't give):
  - *Needs a timing run and the picture check* (`PathTracer.h`, `Present.metal`,
    `DistanceEstimate.h`): the surface's answer to one light, written in `evaluateLight` and
    again in the single-light fast path (kept in step by
    `ExtraLightTests/directionalLightMatchesTheSunOnEverySurfaceLayer` since 2027-01-01); the headlight's beam edge, twice since step 77 (`extraLightReach()` and the estimate in `extraLightWeight()`); Russian
    roulette, four times; the Clamp mapping `(value − min) / span`, four times across
    `PathTracer.h` and `Present.metal`; the raw average blended with the denoised picture, three
    times in `Present.metal`; `foldRangeOnce` and `foldDetailOnce`, one pass over two plane
    lists.
  - *Changes what is sent to the GPU* (`SharedTypes.h`): `PresentUniforms.bloomThreshold` and
    `bloomRadius` are filled but no shader reads them (bloom has `BloomUniforms`);
    `denoisedSampleCount` is 1 in the app and in every test.
  - *Used only by tests, so removing needs a test edit:* `GradientRamp.mappedDriver`,
    `gradientColour(at:)` and `gradientStops(_:)`, `Post.referenceExposure`, `Symmetry.wedge`,
    `ColourSwatch.stopActions`, `InspectorStatus.colour`, `ViewportQualityPopover`'s
    `summary(compact:)`, `toggleCleanCanvas(showNotice:)`, `ThumbnailRenderer`'s default sizes.
  - *Needs a look on screen:* one chip-button builder for the material, cutout and (on Light)
    mood and tint buttons, which `InspectorCheckboxTests` holds apart today; a group heading and
    its rows sharing one marks list, written in two layouts.
  - *Waits for Steps 71 to 73:* `ScrubField` and `SliderBar` share `resetToDefault()`, their
    control registration and the wait-for-typing sequence (also in `MaskBandBarView` and
    `GradientRampEditor`); once every tab is on tiles `SliderBar` may go, and the tile pieces
    now in section files (`foldSwitch`, `tileGap`, `sharedNote`, `tileButton`) belong in
    `InspectorRows.swift`.
  - *Two copies only, left by the rule:* the app's two `SplitMix64` generators (`Mutation`,
    `GradientTools`; they differ at seed 0, and the tests have a third), `measureCamera` and
    its async twin, the final render's set-up for the window and for the control channel,
    `maskSourceTile` and `driverSourceTile`, the two eyedropper buttons.
  - *In the tests, many small edits for little gain:* about 50 lines that wrap
    `renderOffscreen(…)` in `PixelImage(texture:)`, and three written waits for a folder
    event in `SceneFileTests`.
- **A fallback kernel with every option on, drawn while the exact one compiles** (2026-12-24, not
  taken up): any edit would show at once. It needs the plane count as a uniform (it is only a
  function constant), a run-time off switch for every option, and it is the slowest kernel to
  compile, once per build. Worth a look only if waits stay long after the kernels are slimmed.
- **Two generations of the binary archive** (2026-12-24, not taken up): a full archive is deleted
  whole at the next launch. Reading from a current and a previous file and rotating them would
  keep the kernels in use. Unneeded while the `512 MB` ceiling is out of reach.
- **More of a cold test run could overlap the kernel compiles** (2026-12-23, test warm-up; not
  taken up): a test that renders still waits on the main thread for its kernel, so the other
  tests wait with it until the compiles end. `SafeDistanceTests/random4DSlicesNeverOvershoot`
  was seen waiting this way; it could compile first without blocking, as `Slice4DTests`' render
  tests do since step 67c-4a (`docs/howto.md`, "Writing a test"). The test-only check kernels
  are not warmed at all (`PipelineKeyTests`' sweep compiles its own side by side).
- **`Slice4DTests`' unfold loop over five presets instead of every built-in one** (2026-12-23;
  not wanted: recommended, owner OK'd, 2026-12-25): the loop checks that each preset stays solid
  at 12 angles with the 4D slice on, and needs 16 different 4D kernels for it. Kept to five
  presets that between them turn every option on, a full test run after a shader edit measured
  `98` and `98 s` against `97` and `99 s` (step 67c-3, M4 Max): nothing. Together with 4D
  kernels dropping the 3D loop (step 67c-4b, made since) it measured `81` and `84 s`
  against `92` and `94 s` with that change alone. Not worth the check that every built-in
  preset stays solid at every angle of the unfold, which `docs/features/shape.md` promises.

- **Profile the GPU, not only time it** (2026-12-02): so far speed work (18a) timed whole frames.
  Apple's command-line tools, installed with Xcode, show where the time goes: `metalperftrace`
  (performance traces and summaries), `gpucapture` (capture a running app's frame) and `gpudebug`
  (inspect a capture: resources, shader cost). Unlike the Xcode window, Claude can run these
  itself → use them in any speed step (noise and speed checks, a double-float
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

Two more of the kind, from the fresh-eyes review at the end of Batch E (2026-12-30), parked:
both pairs agree today, and each check needs a test kernel of its own.
- **Lens distortion is written twice**: `ViewportRenderer.distorted()` is a copy in Swift of
  `distortUV()` in `Present.metal`, used so both eyedroppers read the surface under the
  pointer when the picture is bent. No test compares them, and none reads a driver value with
  Lens distortion on.
- **The Tone Curve is written twice**: `ToneCurveSpline.Channel.evaluate` (the graph in Post)
  and `evaluateSpline()` in `Present.metal` (the picture). `PostTests` checks each alone.

**A guard from step 40d's fresh-eyes review** (parked; not a bug today; its partner, a test for
a new `SceneDocument` part, is built: `EveryDocumentPartTests`):
- **`SettingReachesGPUTests` copies the renderer's uniform building by hand** (`sent`), held only
  by a rule in `state.md`: one function both `Renderer.encodeSample` and the test call would end
  the copy.
- **Shader & pipeline cleanups** (Batch B focused + unsteered reviews, 2026-12-20; `Foldscape/Shaders/DistanceEstimate.h`, `Foldscape/Renderer/Renderer.swift`):
  1. **Compile-time unified `iterate<bool is4D, bool trackCrease>`:** merge the ~130-line duplicated 3D/4D KIFS loop via Metal template specialization (zero runtime branch cost; benchmark and verify bit-identity).
  2. **Shader register pressure & `setBytes` headroom:** measure `renderSample` register pressure from `trackCrease` double-inlining, `foldThroughDetailPlanes`'s unconditional `MaxFoldPasses` loop, and `preRotations[i]` indexing, and keep an eye on the 4 KB `setBytes` ceiling as Batch D grows `MaterialUniforms`. (`FunctionConstantIterations` was re-measured and dropped in Step 62, cutting pipeline combinations 21× and capping `PipelineCache` on disk (now 512 MB) and at 512 new entries per launch.)
- **CPU/GPU bounding-formula duplication & tautological echo tests** (Batch C fresh-eyes review, 2026-12-21; `Foldscape/Model/Fractal.swift:211`, `FoldscapeTests/MengerAndScheduleTests.swift:262`, `FoldscapeTests/SpaceWarpTests.swift:197,227`): `Fractal.unwarpedEstimatedBoundingRadius` mirrors `DistanceEstimate.h` internals (`k/3` fillet, 4D fold-pass counts, 4D box-fold radius) by hand, while three GPU tests only check that `DistanceEstimate.h`'s `boundingRadius()` echoes back `FractalUniforms.boundingRadius` (real geometric conservatism is checked by `BoundingBallTests`); consider replacing the echo tests (with owner OK) with a direct `isUnbounded` ↔ `hasSpaceWarp` function-constant gating test and cross-checking shared formula constants.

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

- **What the tests-still-lean pass left** (Step 67c-3, 2026-12-25), kept so it isn't raised
  as new: found by read-only helpers, not checked against the code, every saving an
  estimate. The owner took the changes that keep the same protection (Step 67c-4a) and not
  these (2026-12-25): they run on kernels that are already compiled, where no test takes
  over `3.5 s`, and each gives something up. The pass's list of tests to remove was dropped
  (owner, 2026-12-25).
  - Smaller renders, against the rule that no GPU test is shrunk to save time (`state.md`):
    `GlossRenderTests`' three 1,024-sample "settled" renders (try 256);
    `ThumbnailRendererTests`' queue tests at 32 × 24 and one sample, and its 896 × 672
    references at half the samples; `MutationTests` with fewer variations where every slot
    fails by design (`count: 8` → 2, 25 chained steps → 8); `CutoutTests` renders its sliced
    geode twice.
  - Fewer kernels to compile after a shader edit, each giving up a little:
    `BoundingBallTests`' sweeps draw a random plane count and option mix per trial (about
    525 small test kernels): draw from a few fixed mixes. `MengerAndScheduleTests`' 4D
    crease test copies the mid-fold, a 4D kernel of its own. `ThumbnailRendererTests`'
    shared-kernel test uses Fossil Reliquary where a one-option shape would do.
    `CutoutTests`' obsidian geode may be a kernel no other test compiles.

## Not taken

Points from code reviews and cleanups that were looked at and left; kept so they aren't raised
again without a new reason. One line each.

- 4D Slice at zero leaving a Split-planes shape as in 3D: the fix emptied such shapes at some Unfold angles ([shape.md](features/shape.md), Decisions; outside review #3; recommended, owner OK'd, 2026-12-31).
- A protocol for the renderer closures `MetalViewport` hands to `AppState`: that is the fixed architecture in `AGENTS.md` (outside review, 2026-12-02).
- A decode helper for the many `decodeIfPresent … ?? d.x` lines in the model: churn for little gain (steps 20, 26).
- Moving the 128-sample cap during a final render out of `ViewportRenderer`: sharing the GPU is a renderer decision (steps 20, 26).
- Removing `MovieWriter.Codec.fileType` / `fileExtension`: the writer needs its own answer for AVFoundation (steps 20, 26).
- Batching Get Out's 26 probe directions into one GPU job: each backs off on its own, and it is a one-off action (steps 20, 26).
- Renaming `DebugViewFocusProbe` and `ExtraLightUniforms.direction`: churn in a CPU/GPU struct; both are explained in comments (steps 20, 26).
- Moving `contentType` and bytes per pixel off the render `Format` types: `UniformTypeIdentifiers` is neither Metal nor SwiftUI, and both other layers use them (steps 20, 26).
- Replacing the per-frame main-actor hop, `MovieWriter`'s 5 ms polling and its per-frame progress call: a review found all three sound (steps 20, 26).
- Moving `onSurface()` out of `Marcher.h`: it only calls the distance estimate, so the formula boundary holds (steps 20, 26).
- Crossfading a material driver's source between two blended ends: two source evaluations a hit; it switches at 50 % (`features/mixer.md`; review 2026-12-21; owner, 2026-12-24).
- One shared `warpPoint()` for the Space Warp chain of the distance and the colors: the two differ, and merging could change a float's last bit (`ColourSourcesTests` holds them in step; recommended, owner OK'd, 2026-12-22).
- Separate sphere-fold radii for main and detail iterations: two more uniforms read every iteration; the shared radii blend (`features/mixer.md`; review 2026-12-21; owner, 2026-12-24).
- `video wait` answering a stopped video with an error line, as it does a failed one: stopping is the caller's own act, the reply's `state` says `stopped`, and the stop-and-resume flow relies on it (`ControlVideoTests`; Batch D end review, 2026-12-24).
- Outside review, 2026-12-30, found wrong on checking: #12 (`video check from=1e20` is refused before `VideoFrames`), T2 #8 (the command parser refuses negative key times).
- A per-renderer compile hold for `PipelineCacheTests`: the shared hold is on purpose and lasts milliseconds (outside review #37, 2026-12-31).
- A gate for `ControlVideoTests`' stop-and-resume test: no flake seen from it (outside review #38, 2026-12-31).
- Cancelling the ground probe from Show Ground or a drag: its main case can't happen from the UI (outside review #26, 2026-12-31).
- Publishing `shownDriver` only when the GPU is done: reading during a write is accepted in `ViewportRenderer` (outside review #7, 2026-12-31).
- Deferring `isThumbnailRendererReady` and separate bloom caches: no symptom (outside review T2 #11 and #8, 2026-12-31).
- Tinting the sky behind a tinted fog: the tint leaves the backdrop alone, the owner's choice on sheets ([sky-and-fog.md](features/sky-and-fog.md), Decisions, step 87) (fresh-eyes review, 2027-01-01).
- Wider stored ranges so a Placement switch, fog's Scale with camera or a key added mid-blend holds in a very deep zoom: Known limits on [lights.md](features/lights.md) and [sky-and-fog.md](features/sky-and-fog.md) (fresh-eyes review, 2027-01-01).

## Not wanted

Kept so they aren't suggested again; the owner decided against them.

- A polished cut ("Use exterior texture", a Cut Face checkbox to skip Micro-bump on the exposed
  face of a Slice or Sphere): dropped completely (owner, 2026-12-26; the
  [Surface review](research/surface-review.md), UI-034).

- Over-relaxed sphere tracing, MetalFX frame interpolation and two frames in flight: measured in
  18a, little or no gain for a frame of lag (owner, 2026-12-01; `features/rendering.md`, Decisions).

- Denoised video drafts (dropped as 14d): quicker but smeared and can flicker; raw 12–16 samples
  already look finished (owner, 2026-11-30; `features/rendering.md`, Decisions).
- Thermal / Low Power governor: the window already idles and shrinks its moving picture, and a
  silent sample cap would look like a bug (owner, 2026-12-01; `features/rendering.md`, Decisions).
- A mixer with more than two channels: averaging several fractals tends to mush; step 39 added a
  weight per track (owner, 2026-12-06).
- A shape editor (a base shape built from several joined or cut parts), KIFS buildings and
  architecture-only formulas (the old Batch 9): the plan moved away from architecture (dropped
  from the plan, owner, 2026-12-15; owner, 2026-12-24).
- More formula families (Mandelbox, pseudo-Kleinian, Mandelbulb) and hybrids with KIFS: a narrow
  fit for the visual target; the box and sphere folds reach nearby shapes (owner, 2026-12-15 and
  2026-12-24; `features/shape.md`, Decisions).
- "Zoom forever" (the old Batch 8: unpublished 3D perturbation to 10⁻⁵⁰): research-grade
  complexity that doesn't work with sphere folds or organic shapes and isn't needed for macro
  stills and clips (dropped from the plan, owner, 2026-12-15).
- The tactile instruments first planned for Batch E, in favor of scrubbable number fields
  (owner, 2026-12-24; the list: `features/inspector.md`, Decisions).
- Exploration sandbox and physical play (the old Step 70; dropped from the plan, owner,
  2026-12-24): the Latch & Experiment sandbox, Hold-to-Bypass, the Darkroom Light Table and
  USB MIDI / gamepad control.
- One folder listing for video frames kept on a network share (owner, 2026-12-24).
- Floating tool windows: left out of 12c's one-window layout (owner, 2026-12-06).
- A patterned headlight beam (a stencil or "gobo" in front of the light, as stage lights have)
  (owner, 2026-12-06).
- Match Sky copying the sky's stored brightness while the sky is switched off, where a blend uses the brightness shown: a recorded choice (`docs/features/lights.md`, Decisions, step 71b-2b) (fresh-eyes review, 2026-12-30).
