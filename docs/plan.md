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
  the plan before changing code. Completed batches 1–4 are summarized in the `Finished steps` table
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

## Upcoming steps (owner, 2026-12-19)

One remaining themed batch before the Polish batch (Batches A, B, C, and D are finished; see [finished.md](finished.md)): wrap the stabilized controls in tactile instruments next. A Polish batch follows once building is done.

### Control channel: directing an animation (recommended, owner OK'd, 2026-12-24)

Three steps before Batch E, so an agent can direct a whole animation session through
`scripts/control.sh`, from inspecting a scene to a verified movie, with no clicks, dialogs or
hand-edited scene files. Existing commands keep working. New read commands reply with JSON; a
key is named by track and time (`shape@3`), a lane or every track by `lane:light@3` / `all@3`,
or by the start of its id (`id:7f3a9c1e`). Batch D's end checks run after these steps.

- **Step 65e: Read and direct the timeline.** Changes no key. `timeline info` (length, cursor,
  playing, loop, camera path, lanes, selection, tweaks not keyed, what is preview-only), `keys`,
  `key show`, `eval <time> [paths]` (the scene a video shows at a time, without moving the
  cursor), `length`, `time` read back exactly, `play`, `pause`, `loop`, `camera-path`,
  `go start|end|prev|next [track]`, `lane open|close`, `zoom in|out|fit`,
  `preview commit|discard`, `key select`.
- **Step 65f: Edit keys precisely.** `key add|set|move|copy|delete|clear|ease|turns|handle` on
  the eight tracks, a lane or every track, at an exact time: a partial edit keeps the key's other
  values and other tracks' keys at the same time; each is one undo step or refused whole; the
  reply gives the values stored and any adjustment (spacing, a joined neighbour, split turns).
- **Step 65g: Render a video to a destination, and the acceptance demo.** The dialog's resume,
  replace and low-disk checks move into code the dialog and the channel share. `video check`
  (effective settings, frame count, disk, conflicts; the time estimate on request), `video start`
  (returns once accepted; every format, size, half size, frame rate, samples, adaptive, time
  range, Keep frames; existing frames need `on-existing=resume|restart|replace`, low disk
  `low-disk=allow`, else an error that says so), `video status`, `video wait`,
  `video stop [now]`. The report gives the verified path, format, size, frame rate, duration and
  frame count. A movie is made only when every frame of the stretch exists, as in the app. Adds
  a line to `AGENTS.md`'s Exposure (owner's OK needed in that step's proposal). Ends with the
  owner's demo: a six-second loop keyed through the channel, 1280 × 720 H.264 at 24 fps and 32
  samples to a path with spaces, stopped and resumed, 144 frames, with the command sequence in
  the docs; small fixtures for the other formats, collisions, failures and recovery. If the
  video work fills the session, the demo becomes Step 65h.

### Batch E — Tactile Instrument UI & Play

One quiet monochrome hero instrument per Inspector tab, with exact numbers tucked into collapsible
disclosures (following `LightBall`'s pattern) so zero numeric precision or Timeline marking is lost:

- **Step 68a: UI structure cleanup for the instruments** *(recommended, owner OK'd, 2026-12-20)*
  Behavior-neutral: the app looks and works exactly the same, and the full test suite and docs
  pictures don't change. A separate step so a problem in Step 68b can't come from either the
  reorganizing or the new instrument. Starting point (exact scope is the proposal's call): the
  `AppState` split sketch and `LightBall` pattern note in [finished.md](finished.md), Batch B
  end checks.
  - Split `AppState` by area (`WorkspaceState`, `TimelineViewState`, `ViewportState`,
    `StudioState`), with `AppState` kept as the document, undo, file and export coordinator and
    one `cancelTransientWork()` in place of the cleanup now repeated in `load`, `loadSnapshot` and
    `sendSnapshotsToMixer`.
  - Building blocks for the instruments, not one big container: reuse `InspectorDisclosure` for
    the tucked exact numbers, extract a small drag-and-undo modifier (`@GestureState` cancel,
    `FileMenu.endTyping`, `beginEditDrag`/`endEditDrag`), and share `DirectionBall.Drag` between
    `LightBall` and Step 68b's Cutout Orientation Sphere.
  - Split only the Inspector views the instruments replace.
- **Step 68b: Shape & Cutout tactile instruments**
  - **Symmetry Triangle** (Wythoff wedge pad + `Reach`, collapsible exact `Center x, y, z`) for
    continuous morphing across all Platonic, Archimedean, and intermediate solids.
  - **4D Unfold continuous `0°–360°` rotary dial + `XW × YW` Tilt Pad**, **Cutout Orientation
    Sphere** (reusing `LightBall`'s interaction), and optional on-canvas ghost Cutout plane +
    ViewCube.
- **Step 69: Surface, Light & Camera tactile instruments**
  - **2.5D Neutral Material Pad** (`Roughness × Metal` + scroll `Coat`) and **direct-drag
    Interactive Gradient Strip** (drag on the ramp for `Offset`, scroll/handles for `Repeat`).
  - **Kelvin Temperature Strip** (`2600K–9500K`) for Lights.
  - **Optical Focus & Depth-of-Field Scale** (with brief focus-peaking while dragging Focus),
    **3-Zone Color Grading Wheel** (`Shadows / Mids / Highs`, replacing 12 R/G/B Lift/Gamma/Gain
    bars), and a live mini **Histogram** over Exposure.
- **Step 70 (Optional): Exploration sandbox & physical play**
  - **Latch & Experiment** wet/dry sandbox (built on the existing Mixer blend engine),
    **Hold-to-Bypass** module auditioning, full-window **Darkroom Light Table** contact sheet for
    Pins and `Vary`, and native macOS **USB MIDI / Gamepad** (`CoreMIDI` / `GCController`) control.

### Polish batch (placeholder; recommended, owner OK'd, 2026-12-20)

Starts when the owner says building is done. Steps are written then, from the audit's findings.

- **Feature freeze:** recorded in `state.md` as the owner's decision, so no session (Claude Code
  or Antigravity) builds a new feature until the batch is done.
- **Audit (read-only):** one reviewer per factor below, given the code and the factor only, each
  reporting ranked findings with a concrete failure case; a second, independent audit from the
  other agent (Claude Code or Antigravity). Nothing is fixed during the audit.
- **Triage:** findings go to `docs/bugs.md`, `docs/tweaks.md` and `docs/ideas.md`; the owner
  picks fix / keep / drop with `/triage`.
- **Fix in priority order** (factors 1–3 first), each fix a normal step or light session with a
  test written first; then hand-check sittings through `docs/hand-checks.md`.
- **Re-score** with a fresh reviewer that isn't shown earlier scores, then a public release.

Factors, with scores from a Claude review on 2026-12-20 and the targets (done when every factor
meets its target):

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
