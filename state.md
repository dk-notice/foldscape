# State

Updated: 2026-12-02 (step 27c done; step notes replaced by Decisions on the feature pages)

## Now

- Part 1 done (`v1.0`); Batch 1 (`v1.1`) and Batch 2 (`v1.2`) done. Every finished step is in the
  table at the top of `docs/plan.md`.
- **Step 27c (documentation overhaul) is done**; its last part,
  27c-4b, was the first code-only read of every doc against the code. `scripts/check-docs.py` checks
  links and named files and suites; run it before every fact-check.
- **Next: 27d** (a missed field can't silently reset: `clamped()`, `blend`, undo and Swap made safe
  for new scene parts, with a test; owner agreed 2026-12-02; no change on screen). Then 28a (the slider control), 28b (sensible ranges), 29 (headlight beam), then Batch 3 (Materials)
  from step 30. Start each step with `/next-step`.
- Parked, not planned: the rest of an outside code review's points (`docs/ideas.md`, "From an
  outside code review"; owner: park them; its code-only read became 27c-4b and a batch-end rule; its top point became step 27d);
  GPU profiling in speed steps (`docs/ideas.md`, Working on Foldscape).
- Metal validation (API and shader) was first run on the whole suite 2026-12-02: clean
  (`docs/testing.md`). It is now an end-of-batch check; `scripts/test.sh` fails on a validation report.

Where things are: rules in `CLAUDE.md`; the plan in `docs/plan.md`; how each feature works now in
`docs/features/`; terms, layers and one frame in `docs/how-it-works.md`; every control in
`docs/controls.md`; what is tested in `docs/testing.md`; recipes and checklists in `docs/howto.md`;
maths in `docs/math.md`; parked and not-wanted ideas in
`docs/ideas.md`; known bugs in `docs/bugs.md`; tiny changes waiting for a housekeeping session in
`docs/tweaks.md`.

**Every step:** the docs checklist in `docs/howto.md`, "Docs for a step" (feature page, README,
`testing.md`, pictures, Decisions, fact-check agent, this file).

## Decisions that steer future work

Only what a new step must respect. How each feature behaves, and why (its "Decisions"), is on its page in `docs/features/`.

### Project and working rules
- **Docs are for a stranger reading on GitHub first** (owner, 2026-12-01), organised by feature.
  Pictures come from `scripts/docs-pictures.sh`, never by hand. No per-step notes (owner,
  2026-12-02): a reason lives in its feature page's "Decisions" and is kept current; the old
  notes are in git at the tag `step-notes-archive`.
- Native macOS app, SwiftUI + Metal, Apple Silicon, minimum macOS 26, classic Metal API (reason in
  `CLAUDE.md`, owner agreed 2026-11-30). **No third-party packages** (owner, 2026-11-30): borrow
  ideas, write our own. Swift 6, main-actor by default, model types `nonisolated`. One test target
  (Swift Testing, hosted in the app).
- Open source, MIT licence, public repository (owner, 2026-12-01). Signed with the owner's Apple
  Development certificate (team `T2XFMRXG55`), so macOS keeps its Documents permission across
  rebuilds. Git: `main` plus one branch per step; remote https://github.com/dk-notice/foldscape,
  pushed by Claude when `main` is in a good state (owner, 2026-11-30), never force-pushed.
- The project is outside iCloud since 2026-12-02 (moved out of the synced Documents folder, where
  "name 2.jpg"-style conflict copies kept appearing). `.gitignore` still ignores such copies and
  `scripts/docs-pictures.sh` still stops on them, in case the folder is ever synced again.
- Ideas mentioned mid-step are parked in `docs/ideas.md`, never built mid-step. Tiny tweaks go in
  `docs/tweaks.md` (done together in one housekeeping session) and known bugs in `docs/bugs.md`
  (owner, 2026-12-02: files in the repository, not GitHub issues).
- Re-approve a reference or gallery picture only after showing the owner (`docs/testing.md`).
- At the end of each batch, before tagging: the code-only read of the docs, a fresh-eyes code
  review and a Metal validation run (owner, 2026-12-02; `docs/plan.md`, Part 2; recipes in `docs/howto.md`).
- Before archiving a session, run wrap-up so its worktree and branch are removed.

### App
- One window; closing it quits through the same questions as Quit. Not a document app, but a crash
  backup every 15 s (owner; 27b).
- Inspector tabs Shape / Surface / Light / Camera (22c): new lights, ground and fog settings go on
  Light, new material settings on Surface, lens and post on Camera. Viewing choices in the toolbar;
  mixer and timeline in a strip under the picture. On-screen text uses US spelling; code names and
  file keys keep "colour".
- The toolbar's **Move** picker (Camera / Light / Fractal) chooses what a drag in the picture moves
  (owner: Blender-like, but no click-to-select: directional lights have no position).
- Camera moves happen at the pointer (22a); zooming out keeps the orbit centre (owner). Frame Shape
  and Get Out keep the shape turning about its (placed) middle (owner, 22b).
- Every inspector button and checkbox goes through `FileMenu.afterEditing`, so a half-typed number
  is sent first. Checkboxes use `toggleRow`, checked by `InspectorCheckboxTests`, which reads only the
  `Inspector*` files: keep inspector sections in them. Buttons aren't checked (parked in `docs/ideas.md`).
- Final renders suggest a dated name; videos keep the scene's name, so choosing the same movie again
  resumes it (27a).

### Model, files, undo
- `SceneModel` = camera + fractal + placement + lighting + ground + material + lens + post.
  Placement is kept out of `Fractal`, so shape resets leave it (23c). Undo covers everything but the
  camera. One undo step = one drag, typed value, click, Reset, preset or Open.
- Viewing choices (debug view, sample target, Denoise, HDR, render and video settings, timeline
  cursor and Loop, the Move picker, the picked light, Solo) live in `AppState`: not saved in scenes,
  not undone. The inspector tab and the mixer strip are remembered across launches (UserDefaults).
- Files: `.foldscape` JSON, version 1. New settings need no version bump: a missing field takes its
  default. Everything loaded is clamped. **Older files must still open, but needn't keep their look**
  (owner, 2026-11-30): no new `forOlderFiles`; the existing three (material, lighting, post) stay.
- Presets store their whole look, so changing a default never changes a preset. (The built-in files
  lack the settings added since step 21: Follows camera, placement, ground, fog, halo, extra lights, glow. Until
  they are written out again, `docs/tweaks.md`, a changed default there changes them.) Presets use Planes
  coloring except Fractal Dodecahedron and Fractal Football, which use Gradient (owner, 27a).
- The renderer never sees the mixer or timeline: both blend on the CPU into one `SceneModel`. **A new
  setting needs a blend rule** (`docs/features/mixer.md`; checklist in `docs/howto.md`, "Adding a
  scene part").

### Renderer
- Progressive path tracer, matte surfaces, the sun and up to 3 extra lights (a uniform loop, no
  function constant) + sky, up to 8 bounces. The sun stays the main light (owner). Each extra light
  costs ~25–28 % per sample; if that hurts, pick one light at random per bounce.
- Random numbers from pixel + sample index only, so renders repeat exactly. Video frame `n` starts at
  sample `n × 65536`.
- MetalFX denoiser in the window, fading to raw by 128 samples; final renders and video are raw. No
  denoised final render (step 16).
- Sample numbers (step 16): window default 256; final render from 32, default 256; video from 8,
  default 32.
- **Window speed (18a, 18b):** orbiting a full-size window runs at 60 fps. **Nothing SwiftUI observes
  may change at frame or mouse-event rate** (the moving camera skips observation; playback's cursor
  and time are layers). Measure with `OrbitBenchmark`, window in front (`docs/howto.md`).
  Over-relaxed marching, frame interpolation and two frames in flight were measured and dropped
  (`docs/ideas.md`, Not wanted).
- The ground is met exactly per ray, not marched; the bounding ball is unchanged (24a). Fog is on
  camera rays only (25a; light shafts parked). Glow is gathered while marching; its size restarts
  the picture, its strength and color don't (25b); it costs nothing measurable, so it stays a
  uniform, not a function constant.
- Placement goes through `Placement.h`, so `DistanceEstimate.h` stays the formula's only file (23c).
- Function constants only with a measured speed reason. Four today (iterations, plane count, folds
  repeat, extended stack): 126 pipelines at launch, ≤ 504 in all.
- Post and HDR headroom never restart the picture.

### Formula and look
- **One formula:** the KIFS fold stack. The megastructure is options on it (11b), so the mixer can
  morph between both kinds. The formula boundary is untested until a truly different formula exists.
- **Default look (17b, owner chose from sheets):** the Fractal Dodecahedron's shape and camera,
  Gradient coloring (Deep Pastels, Repeat 1), Cool light, AgX at +1.2 EV. The old default is
  `Fractal.reference` / `SceneModel.reference` in the tests. Compare looks with offscreen render
  sheets (`docs/howto.md`).

## Owner's direction

- Drawn to **designed, symmetric, architectural** shapes as much as organic ones (folded
  megastructure, Jos Leys's polyhedral KIFS). Weigh this when choosing what comes after the planned
  steps.
- **Features first, layout and lanes when they're needed** (owner, 2026-12-01): no UI or timeline
  rework ahead of the features. Claude says when one is due: timeline lanes (Batch 5) after the
  lighting and materials batches, unless clip-making starts to hurt.
- **Everything moves independently** (owner, 2026-12-01): camera, fractal, sun and each extra light.
  Click the surface to light that spot stays parked (`docs/ideas.md`).
- **Zoom forever** (owner, 2026-12-01): no depth limit is the goal. Double-float first (Batch 7),
  then perturbation (Batch 8), after the formula settles; research in
  `docs/research/deep-zoom-precision.md`.
- A 2D Fractint-style app is a separate project for later.

## Open questions

- None.

## Known limits

Each feature page lists its own; these are the ones that cut across.

- Float precision: past about 14 iterations at scale 2.75 nothing more appears, and closer than
  about 10⁻⁵ to the surface the picture turns blocky (`docs/features/shape.md`; the fix
  is Batches 7 and 8).
- Computer use can't drive the Save panel (movie export) or pop-up menus: the owner checks those.
- A mix between unrelated fold-plane sets can show nothing part-way (`docs/features/mixer.md`).
- The quit question during a final render doesn't close with Escape; left as is.
- Video resume can't tell frames from an older build from new ones; Replace counts another video's
  frames outside the stretch as this video's (the alert says so).
- Movies tagged with the sRGB curve may look slightly different in non-Apple players.
- The Turn boxes show one of the equivalent angle sets: after a drag or blend y stays within ±90°.
- Smooth camera: a looping clip whose last key repeats the first turns slightly at the seam.

## Machine setup

- Xcode 27.2 at `/Applications/Xcode.app` (checked 2026-11-29), Metal Toolchain downloaded.
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
