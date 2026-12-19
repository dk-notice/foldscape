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

## Upcoming steps (recommended, owner OK'd, 2026-12-19)

Steps 53–55 (Smooth folding, Geode cutout, 4D KIFS slices) are merged (Step 53's on-screen check is
queued in `docs/hand-checks.md`). Before
starting Batch A, run their batch-end checks (`docs/howto.md`, "Batch-end checks": fresh-eyes code
review, Metal API + Shader validation, mechanical scripts; skipping a public `v2.2` release per
owner, 2026-12-19) and optional `/triage`.

Then work through three themed batches in order — fix navigation and darkroom flow first, settle the
3D color/material engine second, and wrap the stabilized controls in tactile instruments last:

### Batch A — Feel, Flow & Darkroom Calm

- **Step 56: Viewport navigation, timeline camera path & camera slots** *(owner confirmed issues, 2026-12-19)*
  - **Timeline zoom-path fix:** couple `OrbitCamera.blend` and `CameraPath.smoothCamera` `target`
    interpolation to normalized log-distance progress `s(t) = (d(t) − d_a) / (d_b − d_a)` (falling
    back smoothly to linear `t` when distances match), so zooming closely onto a surface between
    keys flies straight along the ray instead of plunging inside the fractal.
  - **Surface-aware zoom & visible orbit pivot:** scale scroll dolly speed by distance to the
    nearest surface ahead so a wheel tick near a front edge doesn't punch inside; add a neighborhood
    probe fallback for lacy fractal gaps; show a brief fading pivot reticle when the orbit center
    moves; revisit zoom-out recentering with the owner in Step 56's proposal (note the 2026-12-01
    decision in `state.md`).
  - **Trackpad vs. Mouse separation:** on trackpads (`hasPreciseScrollingDeltas`), map Pinch to Zoom
    (without momentum coasting) and two-finger drag to Orbit / Shift-drag to Pan (using both X and Y
    deltas, with a preference to keep scroll-zoom); on mice, add an Invert Scroll Zoom preference.
  - **Screen-space light drag & clear modes:** move canvas light dragging (`Light.swing`) into
    camera view space (matching `LightBall`), show a clear HUD notice when dragging a Headlight in
    `Move: Light` instead of silently orbiting the camera, give `Move: Light / Fractal` clearer
    visual cues, and add **Camera Memory Slots (`[1–4]`)** to bounce between saved angles without
    touching the fractal.
- **Step 57: Timeline usability overhaul**
  - Standard transport cluster on the bar (`⏮ ◀ ▶/❚❚ ▶ ⏭` + direct `Export Video…` button).
  - Show selected-key controls (`Time`, `Easing`, `Turns`, `Delete`) contextually instead of keeping
    a dozen greyed-out controls permanently on the bar.
  - **1-click Quick Loops** (Turntable 360°, 4D Unfold 0°→360°, Color Flow 0→1, A↔B Ping-Pong) and a
    **Close Loop** action that copies Key 1 to the end.
  - Hide empty lanes by default (taller active rows), add **Duplicate Key** and **Stretch Keys to
    Length**, hover key thumbnail previews, and an explicit Auto-Key indicator/toggle.
- **Step 58: Inspector darkroom calm, settings pruning & chrome polish**
  - Neutral graphite resting slider fills (accent tint on hover/drag only), double-click any slider
    to reset that single parameter, and subtle modified dots on non-default sliders.
  - Active/modified status pills on collapsed section headers and inline enable switches on optional
    headers (`4D Slice`, `Box & Sphere`, `Fog`, `Ground`, `Glow`).
  - Prune inactive/misplaced controls (keeping saved-file compatibility): hide `Ripple size` /
    `Pattern` at `Ripples = 0`, `Halo size` at `Halo = 0`, and `Top / Slope` rows at `Slope = 0`;
    move `Field of view` into `Lens`; collapse `Camera` coordinates and move `Placement` to the
    bottom; tuck `Glitter smoothing` and raw mirror-plane normals neatly into disclosures/advanced.
  - Chrome polish: hover-only `B` and `Pin` badges on Studio Drawer & `Vary` thumbnails, highlight
    the active preset, de-segment the `Studio | Mix | Edit | Animate` toolbar toggles, and add a
    one-key Clean Canvas / Zen toggle (`Tab`).

### Batch B — 3D Color, Materials & Look

- **Step 59: 3D-native palettes & gradient tools** *(owner, 2026-12-19)*
  - Replace the 2D FractalSet ramps in `GradientSet` with ~20 curated 3D-native Oklab palettes
    grouped by mood (*Mineral & Stone*, *Ceramic & Patina*, *Organic & Reef*, *Luminous / Emissive*,
    *Vivid*) with restrained reflectance, smooth cyclic wraps, live mini color ramps in the UI, and
    optional emissive or metallic-vein stop support.
  - Add **Reverse**, palette-wide Hue/Saturation/Lightness nudge, and **Photo Palette Drop**
    (extract an Oklab-balanced 3D palette from a dropped image via Apple's ImageIO; confirm Exposure
    note in `CLAUDE.md` before building).
- **Step 60: Expanded 3D coloring drivers & true Geode Cutout** *(owner, 2026-12-19)*
  - **Cutout Interior / Cut Face** color, finish, and emission override whenever the ray hits the
    cutout surface (`dCutout > dFractal` in `DistanceEstimate.h`), turning Step 54's Cutout into
    true geodes and banded agates.
  - New `Gradient Source` drivers in `PathTracer.h` (and `DistanceEstimate.h`): **Curvature / Edge
    Wear & Crevice Patina**, **Fresnel Rim Iridescence** (`dot(normal, viewDir)`), **Geological
    Strata** (3D height + subtle noise warp), **Radial (Core→Tip)**, **Iteration Level & Alternate
    Orbit Traps** (plane/axis/ring), and **Fine Surface Speckle / Veining** (3D noise / cellular /
    Kaliset in folded or object space).
- **Step 61: Physical surface realism, optical post & organic motion**
  - **Optical Bloom** in `Present.metal` (separable pass, zero extra path-tracing samples) for
    emissive cavities and metallic glints, **Spectral Chromatic Aberration** (multi-tap dispersion),
    and **Polygonal Bokeh** (blade count/rotation in `CameraRay.h`).
  - **Procedural Micro-Surface Bump** (normal perturbation — stone grain, coral pores, carved
    strata, orbit-trap grooves — zero ray-marching overshoot) and energy-conserving **Velvet /
    Mineral Sheen** (`GlossTests`, `FurnaceTests`).
  - **Thin-Edge Translucency** (fast 2-probe DE thickness backlighting for jade, wax, and coral).
  - **Global Twist & Bend** (pre-fold space warp with conservative step factor checked in
    `SafeDistanceTests`) and **Ground Water Drift & Wind Direction** for animated ripples.

### Batch C — Tactile Instrument UI & Play

One quiet monochrome hero instrument per Inspector tab, with exact numbers tucked into collapsible
disclosures (following `LightBall`'s pattern) so zero numeric precision or Timeline marking is lost:

- **Step 62: Shape & Cutout tactile instruments**
  - **Symmetry Triangle** (Wythoff wedge pad + `Reach`, collapsible exact `Center x, y, z`) for
    continuous morphing across all Platonic, Archimedean, and intermediate solids.
  - **4D Unfold continuous `0°–360°` rotary dial + `XW × YW` Tilt Pad**, **Cutout Orientation
    Sphere** (reusing `LightBall`'s interaction), and optional on-canvas ghost Cutout plane +
    ViewCube.
- **Step 63: Surface, Light & Camera tactile instruments**
  - **2.5D Neutral Material Pad** (`Roughness × Metal` + scroll `Coat`) and **direct-drag
    Interactive Gradient Strip** (drag on the ramp for `Offset`, scroll/handles for `Repeat`).
  - **Kelvin Temperature Strip** (`2600K–9500K`) for Lights.
  - **Optical Focus & Depth-of-Field Scale** (with brief focus-peaking while dragging Focus),
    **3-Zone Color Grading Wheel** (`Shadows / Mids / Highs`, replacing 12 R/G/B Lift/Gamma/Gain
    bars), and a live mini **Histogram** over Exposure.
- **Step 64 (Optional): Exploration sandbox & physical play**
  - **Latch & Experiment** wet/dry sandbox (built on the existing Mixer blend engine),
    **Hold-to-Bypass** module auditioning, full-window **Darkroom Light Table** contact sheet for
    Pins and `Vary`, and native macOS **USB MIDI / Gamepad** (`CoreMIDI` / `GCController`) control.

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
