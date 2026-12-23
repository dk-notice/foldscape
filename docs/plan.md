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

Two remaining themed batches, in order (Batches A, B, and C are finished; see [finished.md](finished.md)): settle the 3D color/material/lighting/optics engine next, and wrap the stabilized controls in tactile instruments last. A Polish batch follows once building is done.

### Batch D — 3D Color, Materials, Studio Lighting & Optics

- **Step 65c: Control channel drives and reads the interface** *(recommended, owner OK'd,
  2026-12-22; the owner wants the control channel as capable as agents need to check their own
  work)*
  - **Why:** `patch` changes a value without touching its control, so an agent can show the scene
    changed but not that a button or slider works; Step 65b's check of **Add Light**, **Local**
    and **Place at Camera** needed a throwaway `AXUIElement` script. Most items in
    [hand-checks.md](hand-checks.md) are "click this, confirm that".
  - **List the controls:** every inspector control with its name, current value and whether it
    is enabled (the rows already carry names: `SettingName`, `.marked(…)`).
  - **Operate one by name:** press a button, set a slider, tick a checkbox, through the path a
    click or drag takes (`FileMenu.afterEditing`, one undo step), not through `ScenePatch`.
  - **Reach the rest:** select a light slot; choose a menu item by its title.
  - **Read back:** an open alert's or dialog's text and buttons, and the last on-screen notice;
    answer an alert.
  - **Then:** do the queued hand-checks this makes possible, and say which still need a person.
  - **Exposure:** the same local socket (`--control` only, this user only), with more reach
    inside the app: update `AGENTS.md`, "Exposure", in this step.
  - **To settle in the proposal:** the command names; how a control is named when two rows share
    a label (one per light slot); whether pointer drags and clicks in the picture belong here or
    stay parked ([ideas.md](ideas.md), "Working on Foldscape").
- **Step 65d: Control channel renders at an exact size** *(recommended, owner OK'd, 2026-12-22;
  proposed by Codex after making two galleries through the control channel)*
  - `scripts/control.sh render "House of Windows.png" 1680 2100 512`: output path, width, height
    and sample target, independent of the window and the screen. Today a 1680 × 2100 `capture`
    means resizing the outer window to 840 × 1102 points on that display, allowing for the
    toolbar and Retina scale.
  - Resolve the path in the script, validate against the existing export limits and freeze
    `shownScene` as the Render dialog does. Reuse `MetalViewport`'s `makeFinalRender` closure and
    `FinalRender.run` / `save` for a [final PNG](features/final-render.md) with the scene
    embedded. Leave `capture` for viewport previews.
  - Reply success only after saving; report busy, cancelled, invalid or failed jobs without a
    dialog.
  - **Check:** the same portrait from two different window sizes against a manual export with
    identical sampling settings: compare decoded pixels, and reopen the PNG in Foldscape.
- **Step 66: Physical surface realism, optical post & water motion** *(owner, 2026-12-19)*
  - **Optical Bloom** in `Present.metal` (separable pass, zero extra path-tracing samples) for
    emissive cavities and metallic glints, **Spectral & Depth-Coupled Chromatic Aberration**
    (`CA Rad` + `CA Depth` multi-tap dispersion), **Lens Distortion**, and **Polygonal Bokeh**
    (blade count/rotation in `CameraRay.h`).
  - **Per-channel RGB + Luminance Tone Curve spline** and **Uchimura** tone mapper alongside
    AgX/ACES in Post.
  - **Procedural Micro-Surface Bump** (normal perturbation — stone grain, coral pores, carved
    strata, orbit-trap grooves — zero ray-marching overshoot) and energy-conserving **Velvet /
    Mineral Sheen** (`GlossTests`, `FurnaceTests`).
  - **Thin-Edge Translucency** (fast 2-probe DE thickness backlighting for jade, wax, and coral)
    and **Ground Water Drift & Wind Direction** for animated ripples.
- **Step 67: Volumetric atmosphere & refractive glass / SSS** *(owner, 2026-12-19)*
  - **True volumetric fog & light shafts** (scattering along rays so sunlight and crevices cast
    real god rays and backlit haze planes).
  - **Refractive glass / crystal** (internal ray marching with Snell/Fresnel refraction) and
    **multi-bounce volumetric subsurface scattering** (isolated after core materials so it never
    disturbs matte/GGX renders when off).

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
