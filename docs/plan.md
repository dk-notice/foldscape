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

Three remaining themed batches, in order (Batch A and Batch B are finished; see [finished.md](finished.md)): speed up sampling and ray marching next (so every heavier look feature runs fast from day one), settle the 3D color/material/lighting/optics engine after that, and wrap the stabilized controls in tactile instruments last. A Polish batch follows once building is done.

### Batch C — Renderer Performance & Sampling Efficiency

Built straight into the renderer with no viewport quality toggles (measured per item with
`OrbitBenchmark` and offscreen timings before keeping each change):

- **Step 61: Sampling & ray-marching efficiency** *(owner, 2026-12-19)*
  - **Space Warp Tile seam bug** (`docs/bugs.md`; moved here from a light session, recommended,
    owner OK'd, 2026-12-20): fix it with the marcher work, keeping fractal-specific code out of
    the marcher, plus a test that marches rays across several tile cells.
  - **Low-discrepancy / blue-noise sampling:** replace white-noise PCG in `Random.h` with
    Owen-scrambled Sobol (or blue-noise-dithered low-discrepancy sampling) for faster DOF, soft
    shadow, and glossy convergence and cleaner MetalFX input (re-approve stored reference baselines
    once with the owner).
  - **Beam / coarse-to-fine primary march:** run a tiny conservative coarse prepass (`Marcher.h` /
    `Render.metal`) so full-res primary rays skip empty bounding-ball steps without bias.
  - **Conservative cone-widening on diffuse bounce & soft-shadow rays:** widen hit tolerance with
    distance proportional to roughness or light angular radius (keeping sharp mirror bounces
    untouched; verified on render sheets).
  - **Russian Roulette & stochastic light sampling:** unbiased path termination from bounce 2–3
    onward for dark/low-throughput paths, and unbiased importance-weighted light selection when 3+
    lights are active (or on indirect bounces), preparing for Batch D's multi-light studio rigs.
  - **Zero-change shader cleanups:** share the 4-tap tetrahedron between `surfaceNormal` and
    `surfaceBend` on shiny/coated hits (removing Glitter smoothing's 11–15% duplicate DE cost),
    early-exit `onSurface()` when `|d|` is already on the surface, and pass `tMax = distance` into
    `reachesPoint()` so point/headlight shadow rays stop at the light.
- **Step 62: Adaptive export sampling & shader cache (`MTLBinaryArchive`)** *(owner, 2026-12-19)*
  - **Adaptive sampling for Final Render & Video:** stop shooting samples on converged backdrop and
    flat tiles while focusing GPU time on noisy crevices, metals, and DOF edges, exposed as a single
    optional **Adaptive sampling** checkbox in the Final Render and Video dialogs (on by default;
    never a viewport quality switch).
  - **`MTLBinaryArchive` pipeline cache:** persist compiled Metal pipelines on disk (keyed to the
    build's shader library so new builds invalidate cleanly) to eliminate launch compile work and
    first-toggle stalls across Batch B–D function constants.

### Batch D — 3D Color, Materials, Studio Lighting & Optics

- **Step 63: 3D-native palettes & gradient tools** *(owner, 2026-12-19)*
  - Replace the 2D FractalSet ramps in `GradientSet` with ~20 curated 3D-native Oklab palettes
    grouped by mood (*Mineral & Stone*, *Ceramic & Patina*, *Organic & Reef*, *Luminous / Emissive*,
    *Vivid*) with restrained reflectance, smooth cyclic wraps, live mini color ramps in the UI, and
    optional emissive or metallic-vein stop support.
  - Add **Reverse**, palette-wide Hue/Saturation/Lightness nudge, and **Photo Palette Drop**
    (extract an Oklab-balanced 3D palette from a dropped image via Apple's ImageIO; confirm Exposure
    note in `CLAUDE.md` before building).
  - **Delete & reorder individual gradient stops** *(owner, 2026-12-19)*: remove a specific color
    stop (down to the 2-color minimum) and reorder stops while moving each stop's paired per-color
    `Finish` and `Emission` together as one undo step (still to settle in Step 63's proposal:
    drag-to-reorder vs. move buttons, and Remove in the swatch popover vs. context menu).
- **Step 64: Expanded 3D coloring drivers, clamped range, decoupled finish masks & true Geode Cutout** *(owner, 2026-12-19)*
  - **Cutout Interior / Cut Face** color, finish, and emission override whenever the ray hits the
    cutout surface (`dCutout > dFractal` in `DistanceEstimate.h`), turning Step 54's Cutout into
    true geodes and banded agates.
  - New `Gradient Source` drivers in `PathTracer.h` (and `DistanceEstimate.h`): **Curvature / Edge
    Wear & Crevice Patina**, **Fresnel Rim Iridescence** (`dot(normal, viewDir)`), **Geological
    Strata** (3D height + subtle noise warp), **Radial (Core→Tip)**, **Iteration Level & Alternate
    Orbit Traps** (plane/axis/ring), and **Fine Surface Speckle / Veining** (3D noise / cellular /
    Kaliset in folded or object space).
  - **Clamped Min/Max gradient windowing** (`Wrap` vs. `Clamp` mode with `Min` / `Max` range remap,
    like Kaleo's `DiffSMin`/`DiffSMax`) so outer faces can hold pure chalk-white while color bands
    concentrate tightly in crevices or ridges without wrapping around.
  - **Decoupled material drivers:** allow Roughness, Metal, Coat, and Emission to read an
    independent structural driver from base Color (e.g., Orbit/Strata driving color while
    Curvature/Creases separately drive worn edges or metallic dust).
- **Step 65: Studio lighting, decoupled background & HDRI environment** *(owner, 2026-12-19)*
  - **Decoupled background vs. sky illumination** (`Affect Background` / independent backdrop color
    and brightness so bright ambient fill never forces a washed-out backdrop, and luminous bokeh
    backdrops don't tint the subject) plus a global **Emissive Multiplier** master control.
  - **HDRI environment map lighting** (importance-sampled `.hdr`/`.exr` loaded via Apple ImageIO;
    confirm Exposure note in `CLAUDE.md` before building).
  - **Free-standing local lights (studio area softboxes & 3D sphere/point lights):** positioned
    independently of the camera for controlled specimen wrap, crisp specular reflections, and
    cleanly path-traced internal lights dropped inside fractal hollows.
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
