# Build plan

The work ahead, in order. Each step ends with something visible on screen (or a measured result),
committed. What is already built, batch by batch and step by step, is in
[finished.md](finished.md); how each feature works now and why it is built that way (its
"Decisions") is on its page in `docs/features/`; the detail of a step is in its commits
(`git log --grep "Step 22d"`). Until 2026-12-02 each step also had a note in `docs/steps/`; the
last commit that has them is tagged `step-notes-archive`.

# Part 2 — improving a working app

How it works (revised with the owner, 2026-12-15):
- **Steps & cadence:** work one focused step per branch and per fresh session, stopping to confirm
  the plan before changing code. Completed batches are summarized in the `Finished steps` table
  of `docs/finished.md` and documented in `docs/features/` (their old outline prose was trimmed on 2026-12-15).
- **Cleanup & review:** run `scripts/test.sh`, `scripts/check-tests.py`, and `scripts/check-docs.py`,
  plus a fresh-eyes code review on the branch diff before merging. Keep Metal validation at batch
  ends; drop the heavy 7-agent code-only doc-polish ceremony (owner, 2026-12-15).
- **Versions:** skip per-batch version bumps and GitHub Releases while only the owner uses the app
  (owner, 2026-12-19); keep batch-end checks, and tag/notarize a release (`docs/features/releases.md`)
  only when ready for a public milestone. `v2.0` was the creative arc of Steps 48–51, replacing the
  old Batch 8 deep-zoom gate (owner, 2026-12-15).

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

## Upcoming steps (recommended, owner OK'd, 2026-12-24)

Batches A, B, C and D are built and Batch D's housekeeping is done
([finished.md](finished.md)). What is left before the Polish batch: redesigning the inspector
(making the tools faster, Step 67c, is done). No new
rendering or shape feature is scheduled before the release; the parked candidates are in
[ideas.md](ideas.md).

### Batch E — Inspector redesign

Read the [inspector review](research/inspector-review.md) before proposing Batch E work. It
holds the owner's choices (**Chosen**) and what each step's proposal still has to settle
(**Open**).

- **Scrubbable number fields** (drag to change, click to type; built in Step 68b as the number
  tile, `ScrubField`, on the Fractal section: [inspector.md](features/inspector.md)) wherever a
  single number is edited, in place of the tactile instruments first planned (owner, 2026-12-24; the list is
  under "Dropped from the plan"). The light balls, color swatches and gradient ramp stay.
- One row of six named tabs (Shape, Surface, Light, World, Camera, Post; built in Step 68c with
  the existing sections moved whole) and the nine Shape sections in UI-012 (recommended, owner
  OK'd, 2026-12-23).
- Every step keeps precise entry, live preview, Undo and Timeline marks, and leaves document
  keys and animation tracks independent of where a control appears.
- **Only Shape has been reviewed.** Each other tab's step starts with a walkthrough with the
  owner, recorded in the review, just before the step, so it is judged on the real number field
  and tabs and not on sketches (recommended, owner OK'd, 2026-12-24).

- **A new feature is a step of its own, not a rider on a tab's step** (owner, 2026-12-24): a
  tab step rearranges what exists. The Sphere primitive (69d, built), the gradient ramp editor (70b)
  and the lights rework (71b) each follow the step that lays out their tab. An idea picked at a
  walkthrough becomes a step the same way; the rest stay in [ideas.md](ideas.md).
- **Two kinds of number tile, as Blender has** (recommended after reading Blender's source,
  2026-12-25; [inspector.md](features/inspector.md), "Decisions"). A setting with a natural
  range keeps the tile with a fill bar, scrubbed by a share of its range. A setting with none
  (the ground's Height, fog's Distance: bars that are partly dead today) gets a tile without a
  bar, scrubbed by a fixed amount per point chosen for that setting; Position has one since
  Step 69c. Those amounts
  are guesses when a tab's step lays them out, and are tuned one by one later (owner,
  2026-12-25). Still to settle at each tab's step: which of its settings are of the second kind.

The steps, each building on the one before:

- **Step 70: Surface**
  Starts with the walkthrough (UI-027's proposed order, UI-001 and UI-028's color placement),
  which is where the colors are reworked. Read the [Surface review](research/surface-review.md)
  for the tile layout and material trials (UI-030–032). Shared masks and further rendering
  ideas (UI-033–034) are open proposals for separate steps. Cut Face gets the link back to Shape → Cutout that
  Step 69c's **Edit Cut Face Material →** has no partner for. It may split in two if that turns out large. Ideas to
  weigh there, none agreed ([ideas.md](ideas.md)): soft fold-color edges, color by face, finer gradient bands,
  surface weathering.
  - The new layout should fit 265 points: with macOS set to always show scroll bars, today's
    Colors row loses its stepper at the panel's narrowest ([inspector.md](features/inspector.md),
    Known limits; seen 2026-12-26).
- **Step 70b: The gradient ramp editor** (owner asked 2026-12-24; a step of its own, owner,
  2026-12-24; the points under "Still to settle" are its proposal's open questions)
  Replace the passive Gradient strip and `Colors` swatch row/stepper with a direct-manipulation
  ramp: click the bar to add a stop, drag a pin off to remove it, movable stop positions,
  midpoint diamonds for band width, a `Smooth`/`Linear`/`Step` curve, a surface-value histogram
  above the bar, a viewport hover/click probe to drop or select a stop at a clicked fractal
  spot, and a stop-hover band highlight in post without restarting accumulation. Photo Palette
  Drop and the swatch color/emission popovers are kept.
  - Still to settle: the maximum stop count (e.g. 8), the Mixer/Timeline blend rule for stops at
    different positions, whether viewport probing uses a modifier key or an eyedropper toggle,
    and whether it splits into the ramp and shader first, then the histogram, probe and
    highlight.
- **Step 71: Light and World**
  Starts with the walkthrough. The Sun Size range trial (UI-002) and the review's Match Sky
  note. Splits the Sky section, which Step 68c left whole on Light: the backdrop rows belong on
  World (the owner asked on 2026-12-25 whether Sky belongs there; kept whole until this
  walkthrough, recommended, owner OK'd). Ideas to weigh there, none agreed: click to light a spot, a headlight off to one side,
  a procedural studio dome, studio flags and black cards.
- **Step 71b: Sun toggle, a dedicated headlight and Local by default** (owner asked
  2026-12-24; a step of its own, owner, 2026-12-24; the points under "Still to settle" are its
  proposal's open questions)
  Give the Sun an explicit On/Off toggle (keeping its brightness and angles, and muting the sun
  disc and halo when off), treat the Headlight/Lantern as its own toggleable light, and make
  **Local** the default when adding extra lights, with Directional still available, plus
  per-light mute toggles.
  - Still to settle, first raised in the Step 71 walkthrough: whether the Headlight stays one
    of the 3 extra-light slots or gets a slot of its own, how old files and moods map, and
    whether Directional is a compact `Parallel` toggle or a `Local | Directional` choice.
- **Step 72: Camera and Post**
  Starts with the walkthrough. The Aperture, Bokeh and Chromatic Aberration range trials
  (UI-003, UI-004). Ideas to weigh there, none agreed: an aspect ratio lock, roll, lens shift,
  orthographic projection, tilted focus and focus stacking ("Photographic framing and focus").
- **Step 73: The rest of the window**
  Starts with the walkthrough of the Studio, Mixer, Timeline, menus, dialogs and export, which
  the review hasn't covered. Ideas to weigh there, none agreed: a one-line description
  under each section heading, and the timeline extras ("Timeline lanes, later").
  - Rider (whole-project simplify, 2026-12-22; one of the candidates six read-only reviewers
    found, not applied because each needs a look on screen, a timing run, or touches many
    docs): the Curve Editor's `TimeScale`, `Follow`, snapping,
    tick loop and zoom buttons copy `TimelineRuler`'s (already drifted: minor-tick opacity 0.4
    against 0.35); one shared scale type would save about 65 lines. Its handle geometry is
    also worked out twice (stems and knobs).

### Polish batch (placeholder; recommended, owner OK'd, 2026-12-20)

Starts when the owner says building is done. Steps are written then, from the audit's findings.

- **Feature freeze:** recorded in `state.md` as the owner's decision, so no session (Claude Code
  or Antigravity) builds a new feature until the batch is done.
- **Audit (read-only):** one reviewer per factor below, given the code and the factor only, each
  reporting ranked findings with a concrete failure case; a second, independent audit from the
  other agent (Claude Code or Antigravity). Nothing is fixed during the audit.
- **Known inputs to the audit:** the parked guards and cleanups in [ideas.md](ideas.md),
  "Profiling and code cleanup", and these two, moved here from the tweaks list (2026-12-26):
  - A simplify candidate (the same whole-project simplify, 2026-12-22; not applied): `Fractal`'s
    bounding radius repeats its main-stage sums for the detail stage (about 20 lines). Left
    alone because the number goes to the GPU and the order of additions is its last digit.
  - What the tests-still-lean pass (Step 67c-3, 2026-12-25) left, listed so the audit doesn't
    raise it as new: found by read-only helpers, not checked against the code, every saving an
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
- **Triage:** findings go to `docs/bugs.md`, `docs/tweaks.md` and `docs/ideas.md`; the owner
  picks fix / keep / drop with `/triage`.
- **Fix in priority order** (factors 1–3 first), each fix a normal step or light session with a
  test written first; then hand-check sittings through `docs/hand-checks.md`.
- **Re-score** with a fresh reviewer that isn't shown earlier scores, then a public release.

Factors, with scores from a Claude review on 2026-12-20 and the targets (done when every factor
meets its target). The scores are taken again at the start of the batch, before the audit, since
Batch E will have changed the code they describe; the ten factors stay as the areas the batch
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

## Dropped from the plan (owner, 2026-12-15)
- **Mandelbulb** (second formula family — narrow visual fit for the target aesthetic).
- **True Mandelbox mode (`+ p₀` per iteration and negative scale, optional 47b)** — evaluated side-by-side on a render sheet in Step 49 and skipped; leans cubic/mechanical with floating edge dust and adds a second formula mode, whereas per-plane offsets already unlock rich organic craters, hollow cages, and webs inside KIFS.
- **Batch 8 ("Zoom forever" / unpublished 3D perturbation to 10⁻⁵⁰)** — research-grade complexity
  that doesn't work with sphere folds or organic shapes and isn't needed for macro stills/clips.
- **Batch 9 (KIFS buildings / architectural-only shape editor)** — shifted away from architectural-only
  focus.

Dropped on 2026-12-24 (owner):
- **The tactile instruments** first planned for Batch E, in favor of scrubbable number fields:
  the Symmetry Triangle, the 4D Unfold rotary dial and Tilt Pad, the Cutout Orientation Sphere,
  the on-canvas ghost Cutout plane and ViewCube, the Neutral Material Pad, the Interactive
  Gradient Strip, the Kelvin Temperature Strip, the Focus & Depth-of-Field Scale and the 3-Zone
  Color Grading Wheel. The exposure histogram and focus peaking that came with them are not
  built either: they are readouts, so they can come back as ideas if missed.
- **Exploration sandbox & physical play** (old Step 70): the Latch & Experiment sandbox,
  Hold-to-Bypass, the Darkroom Light Table and USB MIDI / gamepad control.
