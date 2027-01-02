# Shape

## What it does

The Fractal and Transform tabs build the fractal: a small base shape (a box by default), copied again and again
through a set of mirrors, each copy smaller than the last. Each repeat is one **iteration**:

| 1 iteration | 2 | 3 | 12 (the default) |
|---|---|---|---|
| ![1 iteration](../images/feature-shape-iterations-1.jpg) | ![2 iterations](../images/feature-shape-iterations-2.jpg) | ![3 iterations](../images/feature-shape-iterations-3.jpg) | ![12 iterations](../images/feature-shape-iterations-12.jpg) |

The same controls make very different shapes: compare the
[Sierpinski Octahedron](../images/preset-sierpinski-octahedron.jpg),
[Undertow](../images/preset-undertow.jpg) and
[Fossil Reliquary](../images/preset-fossil-reliquary.jpg) presets.

## How to use it

Inspector → Fractal tab (⌥⌘1) and Transform tab (⌥⌘2). Every row: [controls.md, Fractal tab](../controls.md#fractal-tab) and [Transform tab](../controls.md#transform-tab).

- **Fractal:** Iterations (0–20) adds detail. Scale (1–3) is how much each copy shrinks: about 2–3
  gives a fractal, 1.5 a nearly solid polyhedron, 1 no shrinking at all. Center X, Y, Z is the point
  each copy shrinks towards; it is what makes the shape uneven (greyed out at scale 1, where it does
  nothing). At 0 iterations the picture is the bare base shape: the tile says so, and Scale and
  Center are greyed out. **Softness** (bar 0…0.3, typed 0…2, default 0) rounds the sharp V-creases where
  mirror fold planes meet into soft, organic coral, bone and eroded-stone curves; 0 keeps razor-sharp
  edges.

  ![Default shape with Softness 0.2](../images/feature-shape-smooth-folding.jpg)
- **Cutout:** cracks the finished fractal open without altering its folds or shading. Three buttons pick
  **Off**, **Slice** (a flat cutting plane), or **Sphere** (a concave spherical cavity scoop).
  **Slice** sets the plane's **Azimuth** and **Elevation** and its **Offset** (bar −2…2, typed
  −20…20; 0 cuts through the middle), with **Face Camera** (aims the cut at your view in fractal
  space, keeping Offset) and **Flip Side** (the same plane with the other half kept). **Sphere**
  sets **Center X, Y, Z** (bar −2…2, typed −20…20) and **Radius** (bar 0…2.5, typed 0…30), with
  **Scoop Front** (places the bowl on the camera-facing side) and **To Origin** (moves it back to
  the middle); both keep Radius. **Edit Cut Face in Surface →** opens the cut's own color and shine
  on the Surface tab. Because color sources evaluate right
  on the exposed cut face, slicing open a solid specimen reveals its banded mineral layers and
  emissive interior chambers automatically.

  | Default shape, Slice (offset 0) | Default shape, Sphere cutout (radius 1.15) |
  |---|---|
  | ![Default shape sliced flat through its central chamber](../images/feature-shape-cutout-slice.jpg) | ![Default shape with a concave spherical bowl scooped into its front](../images/feature-shape-cutout-sphere.jpg) |
- **4D Slice:** extends the fractal into a fourth dimension (`w`) and shows a 3D slice through it,
  so animating a single angle unfolds structures continuously inside-out without losing symmetry or
  collapsing. Flip the **4D Slice** header switch on (off by default, keeping 3D scenes untouched), then adjust:
  - **Unfold** (bar 0°…360°, typed −3600°…3600°): rotates inside the 4D symmetry wedge so the shape
    blooms and turns inside-out while keeping full 3D Platonic symmetry. Keying 0° to 360° on the
    Timeline makes a seamless loop in two keys.
  - **Slice W** (bar −1.5…1.5, typed −4…4): slides the 3D slice along the fourth dimension, changing
    the cross-section while keeping full 3D symmetry.
  - **Center W** (bar 0…2, typed 0…2, default 0.5; dimmed at Scale 1): sets the 4th coordinate of
    the scaling center, giving the 4D fractal solid thickness along `w`.
  - **Slice XW**, **Slice YW**, **Slice ZW** (bars 0°…360°, typed −3600°…3600°): tilt the 3D slice
    hyperplane across the three 4D rotation planes for classic 4D tumbling loops.

  | Default shape, 4D Unfold 60° | Default shape, 4D Unfold 240° |
  |---|---|
  | ![Default dodecahedron unfolded to 60 degrees in 4D, blooming into a pink icosahedral rosette](../images/feature-shape-4d-unfold-60.jpg) | ![Default dodecahedron unfolded to 240 degrees in 4D, opening recessed pentagonal geodes on every face](../images/feature-shape-4d-unfold-240.jpg) |
- **Fractal → Symmetry and Form:** the quickest way to a new shape. **Symmetry** picks the mirrors:
  Tetrahedral, Octahedral or Icosahedral. **Form** picks where the center sits among them: on a
  Vertex, Edge or Face of the solid, or Truncated; its menu names the polyhedron each gives
  ("Vertex: Dodecahedron"). Picking a Symmetry keeps the Form, and both keep the scale, so a high
  scale can give sparse dust: lower Scale after. Form says Custom once the center is moved by hand.
- **Menger** (a switch in Folds; the Menger fold): mirrors `z` after scaling (Knighty's Menger3) to carve
  cross-cut cube, bone, and open lattice structures. With Octahedral symmetry, Scale 3, Center
  (1, 1, 1), and Box size 1, **Split** at 0.5 builds the classic Menger sponge; lower values
  (0…0.4) widen windows into airy ribs, higher ones (0.6…1) thicken beams. Works with any symmetry,
  rotations, Softness, and 4D Slice.
- **Mid-fold** (the menu on Fold Transforms' **Between** group): inserts a 3D rotation (Between's
  **Rotation** X, Y, Z, scrubbed −45°…+45°, typed ±180°) and translation (its **Shift** X, Y, Z)
  between mirrors. The two rows show while Mid-fold is on and keep their values while it is off:
  - **Off** (default): folds through the plane list once per iteration.
  - **Repeat all** (formerly Fold twice): folds all planes, applies the rotation and shift, and
    folds all planes again (works with any symmetry, including Icosahedral, and builds Scale-1
    megastructures).
  - **Split planes:** divides the mirror list at **Split After** (`1…N−1`, e.g. `3 of 6` on
    Octahedral, sitting right between the 3 axis mirrors and 3 diagonal mirrors) and applies the
    rotation and shift between the two subsets to carve twisted vaults and ribbed arches.
- **Mirror planes, by hand:** open the collapsible **Mirror Planes** disclosure in Folds to edit each plane's Azimuth and Elevation (the direction it faces) and
  **Offset** (scrubbed −0.6…+0.6, typed −2…2: slides the mirror along its direction; negative values
  widen the folded space into hollow cages, cratered mineral coral and open webs, positive values
  tighten and carve the shape inward), Add Plane (up to 7), or remove one with − (at least
  2). A plane's **↑** and **↓** arrows move it one place earlier or later: the mirrors fold in
  order, each seeing the result of the one before, so the order is part of the shape. (It shows
  least where the planes are run often enough to sort every point, as a built-in symmetry's are.)
  Split After counts planes, so it keeps its number and divides the list in its new order.
  Fractal's Symmetry menu then says Custom (also when any plane has a non-zero offset, or when
  Passes is below what the symmetry needs). **Passes** (1–5), in the same disclosure, runs the planes again in each
  iteration; Icosahedral needs 5.

  | Menger fold (Octahedral, Scale 3) | Split planes (`3 of 6`) + a rotation between | Detail Iterations (Icosahedral + Menger detail) |
  |---|---|---|
  | ![Classic Menger sponge carved by Menger fold at split 0.5](../images/feature-shape-menger-fold.jpg) | ![Octahedral Menger split after plane 3 with Between's rotation (−18°, 12°, 0°)](../images/feature-shape-mid-fold-split.jpg) | ![Default dodecahedron silhouette carved with Octahedral Menger detail from iteration 3](../images/feature-shape-hybrid-schedule.jpg) |

  ![Default shape with Plane 1 offset −0.35 and Plane 2 offset −0.2, pulled back to fit the frame](../images/feature-shape-plane-offsets.jpg)
- **Detail Iterations:** flips on a two-stage per-iteration recipe (inline header switch, off and
  collapsed by default). The first **After** iterations (`1…19`, default `3`) use the
  main fractal recipe to establish the macro silhouette; the rest switch to a detail recipe
  with its own **Mirrors** (`Use Main`, `Tetrahedral`, `Octahedral`, `Icosahedral`, or
  `Cubic`), **Scale** (1…3, default 2.5), **Center** X, Y, Z (−2…2, default
  (1, 1, 1)), and independent **Menger**, **Box** and **Sphere** switches. A line under the heading
  says how the iterations divide: 12 with After 3 is "3 main · 9 detail"; lowered to 3 iterations
  it is "3 main · 0 detail", and After is kept.
- **A fold's number is one value for main and detail.** The Menger fold's Split, the box fold's
  Limit and the sphere fold's Outer and Inner each show in Folds while the main fold is on, in
  Detail Iterations while the detail fold is on, and in both, with a line saying it is shared,
  when both are. Editing either moves the other: one stored value, one undo step.
- **Space Warp:** pre-iteration deformations in fractal space (collapsed by default; composes with
  Softness, the Menger, box and sphere folds, Detail Iterations, 4D Slice and Cutout):
  - **Sphere Inversion** (checkbox, off by default): turns space inside out around a movable
    **Center X, Y, Z** (bar −3…3, typed −20…20, default `(0, −2, 0)`) and **Radius** (bar 0.5…3.5,
    typed 0.05…20, default `1.5`), curling rigid KIFS and Menger lattices into sweeping arches,
    ribs, shells, and coral spires.
  - **Twist** (bar −90°…90°/unit, typed ±360°) and **Bend** (bar −45°…45°/unit, typed ±180°) around
    a selectable **Warp Axis** (`X`, `Y`, `Z`; it does nothing while both are 0): spirals or curves
    the shape smoothly from `0` with no pop during Mixer or Timeline blends.
  - **Mirror Repeat:** the **X**, **Y** and **Z** buttons repeat space infinitely along any one,
    two or three axes (X and Z make a horizontal landscape; all three off is no repetition), with
    a **Spacing** under each (bar 1…10, typed 0.5…40, default 4; dimmed and kept while its axis
    is off) and a **Max Distance** horizon cutoff (logarithmic bar 10…200, typed 5…1000, default
    `60`, also shown when Sphere Inversion is on). Each cell is a mirror image of its neighbor (a
    seamless triangle-wave fold), so adjacent cells meet continuously even when overlapping. Pair with Fog for a smooth horizon; **Frame Shape**,
    **Get Out**, and **Touch Shape** measure the central tile so they never back off to the horizon.

  | Off-center Sphere Inversion (`R = 1.5`) | Global Twist (`50°`) & Bend (`25°`) | Infinite Mirror XZ landscape + Fog |
  |---|---|---|
  | ![Default dodecahedron curled into a sweeping shell by off-center sphere inversion](../images/feature-shape-sphere-inversion.jpg) | ![Default dodecahedron spiraled and arched by global Twist and Bend](../images/feature-shape-twist-bend.jpg) | ![Seamless infinite mirrored dodecahedral landscape receding into mist](../images/feature-shape-mirror-tiling.jpg) |
- **Base Shape:** Box, Beveled box, Cylinder, Ring, Slab or Sphere, with only that shape's numbers: Size
  (Radius for the cylinder, the ring and the sphere), Height (cylinder), Thickness (slab) or Tube Radius (ring),
  and Rounding (Bevel for the beveled box; the ring and the sphere have none). A sphere's one
  number is its Radius, 0.1 to 2. Rounding scrubs up to the shape's
  smallest number, where more changes nothing (and to 1 at most). At 12 iterations the base shape is far too small to see; set Iterations to 2
  to watch it.
- **Fold Transforms' Before and After:** a rotation and a shift applied before or after the folds in
  every iteration (the pre-transform and the post-transform). Small rotations twist the whole
  fractal; shifts change it completely. After comes first in the section: it is the one most used.
- **Box and Sphere** (two switches in Folds): two more folds after the planes, the Mandelbox's own,
  each switched on its own. **Box**
  mirrors each coordinate beyond ±**Limit** at that face, as if a cube had mirrors for faces.
  **Sphere** turns space inside out within **Outer**, and only enlarges inside **Inner**. They show mostly together: on the default shape, both on at their starting values
  (limit 1, radii 0.5 and 1) give a rounded, bubbly, porous shape; with Octahedral planes, Scale 2.5
  and the center at (1, 1, 1), a Mandelbox-like cube. Alone, the box fold often swells the shape into a
  solid block and the sphere fold hardly changes it.

  | Default shape, both folds on | Octahedral, Scale 2.5, center (1, 1, 1), both folds on |
  |---|---|
  | ![Box and sphere folds](../images/feature-shape-box-and-sphere-folds.jpg) | ![Mandelbox-like](../images/feature-shape-mandelbox-like.jpg) |
- **Megastructure options:** Rotation Step (Fold Transforms) turns each iteration a little further
  than the one before; **Mid-fold → Repeat all** folds, rotates and shifts by Between's two rows,
  and folds again. With Scale 1 and a Slab or Box base shape, these
  spread copies into folded architectural structures.

Every change is one undo step (one drag, one typed value, one pick).

## How it works

The fractal is drawn by measuring, for any point in space, how far it is from the surface (the
**distance estimate**). For a kaleidoscopic IFS (KIFS) that is cheap: instead of making thousands of
copies of the shape, the point is moved. In each iteration it is:

1. turned and shifted (pre-transform; turned a further rotation step each time),
2. folded through the active iteration's mirror planes: either the main planes (optionally split
   around Between's rotation and shift in **Split planes** mode, or repeated after them in
   **Repeat all** mode) or, once **Detail Iterations** reaches `After`, the chosen detail symmetry
   (`Tetrahedral`, `Octahedral`, `Icosahedral`, `Cubic`, or main planes); when **Softness** is
   above 0, points within `Softness` of a plane follow a C² cubic fillet instead of a sharp V-bend,
3. optionally box-folded, then sphere-folded (each independently selectable for main vs. detail
   iterations),
4. turned and shifted again (post-transform),
5. pushed away from the active iteration's center at its scale: `p ← sᵢ·p − (sᵢ − 1)·cᵢ`, multiplying
   the running scale product `stretch` by `sᵢ`,
6. optionally **Menger-folded** (`mengerFoldZ()`): mirrors `p.z` across `−m` where
   `m = mengerOffset · (sᵢ − 1) · cᵢ.z` (using the same C² fillet when Softness is above 0).

After the last iteration the point is measured against the base shape, and that distance is divided
by the running product `stretch` (equal to `sⁿ` for uniform scales without sphere fold) to undo the
stretching. The folds, mirror-form Menger Z-fold, and turns don't change distances, so the result
is a safe estimate, which the ray marcher can step by. All three Step 59 options work in both
3D (`iterate()`) and 4D Slice (`iterate4D()`).

The **sphere fold** does stretch space, by a factor that depends on the point, so with it the stretch
is tracked per point (a running derivative) and the marcher steps 0.9 of the estimate. That is the
standard approximation, not a guarantee (Known limits). The box fold is made of mirrors, so it needs
nothing.

**Symmetry** is a choice of mirrors. The three mirror symmetries of the Platonic solids each cut space
into identical wedges; folding sorts every point into one wedge. A wedge's three corners point at a
vertex, an edge middle and a face middle of the solid, and the center placed in a corner builds that
corner's polyhedron. Icosahedral mirrors meet at 36°, so one pass through them reaches only about 7%
of directions; five passes reach all (the group's longest chain of mirrorings is 15). A pass that
mirrors nothing stops the loop early.

**Base shapes** are measured by four distance functions: the rounded box's (box and slab), the
beveled box's, the cylinder's and the ring's. The sphere uses the rounded box's too, and has no
shader kind of its own: it is sent to the GPU as a box rounded by its whole half-side, which
that function measures as `|p| − radius` (`BaseShapeUniforms.init`).

**Cutout** runs once after `iterate()` in fractal space (`applyCutout()` in `DistanceEstimate.h`),
intersecting the finished fractal distance with either a flat half-space (`max(d, dot(p, n) − offset)`)
or the exterior of a sphere (`max(d, radius − |p − center|)`). Because it sits in fractal space,
rotating or moving the specimen with Placement turns the cut with it; because both cut distances have
unit gradient, `max(d, cut)` never overshoots and never expands the bounding ball. Camera probes
(`isCameraInside`, `Frame Shape`, `Get Out`, surface probe and `Touch Shape`) all march through the
same distance, so a camera placed inside a scooped bowl or on the cut-away side of a slice counts as
outside the solid.

**4D Slice** (`iterate4D()` in `DistanceEstimate.h`) lifts each 3D point into 4D as
`R₄(xw, yw, zw) · (p, sliceW)` before iterating. In every iteration, after the 3D pre-transform and
3D mirror folds sort `p` into the symmetry wedge, **Unfold** rotates `(p·u, w)` in the 2D plane
linking the 3D symmetry axis `u = normalize(centre)` with `w`, then two 4D mirrors (`w ≥ 0` and
`p·u ≥ w`, using the same C² cubic fillet when Softness is above 0) fold `w` back into the 4D
wedge so presets stay solid across every angle instead of escaping at scales above 2. Box and sphere
folds (when on) and scaling about `(centre, centreW)` operate in 4D, and `extrude4D()` extrudes any
base shape (or morph) along `[-size, +size]` in `w` (a plain Box becomes an exact 4D hypercube).
Every 4D rotation and reflection preserves Euclidean length, and a 3D slice distance never exceeds
the 4D distance, so the estimate stays strictly safe (`|∇d| ≤ 1`).
Post-iteration Cutout still runs on the 3D slice point, so 4D slices can be cut open like geodes too.

**Space Warp** (`applyRepeat()`, `applyTwistBend()`, and sphere inversion in `DistanceEstimate.h`) runs
in fractal space right before `iterate()` / `iterate4D()` (and in `colourSources()` so surface colors
follow the warped structure, while post-iteration `applyCutout()` still operates on the unwarped
fractal point):

1. **Infinite spatial repetition** (`Mirror` triangle-wave fold onto `[−s/2, +s/2]`, exact identity on
   the central cell and 1-Lipschitz at any spacing),
2. **Global Twist & Bend** (2D rotations driven by the primary axis: both C∞ smooth everywhere and
   norm-preserving, with conservative local Jacobian stretch bound `((aₜ + √(4 + aₜ²))/2) · (1 + |k_b|·r)`
   where `aₜ = |kₜ|·r`, dividing the returned distance so marching stays overshoot-free, outside
   the solid and inside it),
3. **Off-center Sphere Inversion** (`p' = c + R²·(p − c) / |p − c|²`), returning the exact conformal
   lower bound `r²·d' / (R² + r·d')` for `d' > 0` (and the same bound on the distance's size
   inside the solid, `r²·d' / (R² − r·d')` for `d' < 0`) combined with the empty hole-ball lower bound
   `R² / (B + |c|) − r` so rays step cleanly across the inversion center without hitting a singularity
   dot or overflowing float32.

When infinite repetition is active, or when sphere inversion's center sits within `B + 0.05` (or its
inverted bound exceeds `maxMarchDistance`), `isUnbounded()` tells `Marcher.h`'s `intersectBounds()`
to march from `0` to `placement.size · maxMarchDistance`.

**Mixer and timeline.** Both blend the shape setting by setting (fold passes take the larger end's,
and Mid-fold is on if either end has it). When the two ends have different
base shape kinds, the distance is the weighted average
(1 − t)·d₁ + t·d₂, which melts one shape into the other. Keep Mix part-way keeps that in-between
shape (a **morph**, shown as a **Morph %** tile, "towards …"); it is saved with the scene, and
scrubbing that tile to 0 or 100, choosing another Shape or the Base Shape section's Reset ends it;
the Fractal section's Reset leaves it.

The marcher only looks inside a **bounding ball**. Its radius (`unwarpedBoundingRadius`,
`boundingRadius`, and `isUnbounded`) is precomputed once per frame on the CPU in `Fractal.swift`
and packed into `FractalUniforms` from the base shape's reach, the center, the shifts and the scale
(below scale 1.1 or under Detail Iterations by running the bound backwards over the iterations), so
no setting can clip the shape and the GPU never repeats the per-iteration bound loop.

The iteration count, the plane count, whether folds repeat, whether any megastructure option is
on (which also counts any base shape but a plain box, and a morph), whether the box or sphere fold is on (in main or detail iterations), whether smooth folding is on, whether a cutout is on, whether 4D Slice is on, whether Menger fold is on (main or detail), whether Detail Iterations or interleaved mid-fold split/rotation is on, and whether any Space Warp option is on are **function constants**: each combination is its own compiled shader. A fixed iteration count
lets the compiler unroll the loop; zeroed spare planes made 2–3-plane shapes almost twice as slow;
an unused repeat loop cost 6–19%, the megastructure options as plain settings 25%, the box and
sphere folds, left off, 28%, smooth folding, left off, 5.5–35%, an un-gated cutout uniform branch 5.6–7.5% on Megastructure, an un-gated 4D uniform branch 5.2–5.6% on Megastructure, an un-gated Menger fold branch 2.6–4.5%, un-gated Detail Iterations / interleaved mid-fold branches 70.8–94.4%, and un-gated Space Warp checks 5.7–34.9% (below). 126 are built at launch (those with one fold pass and no other
option), the rest when first needed (at most 64,512). The default shape has five fold passes, so its own is built on the first frame.

The bounding ball allows for negative plane offsets (each negative offset `d` can pull a point
closer to the origin by up to 2|d| per fold pass, and twice that when repeating all planes; positive offsets
only push points outward), for smooth folding (each plane's C² fillet adds up to `k/3` per fold
pass, plus `k/3` for a smoothed Menger Z-mirror), for the box fold, which can pull a point in by up to 2√3 × its limit
(4 × its limit in 4D), as for a shift, and in 4D mode for the 4D base-shape reach, 4D center length,
and worst-case 4D fold/smoothness shifts. The hard Menger Z-mirror (`offset ∈ [0, 1]`) and sphere fold need no extra radius. When **Detail Iterations** is active, `Fractal.unwarpedEstimatedBoundingRadius` runs exact backward induction on the CPU from iteration `n − 1` down to `0` using each iteration's actual scale, center, and shift.

Maths: [math.md](../math.md) ("A fold", "Symmetry", "One iteration", "The distance estimate",
"Base shapes", "The bounding ball").

## Files

- Model: `Foldscape/Model/Fractal.swift` (the settings and their ranges), `FoldPlane.swift`,
  `Symmetry.swift` (each symmetry's planes and the centers of its four forms), `IterationSchedule.swift` (two-stage
  hybrid KIFS detail recipe), `SpaceWarp.swift` (off-center sphere inversion, Twist & Bend, Mirror
  repetition), `BaseShape.swift`, `Cutout.swift`,
  `Slice4D.swift`, `FractalTransform.swift`, `ShapeMorph.swift`; blending in `Blend.swift`.
- Renderer: `FractalUniforms+Fractal.swift` (rotations built as matrices on the CPU, one per
  iteration), `BaseShapeUniforms+BaseShape.swift`, `Renderer+CameraProbes.swift` (central-tile
  framing for unbounded scenes); the pipelines in `Renderer.swift`.
- Shader: `Foldscape/Shaders/DistanceEstimate.h`: `iterate()`, `iterate4D()`, `foldThroughPlanes()`,
  `foldThroughPlaneRange()`, `foldThroughDetailPlanes()`, `smoothFoldShift()` (the smooth fold's formula, written once), `mengerFoldZ()`, `applyRepeat()`,
  `applyTwistBend()`, `twistBendStretch()`, `isUnbounded()`,
  `baseShapeDistance()`, `extrude4D()`, `applyCutout()`, `boundingRadius()`, `distanceEstimate()`. This is the only file that knows
  the formula.
- Interface: `Foldscape/UI/Inspector+Fractal.swift`, `Inspector+BaseShape.swift`, `Inspector+Cutout.swift`,
  `Inspector+Slice4D.swift`, `Inspector+Folds.swift`, `Inspector+FoldTransforms.swift`,
  `Inspector+DetailIterations.swift`, `Inspector+SpaceWarp.swift`.
- Tests: `ReferenceImageTests` and `GalleryTests` (stored pictures), `SymmetryTests`,
  `BoundingBallTests` and `SafeDistanceTests` (GPU: the bounding ball and the distance estimate),
  `SmoothFoldingTests`, `CutoutTests`, `Slice4DTests`, `MengerAndScheduleTests`, `SpaceWarpModelTests`,
  `SpaceWarpGPUTests`, `ExtendedStackTests` (the megastructure
  list), `IterationDetailTests`, `MixerTests` (morph rules), `SceneFileTests`, `UndoTests`.

## Known limits

- Past about 14 iterations at scale 2.75 nothing more appears: float rounding grows by the scale
  every iteration. Closer than about 10⁻⁵ to the surface the picture turns blocky. (Parked:
  double-float deep zoom, in [ideas.md](../ideas.md), "Camera".)
- A morph holds two base shapes at most; blending towards a third keeps the two heaviest, so the
  picture jumps where the newcomer outweighs one of them.
- Dense architectural Scale-1 shapes (**Mid-fold → Repeat all**) are meant to be seen from outside: from inside
  they are nearly black without a headlight.
- With the sphere fold on, the distance estimate can overshoot: a point inside the shape can lie nearer
  than the estimate says, so a thin part may be stepped through (a speck or a gap). On 300 random
  shapes with 8 or more iterations, before the 0.9 step share, 14 overshot, the nearest inside point at
  0.6 × the estimate, mostly at scales below 1.6; at 2 to 6 iterations down to 0.5 × (one-off, with
  `SafeDistanceTests`' kernel, step 47a). The everyday shapes tried showed none. From inside the
  solid (Glass, Subsurface), the everyday shapes without a sphere fold showed none at 0 and 2
  iterations; the sphere fold is not tested from inside.
- Picking a symmetry keeps the scale, so the new shape can come out as sparse dust.
- **3D ↔ 4D blend boundary:** mixing a 3D scene (`slice4D` off) with a 4D scene starts 4D at all
  zeros (`foldAngle = 0`, `sliceW = 0`, `centreW = 0`, slice tilts `0°`). That matches the 3D
  shape with no jump on sharp-fold scenes whose `foldPasses` cover the symmetry and whose `centre`
  lies inside the folded wedge (such as the default scene). Scenes with `foldPasses` below what
  their planes need, a `centre` outside the folded wedge, `foldSmoothness > 0` or **Mid-fold →
  Split planes** step visibly when leaving the 3D end because `iterate4D()` runs extra 4D folds
  per iteration. For the same reason, switching **4D Slice** on usually changes a Split-planes
  shape even with every 4D number at zero: the extra folds go through every mirror after Between's rotation
  and shift, which 3D's split fold never does (Decisions).
- **Interior viewpoints during 4D Unfold:** every built-in preset stays solid across the full 360°
  Unfold loop, but a preset whose camera starts inside an interior hollow (such as `Bioluminescent
  Cavern`) can have the unfolding wall sweep across the camera at intermediate angles (e.g. 90° and
  270°), showing the red inside-shape screen until you pull back with **Get Out** or **Frame Shape**.
- **Interior sphere inversion center:** placing Sphere Inversion's **Center** inside the solid fractal itself
  inverts its exterior into the cavity around the center (turning distant space solid); move the
  camera inside the cavity or move the center outside the solid (the default `(0, −2, 0)` sits just
  outside the default dodecahedron).

Not verified:

- The formula boundary (that only `DistanceEstimate.h` knows the formula) has no test: there is no
  second formula yet.
- Iteration speed beyond the default scene, the Sierpinski shapes and the Megastructure fixture.

## Decisions

- **One loop, `iterate()`, serves both the distance and the colours.** `distanceEstimate()` throws
  the fold history away and the compiler drops that arithmetic, so there is one copy of the formula
  and no cost to the marcher. Don't split it into two loops that can drift apart (step 2).
- **A bounding ball, not a maximum march distance.** The camera can be 10⁴ units out, so a fixed
  cut-off would hide the shape. `intersectBounds()` uses the ray's closest approach to the middle,
  not the textbook quadratic, which cancels to noise in `float` from far away (step 1b).
- **The box's reach is 1.8 × size, and the radius formula switches at scale 1.1.** Sampling the
  first shape found it reaches about 1.74 at any iteration count; 1.8 leaves the estimate on the
  ball at least 0.057, so no ray starts inside. The backward bound used below scale 1.1 is also
  valid above it and never larger, but using it there would move the default ball and with it the
  reference pictures (steps 2, 4, 11b).
- **Hit tolerance floor 10⁻⁷ × (1 + |p|), not 10⁻⁶.** At scale 2.75, iteration 13's detail is about
  2·10⁻⁶ across, so the larger floor hid it: raising Iterations past 12 changed nothing. 10⁻⁷ is
  about two float steps of a coordinate near the shape. The normal's offset floor (`normalOffset`
  in `Marcher.h`) stays 10× higher, 10⁻⁶ × (1 + |p|): a difference of nearly equal distances needs
  more headroom. In `IterationDetailTests`, 13 → 14 iterations changed 23% of pixels before and
  96% after (the test asks for 60%) (steps 1b, 22d).
- **Running out of the 256 steps counts as a hit**, as in the reference shader, so crevices don't
  show pinholes. The reference's 0.9 step factor was not needed: the Steps view showed no ray
  running out on the first KIFS or on the Megastructure, inside or out (steps 1b, 2, 11b).
- **Planes are stored as unit vectors and edited as angles.** The default planes stay exact (the
  fold through (1, 0, 0) is bit for bit `abs`, where cos 90° would leave 6·10⁻¹⁷). The angle
  setters don't snap such crumbs to zero: at elevation ±90° they are what keeps the azimuth (step 4).
- **Add Plane adds a plane facing (−1, 1, 1).** After the six octahedral folds every point has
  x ≥ y ≥ z ≥ 0, so a plane facing (1, 1, 1) would never fold anything (step 4).
- **What the function constants were measured against.** Milliseconds per sample at 1600 × 1000,
  64 samples, best of 5, old and new builds alternated, each measured once when it was added.
  Fold passes (step 11a): the then default scene 15.3 before; 18.0 with a pass loop for every shape, 16.3 at
  best with the loop rearranged; 15.4 with the constant. Megastructure options (step 11b): 15.4
  with the constant off; 19.3 with everything as uniforms (16.9 without the second fold, 16.1
  without per-iteration rotations, 18.2 without the shape switch). With either constant off the
  shader is exactly the one before it. The number of passes stays a uniform.
- **A fold pass that mirrors nothing ends the loop.** It leaves the point bit for bit as it was, so
  the shape can't change, and five icosahedral passes ran about 20% faster (4.3 against 5.5 ms at
  800 × 600) than always running five (step 11a).
- **Octahedral is the reference shape's six planes in one pass, not its three mirrors run three times.** Six
  folds are cheaper than nine, and the reference shape is then named Octahedral. Tetrahedral
  likewise: the Sierpinski tetrahedron's three planes, then three that sort. Only Icosahedral
  repeats: no list of 7 or fewer planes sorts every point in one pass. Renders with 1, 2, 3 and 5
  passes showed two fragments, then a lopsided half, and the whole shape only at 5 (step 11a).
- **Picking a symmetry keeps the center's length** (√3 if it was under 0.1 or over 2), so the shape
  stays about the size it was (step 11a).
- **Pre-rotations are built on the CPU, one matrix per iteration**, so the shader needs no sines.
  Without the megastructure constant only matrix 0 is read: reading one per iteration cost 5%
  (step 11b).
- **The Megastructure preset is the reference's `fractal_position()` with x and z swapped.** The
  reference turns about y then z; Foldscape about z, then y, then x, and the directions differ.
  Its angles (0.37 and 0.71 rad) became rotation step x −40.68°, y 21.20°, checked numerically;
  its shifts are × 0.35 with x and z swapped. Don't "correct" the preset's numbers (step 11b).
- **The morph is a straight blend with no easing curve, and has no function constant of its own.**
  Renders at 0, 25, 50, 75 and 100% (box → ring, box → slab, slab → ring) looked even enough. The
  morph check costs megastructure-style scenes about 4% (7.3–7.4 → 7.6–7.9 ms per sample); a fifth
  constant would double the possible pipelines (then 504 → 1008) to win that back (step 12b).
- **Box and sphere folds come after the planes (and Fold twice), before the post-transform**, as the
  Mandelbox does them, box first. Off, the shader is exactly the one before (a function constant of
  their own): inside the megastructure's constant they slowed the Megastructure from 6.35 to 8.13 ms per
  sample with both off; on their own, 6.31–6.43 against 6.42–6.44 before, the default scene 8.72–8.85
  against 8.86–8.87 (1600 × 1000, 64 samples, best of 5, old and new alternated; step 47a).
- **Starting values are the Mandelbox's own: limit 1, radii 0.5 and 1.** On the default shape both
  on give the rounded, porous look; the sphere fold alone at these values changes nothing visible there
  (render sheets, step 47a). The bars were judged on range sheets with both folds on (`RangeSheets`).
- **The sphere fold steps 0.9 of the estimate** while it can do anything (inner radius below outer).
  Without it, 5 of 120 random low-iteration shapes overshot; with it, 3 (one-off, step 47a). Its running derivative has no exact bound, so a share
  covering every case would have to be about 0.5, halving speed for every sphere-fold scene.
- **Mixing: Box fold jumps on, the sphere fold grows from radii 0** (`docs/features/mixer.md`). A box
  fold with no effect would need an endless limit, which can fold far-off points back into the shape.
- **A kept morph is saved, and written only when there is one.** Keep Mix and Save as Preset take
  the picture on screen; unsaved, a kept morph would snap to one end. Files without one read as
  before, with no version change. On load an amount ≤ 0 drops it, ≥ 1 makes the second shape the
  shape, and a damaged one is dropped (step 12b).
- **The morph's bounding test is tight on purpose:** no shifts, a small center, one shape small and
  one big. A first version with random shifts still passed with the second shape's reach left out
  of the bound: the shifts made the ball too big for the reach to matter (step 12b).
- **Older files.** A file with `shapeSize` and no `shape` opens as a plain box of that size
  (step 11b). A file that lists planes but no fold passes reads 1 pass, not today's default of 5;
  a file with no planes takes today's planes and passes (step 17b).
- **Per-plane fold offsets ride in `simd_float4 planes[MaxFoldPlanes]` (`w` component),** using
  the 4-byte padding `simd_float3` already occupied in `FractalUniforms` (zero extra buffer size,
  no extra memory load in `foldRangeOnce()`, and no new function constant). At offset 0 every existing
  preset and gallery picture renders byte-identical. The slider bar runs −0.6…+0.6 linear (typed
  box −2…2), chosen on `RangeSheets` (`Plane 1 offset`, `All planes offset`): a wider ±1 bar left
  the upper third of the default scene empty sky. Any non-zero plane offset makes `Symmetry.matching`
  report Custom, since Platonic mirrors meet at the origin (step 49).
- **Smooth folding uses a C² compact cubic fillet and its own function constant** (step 53). Replacing `|d|` inside `|d| < k` with `|d| + (k/3)·(1 − |d|/k)³` (and exact `|d|`
  outside) keeps both slope and curvature continuous at `d = 0` and `|d| = k` for clean glossy
  highlights, stays strictly contractive (`|dd'/dd| ≤ 1`, so ray marching never overshoots and needs
  no step factor), avoids global swelling far from creases, keeps multi-pass early exit exact
  (`d < k`), and needs no `sqrt` (unlike hyperbolic `sqrt(d² + ε²)`, which pushes points on every
  pass and breaks early exit). `foldSmoothness` sits at offset 1348 in `FractalUniforms`
  (using trailing padding in Step 53 so the stride stayed 1360 before Steps 54–55 grew it to 1488)
  and is gated by `FunctionConstantSmoothFolds`: at
  1600 × 1000, 64 samples, best of 5 on M4 Max, an un-gated uniform branch slowed the default scene
  by 19 % (`10.82 → 12.89 ms/sample`), `Brain Coral` by 5.5 % (`26.52 → 27.97 ms`), and the
  Megastructure fixture by 35 % (`8.46 → 11.44 ms`); with the constant off, `foldSmoothness == 0`
  runs at full speed and renders bit-identical (one-off, step 53). On step 53's sheet, when the bar
  was curved to 0.6, 0.07–0.15 carved bone/coral, 0.27–0.42 eroded stone, and 0.6 rounded into a
  smooth orb. The setting is named Softness on screen and its bar runs straight over 0…0.3
  since step 69a-2 (typed 0…2; the reasons: [Inspector](inspector.md), Decisions);
  the saved key is still `foldSmoothness`.
- **Geode cutout lives in fractal space, uses `FunctionConstantCutout`, and retracts smoothly in
  blends** (step 54). Applying `max(d, cut)` once after `iterate()` in `DistanceEstimate.h` keeps
  cuts locked to the specimen under Placement rotations/moves, lets `onSurface()` + `colourSources()`
  paint the cross-section automatically without touching shading, and stays strictly safe (`|∇cut| = 1`,
  no bounding-ball growth). Even though `applyCutout()` runs outside the fold loop, keeping `p` live
  across `iterate()` for an un-gated uniform branch added register pressure on `extendedStack` shapes
  and slowed the Megastructure fixture by 5.6–7.5 % (`6.84–6.86 → 7.25–7.35 ms/sample` at 1600 × 1000,
  64 samples, best of 5 on M4 Max); gating it with `FunctionConstantCutout` (seventh function constant;
  launch prewarm stays 126 plain pipelines, lazy ceiling 4032) restored Megastructure to `6.88 ms/sample`
  and kept `Off` bit-identical across all 77 existing `docs-pictures.sh` renders (one-off, step 54).
  The bars (`Offset` −2…2, `Radius` 0…2.5, `Center` −2…2; typed up to ±20 / 30 for large
  scale-1 megastructures) were chosen on `RangeSheets` (`Cutout offset`, `Cutout radius`). Flip Side is an
  action button (reversing normal and offset) rather than a boolean so blends rotate smoothly instead
  of popping.
- **4D Slice uses two 4D mirrors (`w ≥ 0` and `p·u ≥ w`), straight 0°…360° angle blending, a 0…2
  Center W bar, and `FunctionConstantSlice4D`** (step 55). Mirroring only `w ≥ 0` lets `w` escape at
  scales above 2 whenever `centreW > 0` (collapsing presets to empty sky at 0°/180°); adding the
  diagonal mirror `p·u ≥ w` along `u = normalize(centre)` extends every Platonic and custom 3D
  symmetry into a bounded 4D wedge so all presets stay solid across the entire 360° loop. Putting
  **Unfold** in the `(u, w)` plane after the 3D mirrors preserves full 3D Platonic symmetry at every
  frame while unfolding radially inside-out, and **Slice XW/YW/ZW** + **Slice W** add classic 4D
  hyperplane tumbling and slicing. Angles blend straight (`Blend.value`, matching `Gradient offset`,
  with exact identity at multiples of 360°) so keying 0° → 360° in two Timeline keys makes a
  bit-identical seamless loop instead of standing still under short-way wrapping. `RangeSheets`
  (`4D unfold`, `Slice W`, `Center W`, `Slice XW`) confirmed `Slice W` (−1.5…1.5) and showed that
  negative `Center W` values empty the slice under `w ≥ 0`, narrowing `Center W` to `0…2` (default
  0.5). Leaving `iterate4D()` compiled behind a uniform branch slowed the Megastructure fixture by
  5.2–5.6 % (`6.84–6.90 → 7.22–7.26 ms/sample` at 1600 × 1000, 64 samples, best of 5 on M4 Max);
  gating it behind `FunctionConstantSlice4D` (eighth function constant; launch prewarm stays 126
  plain pipelines, lazy ceiling 8064) restored Megastructure to `6.86 ms/sample` and kept all 79
  existing `docs-pictures.sh` renders byte-identical (one-off, step 55). Since step 67c-4b the
  constant alone picks the loop: a 4D kernel holds no 3D loop, which cut its compile time by
  about `40`–`60 %` ([Rendering](rendering.md), "4D kernels without the 3D loop"). The
  uniforms still carry the switch (`sliceParams4D.w`); no shader reads it.
- **3D ↔ 4D blending stays parameter-based (no extra `blendAmount` or dual-pass SDF crossfade)**
  (owner, 2026-12-19). Testing 3D vs 4D at all zeros confirmed exact match on the default scene
  (`Slice4DTests.threeDAndZeroedFourDMatchOnDefaultScene`), and steps for under-passed `foldPasses`,
  outside-wedge `centre`, and `foldSmoothness > 0`. Two crossfade prototypes were tried and rejected:
  blending `(p, w)` inside `iterate4D()` shrinks vector norms (`|mix(a, b, w)| < |a|`), violating
  `boundingRadius()` (a reflection cannot deform continuously into identity while preserving norm),
  and linearly mixing two-pass distances `mix(d3, d4, w)` broke 4D-end continuity even on the default
  scene because KIFS interior distances sit around `−10⁻⁶` while exterior distances are `+0.5`,
  erasing non-overlapping 4D parts until `w = 1`. Leaving `iterate4D()` single-pass and documenting
  the exact 3D-end boundary keeps the shader, model, and bounding ball clean.
- **Under Split planes the 4D loop still folds through every plane after the Unfold turn and
  after the 4D mirrors**, so a Split-planes shape in 4D at all zeros is usually not its 3D shape
  (outside review #3; fix tried and undone on the stop rule agreed beforehand: recommended,
  owner OK'd, 2026-12-31). Tried: those two folds through the second group only. On 21
  Split-planes shapes (Octahedral split after 1 to 5 and Icosahedral after 1 and 2, each tried
  with three Between settings: two rotations and one shift; Normals pictures) 12 then matched 3D
  exactly at zero where 1 did before (two of the 12 were nearly empty pictures in 3D), but 15 were empty at some Unfold angle where 2 were before (one showed only sky
  from 120° to 270°), and 5 of the 6 Octahedral shapes split after 1 or 2 differed from 3D
  exactly as before. The likely reason, reasoned from the code and not measured: staying solid
  through Unfold needs the point sorted into the full wedge before the 4D mirror `p·u ≥ w`,
  and matching 3D at zero needs it left where the split fold put it, so both cannot hold.
  `Slice4DTests/unfoldLoopClosesBitIdenticallyAndStaysSolidAtEveryAngle` holds a Split-planes
  shape, so the tried change fails it.
- **True Mandelbox mode (`+ p₀` per iteration and negative scale, optional 47b) was skipped** after
  a side-by-side render sheet against KIFS with plane offsets and box/sphere folds (owner,
  2026-12-15): true Mandelbox leans cubic/mechanical with floating edge dust and adds a second
  formula mode, whereas plane offsets already add rich hollow cages, craters and webs inside the
  single KIFS formula (one-off sheet, step 49).
- **Conditional-Z Menger fold uses a continuous mirror reflection, interleaved mid-fold splits the
  plane list with a single mid-transform, Detail Iterations uses two stages with symmetry presets, and
  both earn Metal function constants** (step 59). Mirror-reflecting post-scale `p.z` across `−m`
  (`m = mengerOffset · (scale − 1) · c.z`, returning `−m + sign(span)·|z + m|`) matches Knighty's
  `Menger3` identically on octahedral Menger sponges (where the next iteration takes `abs(z)`), stays
  continuous and 1-Lipschitz under arbitrary rotations, smooth creases, custom planes, and 4D slicing
  (avoiding the `2m` jump discontinuity of `if (z < −m) z += 2m`), stays continuous as `mengerOffset → 0`,
  and satisfies `|p_new| ≥ s|p| − (s − 1)|c|` for all `mengerOffset ∈ [0, 1]` with zero bounding-ball
  growth. Interleaved mid-fold extends `foldsTwice` + `shiftBetweenFolds` with `rotateBetweenFolds`
  and `midFoldSplit` (`0` = Repeat all for full backward compatibility, `1..<N` = Split planes)
  instead of an arbitrary heterogeneous transform/plane block list, keeping `Symmetry` matching,
  plane colors, Mixer plane pairing, and loop unrolling clean; the **Menger** switch sits in **Folds** beside Box and Sphere, each on its own (step 69b-1; before, a
  Box & Sphere section's heading switched those two together, and Menger was kept out of it).
  **Detail Iterations** (`IterationSchedule`) separates macro iterations (`0..<startIteration`) from
  detail iterations (`startIteration..<iterations`) with five symmetry presets (`Same`, `Tetrahedral`,
  `Octahedral`, `Icosahedral`, `Cubic`), detail scale/center, and independent detail Menger/Box/Sphere
  flags, tracking the running product of scales in `stretch` and using exact backward induction in
  `boundingRadius()`. Measured on M4 Max (1600 × 1000, 64 samples, best of 5): an un-gated Menger
  branch cost 2.6–4.5 % (`Default` `8.66 → 8.89`, `Brain Coral` `22.93 → 23.97`, `Megastructure`
  `6.47 → 6.66 ms/sample`), and leaving Detail Iterations or split/rotated mid-fold un-gated cost
  70.8–94.4 % (`Default` `8.66 → 14.80`, `Brain Coral` `22.93 → 40.88`, `Megastructure`
  `6.47 → 12.58 ms/sample`); gating them behind `FunctionConstantMengerFold` and
  `FunctionConstantSchedule` (ninth and tenth function constants; launch prewarm stays 126 plain
  pipelines, lazy ceiling 32,256) restores full speed and keeps existing renders unchanged. Slider
  bars (Menger `Split` 0…1, Between's `Rotation` −45°…+45°, the detail `Scale` 1…3) were confirmed on
  `RangeSheets`.
- **Space Warp runs pre-iteration (Repeat → Twist & Bend → Sphere Inversion), repeats by Mirror, uses exact conformal/Lipschitz bounds, and earns `FunctionConstantSpaceWarp`**
  (step 60; a second repeat mode, Tile, was built with it and pruned 2026-12-22). Placing Repetition first bounds
  coordinates per cell before Twist/Bend/Inversion so infinite landscapes stay bounded and never
  self-overlap at infinity; post-iteration `Cutout` still reads the unwarped fractal point so flat
  slices stay flat. Global Twist and Bend use norm-preserving 2D rotations (`|p'| = |p|`, C∞ smooth
  with zero branch cuts — preferred over polar circular bend, which introduces a discontinuous shear
  cut when an asymmetric shape wraps past ±π) with conservative local Jacobian stretch bound
  `((aₜ + √(4 + aₜ²))/2) · (1 + |k_b|·r)` (with `aₜ = |kₜ|·r`) and zero bounding-ball growth. Off-center Sphere Inversion combines the exact conformal lower bound
  `r²·d' / (R² + r·d')` with the empty hole-ball bound `R² / (B + |c|) − r` so rays step cleanly
  across `inversionCenter` with zero phantom singularity dot and zero float32 overflow. Both
  bounds hold for a negative distance's size too, for rays that march inside the solid (bug fix,
  2026-12-31): Sphere Inversion's plain scaling `r²/R² · d'` overshot there (with the center close
  to the shape, 936 of 1312 inside starts at 0 iterations); Twist and Bend widened their stretch only for `d > 0`, which no test
  could make overshoot (42 shapes to the sliders' limits), and now widen it by `|d|` as a margin
  that is proven rather than observed (recommended, owner OK'd, 2026-12-31). Measured on
  M4 Max (1600 × 1000, 64 samples, best of 5): leaving Space Warp checks un-gated slowed `Default` by
  5.7 % (`9.854 → 10.420 ms/sample`), `Brain Coral` by 8.4 % (`23.983 → 25.998 ms/sample`), and
  `Megastructure` by 34.9 % (`6.863 → 9.255 ms/sample`); gating them behind `FunctionConstantSpaceWarp`
  (eleventh function constant; launch prewarm stays 126 plain pipelines, lazy ceiling 64,512) restores
  full speed and keeps untouched scenes at full accuracy. The bars (`Inversion radius` 0.5…3.5 with
  default 1.5, `Inversion center` −3…3, `Twist` −90°…90°, `Bend` −45°…45°, `Repeat spacing` 1…10,
  `Max Distance` 10…200 logarithmic) were chosen on `RangeSheets`.
- **CPU-precomputed bounding ball** (step 61a; `Tile` mode and its cell-wall clamping pruned 2026-12-22).
  `FractalUniforms` carries `unwarpedBoundingRadius`, `boundingRadius`, and `isUnbounded` computed
  once per frame by `Fractal.swift`, deleting the ~135-line duplicated Metal calculation in
  `DistanceEstimate.h` (eliminating per-DE-call bound loops under Space Warp sphere inversion /
  Twist & Bend and eliminating any CPU/GPU edge mismatch at tiny inversion radii). Removing `Tile`
  repeat mode in favor of seamless 1-Lipschitz `Mirror` repeat also dropped all cell-wall step
  clamping and open-air clipping from `DistanceEstimate.h`, `Placement.h`, and `Marcher.h`.
- **The sphere is a kind in the model and a fully rounded box on the GPU** (step 69d;
  recommended, owner OK'd, 2026-12-26). A box with Rounding equal to Size already measured
  `|p| − size`, so a shader case of its own would have drawn the same picture, and rebuilt
  every kernel that reads the base shape for it. The model keeps Sphere apart from Box: its own
  name in the menu and in files, one Radius tile, a tighter bounding ball (1.04 × radius against
  a box's 1.8 × size), and a blend with a box is a morph. A box saved with full rounding stays a
  box. `BaseShapeKind` in `SharedTypes.h` therefore has no sphere.
- **BaseShape cylinder cut (`cutRadius` / `cutAxis`) removed (2026-12-22).** Post-iteration
  `Cutout` (Slice and Sphere) handles cutting cleanly at the whole-fractal level without extra
  base-shape morph combinations.
- **Tests worked out on the first default shape keep it.** The default became the Fractal
  Dodecahedron's shape in step 17b; tests whose numbers come from the old one (six planes, scale 2,
  camera distance 2.3) start from `Fractal.reference`, `OrbitCamera.reference` and
  `SceneModel.reference` in `FoldscapeTests/ReferenceShape.swift`, so a new default doesn't move
  them (step 17b).
- **No second formula family** (owner, 2026-12-15). Mandelbulb was dropped from the plan as a
  narrow fit for the visual target. A true Mandelbox mode (`+ p₀` per iteration and negative
  scale, the optional step 47b) was evaluated side by side on a render sheet in Step 49 and
  skipped: it leans cubic and mechanical with floating edge dust and adds a second formula
  mode, where per-plane offsets already give organic craters, hollow cages and webs inside KIFS.
