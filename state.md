# State

Updated: 2026-12-02 (step 27c-3 done; outside code review parked)

## Now

Part 1 (steps 0–14) done, tagged `v1.0`. Part 2, Batch 1: steps 15 (samples test), 16 (new sample
settings), 17a (picture gallery test), 17b (new default look), 18a (speed measurements) and 18b
(speed-ups: orbiting 30 → 60 fps) done, plus the Gradient size fix. Step 19 (quality modes) parked by the
owner 2026-12-01 (`docs/ideas.md`, Rendering speed). Step 20 (cleanup: 20a Model and Shaders, 20b
Renderer and video, 20c UI) done (`docs/steps/20-cleanup.md`). **Batch 1 is finished and tagged `v1.1`
(2026-12-01).** Batch 2 (Lighting and setting) re-read with the owner 2026-12-01 and adjusted (steps
21a/b, 22b (now 22c), 23b added; it became 23c when 23 was split). **Step 21 (sun control) done: 21a sun follows camera, Move picker,
sun drag (`docs/steps/21a-sun-control.md`); 21b light ball (`docs/steps/21b-light-ball.md`). Step 22
(camera conveniences) done: 22a moves at the pointer (`docs/steps/22a-pointer-camera.md`), 22b Get Out and
Frame Shape (`docs/steps/22b-get-out-and-frame.md`). Step 22c (inspector layout) done
(`docs/steps/22c-inspector-layout.md`). Bug fix after 22c: iterations past 12 now add detail
close up (`docs/steps/22d-iteration-detail.md`). Step 23 split with the owner: **23a extra lights done**
(`docs/steps/23a-extra-lights.md`), **23b handling the lights done** (`docs/steps/23b-handling-lights.md`).
**23c fractal placement done** (`docs/steps/23c-fractal-placement.md`). Step 24 (ground) split with
the owner 2026-12-01: **24a ground in the renderer done** (`docs/steps/24a-ground-renderer.md`): a plane
met exactly per ray, not marched; from the option sheet the owner chose matte, endless, with an
optional disc. **24b ground in the scene done** (`docs/steps/24b-ground-scene.md`): Light tab Ground
section, saved, undone, blended (dissolves in). Its controls were checked by hand in the app
(2026-12-02). Step 25 split with the owner 2026-12-01 (the mirror or
water ground moved to step 30b): **25a fog and sun halo done** (`docs/steps/25a-fog-and-halo.md`),
**25b glow done** (`docs/steps/25b-glow.md`). **Step 26 (cleanup) done** (`docs/steps/26-cleanup.md`): four
parallel agents, one per area, no change on screen. **Batch 2 is finished and tagged `v1.2` (2026-12-01).** Batches 3–5 re-ordered with the owner 2026-12-01 (`docs/plan.md`): **27a (bug and small tweaks) done**
(`docs/steps/27a-housekeeping.md`), **27b (autosave) done** (`docs/steps/27b-autosave.md`); **27c (documentation overhaul) under way**: 27c-1 (README and pictures) and 27c-2 (`docs/controls.md`, `docs/how-it-works.md`, which replaced `architecture.md`) done; **27c-3 (feature pages) done**: all 13 pages in `docs/features/` (`docs/steps/27c-documentation.md`).
**Next: 27c-4** (testing page, rules, this file trimmed). An outside code review (2026-12-02) is
parked in `docs/ideas.md` ("From an outside code review", with Claude's view on each); the owner
said park it all for now. Its code-only-read-per-batch point fits 27c-4's rules; propose it there. Then 28a (the slider control), 28b (sensible ranges), 29 (headlight beam), then Batch 3 (Materials) from step 30.** Start each step with `/next-step`.
**Deep zoom** added 2026-12-01 as Batches 7 (double-float) and 8 (perturbation) in `docs/plan.md`, chosen
at a batch boundary from step 40; suggested after Batch 6's new shapes.

Where things are: rules in `CLAUDE.md`; the plan and Part 2 batches in `docs/plan.md`; terms, layers and one
frame in `docs/how-it-works.md`; every control in `docs/controls.md`; recipes and checklists in `docs/howto.md`; what each step built and why
in `docs/steps/`; maths in `docs/math.md`; parked and
not-wanted ideas in `docs/ideas.md`.

## Decisions that steer future work

Only what a new step must respect. The reasons and the history are in the step notes named.

### Project and working rules
- **Docs are for a stranger reading on GitHub first** (owner, 2026-12-01, step 27c), organised by feature,
  not by date: README, then `docs/features/` (from 27c-3: one page per feature, the same sections each,
  template in `docs/features/README.md`; pages link `controls.md` and `math.md` instead of repeating
  them). Step notes stay as history. Pictures come from `scripts/docs-pictures.sh`
  (`DocsPictures`), never by hand. How a page is made (27c-3): read the step notes and code, add a few
  half-size pictures to `DocsPictures.featurePictures` (the default scene with one thing changed), look
  at them (when one change alone shows nothing, change what it needs, e.g. lower the camera for fog,
  and say so in the caption), write the page, then a separate agent fact-checks it against the code; name only tests that
  exist; label guesses as such. `scripts/docs-pictures.sh` stops on stray "name 2.jpg" copies (likely iCloud
  Drive conflict copies: the project is in a synced Documents folder); `.gitignore` keeps them out of commits.
- Native macOS app, SwiftUI + Metal, Apple Silicon, minimum macOS 26, classic Metal API (Metal 4 has no speed gain for a GPU-bound
  renderer; reason in `CLAUDE.md`, owner agreed 2026-11-30). **No third-party
  packages** (owner prefers none, 2026-11-30): borrow ideas or techniques from open-source code, write our own. Swift 6,
  main-actor by default, model types `nonisolated`. One test target (Swift Testing, hosted in the app).
- Open source, MIT licence (`LICENSE`), public repository (owner, 2026-12-01). Signed with the owner's Apple Development certificate (team `T2XFMRXG55`, 2026-11-30), so macOS
  keeps its Documents permission across rebuilds (ad hoc signing asked again after every build). Git: `main` plus one branch per step; remote
  https://github.com/dk-notice/foldscape (`origin`), pushed by Claude when `main` is in a good state (owner, 2026-11-30), never force-pushed. A 2D Fractint-style
  app is a separate project for later.
- The owner approves plans by what they'll see and checks results in the app (`CLAUDE.md`).
- Ideas mentioned mid-step are parked in `docs/ideas.md`, tagged with the step they fit, never built
  mid-step. Tiny tweaks go under "Small tweaks" there and are done together in one housekeeping session.
- Re-approve a reference image only after showing the owner (`scripts/approve-references.sh`). The
  gallery test (17a) renders every preset, old files, a blend, gradient and depth of field: a change
  to any of them fails it.
- Before archiving a session, run wrap-up so its worktree and branch are removed.

### App
- One window; closing it quits through the same questions as Quit. Not a document app (no version
  history), but a **crash backup** (27b): unsaved changes go to Application Support every 15 s (owner),
  saving or a clean quit deletes them, and one found at launch is offered back (`AppState+Autosave`).
- Inspector tabs Shape / Surface / Light / Camera (22c: Surface = material, Light = sun and sky, Camera
  = camera, lens, post; new lights, ground and fog go on Light, new material settings on Surface); viewing choices in the toolbar; mixer and timeline in a strip
  under the picture (step 12c). On-screen text uses US spelling; code names and file keys keep "colour".
- The toolbar's **Move** picker (**Camera / Light / Fractal**) chooses what a drag in the picture moves; Light
  = the light picked in the Light tab (`AppState.selectedLight`, a viewing choice), as Option-drag always
  does; a picked headlight makes the drag move the camera. Fractal (23c): drag turns it about its middle,
  Shift-drag slides it; scrolling still moves the camera.
- **Lights section** (23b, Light tab): picker Sun · 1 · 2 · 3, the ball, the shown light's rows; the sky,
  colors and bounces in a Sky section. **Solo** (hold) shows the shown light alone with the sky dark,
  window picture only (`AppState.pictureScene`).
- **Camera at the pointer** (22a): scroll and pinch zoom in towards the surface under the pointer (over the
  sky, to the target); zooming out backs straight away from the orbit centre and keeps it (owner,
  2026-12-01); ⌘-double-click turns to the clicked surface and orbits it; plain double-click only
  focuses. All use the surface probe (`Renderer+SurfaceProbe`, the world point under the cursor).
- **Frame Shape ⌘9 / Get Out ⇧⌘0** (22b, View menu): both keep the shape turning about its middle
  (owner, 2026-12-01; since 23c the placed fractal's middle). Frame keeps the direction, orbits that middle and fits the shape seen
  (probe pictures, not the bounding ball); Get Out keeps the direction and backs out to 1.1 × the shape's
  reach from its middle (measured from 26 directions), so dragging never enters the shape. Scrolling in
  still moves the orbit centre to the surface (22a), so dragging while zoomed in swings about it.
  Measured by `Renderer+CameraProbes`, decided by `OrbitCamera+Framing`.
- Every inspector button and checkbox goes through `FileMenu.afterEditing`, so a half-typed number is
  sent first (checkboxes via `toggleRow`; a test reads the `Inspector*` files).
- Final renders suggest a dated name ("Scene 2026-12-01 at 19.42.07.png"); videos keep the scene's name,
  so choosing the same movie again resumes it (27a).
  A mouse wheel writes the camera once it has been still 0.25 s (`docs/steps/20d-bugs.md`).

### Model, files, undo
- `SceneModel` = camera + fractal + placement + lighting + ground + material + lens + post. **Placement** (23c,
  Shape tab's Placement section): where the whole fractal stands (position ±5, turn, size ¼–4), kept
  out of `Fractal` so shape resets leave it; blended position straight, turn by quaternion slerp,
  size on a log scale. Undo covers everything but the
  camera. One undo step = one drag, typed value, click, Reset, preset or Open.
- Viewing choices (debug view, sample target, Denoise, HDR, render and video settings, timeline cursor)
  live in `AppState`: not saved, not undone.
- Files: `.foldscape` JSON, version 1. New settings need no version bump: a missing field takes its
  default. Everything loaded is clamped. **Older files must still open, but needn't keep their look**
  (owner, 2026-11-30): a new default may change them, and no new `forOlderFiles` is needed. The
  existing ones (13a's colours, light, post) stay.
- Presets store their whole look, so changing a default never changes a preset.
- Presets keep Planes coloring except Fractal Dodecahedron and Fractal Football, which use Gradient
  (owner chose from the 27a sheet, 2026-12-01).
- The renderer never sees the mixer or timeline: both blend on the CPU into one `SceneModel`
  (rules in `docs/plan.md`, step 12). A new setting needs a blend rule there.

### Renderer
- Progressive path tracer, matte surfaces, sun and up to 3 extra lights (next event estimation) + sky,
  up to 8 bounces.
- **Follows camera** (21a): the sun's azimuth is then measured from the camera's turn (0 = behind the
  camera); elevation stays the world's. The renderer gets the world direction (`sunDirection(cameraYaw:)`).
  Keys or mixer ends that differ in the switch blend the sun in the world, switch flips at halfway.
- **Light ball** (21b, every light 23b): each light a dot on a ball seen from the camera, tilt included
  (`Light.inView` / `setInView`); solid = lights the front, hollow = from behind, a headlight a diamond in
  the middle; click a dot to pick its light, double-click flips (a caption says so). Lights are named by
  where they shine from (`Light.placeName`). Azimuth and elevation are plain number boxes (no sliders).
- **Extra lights** (23a, Light tab): up to 3 beside the sun (`Lighting.lights`, a uniform loop, no
  function constant), directional or headlight. A headlight is a point at the camera whose brightness is
  set at the orbit distance, inverse square (owner chose). Extra lights don't show in the sky. Each costs
  ~25–28% per sample (one shadow ray per bounce); if that hurts, pick one light at random per bounce.
  Blends pair lights by place: one-end lights fade, different kinds dim to 0 at halfway and swap.
- Random numbers from pixel + sample index only, so renders repeat exactly. Video frame `n` starts at
  sample `n × 65536` (noise changes per frame, still repeatable).
- MetalFX denoiser in the window, fading to raw by 128 samples; final renders and video are raw.
- **Sample numbers** (step 16): window default 256; final render from 32, default 256 (1024 looks
  cleaner with wide apertures), draft note below 128; video from 8, default 32. No denoised final render.
- **Window speed (18a, 18b):** 120 Hz cap, one frame on the GPU at a time, 8×4 thread groups. The
  moving preview is ½ size, or down to ⅓ when a frame would take over 15 ms (`PreviewSize`); the
  sample pass is committed before the denoiser is encoded. Orbiting a full-size window: 60 fps.
  **Nothing SwiftUI observes may change at frame or mouse-event rate**: the moving camera skips
  observation (`AppState+CameraMove`), playback's cursor and time are layers (`ClockLayerView`).
  Measure with `OrbitBenchmark`, window in front (`docs/howto.md`). Over-relaxed marching, frame
  interpolation and two frames in flight were measured and dropped (`docs/ideas.md`, Not wanted).
- **Ground** (24a, owner chose from a sheet): matte, endless or a disc, a plane y = height met by one
  division per ray in `Ground.h` (not marched; the bounding ball is unchanged), seen from above only.
  Its uniforms ride in `LightingUniforms` (shadow rays test it). In the model as `Ground` (24b): Light
  tab under Sky; Show ground / Touch Shape put it at the shape's lowest point (`Renderer.lowestPoint`);
  a disc is centred under the placement; mixer B carries it (with the light); a ground on one end of a
  blend dissolves (hidden saved `amount`, rays pass with chance 1 − amount). The pointer probe and
  Normals / Depth views see it; Frame Shape, Get Out and the lowest point switch it off.
- **Fog and halo** (25a): `Lighting.fog` (Light tab, Fog section) and `Lighting.haloStrength` /
  `haloSize` (Sky section; defaults = the old cos^24 halo). Picture fog on camera rays only, coloured
  like the sky in that direction (halo included), so an endless ground melts into the horizon;
  bounce and shadow rays pass clear (light shafts parked). Thickest at the ground's height when it
  hugs the ground (even while the ground is hidden). Solo turns it off. Default distance 40.
- **Glow** (25b, owner chose from an option sheet): `Post.glow`, Camera tab under Post. Gathered
  along the camera ray while marching (`glowAlong`, Gaussian falloff) into the accumulation's
  alpha, coloured in the present pass after exposure. Size is a share of the shape's bounding
  radius (owner), so Show glow and Size restart the picture (`Post.forSamples`); Strength and Color
  don't. Stops at the ground; not fogged. Costs nothing measurable. The mixer doesn't carry it (post
  stays A's); timeline keys blend it.
- **Placement in the shader** (23c): `Placement.h` takes world points into the fractal's space
  (Rᵀ(p − position)/size, distance × size) for everything that measures the shape, so
  `DistanceEstimate.h` stays the formula's only file. A uniform: unplaced changes no float; it costs
  ~0.5% on the default scene, ~4% on Megastructure.
- Function constants only with a measured speed reason. Four today (iterations, plane count, folds
  repeat, extended stack): 126 pipelines at launch, ≤ 504 in all.
- Post and HDR headroom never restart the picture.

### Formula and look
- **One formula:** the KIFS fold stack. The megastructure is options on it (step 11b), so the mixer can
  morph between both kinds. The formula boundary is untested until a truly different formula exists.
- **Default look (17b, owner chose from sheets):** the Fractal Dodecahedron's shape and camera,
  Gradient coloring (Deep Pastels, Repeat 1), Cool light, AgX at +1.2 EV. The old default (the reference
  shader's box) is `Fractal.reference` / `SceneModel.reference` in the tests. Coloring: Planes or
  Gradient (13b; Gradient is the default since 17b). Gradient reads the orbit on the surface itself (`onSurface()`), so its colours
  don't change with render size (fix, 2026-11-30; `docs/steps/13b-gradient.md`). Compare looks with offscreen render sheets (`docs/howto.md`).

## Owner's direction

- Drawn to **designed, symmetric, architectural** shapes as much as organic ones (folded megastructure,
  Jos Leys's polyhedral KIFS). Weigh this when choosing what comes after the planned steps.
- **Features first, layout and lanes when they're needed** (owner, 2026-12-01): no UI or timeline rework
  ahead of the features. Claude says when one is due: an inspector layout step (22c) before step 23,
  timeline lanes (Batch 5) after the lighting and materials batches, unless clip-making starts to hurt.
- **Everything moves independently** (owner, 2026-12-01): camera, fractal (placement, step 23c), sun and
  each extra light. A toolbar **Move** picker chooses what the mouse moves (Blender-like objects, but no
  click-to-select: directional lights have no position). The sun stays the main light; up to 3 extras.
  Click the surface to light that spot stays parked (`docs/ideas.md`).
- **Zoom forever** (owner, 2026-12-01): no depth limit is the goal, not a fixed target like 10⁻¹².
  Double-float first (Batch 7), then perturbation (Batch 8) as the route past it. Claude placed them
  after the formula settles (owner asked Claude to choose); research in `docs/research/deep-zoom-precision.md`.

## Open questions

- None.

## Known limits

- Float precision: past about 14 iterations at scale 2.75 nothing more appears, and closer than
  about 10⁻⁵ to the surface the picture turns blocky (`docs/steps/22d-iteration-detail.md`; the fix,
  double-float maths then perturbation, is Batches 7 and 8 in `docs/plan.md`; research in `docs/research/deep-zoom-precision.md`).
- The quit question during a final render doesn't close with Escape; left as is.
- Video resume can't tell frames from an older build from new ones; Replace counts another video's
  frames outside the stretch as this video's (the alert says so).
- Computer use can't drive the Save panel (movie export) or pop-up menus: the owner checks those.
- Movies tagged with the sRGB curve may look slightly different in non-Apple players.
- The Turn boxes show one of the equivalent angle sets: after a drag or blend y stays within ±90°
  (23c).
- Smooth camera: a looping clip whose last key repeats the first turns slightly at the seam.
- A mix between unrelated fold-plane sets can show nothing part-way (default scene towards Sierpinski
  Octahedron: nothing from about 25 % to 75 %; `docs/features/mixer.md`, parked in `docs/ideas.md`).

## Machine setup

- Xcode 27.2 at `/Applications/Xcode.app` (checked 2026-11-29), Metal Toolchain downloaded.
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
