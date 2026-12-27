# Build plan

The work ahead, in order. Each step ends with something visible on screen (or a measured result),
committed. What is already built, batch by batch and step by step, is in
[finished.md](finished.md); how each feature works now and why it is built that way (its
"Decisions") is on its page in `docs/features/`; the detail of a step is in its commits
(`git log --grep "Step 22d"`).

# Part 2 — improving a working app

How the work goes is in `AGENTS.md` ("How we work") and `/next-step`: one step per branch and
session, a plan agreed before any code, a review before each merge. What a batch end checks is
in `docs/howto.md`, "Batch-end checks". Releases are skipped while only the owner uses the app
(`state.md`, "Owner decided"). Each step below has a heading of its own, deleted when the step
is finished ([finished.md](finished.md) keeps its row).

## Visual target (owner, 2026-12-15)

Matte mineral, coral, bone, and carved-stone KIFS macro photography plus smooth, hypnotic
shape-morph loops (inspired by Tamas Melykuti's Kaleo gallery at
https://blood2oo1.github.io/fractals/gallery/index.html):
- Two main framings: museum specimens floating on pure black or soft cyclorama vignettes, and
  wall-to-wall macro close-ups with deep shadow in crevices.
- Color that follows structure (symmetry veins, cavity-to-tip gradients, restrained mineral tones)
  plus glowing emissive pockets inside dark cavities.
- Visual discovery by eye—no fractal math required to find interesting shapes and build morph loops.

---

## Upcoming steps (owner, 2026-12-27)

Batches A to D are built ([finished.md](finished.md)). What is left before the Polish batch
is the rest of Batch E and seven batches of photographic work, F to L: lights, world, camera
and post for close-up pictures that are dramatic and soft at once.

Where the new steps came from, and the findings each one starts from, is
[the lighting and camera ideas](research/lighting-and-camera-ideas.md): the ideas keep their
names from it (`L2`, `C7`, `P1`) so a step can be traced to its discussion. Its Section 12.1
lists three costs every step here must count: light sampling is written in four places until
Step 77, every saved setting has a fixed checklist (`state.md`, "Rules a step in any area can
break"), and each new `march()` call is another copy of the distance function in every kernel.

Rules for Batches F to L:

- **Every idea listed is agreed, and all of it is built before Polish** (owner, 2026-12-27),
  so the Polish audit covers the final lights, camera and post code. Dropped: a headlight off
  to one side (`L4`, replaced by Step 78's light) and a shadow-only ground (`W8`, tried and
  removed in step 24a).
- **Nothing is dropped before it is tried** (owner, 2026-12-27). A step marked *Trial* builds
  the idea and shows the owner the result; its proposal says beforehand what result would mean
  dropping it, and the steps that depend on it are then skipped.
- **The number of sessions is not a limit** (owner, 2026-12-27). A step that proves too big
  for one session splits (`-1`, `-2`); scope is not cut to shorten the list.
- **The order, the splits and the batches** are recommended, owner OK'd, 2026-12-27. Each
  batch ends with the batch-end checks (`docs/howto.md`) and a stretch for making pictures.
- A look (a range, a mood, a default) is chosen by the owner on render sheets
  (`docs/howto.md`, "Choosing a look from render sheets").

### Batch E — Inspector redesign

Read the [inspector review](research/inspector-review.md) before proposing Batch E work. It
holds the owner's choices (**Chosen**) and what each step's proposal still has to settle
(**Open**). The [Surface walkthrough notes](research/surface-review.md) (2026-12-26) hold
the eight-tab choice and the order of work the Color and Surface steps started from.

What is built so far (the number tile, the eight tabs, and the Fractal, Transform, Color and
Surface tabs with the Palette Library, the gradient ramp editor and the Material Mask) and
why is in [inspector.md](features/inspector.md) and [surface.md](features/surface.md),
"Decisions". Rules for every step still to come:

- A single number is edited on a number tile (`ScrubField`). The light balls, color swatches
  and gradient ramp stay; the tactile instruments first planned were dropped (owner,
  2026-12-24; the list: [inspector.md](features/inspector.md), "Decisions").
- Every step keeps precise entry, live preview, Undo and Timeline marks, and leaves document
  keys and animation tracks independent of where a control appears.
- **Light, World, Camera, Post and the rest of the window have not been reviewed** (Fractal,
  Transform, Color and Surface have). Each of their steps starts with a walkthrough with the
  owner, recorded in the review, just before the step, so it is judged on the real number field
  and tabs and not on sketches (recommended, owner OK'd, 2026-12-24).
- **A new feature is a step of its own, not a rider on a tab's step** (owner, 2026-12-24): a
  tab step rearranges what exists. The new features are Batches F to L.
- **Which settings get a tile without a bar** is settled at each tab's step: a setting with no
  natural range (the ground's Height, fog's Distance) is scrubbed by a fixed amount per point,
  a guess when the step lays it out and tuned later (owner, 2026-12-25;
  [inspector.md](features/inspector.md), "Decisions").

**Done when** (recommended, owner OK'd, 2026-12-26): every tab's numbers are on tiles; each
tab's walkthrough is recorded in the review; no item of this batch is left in
[hand-checks.md](hand-checks.md); the batch-end checks are run and noted in
[finished.md](finished.md).

The steps, each building on the one before.

#### Step 71-1: Light, on tiles

Starts with the Light walkthrough. Light's numbers move onto tiles. The Sky section, which
Step 68c left whole on Light, splits: sky illumination stays on Light.

#### Step 71-2: World, on tiles (`W1`, `W7`)

Starts with the World walkthrough. World's numbers move onto tiles, with barless tiles for
the ground's Height and fog's Distance. The backdrop rows arrive from Light, with a
**Match Sky** action linked to Light's sky editor (the review's note), and **Keep backdrop**:
applying a mood can leave a separate backdrop as it is (`LightingMood.applying` relinks it
today).

#### Step 71-3: Light and World range trials (`UI-002`, `L5`, `L19`)

The Sun Size trial: Sun and Directional Size up to about 90° on a curved bar that keeps
0–15° fine. Fog Distance's lower end, below 0.1, for close-up haze (the range only; fog that
scales with the camera is Step 88).

#### Step 71b-1: Sun toggle, the Headlight's row, Local by default, Mute (`L1`)

Owner asked 2026-12-24. The Sun gets an On/Off switch that keeps its brightness and angles
and mutes its disc and halo; the Headlight gets a row and switch of its own while staying
one of the three extra lights (`state.md`; a fourth slot would shift every later random
number, `Random.h`); a new extra light is **Local**, with Directional still offered; each
light has Mute. No shader change: a light of zero power is already skipped.
- Still to settle in the proposal: how old files and moods map, and whether Directional is a
  compact `Parallel` toggle or a `Local | Directional` choice. A muted light is blended in
  place, by its effective brightness.

#### Step 71b-2: The Light Stack (`L21`, `L12`)

Sun, the extra lights, Sky and Emissive in one compact stack (on/off, Solo, color dot, name,
brightness); a row opens that light's settings below. Solo changes the preview only and
never an export. Brightness also reads in stops, with halve and double actions; the bars'
curved travel is already built (`SliderTravel`).

#### Step 72-1: Camera, on tiles

Starts with the Camera walkthrough. Camera and Lens numbers move onto tiles, with a one-line
pointer to Post's Optics.

#### Step 72-2: Post, on tiles

Starts with the Post walkthrough. Post's numbers move onto tiles. Lens Distortion, Chromatic
Aberration, Depth Aberration and Vignette stay on Post, grouped as **Optics**, so every Post
control keeps "never restarts the picture".

#### Step 72-3: Camera and Post range trials (`UI-003`, `C14`, `UI-004`)

Aperture: stop-like spacing and a higher ceiling than 2 %, with Circle against five blades
judged separately. The Chromatic Aberration bar past 0.5 % with 0.1–0.2 % still easy to
reach, Depth aberration held fixed.

#### Step 73: The rest of the window

Starts with the walkthrough of the Studio, Mixer, Timeline, menus, dialogs and export, which
the review hasn't covered. Ideas to weigh there, none agreed: a one-line description
under each section heading, and the timeline extras ("Timeline lanes, later"). Splits by
what the walkthrough finds. The export dialogs' size rows are redone by Steps 74 and 75.
- Rider (whole-project simplify, 2026-12-22; one of the candidates six read-only reviewers
  found, not applied because each needs a look on screen, a timing run, or touches many
  docs): the Curve Editor's `TimeScale`, `Follow`, snapping,
  tick loop and zoom buttons copy `TimelineRuler`'s (already drifted: minor-tick opacity 0.4
  against 0.35); one shared scale type would save about 65 lines. Its handle geometry is
  also worked out twice (stems and knobs).

### Batch F — Framing and the macro light

A locked frame first, so every later trial is judged in the same crop; then a light that
travels with the camera and keeps its size and falloff at any zoom; then the sky, ground and
fog a studio shot needs; then the two moods that prove it.

#### Step 74: Aspect lock (`C1`)

Ratios (`Free`, `1:1`, `3:2`, `4:3`, `16:9`, `2.39:1`, `Custom`) with a Portrait/Landscape
flip and a dark matte around the picture, so opening a panel never moves the frame's edges.
Only the crop is rendered and the view draws the matte, so no shader learns of it; one
picture rectangle serves every click, zoom, eyedropper, probe and overlay.
- To settle: whether the ratio is saved with the scene or is a viewing choice.

#### Step 75: Export follows the lock (`C1`)

Final Render and Video offer sizes for the locked ratio, with destination presets: iPhone
Wallpaper (`9:19.5`, 1320 × 2868), Instagram Portrait (`4:5`), Reels (`9:16`), MacBook
(`16:10`), Ultrawide (`21:9`). Video's even-pixel rounding is checked at each.

#### Step 76: Composition guides (`C2`)

Thirds, golden ratio, diagonals and a center cross inside the crop, and the Lock Screen
clock's zone for the iPhone preset. A viewing choice; never in a render.

#### Step 77: Light sampling in one place

`evaluateLight()`, `sssExitDirectLight()` and `volumetricFogLight()` each work out where a
light is and how much arrives. One shared function replaces the three copies;
`extraLightWeight()` stays a conservative estimate of its own, so one sample outside a beam
never rules out a whole bulb. No picture may change (the gallery sheet and
`scripts/docs-pictures.sh`), and render speed is measured before and after.

#### Step 78: A Local light that travels with the camera (`L2`)

A new placement mode beside the existing two: the light orbits the camera's target, follows
its yaw and pitch, and its Distance, Radius and falloff reference are multiples of the
camera's distance, as `Lens` is relative. "Follows camera" keeps its old meaning, so old
files don't move their lights. The falloff reference is saved with the light, and the
close-up floor in `lightNearness()` moves from a tenth of the reference to the bulb's radius.
Pictures with a Local light nearer than 0.2 units change: their references are re-approved
with the owner.

#### Step 79: That light in the Timeline and Mixer, and Leave it here (`L2`, `L27`)

Two camera-relative ends blend their relative numbers; a pair with one pinned end is resolved
to world positions first, which needs the whole camera where `Track.scene(at:cameraYaw:)`
passes only its yaw. **Leave it here** pins the light in the world at its exact position,
radius, aim and falloff reference, as one Undo. Checked on *House of Windows*: the pool of
light stays in its window after pulling back, saving and reopening, and with Camera and
Lights keys at different times.

#### Step 80: Meter (`P8`)

One click sets Exposure so a bright percentile of the linear picture, before tone mapping,
lands just under clipping. No saved setting.

#### Step 81: A Local light's aim and beam (`L3`)

A Local light gains an aim point, the orbit center until one is captured, and the Headlight's
beam width and soft edge about it. The beam applies only once the light has an aim, so old
Local lights carrying unused beam values stay all-round.

#### Step 82: Click to light a spot (`L13`)

Un-parked (owner, 2026-12-27; parked 2026-12-01). With the picked light: click to aim its
beam at a point, to place a Local bulb a set distance off the surface there, or to put its
highlight there. The surface probe has to return the hit's normal as well as its point.
- To settle: how the three actions are offered beside the Move picker, which stays (no
  click-to-select: `state.md`).

#### Step 83: Light Guides (`L14`)

A viewport-only outline of the picked light, drawn as the orbit pivot is so nothing SwiftUI
watches changes each frame: its nominal radius, an aim line and a target cross, kept when the
lamp is behind the camera. Checked with Lens Distortion on and a portrait crop. No wall
occlusion yet (Step 118).

#### Step 84: Kelvin (`L11`)

A temperature strip (about 2000–10000 K) as a second way to set a light's color. It writes
the color; no new saved setting, and the Timeline blends colors as before.

#### Step 85: A lower sky color and a radial backdrop (`L7`, `L24`)

`sky()` gains a color for the lower hemisphere, so a floating specimen's underside can fall
into shadow, defaulting to today's look; the separate backdrop gains a radial mode, a soft
pool behind the subject falling to dark edges.

#### Step 86: Ground recipes and a soft-edged disc (`W2`, `W3`)

One-click ground starting points (Matte Stone, Obsidian, Still Water, Rippled Water, Mirror),
and an Edge fade on the disc: the ray-by-ray dissolve `ground.amount` already does, made a
function of radius, the same in `groundDistance`, `groundLetsBy` and `groundSeen`. The rim is
checked in a moving 32-sample clip as well as a still.

#### Step 87: Fog tint and start distance (`W4`, `W5`)

Fog can have a color of its own (default: the sky's, so existing pictures keep every bit), and
can start some way in front of the camera, a multiple of the camera's distance, shifting both
the fade and `sampleFogDistance()`; light paths stay as they are.

#### Step 88: Fog at macro scale (`L19`)

Fog's Distance can be relative to the camera's distance, so haze and light shafts hold as the
camera closes in.
- To settle: a switch on Fog, or the only meaning for new scenes.

#### Step 89: Forward-scattering subsurface light (`L18`)

A Henyey–Greenstein direction for the two places that scatter inside a solid
(`subsurfaceRandomWalk()` and the cloudy-glass scatter in `radiance()`), 0 keeping today's
lines and pictures. Judged on a before/after sheet of a backlit thin edge, with the tint shift
and the light lost at the 24-step cap measured.

#### Step 90: The Macro Softbox and Backlit Coral moods (`L6`)

Two built-in moods from the lights, sky, ground and fog above, picked on sheets: a big close
off-axis key on black with a faint cool rim, and a warm grazing key against a molten backlight.

### Batch G — Softboxes

Reflections of lights, then a flat panel light with a shape.

#### Step 91: *Trial:* directional lights seen in reflections (`L28`)

A sharp bounce ray that leaves the scene inside a directional light's cone sees its disc, so
with Step 71-3's wider Size the sun and extra lights are round softboxes in mirror, coat and
glass. Nothing may be counted twice: the split with the direct sample goes through
`Gloss.lightAlpha`, and the direct sample keeps the full weight on a path's last surface.
The test: *Scarab*, black sky, Bounces 1 and 2; the highlight must match.

#### Step 92: Reflected lights through coat, glass and the ground's mirror (`L28`)

The rest of Step 91, with the energy tests (`GlossTests`, `FurnaceTests`). Skipped if 91 is
dropped.

#### Step 93: The Softbox light (`L20`)

A fourth kind of extra light: a one-sided flat disc that shines forward only, in every
lighting path, built on one ray-and-panel function so Steps 96 and 97 reuse it.
`SettingReachesGPUTests`' cycle of kinds grows to four.

#### Step 94: Softbox shapes and Spread (`L20`)

Square and Strip beside the disc, and Spread (1–180°), which narrows what each point of the
panel emits so a large soft light keeps off the backdrop. Narrow Spread on polished metal is
measured at 32 and 128 samples.

#### Step 95: Feathering, placement and controls (`L22`, `L20`)

Brightness that rolls off across the panel; the camera-relative placement of Step 78; the
Softbox in the Light Stack, the Light Ball and Light Guides.

#### Step 96: Visible to Camera (`L25`)

A Local bulb or a Softbox can show in the picture: off by default, first hit decided against
the fractal and the ground, with the denoiser's guides written for it.

#### Step 97: Softboxes seen in reflections (`L15`)

Glossy bounce rays can hit a Softbox, weighted against the direct sample so nothing is counted
twice. Local lights stay as they are: a disc that turns to face each surface has no shape a
ray can hit.

#### Step 98: Polished-surface checks, and softbox moods (`L15`, `L6`)

Speckle and energy measured on mirror-smooth surfaces against a long reference render, and
moods that use a strip softbox added to Step 90's.

### Batch H — Camera and focus

#### Step 99: Focal length and Keep framing (`C4`, `C12`)

Field of view also reads, and scrubs, as a 35 mm-equivalent focal length; the stored value
stays the angle. **Keep framing** moves the camera as the focal length changes so the subject
at the target stays the same size.

#### Step 100: Camera roll in the model and renderer (`C3`)

`roll` (−180…180°) in `OrbitCamera`, the renderer, the probes, Frame Shape and the motion
guides.

#### Step 101: Camera roll in the window (`C3`)

Orbit and pan drags that follow the rolled view, the Timeline's angle unrolling, Camera Slots,
and a control for it.

#### Step 102: Focus peaking (`C7`)

While Focus is scrubbed, or switched on, a colored band marks what lies on the focus plane.
Built on the sharp one-sample path the debug views use (`lensOffset()` returns the lens's
center for them), not on the depth in the picture's fourth channel, which is a mean over the
lens blur capped at 8×.

#### Step 103: Focus lock (`C13`)

Pin focus to the point double-clicked, so reframing and dollying keep it sharp, with a
one-click return to the target (1×).

#### Step 104: Two-point focus check (`C19`)

Pick two points and read the blur each will have, in output pixels, before deciding whether to
tilt. No shader change.

#### Step 105: Focus tilt (`C8`)

The plane of focus tilts on two axes in `CameraRay.h`, with grazing rays guarded. Double-click
focus, peaking, the lock and Depth aberration follow the tilted plane.

#### Step 106: Bokeh softness (`C9a`)

One number from creamy (lens samples drawn towards the center) to ringed (towards the rim), in
`lensOffset()`, for the circle and the blades.

### Batch I — Darkroom

Everything here runs in the present pass and never restarts the picture.

#### Step 107: White balance, vibrance and warm halation (`P1`, `P5`)

Warmth, Tint, Vibrance and Saturation in linear light, and a warm tint for Bloom.

#### Step 108: Before/After and Hold for monochrome (`P3`, `P7`)

A held key or a split bar compares exposure and tone map alone against the whole Post stack;
another held key shows the picture without color. Viewing choices, through
`ViewportRenderer.presentAgain`.

#### Step 109: Histogram and clipping warnings (`P2`)

A live RGB and luma histogram at the top of Post, in `GradientHistogramView`'s style, and an
overlay marking clipped highlights and shadows. Updated no faster than SwiftUI may be asked to.

#### Step 110: Clarity and output sharpening (`P4`)

Local contrast from a pyramid of its own: Bloom's is thresholded, half-size and built only
with Bloom on. In the export path too. Checked on dark stone with Bloom off, for halos against
black.

#### Step 111: Grain size and a radial vignette (`P5`)

A size control on top of the scaling by output height the grain already has, and an elliptical
vignette beside the present one.

#### Step 112: Finishing Looks (`P6`)

One-click Post looks and saved ones of the owner's, once every Post control above is settled.
- Saved looks as files need the owner's OK on an Exposure line (`AGENTS.md`).

### Batch J — The studio

#### Step 113: Studio dome (`L8`)

Feathered softbox panels and dark gaps in `sky()`, for reflections without image files. The
sky is found only by chance on a bounce, so the speckle a panel adds on matte and satin
surfaces is measured, and panel size and brightness bounded by it.

#### Step 114: The dome's layouts and controls (`L8`)

Layouts (strip, overhead tent, twin rim, ring) as continuous numbers, so the Mixer and
Timeline blend them; rotation and follow camera.

#### Step 115: Directional sky warmth and contrast (`L10`)

The sky brighter or warmer on the key's side and darker opposite, and optionally a horizon
that warms as the sun lowers.

#### Step 116: Shadowless fill (`L23`)

A light can stop casting shadows, as a reflector card lifts crevices. It also shines through
walls, which the control's help says.

#### Step 117: Reflections-only lights (`L23`)

A light can add its highlight without its matte light. The matte path keeps its own
statements and every bit.

#### Step 118: Light Guides that know the walls (`L14`)

Step 83's outline drawn solid in open air and dimmed where the light is behind or inside the
shape, from a sharp depth of the first hit.

#### Step 119: Flags and black cards in the renderer (`L9`)

A card, unseen by the camera, that blocks light and shows dark in reflections.

#### Step 120: Placing and moving a flag (`L9`)

Its controls, its place in the Move picker and its guide.

#### Step 121: *Trial:* light through glass in shadows (`L16`)

A shadow ray that meets glass carries tinted, dimmed light on. It needs a march through the
inside, so compile time and render speed are measured, on a shape with many thin walls in a
row as well as a single crystal.

#### Step 122: Transparent background: coverage (`W6`)

How much of each pixel the scene covers, kept in an image of its own (the picture's fourth
channel holds depth), through depth of field and anti-aliasing.

#### Step 123: Transparent background in export (`W6`)

PNG and 16-bit PNG with alpha, and what bloom, fog and the ground do where the background is
clear.

#### Step 124: Saved lighting rigs (`L26`)

**My Moods**, as My Palettes is for gradients (step 70d): save, rename, delete and apply a
whole rig. Last of the lighting steps, so a saved rig holds every kind of light.
- Needs the owner's OK on an Exposure line (`AGENTS.md`): files other people made.

### Batch K — Lenses and views

#### Step 125: Lens shift (`C5`)

The picture slides up, down or sideways without tilting the camera: straight verticals, or a
subject off-center with the orbit unchanged. Probes and the denoiser's projection follow.

#### Step 126: Fine nudge and view snaps (`C17`)

A finer drag and keyboard nudge, and Front, Side, Top and Iso views.

#### Step 127: Cat's-eye and anamorphic bokeh (`C9b`, `C9c`)

Bokeh discs clipped to almond shapes towards the corners, and stretched to ovals.

#### Step 128: Lens Looks (`C15`)

One-click lens starting points (Macro 105 STF, Vintage 50, Anamorphic 40, Tilt-Shift 90) that
leave the shape and light alone.

#### Step 129: Camera-only near clip (`C16`)

The camera's own rays skip what is within a short distance of the lens; shadow and bounce rays
still see it. Needs a rule for a clip that starts inside solid (`Marcher.h` skips its
started-inside check when a march begins past zero), agreed with the beam prepass.

#### Step 130: *Trial:* Sharp zone (`C20`)

With a Near and a Far focus, each sample focuses at its own pixel's depth held between them:
sharp throughout, blurred beyond, in one pass. One more primary march; checked for ghost
fringes around fine foreground edges.

#### Step 131: Focus stacking: the slices (`C10`)

Render a set of focus distances between two picked depths.

#### Step 132: Focus stacking: the blend (`C10`)

Combine them by depth, checked for halos on lacy edges.

#### Step 133: Orthographic projection in the renderer (`C6`)

Parallel camera rays. A pixel's footprint no longer grows with distance, which the hit
tolerance, the normal offset and the beam prepass all assume.

#### Step 134: Orthographic in the window (`C6`)

Probes, Frame Shape, zoom, the motion guides and the denoiser's projection.

#### Step 135: Fisheye projection (`C18`)

Stereographic or equisolid rays for very wide interiors, through the same places as Steps
133 and 134.

#### Step 136: Camera discovery: the framings (`C11`)

Eight different, probe-checked framings of one scene (a grazing macro, through a gap, inside
a chamber, distant and narrow), none inside solid or facing empty sky.

#### Step 137: Camera discovery in Vary (`C11`)

A Camera scope beside Shape, Surface and Light, to pin a view or take just its camera.

### Batch L — Light Mix

Rebalancing the lights of a settled picture without rendering it again (`L17`).

#### Step 138: Memory at 4K, and the design

Measure what keeping each light's contribution apart costs at 4K, and choose from that: full
size, or mixing at the window's size and writing the result back into the real lights for
export.

#### Step 139: Each light's contribution kept apart

In the renderer, bounces included, with sky and emission in the remainder.

#### Step 140: Mixing live

The Light Stack's brightness changes a settled picture at once. Compared with a full render at
the new brightnesses.

#### Step 141: The mix in Final Render

With the denoiser and adaptive export.

#### Step 142: Color as well as brightness

A light's color changed on a settled picture.

### Polish batch (placeholder; recommended, owner OK'd, 2026-12-20)

Starts when the owner says building is done. Steps are written then, from the audit's findings.

- **Feature freeze:** recorded in `state.md` as the owner's decision, so no session (Claude Code
  or Antigravity) builds a new feature until the batch is done.
- **Audit (read-only):** one reviewer per factor below, given the code and the factor only, each
  reporting ranked findings with a concrete failure case; a second, independent audit from the
  other agent (Claude Code or Antigravity). Nothing is fixed during the audit.
- **Known inputs to the audit:** the parked guards and cleanups in [ideas.md](ideas.md),
  "Profiling and code cleanup" (with what the tests-still-lean pass left, which the owner did
  not take), and one simplify candidate (whole-project simplify, 2026-12-22; not applied): `Fractal`'s
  bounding radius repeats its main-stage sums for the detail stage (about 20 lines). Left
  alone because the number goes to the GPU and the order of additions is its last digit.
- **Triage:** findings go to `docs/bugs.md`, `docs/tweaks.md` and `docs/ideas.md`; the owner
  picks fix / keep / drop with `/triage`.
- **Fix in priority order** (factors 1–3 first), each fix a normal step or light session with a
  test written first; then hand-check sittings through `docs/hand-checks.md`.
- **Re-score** with a fresh reviewer that isn't shown earlier scores, then a public release.

Factors, with scores from a Claude review on 2026-12-20 and the targets (done when every factor
meets its target). The scores are taken again at the start of the batch, before the audit, since
Batches E to L will have changed the code they describe; the ten factors stay as the areas the batch
works on (owner, 2026-12-24):

| # | Factor | 2026-12-20 | Target |
|---|---|---|---|
| 1 | Correctness and silent failure modes | 6 | 8 |
| 2 | Security, trust boundaries and data integrity | 8 | 9 |
| 3 | State ownership, concurrency and lifecycle | 6 | 8 |
| 4 | Architecture, layer boundaries, single source of truth | 7 | 9 |
| 5 | Failure handling, recovery and debuggability | 7 | 8 |
| 6 | Test signal and blind spots | 7 | 8 |
| 7 | Structural performance and resource ceilings | 6 | 8 |
| 8 | Changeability and future-edit safety | 7 | 8 |
| 9 | Simplicity vs. premature abstraction | 8 | 9 |
| 10 | Readability, naming and doc truthfulness | 7 | 9 |
| | Overall | about 7 | about 8.5 |

---

## Optional / lower-priority backlog (only if missed later)
- **Fly camera (WASD):** only if deep interior presets like `Bioluminescent Cavern` feel cramped with orbit, Shift-pan, scroll-toward-pointer, and `Get Out`.
- **Double-float deep zoom (~10⁻¹²):** only if the ~10⁻⁵ float zoom wall gets in the way of making pictures (research stays in `docs/research/deep-zoom-precision.md`).
