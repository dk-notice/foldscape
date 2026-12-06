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
base shapes (another kind, or cuts along different axes when both ends have a cut), the distance is the weighted average
(1 − t)·d₁ + t·d₂, which melts one shape into the other. Keep Mix part-way keeps that in-between
shape (a **morph**, shown as "Morphing N % towards …"); it is saved with the scene, and choosing
another Shape or the Base Shape section's Reset ends it; the Fractal section's Reset leaves it.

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
- Interface: `Foldscape/UI/Inspector+Fractal.swift`, `Inspector+BaseShape.swift`,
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
- `ExtendedStackTests` (on the GPU): from the plain reference shape, each fractal setting changed
  alone gives the same distances (4096 points through the ball) in the kernel the renderer picks
  as in the one compiled with every megastructure option, so `Fractal.usesExtendedStack` misses
  none. Taking the rotation step off the list made it fail (one-off, step 40c-1).
- `IterationDetailTests`: zoomed in to 10⁻⁴ from the default shape, iterations 13 and 14 still add
  detail.
- `MixerTests` (morph rules), `SceneFileTests` (loading, clamping, older files), `UndoTests`.
- Fold passes, the megastructure options and the morph were timed against the build before them
  (numbers under Decisions).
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
  constant would double the possible pipelines (504 → 1008) to win that back (step 12b).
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
- **Tests worked out on the first default shape keep it.** The default became the Fractal
  Dodecahedron's shape in step 17b; tests whose numbers come from the old one (six planes, scale 2,
  camera distance 2.3) start from `Fractal.reference`, `OrbitCamera.reference` and
  `SceneModel.reference` in `FoldscapeTests/ReferenceShape.swift`, so a new default doesn't move
  them (step 17b).
