# Shape

## What it does

The Shape tab builds the fractal: a small base shape (a box by default), copied again and again
through a set of mirrors, each copy smaller than the last. Each repeat is one **iteration**:

| 1 iteration | 2 | 3 | 12 (the default) |
|---|---|---|---|
| ![1 iteration](../images/feature-shape-iterations-1.jpg) | ![2 iterations](../images/feature-shape-iterations-2.jpg) | ![3 iterations](../images/feature-shape-iterations-3.jpg) | ![12 iterations](../images/feature-shape-iterations-12.jpg) |

The same controls make very different shapes: compare the
[Sierpinski Octahedron](../images/preset-sierpinski-octahedron.jpg),
[Ivory Radiolarian](../images/preset-ivory-radiolarian.jpg) and
[Fossil Reliquary](../images/preset-fossil-reliquary.jpg) presets.

## How to use it

Inspector → Shape tab (⌥⌘1). Every row: [controls.md, Shape tab](../controls.md#shape-tab).

- **Fractal:** Iterations (0–20) adds detail. Scale (1–3) is how much each copy shrinks: about 2–3
  gives a fractal, 1.5 a nearly solid polyhedron, 1 no shrinking at all. Center x, y, z is the point
  each copy shrinks towards; it is what makes the shape uneven (greyed out at scale 1, where it does
  nothing). **Smoothness** (curved bar 0…0.6, typed 0…2, default 0) rounds the sharp V-creases where
  mirror fold planes meet into soft, organic coral, bone and eroded-stone curves; 0 keeps razor-sharp
  edges.

  ![Default shape with Smoothness 0.2](../images/feature-shape-smooth-folding.jpg)
- **Cutout:** cracks the finished fractal open without altering its folds or shading. **Mode** picks
  **Off**, **Slice** (a flat cutting plane), or **Sphere** (a concave spherical cavity scoop).
  **Slice** sets **Offset** (bar −2…2, typed −20…20; 0 cuts through the middle) and the plane's
  **Azimuth** and **Elevation**, with **Face Camera** (aims the cut at your view in fractal space)
  and **Flip** (swaps which half is kept). **Sphere** sets **Radius** (bar 0…2.5, typed 0…30) and
  **Center x, y, z** (bar −2…2, typed −20…20), with **Scoop Front** (places the bowl on the
  camera-facing side) and **Center** (moves it to the origin). Because color sources evaluate right
  on the exposed cut face, slicing open a solid specimen reveals its banded mineral layers and
  emissive interior chambers automatically.

  | Default shape, Slice (offset 0) | Default shape, Sphere cutout (radius 1.15) |
  |---|---|
  | ![Default shape sliced flat through its central chamber](../images/feature-shape-cutout-slice.jpg) | ![Default shape with a concave spherical bowl scooped into its front](../images/feature-shape-cutout-sphere.jpg) |
- **4D Slice:** extends the fractal into a fourth dimension (`w`) and shows a 3D slice through it,
  so animating a single angle unfolds structures continuously inside-out without losing symmetry or
  collapsing. Switch **Enable 4D slice** on (off by default, keeping 3D scenes untouched), then adjust:
  - **Unfold** (bar 0°…360°, typed −3600°…3600°): rotates inside the 4D symmetry wedge so the shape
    blooms and turns inside-out while keeping full 3D Platonic symmetry. Keying 0° to 360° on the
    Timeline makes a seamless loop in two keys.
  - **Slice W** (bar −1.5…1.5, typed −4…4): slides the 3D slice along the fourth dimension, changing
    the cross-section while keeping full 3D symmetry.
  - **Center w** (bar 0…2, typed 0…2, default 0.5; dimmed at Scale 1): sets the 4th coordinate of
    the scaling center, giving the 4D fractal solid thickness along `w`.
  - **Slice XW**, **Slice YW**, **Slice ZW** (bars 0°…360°, typed −3600°…3600°): tilt the 3D slice
    hyperplane across the three 4D rotation planes for classic 4D tumbling loops.

  | Default shape, 4D Unfold 60° | Default shape, 4D Unfold 240° |
  |---|---|
  | ![Default dodecahedron unfolded to 60 degrees in 4D, blooming into a pink icosahedral rosette](../images/feature-shape-4d-unfold-60.jpg) | ![Default dodecahedron unfolded to 240 degrees in 4D, opening recessed pentagonal geodes on every face](../images/feature-shape-4d-unfold-240.jpg) |
- **Fold Planes → Symmetry:** the quickest way to a new shape. Pick Tetrahedral, Octahedral or
  Icosahedral, then where the center sits: on a Vertex, Edge or Face of the solid, or Truncated. The
  menu names the polyhedron each gives ("Vertex: Dodecahedron"). Picking keeps the scale, so a high
  scale can give sparse dust: lower Scale after.
- **Fold Planes, by hand:** each plane's Azimuth and Elevation (the direction it faces) and
  **Offset** (bar −0.6…+0.6, typed −2…2: slides the mirror along its direction; negative values
  widen the folded space into hollow cages, cratered mineral coral and open webs, positive values
  tighten and carve the shape inward); Add Plane (up to 7), the − button to remove one (at least
  2). The Symmetry label then says Custom (also when any plane has a non-zero offset, or when Fold
  passes is below what the symmetry needs). **Fold passes** (1–5) runs the planes again in each
  iteration; Icosahedral needs 5.

  ![Default shape with Plane 1 offset −0.35 and Plane 2 offset −0.2, pulled back to fit the frame](../images/feature-shape-plane-offsets.jpg)
- **Base Shape:** Box, Bevelled box, Cylinder, Ring or Slab, with Size, Thickness (Cylinder and Slab; Tube for the
  ring), Rounding (Bevel for the bevelled box; the ring has none) and a Cut radius that drills a cylinder through every
  copy, along x, y or z (Cut along shows once the radius is above 0). At 12 iterations the base shape is far too small to see; set Iterations to 2
  to watch it.
- **Pre-transform and Post-transform:** a rotation and a shift applied before or after the folds in
  every iteration. Small rotations twist the whole fractal; shifts change it completely.
- **Box and Sphere Folds:** two more folds after the planes, the Mandelbox's own. **Box fold**
  mirrors each coordinate beyond ±**Fold limit** at that face, as if a cube had mirrors for faces.
  **Sphere fold** turns space inside out within **Outer radius**, and only enlarges inside **Inner
  radius**. They show mostly together: on the default shape, both on at their starting values
  (limit 1, radii 0.5 and 1) give a rounded, bubbly, porous shape; with Octahedral planes, Scale 2.5
  and the center at (1, 1, 1), a Mandelbox-like cube. Alone, the box fold often swells the shape into a
  solid block and the sphere fold hardly changes it.

  | Default shape, both folds on | Octahedral, Scale 2.5, center (1, 1, 1), both folds on |
  |---|---|
  | ![Box and sphere folds](../images/feature-shape-box-and-sphere-folds.jpg) | ![Mandelbox-like](../images/feature-shape-mandelbox-like.jpg) |
- **Megastructure options:** Rotation step (Pre-transform) turns each iteration a little further
  than the one before; **Fold twice** (Fold Planes) folds, shifts by **Shift between**, and folds
  again. With Scale 1 and a Slab or Box base shape, these spread copies into folded architectural structures.

Every change is one undo step (one drag, one typed value, one pick).

## How it works

The fractal is drawn by measuring, for any point in space, how far it is from the surface (the
**distance estimate**). For a kaleidoscopic IFS (KIFS) that is cheap: instead of making thousands of
copies of the shape, the point is moved. In each iteration it is:

1. turned and shifted (pre-transform; turned a further rotation step each time),
2. folded through each mirror plane: a point behind a plane (`dot(p, n) < offset`) is reflected to its front (when **Smoothness** is above 0, points within `Smoothness` of the plane follow a C² cubic fillet instead of a sharp V-bend),
3. optionally shifted and folded again (Fold twice),
4. optionally box-folded, then sphere-folded,
5. turned and shifted again (post-transform),
6. pushed away from the center: p ← s·p − (s − 1)·c.

After the last iteration the point is measured against the base shape, and that distance is divided
by sⁿ (n iterations at scale s) to undo the stretching. The folds and turns don't change distances,
so the result is a safe estimate, which the ray marcher can step by.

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

**Base shapes** have their own distance functions (rounded box, bevelled box, cylinder, ring, slab;
the cut is a `max` with a cylinder).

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
`p·u ≥ w`, using the same C² cubic fillet when Smoothness is above 0) fold `w` back into the 4D
wedge so presets stay solid across every angle instead of escaping at scales above 2. Box and sphere
folds (when on) and scaling about `(centre, centreW)` operate in 4D, and `extrude4D()` extrudes any
base shape (or morph) along `[-size, +size]` in `w` (a plain Box becomes an exact 4D hypercube).
Every 4D rotation and reflection preserves Euclidean length, and a 3D slice distance never exceeds
the 4D distance, so the estimate stays strictly safe (`|∇d| ≤ 1`). Post-iteration Cutout still runs
on the 3D slice point, so 4D slices can be cut open like geodes too.

**Mixer and timeline.** Both blend the shape setting by setting (fold passes take the larger end's,
and Fold twice is on if either end has it). When the two ends have different
base shapes (another kind, or cuts along different axes when both ends have a cut), the distance is the weighted average
(1 − t)·d₁ + t·d₂, which melts one shape into the other. Keep Mix part-way keeps that in-between
shape (a **morph**, shown as "Morphing N % towards …"); it is saved with the scene, and choosing
another Shape or the Base Shape section's Reset ends it; the Fractal section's Reset leaves it.

The marcher only looks inside a **bounding ball**. Its radius comes from the base shape's reach, the
center, the shifts and the scale (below scale 1.1 by running the bound backwards over the
iterations), so no setting can clip the shape.

The iteration count, the plane count, whether folds repeat, whether any megastructure option is
on (which also counts any base shape but a plain box, and a morph), whether the box or sphere fold is on, whether smooth folding is on, whether a cutout is on, and whether 4D Slice is on are **function constants**: each combination is its own compiled shader. A fixed iteration count
lets the compiler unroll the loop; zeroed spare planes made 2–3-plane shapes almost twice as slow;
an unused repeat loop cost 6–19%, the megastructure options as plain settings 25%, the box and
sphere folds, left off, 28%, smooth folding, left off, 5.5–35%, an un-gated cutout uniform branch 5.6–7.5% on Megastructure, and an un-gated 4D uniform branch 5.2–5.6% on Megastructure (below). 126 are built at launch (those with one fold pass and no other
option), the rest when first needed (at most 8064). The default shape has five fold passes, so its own is built on the first frame.

The bounding ball allows for negative plane offsets (each negative offset `d` can pull a point
closer to the origin by up to 2|d| per fold pass, and twice that with Fold twice; positive offsets
only push points outward), for smooth folding (each plane's C² fillet adds up to `k/3` per fold
pass, twice that with Fold twice), for the box fold, which can pull a point in by up to 2√3 × its limit
(4 × its limit in 4D), as for a shift, and in 4D mode for the 4D base-shape reach, 4D center length,
and worst-case 4D fold/smoothness shifts. The sphere fold only pushes points outward, so it needs nothing.

Maths: [math.md](../math.md) ("A fold", "Symmetry", "One iteration", "The distance estimate",
"Base shapes", "The bounding ball").

## Files

- Model: `Foldscape/Model/Fractal.swift` (the settings and their ranges), `FoldPlane.swift`,
  `Symmetry.swift` (the planes and centers of the 12 menu entries), `BaseShape.swift`, `Cutout.swift`,
  `Slice4D.swift`, `FractalTransform.swift`, `ShapeMorph.swift`; blending in `Blend.swift`.
- Renderer: `FractalUniforms+Fractal.swift` (rotations built as matrices on the CPU, one per
  iteration), `BaseShapeUniforms+BaseShape.swift`; the pipelines in `Renderer.swift`.
- Shader: `Foldscape/Shaders/DistanceEstimate.h`: `iterate()`, `iterate4D()`, `foldThroughPlanes()`,
  `baseShapeDistance()`, `extrude4D()`, `applyCutout()`, `boundingRadius()`, `distanceEstimate()`. This is the only file that knows
  the formula.
- Interface: `Foldscape/UI/Inspector+Fractal.swift`, `Inspector+BaseShape.swift`, `Inspector+Cutout.swift`,
  `Inspector+Slice4D.swift`, `Inspector+FoldPlanes.swift`, `Inspector+BoxAndSphereFolds.swift`, `Inspector+Transforms.swift`.

## How it was checked

- `ReferenceImageTests`: the reference shader's shape (written out in the test) in the Normals and
  Shaded views, compared with stored pictures.
- `GalleryTests`: every built-in preset and six scene files (two of them older files), rendered and compared with stored
  pictures, so a change to any shape setting shows up.
- `SymmetryTests`: the planes sort 5000 random points into the wedge (one icosahedral pass is not
  enough); the corners give the named polyhedra; the inspector names a symmetry only when the
  planes match; picking keeps everything but the planes, passes and the center's direction.
- `BoundingBallTests` (on the GPU): random settings over every option, every shape at scale 1, every
  pair of base shapes mid-morph, random box and sphere folds, random per-plane fold offsets
  (`planeOffsetsStayInsideTheBoundingBall`, including negative offsets with multiple passes and Fold
  twice), random smooth folding (`smoothFoldingStaysInsideTheBoundingBall`, across the full
  0…2 range with scale 1, Fold twice and plane offsets), random cutouts
  (`cutoutsStayInsideTheBoundingBall`, Slice and Sphere across random settings), and random 4D slices
  (`slice4DStaysInsideTheBoundingBall`, across full 4D ranges with scale 1, Fold twice, negative
  plane offsets, smooth folding, and box/sphere folds) stay inside the ball. Each was checked by breaking the bound (for the folds: leaving the
  box fold out of it, one-off, step 47a).
- `SafeDistanceTests` (on the GPU): from 2048 points spread through the cube around the ball, no point closer than the
  estimate may be inside the shape. The default shape with each fold, two Mandelbox-like shapes,
  positive, negative and mixed plane offsets, smooth-folded shapes, Slice/Sphere cutouts, and 4D slices: none at all; 30 random shapes with plane offsets
  (`randomPlaneOffsetsNeverOvershoot`), 30 random shapes with smooth folding (`randomSmoothFoldingNeverOvershoots`), 30 random shapes with Slice/Sphere cutouts (`randomCutoutsNeverOvershoot`), and 30 random shapes with 4D slices (`random4DSlicesNeverOvershoot`, including smooth folding and plane offsets): none at all; 60 random shapes with the box/sphere folds
  (8 iterations or more): none nearer than half the estimate. Dropping the sphere fold's stretch
  from the derivative failed both (one-off, step 47a).
- `SmoothFoldingTests`: older files without `foldSmoothness` load with 0; negative, `NaN` and
  over-range values clamp to `0…2`; Mixer/Timeline blending interpolates smoothly; `Reset Fractal`
  restores 0 without touching Box/Sphere Folds; on the GPU, Smoothness 0.2 visibly rounds the
  default shape and Smoothness 2 renders finite pixels with zero `NaN`s.
- `CutoutTests`: missing or unknown cutout fields decode as `.off`; clamping wraps azimuth and bounds
  ranges; `Flip`, `Face Camera` and `Scoop Front` handle Placement rotations; `Mutation` leaves uncut
  scenes intact and gently nudges active cutouts; Mixer/Timeline blends (`Off ↔ Sphere`, `Off ↔ Slice`,
  `Slice ↔ Sphere`) transition without popping and stay symmetric under Swap A and B; `Off` picks the
  uncut pipeline and renders byte-identical to default; Slice removes the front half and exposes an exact
  flat normal; Sphere scoops a concave bowl and matches uncut at radius 0; slicing `Obsidian Geode`
  exposes emissive interior light with finite pixels. `CameraProbeTests.probesAndFramingRespectCutouts`
  checks `isCameraInside`, `frameShape` (including a fully sliced-away shape returning `nil`) and `getOut`
  with Slice and Sphere cutouts.
- `Slice4DTests`: missing `slice4D` decodes as off with `centreW = 0.5`; clamping bounds ranges and
  handles `NaN`/negative `centreW`; multiples of 360° produce exact identity matrices and matching
  uniforms for bit-identical loop closure; `Reset 4D Slice` restores defaults without touching other
  sections; `Mutation` leaves 3D scenes untouched and nudges active 4D slices; straight angle blending
  sweeps 0° → 360° through 180° and stays Swap-symmetric, and 3D ↔ 4D blends smoothly from 0; `Off`
  uses the 3D pipeline and renders bit-identical to default; on the GPU, an Unfold 0° → 360° loop
  closes bit-identically while staying solid across 60°/180°/240°, and 4D + Smoothness + Cutout on
  `Obsidian Geode` renders finite pixels.
- `ExtendedStackTests` (on the GPU): from the plain reference shape, each fractal setting changed
  alone gives the same distances (4096 points through the ball) in the kernel the renderer picks
  as in the one compiled with every megastructure option, so `Fractal.usesExtendedStack` misses
  none. Taking the rotation step off the list made it fail (one-off, step 40c-1).
- `IterationDetailTests`: zoomed in to 10⁻⁴ from the default shape, iterations 13 and 14 still add
  detail.
- `MixerTests` (morph rules), `SceneFileTests` (loading, clamping, older files), `UndoTests`.
- Fold passes, the megastructure options, the morph and the box and sphere folds were timed against
  the build before them (numbers under Decisions).
- With both folds off, the gallery's contact sheet was byte-identical to the build before step 47a
  (one-off, step 47a). With all plane offsets at 0, the gallery's contact sheet and all 73 existing
  pictures from `scripts/docs-pictures.sh` were byte-identical to the build before step 49
  (one-off, step 49).
- On screen: each step was tried in the app; the Symmetry menu with full-screen computer use (it is a
  pop-up, which background control can't open). Checked by hand (`v2.0`, 2026-12-16): per-plane fold
  offsets (negative cratered expansion, positive inward carving, Custom label and Reset) and the
  Base Shape pop-up menu (Box, Bevelled box, Cylinder, Ring, Slab). Checked by hand (step 54,
  2026-12-18): Shape → Cutout (`Off | Slice | Sphere`), Offset / Azimuth / Elevation / Radius /
  Center controls, Face Camera / Flip / Scoop Front / Center actions, and smooth Mixer/Timeline
  cutout transitions. Checked by hand (step 55, 2026-12-19): Shape → 4D Slice (`Enable 4D slice`,
  Unfold 0° → 360°, Slice W, Center w dimming at Scale 1, Slice XW / YW / ZW, Reset 4D Slice in one
  Undo, 2-key 0° → 360° Timeline morph loop, and 3D ↔ 4D Mixer blending).

## Not checked

- The formula boundary (that only `DistanceEstimate.h` knows the formula) has no test: there is no
  second formula yet.
- Iteration speed beyond the default scene, the Sierpinski shapes and the Megastructure fixture.

## Known limits

- Past about 14 iterations at scale 2.75 nothing more appears: float rounding grows by the scale
  every iteration. Closer than about 10⁻⁵ to the surface the picture turns blocky. (Optional
  backlog: double-float deep zoom in [plan.md](../plan.md).)
- A morph holds two base shapes at most; blending towards a third keeps the two heaviest, so the
  picture jumps where the newcomer outweighs one of them.
- Dense architectural Scale-1 shapes (`Fold twice`) are meant to be seen from outside: from inside
  they are nearly black without a headlight.
- With the sphere fold on, the distance estimate can overshoot: a point inside the shape can lie nearer
  than the estimate says, so a thin part may be stepped through (a speck or a gap). On 300 random
  shapes with 8 or more iterations, before the 0.9 step share, 14 overshot, the nearest inside point at
  0.6 × the estimate, mostly at scales below 1.6; at 2 to 6 iterations down to 0.5 × (one-off, with
  `SafeDistanceTests`' kernel, step 47a). The everyday shapes tried showed none.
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
  no extra memory load in `foldOnce()`, and no new function constant). At offset 0 every existing
  preset and gallery picture renders byte-identical. The slider bar runs −0.6…+0.6 linear (typed
  box −2…2), chosen on `RangeSheets` (`Plane 1 offset`, `All planes offset`): a wider ±1 bar left
  the upper third of the default scene empty sky. Any non-zero plane offset makes `Symmetry.matching`
  report Custom, since Platonic mirrors meet at the origin (step 49).
- **Smooth folding uses a C² compact cubic fillet, its own function constant, and a 0…0.6 curved
  bar** (step 53). Replacing `|d|` inside `|d| < k` with `|d| + (k/3)·(1 − |d|/k)³` (and exact `|d|`
  outside) keeps both slope and curvature continuous at `d = 0` and `|d| = k` for clean glossy
  highlights, stays strictly contractive (`|dd'/dd| ≤ 1`, so ray marching never overshoots and needs
  no step factor), avoids global swelling far from creases, keeps multi-pass early exit exact
  (`d < k`), and needs no `sqrt` (unlike hyperbolic `sqrt(d² + ε²)`, which pushes points on every
  pass and breaks early exit). `foldSmoothness` sits in `FractalUniforms`'s trailing padding at
  offset 1348 (stride unchanged at 1360) and is gated by `FunctionConstantSmoothFolds`: at
  1600 × 1000, 64 samples, best of 5 on M4 Max, an un-gated uniform branch slowed the default scene
  by 19 % (`10.82 → 12.89 ms/sample`), `Brain Coral` by 5.5 % (`26.52 → 27.97 ms`), and the
  Megastructure fixture by 35 % (`8.46 → 11.44 ms`); with the constant off, `foldSmoothness == 0`
  runs at full speed and renders bit-identical (one-off, step 53). The curved 0…0.6 bar (typed 0…2)
  was chosen on `RangeSheets` (`Smoothness`): 0.07–0.15 carves bone/coral, 0.27–0.42 erodes stone,
  and 0.6 rounds into a smooth orb.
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
  The slider bars (`Offset` −2…2, `Radius` 0…2.5, `Center` −2…2; typed up to ±20 / 30 for large
  scale-1 megastructures) were chosen on `RangeSheets` (`Cutout offset`, `Cutout radius`). Flip is an
  action button (reversing normal and offset) rather than a boolean so blends rotate smoothly instead
  of popping.
- **4D Slice uses two 4D mirrors (`w ≥ 0` and `p·u ≥ w`), straight 0°…360° angle blending, a 0…2
  Center w bar, and `FunctionConstantSlice4D`** (step 55). Mirroring only `w ≥ 0` lets `w` escape at
  scales above 2 whenever `centreW > 0` (collapsing presets to empty sky at 0°/180°); adding the
  diagonal mirror `p·u ≥ w` along `u = normalize(centre)` extends every Platonic and custom 3D
  symmetry into a bounded 4D wedge so all presets stay solid across the entire 360° loop. Putting
  **Unfold** in the `(u, w)` plane after the 3D mirrors preserves full 3D Platonic symmetry at every
  frame while unfolding radially inside-out, and **Slice XW/YW/ZW** + **Slice W** add classic 4D
  hyperplane tumbling and slicing. Angles blend straight (`Blend.value`, matching `Gradient offset`,
  with exact identity at multiples of 360°) so keying 0° → 360° in two Timeline keys makes a
  bit-identical seamless loop instead of standing still under short-way wrapping. `RangeSheets`
  (`4D unfold`, `Slice W`, `Center w`, `Slice XW`) confirmed `Slice W` (−1.5…1.5) and showed that
  negative `Center w` values empty the slice under `w ≥ 0`, narrowing `Center w` to `0…2` (default
  0.5). Leaving `iterate4D()` compiled behind a uniform branch slowed the Megastructure fixture by
  5.2–5.6 % (`6.84–6.90 → 7.22–7.26 ms/sample` at 1600 × 1000, 64 samples, best of 5 on M4 Max);
  gating it behind `FunctionConstantSlice4D` (eighth function constant; launch prewarm stays 126
  plain pipelines, lazy ceiling 8064) restored Megastructure to `6.86 ms/sample` and kept all 79
  existing `docs-pictures.sh` renders byte-identical (one-off, step 55).
- **True Mandelbox mode (`+ p₀` per iteration and negative scale, optional 47b) was skipped** after
  a side-by-side render sheet against KIFS with plane offsets and box/sphere folds (owner,
  2026-12-15): true Mandelbox leans cubic/mechanical with floating edge dust and adds a second
  formula mode, whereas plane offsets already add rich hollow cages, craters and webs inside the
  single KIFS formula (one-off sheet, step 49).
- **Tests worked out on the first default shape keep it.** The default became the Fractal
  Dodecahedron's shape in step 17b; tests whose numbers come from the old one (six planes, scale 2,
  camera distance 2.3) start from `Fractal.reference`, `OrbitCamera.reference` and
  `SceneModel.reference` in `FoldscapeTests/ReferenceShape.swift`, so a new default doesn't move
  them (step 17b).
