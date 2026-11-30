# Step 11b — Megastructure options

## What was built

The folded megastructure (`reference/shadertoy/folded_megastructure_*.glsl`) is now options on the
fold stack, not a second formula. Maths: `docs/math.md`, "One iteration", "Base shapes", "The bounding ball".

- **Base Shape section** (under Fractal; Shape size moved here from Fractal as Size):
  - Shape: Box, Bevelled box, Cylinder, Ring, Slab (`Model/BaseShape.swift`).
  - Size; Thickness (Tube for the ring), only for cylinder, ring, slab.
  - Rounding (Bevel for the bevelled box; hidden for the ring).
  - Cut radius (0 = off) and Cut along x / y / z (shown once the cut is on): a cylinder cut through
    the shape, so every copy gets the hole.
- **Scale down to exactly 1** (range 1–3). At 1 copies don't shrink; the Centre rows grey out (they
  do nothing there).
- **Rotation step x/y/z** in Pre-transform: iteration i turns by rotation + i × step.
- **Fold twice** in Fold Planes, with Shift between x/y/z: fold, shift, fold again in each iteration.
- **Megastructure preset** (13 built-in): the reference's `fractal_position()` exactly, 4 rounds, its slab.
- Transform shift sliders now cover the full ±2 (the preset's shifts are about ±1.9); rotation step ±45°.

## Files

- Scene files gain `fractal.shape` (`kind`, `size`, `thickness`, `rounding`, `cutRadius`, `cutAxis`),
  `rotationStep`, `foldsTwice`, `shiftBetweenFolds`. No version bump.
- Older files (and the 12 older presets, left as they were) have `shapeSize`: it becomes the box's size
  (`Fractal.LegacyKeys`). They open as a plain box with no step and one fold.

## Key decisions

- **A fourth function constant, `extendedStack` (measured).** ms per sample, default scene, 1600×1000,
  64 samples, best of 5, old and new builds alternated:

  | Shader | Default scene |
  |---|---|
  | Before (step 11a) | 15.3–15.6 |
  | Everything as uniforms | 19.3 |
  | …without the second fold | 16.9 |
  | …without per-iteration rotations | 16.1 |
  | …without the shape switch | 18.2 |
  | **Constant off (kept)** | **15.4–15.6** |
  | Constant on, same shape | 19.1–19.4 |

  It's on when `Fractal.usesExtendedStack`: a shape other than the plain box, any rounding or cut, a
  rotation step, or Fold twice. Off, the shader is step 11a's (reference images unchanged). Launch still
  builds 126; any other combination builds its 21 iteration counts in the background on first use
  (`PipelineKey.siblings`). At most 504.
- **Rotations per iteration are built on the CPU** (`FractalUniforms.preRotations`, 20 matrices), so the
  GPU needs no sines. Without the constant only matrix 0 is read: reading one per iteration cost 5%.
- **Bounding radius:** today's formula from scale 1.1 up (unchanged numbers), a backward bound below
  (ρ + n·T at scale 1). `BoundingBallTests`: 60 random scenes over every option, plus 12 per shape at
  scale 1. Checked by breaking the bound: dropping the shift term or the ring's tube fails it.
- **The preset matches the reference exactly** by swapping x and z: the reference rotates about y then
  z, ours z then y then x, and its rotation directions differ. Its angles (0.37, 0.71 rad) become
  rotation step x −40.68°, y 21.20° (checked numerically), its shifts ×0.35 with x/z swapped
  (between −1.785, −1.82, −0.91; post −1.925, −1.75, −1.68), its slab 0.875 × 0.07 × 0.875 rounded 0.035.
- **Seen from outside.** From inside (the reference's fly-through) it is nearly black: the reference
  carves a tunnel along the camera path and lights it from the camera. Both stay parked in `ideas.md`,
  with endless repetition and two-part tiles (slab + ring, the shape editor).
- **No step limit trouble:** the Steps view shows no ray running out of steps on the preset, inside or out.
- **The cut is in the base shape's space** (every copy gets a hole), not a world-space tunnel.

## Gotchas found while testing (keep these)

- `[\Fractal.a.x, \Fractal.a.y]` as an array literal fails to type-check (Sendable key paths); declare
  the array's type, as `centreAxis` does.
- The Shape picker is a pop-up: background computer use can't open it (as with the Symmetry menu).
- Shader timing needs a second checkout of `main` built into its own derived-data folder
  (`git worktree add --detach <scratch>/old main`), then `test-without-building` alternating the two.

## Try in the app

- Presets → Megastructure. Then Base Shape → Cut radius 0.4: every slab gets a hole. Cut along z: they split.
- Shape → Cylinder, Size 1.4, Thickness 0.14, Cut radius 1.3: rings (the reference's ring band).
- Pre-transform → Rotation step y: drag slowly, the structure twists more with each round.
- Fold Planes → Fold twice off: half the structure's folds go.
- Default scene → Scale 1: a solid shape; add Post-transform shifts to spread copies.
- Any older file or preset: looks and runs exactly as before.
