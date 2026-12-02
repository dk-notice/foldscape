# Shape

## What it does

The Shape tab builds the fractal: a small base shape (a box by default), copied again and again
through a set of mirrors, each copy smaller than the last. Each repeat is one **iteration**:

| 1 iteration | 2 | 3 | 12 (the default) |
|---|---|---|---|
| ![1 iteration](../images/feature-shape-iterations-1.jpg) | ![2 iterations](../images/feature-shape-iterations-2.jpg) | ![3 iterations](../images/feature-shape-iterations-3.jpg) | ![12 iterations](../images/feature-shape-iterations-12.jpg) |

The same controls make very different shapes: compare the
[Sierpinski Tetrahedron](../images/preset-sierpinski-tetrahedron.jpg),
[Fractal Football](../images/preset-fractal-football.jpg) and
[Megastructure](../images/preset-megastructure.jpg) presets.

## How to use it

Inspector → Shape tab (⌥⌘1). Every row: [controls.md, Shape tab](../controls.md#shape-tab).

- **Fractal:** Iterations (0–20) adds detail. Scale (1–3) is how much each copy shrinks: about 2–3
  gives a fractal, 1.5 a nearly solid polyhedron, 1 no shrinking at all. Center x, y, z is the point
  each copy shrinks towards; it is what makes the shape uneven (greyed out at scale 1, where it does
  nothing).
- **Fold Planes → Symmetry:** the quickest way to a new shape. Pick Tetrahedral, Octahedral or
  Icosahedral, then where the center sits: on a Vertex, Edge or Face of the solid, or Truncated. The
  menu names the polyhedron each gives ("Vertex: Dodecahedron"). Picking keeps the scale, so a high
  scale can give sparse dust: lower Scale after.
- **Fold Planes, by hand:** each plane's Azimuth and Elevation (the direction it faces); Add Plane
  (up to 7), the − button to remove one (at least 2). The Symmetry label then says Custom (also when Fold passes is below what the symmetry needs). **Fold
  passes** (1–5) runs the planes again in each iteration; Icosahedral needs 5.
- **Base Shape:** Box, Bevelled box, Cylinder, Ring or Slab, with Size, Thickness (Cylinder and Slab; Tube for the
  ring), Rounding (Bevel for the bevelled box; the ring has none) and a Cut radius that drills a cylinder through every
  copy, along x, y or z (Cut along shows once the radius is above 0). At 12 iterations the base shape is far too small to see; set Iterations to 2
  to watch it.
- **Pre-transform and Post-transform:** a rotation and a shift applied before or after the folds in
  every iteration. Small rotations twist the whole fractal; shifts change it completely.
- **Megastructure options:** Rotation step (Pre-transform) turns each iteration a little further
  than the one before; **Fold twice** (Fold Planes) folds, shifts by **Shift between**, and folds
  again. With Scale 1 these spread whole copies of the base shape into buildings: start from
  Presets → Megastructure.

Every change is one undo step (one drag, one typed value, one pick).

## How it works

The fractal is drawn by measuring, for any point in space, how far it is from the surface (the
**distance estimate**). For a kaleidoscopic IFS (KIFS) that is cheap: instead of making thousands of
copies of the shape, the point is moved. In each iteration it is:

1. turned and shifted (pre-transform; turned a further rotation step each time),
2. folded through each mirror plane: a point behind a plane is reflected to its front,
3. optionally shifted and folded again (Fold twice),
4. turned and shifted again (post-transform),
5. pushed away from the center: p ← s·p − (s − 1)·c.

After the last iteration the point is measured against the base shape, and that distance is divided
by sⁿ (n iterations at scale s) to undo the stretching. The folds and turns don't change distances,
so the result is a safe estimate, which the ray marcher can step by.

**Symmetry** is a choice of mirrors. The three mirror symmetries of the Platonic solids each cut space
into identical wedges; folding sorts every point into one wedge. A wedge's three corners point at a
vertex, an edge middle and a face middle of the solid, and the center placed in a corner builds that
corner's polyhedron. Icosahedral mirrors meet at 36°, so one pass through them reaches only about 7%
of directions; five passes reach all (the group's longest chain of mirrorings is 15). A pass that
mirrors nothing stops the loop early.

**Base shapes** have their own distance functions (rounded box, bevelled box, cylinder, ring, slab;
the cut is a `max` with a cylinder).

**Mixer and timeline.** Both blend the shape setting by setting (fold passes take the larger end's,
and Fold twice is on if either end has it). When the two ends have different
base shapes (another kind, or cuts along different axes), the distance is the weighted average
(1 − t)·d₁ + t·d₂, which melts one shape into the other. Keep Mix part-way keeps that in-between
shape (a **morph**, shown as "Morphing N % towards …"); it is saved with the scene, and choosing
another Shape, the section's Reset or the Fractal section's Reset ends it.

The marcher only looks inside a **bounding ball**. Its radius comes from the base shape's reach, the
center, the shifts and the scale (below scale 1.1 by running the bound backwards over the
iterations), so no setting can clip the shape.

The iteration count, the plane count, whether folds repeat and whether any megastructure option is
on (which also counts any base shape but a plain box, and a morph) are **function constants**: each combination is its own compiled shader. A fixed iteration count
lets the compiler unroll the loop; zeroed spare planes made 2–3-plane shapes almost twice as slow;
an unused repeat loop cost 6–19%, and the megastructure options as plain settings 25%. 126 are built
at launch (those with one fold pass and no megastructure option), the rest when first needed (at
most 504). The default shape has five fold passes, so its own is built on the first frame.

Maths: [math.md](../math.md) ("A fold", "Symmetry", "One iteration", "The distance estimate",
"Base shapes", "The bounding ball").

## Files

- Model: `Foldscape/Model/Fractal.swift` (the settings and their ranges), `FoldPlane.swift`,
  `Symmetry.swift` (the planes and centers of the 12 menu entries), `BaseShape.swift`,
  `FractalTransform.swift`, `ShapeMorph.swift`; blending in `Blend.swift`.
- Renderer: `FractalUniforms+Fractal.swift` (rotations built as matrices on the CPU, one per
  iteration), `BaseShapeUniforms+BaseShape.swift`; the pipelines in `Renderer.swift`.
- Shader: `Foldscape/Shaders/DistanceEstimate.h`: `iterate()`, `foldThroughPlanes()`,
  `baseShapeDistance()`, `boundingRadius()`, `distanceEstimate()`. This is the only file that knows
  the formula.
- Interface: `Foldscape/UI/Inspector.swift` (Fractal section), `Inspector+BaseShape.swift`,
  `Inspector+FoldPlanes.swift`, `Inspector+Transforms.swift`.

## How it was checked

- `ReferenceImageTests`: the reference shader's shape (written out in the test) in the Normals and
  Shaded views, compared with stored pictures.
- `GalleryTests`: every built-in preset and six scene files (two of them older files), rendered and compared with stored
  pictures, so a change to any shape setting shows up.
- `SymmetryTests`: the planes sort 5000 random points into the wedge (one icosahedral pass is not
  enough); the corners give the named polyhedra; the inspector names a symmetry only when the
  planes match; picking keeps everything but the planes, passes and the center's direction.
- `BoundingBallTests` (on the GPU): random settings over every option, every shape at scale 1, and
  every pair of base shapes mid-morph stay inside the ball. Each was checked by breaking the bound.
- `IterationDetailTests`: zoomed in to 10⁻⁴ from the default shape, iterations 13 and 14 still add
  detail.
- `MixerTests` (morph rules), `SceneFileTests` (loading, clamping, older files), `UndoTests`.
- Fold passes, the megastructure options and the morph were timed against the build before them
  (tables in the step notes).
- On screen: each step was tried in the app; the Symmetry menu with full-screen computer use (it is a
  pop-up, which background control can't open).

## Not checked

- No on-screen check of the Shape pop-up (Box, Ring, …) is recorded; the morph and gallery tests
  cover what it sets.
- The formula boundary (that only `DistanceEstimate.h` knows the formula) has no test: there is no
  second formula yet.
- Iteration speed beyond the default scene, the Sierpinski shapes and the Megastructure.

## Known limits

- Past about 14 iterations at scale 2.75 nothing more appears: float rounding grows by the scale
  every iteration. Closer than about 10⁻⁵ to the surface the picture turns blocky. (Planned:
  double-float maths, then perturbation, in [plan.md](../plan.md), Batches 7 and 8.)
- A morph holds two base shapes at most; blending towards a third keeps the two heaviest, so the
  picture jumps where the newcomer outweighs one of them.
- The Megastructure is meant to be seen from outside: from inside it is nearly black.
- Picking a symmetry keeps the scale, so the new shape can come out as sparse dust.

## History

[Step 2](../steps/02-first-kifs.md) (the first KIFS), [step 4](../steps/04-fold-stack.md) (editable
fold stack), [11a](../steps/11a-symmetry.md) (symmetry menu, fold passes),
[11b](../steps/11b-megastructure.md) (base shapes, megastructure options),
[12b](../steps/12b-shape-morph.md) (morph), [17b](../steps/17b-default-look.md) (the default shape),
[22d](../steps/22d-iteration-detail.md) (detail past 12 iterations).
