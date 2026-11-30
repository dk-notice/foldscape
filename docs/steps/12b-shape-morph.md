# Step 12b — Base-shape morph

## What was built

- Mixing two scenes with **different shape kinds** (or cuts along different axes) now melts one shape
  into the other as Mix moves. Before, it switched at 50 %.
- A cut on one end only now grows from nothing along its own axis (no morph needed).
- **Keep Mix** part-way through a morph keeps the in-between shape. Base Shape then shows
  "Morphing 30 % towards Ring" above Shape; the rows edit the first shape. Choosing another Shape or Reset
  ends it (re-choosing the shape already shown doesn't: a picker doesn't report it).
- Files save a kept morph (`fractal.shapeMorph`: `shape`, `amount`), only when there is one.

## Key decisions

- **Distances blend:** `d = (1 − t)·d₁ + t·d₂` in `iterate()` (`DistanceEstimate.h`), each from
  `baseShapeDistance()` with its own settings (math: `docs/math.md`, "Base shapes"). Only with the
  `extendedStack` constant on, and only while `FractalUniforms.morphAmount > 0`. Bounding ball: the larger
  of the two shapes' reaches.
- **Straight blend, no easing curve** (owner looked at renders at 0/25/50/75/100 %: box→ring, box→slab,
  Megastructure slab→ring; even enough).
- **Model:** `Fractal.shapeMorph: ShapeMorph?` (`Model/ShapeMorph.swift`), made only by `Fractal.blend`.
  Saved (owner chose), because Keep Mix and Save as Preset take the picture on screen; without saving a
  kept morph would snap to one end. Written only when present: older files and the 13 presets read as
  before, no version bump. Clamping: amount ≤ 0 drops it, ≥ 1 makes the second shape the shape; a damaged
  one is dropped. `usesExtendedStack` is on during a morph (box → ring keeps the box as shape 1).
- **Blend rule** (`Fractal.blendShapes`): two plain shapes that `blends(with:)` each other (same kind, and
  same cut axis or a cut on at most one) blend setting by setting, as in 12a; otherwise A's shape morphs
  towards B's. An end that already morphs is two weighted shapes; matching shapes merge. More than two
  different shapes don't fit the shader's two slots: the two heaviest are kept. So a kept morph carries on
  unchanged as Mix leaves 0; the jump comes where the third shape outweighs one of A's (e.g. 70/30
  slab/ring towards a box: at about 23 % the ring, then weighing 23 %, gives way to the box).
- **No new function constant.** ms per sample, 1600×1000, 64 samples, best of 5, three alternating rounds
  against main:

  | Scene | main | 12b |
  |---|---|---|
  | Default scene (constant off) | 15.4 | 15.4 |
  | Megastructure, no morph | 7.3–7.4 | 7.6–7.9 |
  | Megastructure mid-morph (slab → ring 50 %) | — | 7.8–8.1 |

  The ~4 % on megastructure-style scenes is the morph check; a fifth constant would double the possible
  pipelines (504 → 1008) for it, so not worth it.
- **12a's Swap at 50 % flip is fixed:** ½·A + ½·B either way round (`MixerTests.swapAtHalfKeepsThePicture`,
  and checked on screen).

## Tests

- `BoundingBallTests.morphStaysInsideTheBoundingBall`: every pair of kinds at 25/50/75 %, tight (no shifts,
  small centre, one shape small and one big), a third at scale 1 with cuts along different axes. Checked by
  breaking it: dropping the second shape's reach fails it. (A first version with random shifts passed even
  then: the shifts made the ball too big for the reach to matter.)
- `MixerTests`: the rules (morph only when kinds or axes differ, cut growing, kept morph merging, three
  kinds) and Swap at 50 % on the GPU. `SceneFileTests`: no morph written, bad morphs. Layout test.

## Try in the app

- Presets → Megastructure. Mixer → B → Current Scene. Then Base Shape → Shape → Ring and drag Mix:
  rings flatten into slabs.
- At 30 %: Keep Mix. The picture stays; Base Shape says "Morphing 30 % towards Slab". Save, reopen: the
  same picture. Choosing another Shape ends the morph; Undo brings it back.
- Swap A and B at exactly 50 %: the picture no longer changes.
- On the default scene the base shape is too small to see at 11 iterations: set Iterations 2 first.
