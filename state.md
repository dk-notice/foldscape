# State

Updated: 2026-11-30
Current step: steps 0–14 done (Part 1, tagged `v1.0`). **Step 15, samples test, done** 2026-11-30
(`docs/steps/15-samples.md`): sheets and clips from the opt-in `SampleSheets` test; owner chose the new
sample numbers (below). No app change. **Next: step 16, new sample settings** (Batch 1 of Part 2,
`docs/plan.md`). Later, if wanted: render presets with Gradient so the owner can decide whether any
should switch (presets untouched in 13b).

Where things are: rules in `CLAUDE.md`; layers and one frame in `docs/architecture.md`; recipes and
checklists in `docs/howto.md`; per-step detail in `docs/steps/`; maths in `docs/math.md`.

## Decided

### Project
- Name: Foldscape (working name). Private: not for sale or sharing (no licensing rules needed).
- Native macOS app, SwiftUI + Metal, Apple Silicon, **minimum macOS 26** (shader logging, MetalFX
  denoiser). Classic Metal API, not Metal 4.
- Hand-made Xcode project with synchronized folders, shared scheme `Foldscape`. One test target,
  `FoldscapeTests`, Swift Testing, hosted in the app for the GPU.
- Swift 6, main-actor isolation by default; model types are `nonisolated`.
- Bundle ID `local.foldscape.Foldscape`, signed to run locally (no developer account).
- **Git:** `main` plus one branch per step, merged when done. Remote: private GitHub repo
  https://github.com/dk-notice/foldscape (`origin`).
- A 2D Fractint-style app is a separate project for later.

### Working rules (owner, 2026-11-27)
- The owner doesn't review code; they approve plans by what they'll see and check results in the app.
  Done = works on screen, tests pass, `/simplify` or `/code-review`, docs current (`CLAUDE.md`).
- **Ideas mid-step (2026-11-29):** the owner mentions them, Claude parks them in `docs/ideas.md` tagged
  with the step they fit; none are built mid-step. Small viewing toggles may ride along with any step as
  housekeeping; anything touching shaders or the model goes with a related step or its own. Review the
  ideas list when planning each step.
- Re-approve a reference image only after showing the owner.

### App and controls
- One window (no New Window, no window tabs; closing it quits, through the same questions as Quit).
  Default size 1440×930 points, the shape of the owner's screen (1728×1117 points).
- Camera: drag orbit, right/Shift-drag pan, scroll or pinch dolly (scroll "up" = closer, owner
  confirmed), Option-scroll field of view, View → Reset Camera (⌘0), double-click focuses the lens.
- View menu: debug views ⌘1–⌘7 (Shaded, Normals, Steps, Depth, Distance Estimate, Albedo, Motion),
  Denoise ⌘D, inspector tabs ⌥⌘1–3, Show/Hide Mixer and Timeline ⌥⌘M. File: Open, Open Recent, Save,
  Save As, Render Final Image… (⌘R). Presets menu. Mixer menu: Keep Mix ⌘K, Swap A and B ⇧⌘K. Timeline
  menu: Play/Pause ⌥Space (plain Space outside text boxes), Loop, Smooth Camera Path, Add Key ⌥⌘K, Delete
  Key ⌥⌘⌫, Previous/Next Key ⌘[ ⌘], Go to Start ⌥⌘←.
- **Layout (12c, owner agreed 2026-11-29):** inspector (SwiftUI `.inspector`, right, open at launch, ~320
  points) in icon tabs Shape / Look / Camera, Xcode-style: fixed label column, plain headings with thin
  lines, sliders on their own line under label + box. Toolbar: debug view, samples, Denoise, HDR, Render
  Final, strip, inspector. Strip under the picture: mixer line, then timeline line (12d). A note on the
  picture while mixing or off a key. Tab, open sections and strip remembered across launches
  (UserDefaults). Colors are edited with a swatch that opens a color wheel (hue around, saturation
  outwards), a brightness slider and H/S/B boxes (owner asked, 2026-11-29; one drag = one undo step), not
  the system color picker.
- **US spelling on screen** ("color"; owner, 2026-11-29). Code names and file keys keep "colour" so saved
  scenes and presets still load (rule in `CLAUDE.md`).

### Model, files, undo
- `SceneModel` = camera + fractal + lighting + material + lens + post. **Undo covers everything but the
  camera** (orbiting shouldn't bury shape edits). One step = one drag, typed value, click, Reset,
  preset or Open.
- **Viewing choices** live in `AppState`, not saved or undone: debug view, samples target (default
  1024 until step 16 makes it 256), Denoise (on), HDR highlights (on), final-render and video settings.
- **Sample numbers (owner, 2026-11-30, from step 15's sheets; step 16 applies them):** window target
  default 256 (choices 16–16384, adding 32 and 128); final render from 32, default 256 (1024 for wide
  apertures); video from 8, default 32; no denoised final render. Step 15 found the window's fade worse
  than raw with a wide aperture from ~64 samples: step 16 checks it.
- Files: `.foldscape` (owner chose 2026-11-29; its own type so Finder opens it in Foldscape), JSON with
  `format` + `version` 1; older `.json` scenes still open. Missing fields keep defaults (no version bump for
  new settings); everything loaded is clamped. PNG and HEIC renders carry the scene as XMP and File → Open
  reads them.
- **Unsaved changes (12c):** the window's dot and "Save changes?" (before Open, Open Recent, a Finder
  open, close, Quit). Unsaved = scene **including the camera** (owner agreed), mixer or timeline differs
  from what was last opened or saved; the timeline's cursor never counts. Not a document app (one window),
  so no autosave or versions.
- **Timeline (12d, owner agreed 2026-11-29/30):** one lane of keys, each the whole scene incl. camera,
  saved and undoable (cameras still not undone, except a key's comes and goes with it). Per-key easing
  shown by shape (diamond steady, hourglass ease, circle hold). On a key the inspector edits it; between
  keys an edit (orbiting too) adds a key there. The mixer works on a key; between keys and while playing
  the picture is the timeline's alone. Cursor, playing and Loop are viewing choices. Camera path is a
  saved switch, Smooth (default: monotone cubic through the keys, never wider than them) or Straight
  (owner asked for the choice after the test clip `docs/clips/fly-around.foldscape`).
- 13 built-in presets (`Foldscape/Presets/`), the user's in `~/Library/Application Support/Foldscape/Presets/`.

### Renderer
- Progressive path tracer: matte surfaces, next event estimation to a sun with a size, sky, bounces
  (uniform, max 8). Linear light throughout; random numbers from pixel + sample index only, so offscreen
  renders repeat exactly. **Video noise changes per frame** (owner chose from two test clips, 2026-11-30):
  frame `n` seeds at sample `n × 65536`, so videos repeat exactly too; grain stays fixed per pixel.
- Window: 16-bit float, extended linear sRGB; offscreen and 8-bit PNG: sRGB, encoded by the GPU.
- Preview at ½ resolution while changing, full after 0.15 s still; one frame in flight.
- **Denoiser:** MetalFX in preview; on the still picture it fades to raw by 128 samples (owner chose
  this over always-denoised, 2026-11-28). Final renders use no denoiser (they start at 128 samples).
- Post and HDR headroom never restart the picture. HDR stretch capped at 4× (owner agreed 2026-11-28).
- **Function constants:** only with a measured speed reason (`CLAUDE.md`). Four today: iterations,
  plane count, folds repeat, extended stack. 126 pipelines built at launch, others on first use, ≤ 504.
  Bounces, debug views, guides, lens, post, base shape and its morph, colouring method: uniforms (each measured, see step
  notes; the morph check costs megastructure-style scenes ~4 %, accepted).
- `maxSteps` (256) and `maxBounceSteps` (160) are plain shader constants. If one becomes adjustable,
  measure before making it a function constant.

### Formula and look
- **One formula (owner agreed 2026-11-29):** the KIFS fold stack. The folded megastructure is options on
  it (base shapes, scale 1, rotation step, Fold twice), not a second formula, so the mixer can morph
  between both kinds. Testing the formula boundary waits for a truly different formula (Mandelbulb /
  Mandelbox).
- Default scene = the reference shader's shape, camera (distance 2.3, yaw −126°, pitch 24°, fov 42°) and
  sun position. **Its colours are no longer the target (owner, 13a):** default colours are written as screen
  colours and converted, Fold color 1, neutral light (Light → Colors: Warm / Neutral buttons), AgX at +2 EV (owner checked AgX with HDR on screen, 2026-11-30).
  The Shaded reference image uses its own fixed pre-13a scene and post, unchanged since step 7.
- **Presets store their whole look** (13a, tested), so changing a default never changes a preset.
- **Older files keep their look:** a field missing from a file falls back to its pre-13a value
  (`forOlderFiles`), not today's default.
- Colour: **Coloring switch Planes | Gradient** (13b). Planes (default): trap banding, then **strongest
  fold plane wins** (owner chose from renders 2026-11-28). Gradient (owner chose from renders and three
  reference videos, 2026-11-30): a looping ramp of 2–5 colours along the formula's orbit average,
  blended in Oklab, Repeat and Offset, sets Geode / Kaleido / Orchid / Earth / From planes plus a More
  sets menu of twelve adapted from FractalSet (owner asked; lightness remapped for lit surfaces) (sets
  write colours; files store colours). Both then a top colour on up-facing surfaces. Planes ↔ Gradient
  crossfade in the mixer and timeline. Level, plane traps, crevice tint parked in `docs/ideas.md`.
- Lens: focus and aperture relative to the camera's distance (owner agreed 2026-11-28).
- Grade as lift / gamma / gain, not a point-curve editor (owner chose, step 9).
- Final-render formats (owner agreed): PNG, PNG 16-bit, HDR HEIC (gain map), OpenEXR.

### Plan
- **Step 12 (owner agreed 2026-11-29):** blending on the CPU into one ordinary `SceneModel`; the renderer
  never sees the mixer or timeline. 12a an **A↔B crossfader** (not several channels: averaging many
  fractals tends to mush), 12b base-shape morph (owner asked; straight distance blend, no easing, owner
  chose from renders; a kept morph is saved in the file, owner chose 2026-11-29), 12c window layout
  (owner agreed 2026-11-29: tabs Shape / Look / Camera, viewing choices in the toolbar, mixer and later
  timeline in a strip under the picture; Xcode-style inspector look), 12d timeline (done; see Model above).
  Possible later: Camera/Scene two lanes, ruler zoom. Mixer and timeline are saved beside
  `scene` in the file; presets stay single scenes. Blending rules: `docs/plan.md`, step 12.
- Step 13 colour pass (owner agreed 2026-11-30): 13a done (chosen from a sheet of whole looks: Today /
  Recommended / Bolder / Softer, owner picked Recommended; preset retune also from renders). 13b done
  (gradient coloring). Compare looks by rendering sheets offscreen (`docs/howto.md`).
- **Step 14 video export (owner agreed 2026-11-30):** frames are always PNGs in a folder first (never
  lost; resume = skip frames already there, identical results). 14a done: dialog (size, draft half size,
  frame rate, samples from 16, seconds from/to, PNG / PNG 16-bit), resume, disk check, quit question.
  14b done (owner agreed 2026-11-30): H.264 (8-bit, plays anywhere), HEVC 10-bit only (no banding), ProRes
  422 HQ, made from the frames by AVFoundation; Save panel for the movie, frames in "<movie> frames" beside
  it, removed after the movie checks out unless Keep frames; constant quality, no quality choice; tagged
  sRGB curve so QuickTime matches the PNGs. 14c motion blur and 14d denoised preview dropped (owner,
  2026-11-30: mostly 60 fps videos; raw drafts at 12–16 samples look finished). HDR video parked in
  `docs/ideas.md`.
- **Part 2 (owner agreed 2026-11-30):** batches in this order, because speed and defaults change what every
  later decision is based on: 1 Faster and fresher (15 samples test, 16 new sample settings, 17 new
  default look from Fractal Dodecahedron + Pastels, 18 window speed-ups, 19 quality modes Fast / Normal /
  High Quality, 20 cleanup) → `v1.1`; 2 Lighting and setting (sun control: "follows camera" switch and
  Option-drag, camera conveniences, several lights + headlight, ground, horizon / fog / glow); 3 Materials
  (GGX roughness and metal, clear coat, material presets); 4 Shape review (symmetry thumbnails, review
  sheets of every shape control, apply + descriptions + morph slider, slice + new options, randomize /
  mutate); 5 Timeline lanes (design mock-up first, lanes per camera / shape / colour / light, mixer weight
  per group). Batch 1 is firm; 2–5 are outlines, re-read with the owner before each. Other ideas stay
  parked; motion blur and denoised video drafts are "not wanted" (`docs/ideas.md`).

## Owner's direction (2026-11-28)

- Drawn to **designed, symmetric, architectural** shapes as much as organic ones: wanted "all of" the
  folded-megastructure shader and liked Jos Leys's polyhedral KIFS gallery. Our fold stack is Leys's
  original KIFS algorithm, so his gallery is reachable without new features. Weigh this when choosing
  what follows the planned steps. The rest of the megastructure (shape editor, tunnel, endless
  repetition, fold-following textures) is in `docs/ideas.md`.

## Open questions

- None open. Window speed is steps 18–19.

## Known limits

- The quit question during a final render doesn't close with Escape (Return keeps rendering); left as is.
- `AppState` starts a final render through a closure from `MetalViewport` (see `docs/architecture.md`).
- Video resume can't tell frames from an older Foldscape build (shader changes) from new ones; Replace
  keeps another video's frames outside the stretch and counts them as this video (the alert says so).
- Computer use can't drive the Save panel (movie export): the owner clicks it (`docs/howto.md`).
- Movies tagged with the sRGB curve may look slightly different in players that ignore the tag (non-Apple).
- Smooth camera: a looping clip whose last key repeats the first turns slightly at the seam (curve ends use
  the straight slope).

## Machine setup

- `xcode-select` points at `/Applications/Xcode.app` (Xcode 27.2, checked 2026-11-29). Metal Toolchain
  downloaded (`xcodebuild -downloadComponent MetalToolchain`).
- The Claude app has Screen Recording permission. Computer use: ask each session (`docs/howto.md`).
