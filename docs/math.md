# How KIFS fractals work

## The idea

An iterated function system (IFS) defines a shape as smaller copies of itself. A Menger sponge is
20 copies of itself, each ⅓ the size. Drawing it by copying would need 20ⁿ copies after n levels.

The kaleidoscopic trick runs it backwards: transform the *point*, not the shape. Mirror folds map every
copy onto one "fundamental" copy, so each point follows a single path. Like a kaleidoscope: one wedge
plus mirrors looks like a whole pattern.

## A fold

For a plane with unit normal **n** at signed distance d from the origin (`p·n = d`, with d = 0 passing through the origin):

    p ← p − 2·min(0, p·n − d)·n

If the point is behind the plane (`p·n < d`), reflect it to the front. Otherwise leave it alone.
`abs(p.x)` is the same fold across the x = 0 plane (d = 0). Reflection across a shifted plane is
still a rigid isometry, so it preserves all distances and leaves the distance estimate safe.

Folding through the planes once lands the point in the wedge for the octahedral and tetrahedral lists,
but not for the icosahedral mirrors, two of which meet at 36°. `foldPasses` repeats the run through the planes,
stopping early once a pass mirrors nothing (see "Symmetry").

**Smooth folding.** When `foldSmoothness` k > 0 (step 53), the hard mirror `|d|` (where `d = p·n − offset`)
is replaced inside `|d| < k` by a C² compact cubic fillet:

    u = max(1 − |d|/k, 0)
    p ← p + ((k/3)·u³ − 2·min(0, d))·n

For `|d| ≥ k` this is the exact hard mirror (and leaves `d ≥ k` untouched, so multi-pass early exit
stays exact). Inside `|d| < k`, the signed distance becomes `d' = |d| + (k/3)·(1 − |d|/k)³`, whose
first derivative `dd'/d|d| = 1 − (1 − |d|/k)²` lies in `[0, 1]` everywhere and vanishes at `d = 0`,
while its second derivative is continuous at both `d = 0` and `|d| = k`. Because `|dd'/dd| ≤ 1`
everywhere, smooth folding is strictly contractive: the distance estimate never overshoots and needs
no step-size reduction. Each plane shifts a point by at most `k/3` relative to the hard mirror, so
`boundingRadius()` adds `k/3` per plane per fold pass.

## Symmetry

The Platonic solids have three mirror symmetries. Each one's mirrors cut the sphere into identical
spherical triangles with angles 90°, 60° and 180°/k, where k = 3 (tetrahedral), 4 (octahedral) or
5 (icosahedral). Folding sorts every point into one of these triangles' cones, the **wedge**.
Its three corners point at a vertex, an edge middle and a face middle of the solid (Wythoff's
construction, via Jos Leys's KIFS article). The centre **c** in one corner makes the KIFS build that
corner's polyhedron (at scale 1.5 a solid, at 2 a Sierpinski version):

| Symmetry | Planes (in folding order) | Wedge | Vertex · Edge · Face · Truncated |
|---|---|---|---|
| Tetrahedral | x+y, x+z, y+z, then x−y, x−z, y−z (≥ 0) | x ≥ y ≥ \|z\| | (1,1,1) tetrahedron · (1,0,0) octahedron · (1,1,−1) tetrahedron, turned · (3,1,1) truncated tetrahedron |
| Octahedral | x, y, z, then x−y, x−z, y−z (≥ 0): abs, then sort | x ≥ y ≥ z ≥ 0 | (1,1,1) cube · (1,1,0) cuboctahedron · (1,0,0) octahedron · (2,1,0) truncated octahedron |
| Icosahedral | (1,0,0), (0,1,0), (−φ/2, −½, 1/(2φ)), 5 passes | front of all three | (1, 0, φ²) dodecahedron · (0,0,1) icosidodecahedron · (0,1,φ) icosahedron · (0,1,3φ) truncated icosahedron (football) |

"Truncated" points a third of the way along an edge of a corner's solid (the face corner's for
octahedral and icosahedral, the vertex corner's for tetrahedral): the truncated solid's vertices.
Example: a third of the way from the octahedron's vertex (1,0,0) to (0,1,0) is (⅔,⅓,0) ∝ (2,1,0).

**The icosahedral numbers.** φ = (1+√5)/2, the golden ratio; the icosahedron's vertices are (0, ±1, ±φ)
and their cyclic shifts, so the planes x = 0 and y = 0 are mirrors. Take n₁ = (1,0,0) and n₃ = (0,1,0)
(at 90°). The third normal n₂ must meet n₁ at 36° and n₃ at 60°. For inward normals that means
n₁·n₂ = −cos 36° = −φ/2 and n₃·n₂ = −cos 60° = −½, so n₂ = (−φ/2, −½, z) with
z² = 1 − φ²/4 − ¼ = (3 − φ²)/4 = 1/(4φ²) (since φ² = φ + 1). So n₂ = (−φ/2, −½, 1/(2φ)) ≈ (−0.809, −0.5, 0.309).
The corners are where two mirrors meet: n₁ ∩ n₂ gives (0, 1, φ), an icosahedron vertex; n₂ ∩ n₃ gives
(1, 0, φ²), a dodecahedron vertex (an icosahedron face centre); n₁ ∩ n₃ gives (0, 0, 1), an edge middle.

**Why repeat.** One pass through the three icosahedral mirrors leaves about 93% of directions outside
the wedge; the best list of 7 planes still misses 39%. The icosahedral group's longest chain of
mirrorings is 15, so 5 passes through 3 mirrors reach every point (`SymmetryTests` checks 5000 points).
A pass that mirrors nothing changes nothing, so the shader stops there. With 1 pass the wedge is
mostly missed and the render shows two or three fragments instead of the whole icosahedron.

Code: `Model/Symmetry.swift` (planes, corners, the matching that names the symmetry in the inspector);
`foldThroughPlanes()` in `Shaders/DistanceEstimate.h`.

## One iteration

For iteration i = 0, 1, 2, …:

1. Pre-transform: `p ← R₁(θ + i·Δ)·p + t₁` (a rotation and a shift; none by default). Δ is the
   rotation step: each iteration turns further than the one before (the megastructure's growing twist).
2. Mirror planes and optional **Mid-fold**:
   - When **Hybrid Schedule** is active with `i ≥ startIteration` and a symmetry **Detail fold**
     (anything other than `Same as main`), fold through that symmetry's planes (up to its required passes).
   - Otherwise, fold through the main planes (2–7 planes, up to `foldPasses` passes):
     - **Off:** fold all planes once.
     - **Repeat all** (`foldsTwice`, `midFoldSplit = 0`): fold all planes, apply `p ← R_m·p + t_m`,
       then fold all planes again.
     - **Split planes** (`foldsTwice`, `1 ≤ midFoldSplit < N`): fold planes `0..<split`, apply
       `p ← R_m·p + t_m`, then fold planes `split..<N` (replaces folding all planes at once).
3. Only with Box fold (main or detail): `p ← clamp(p, −L, L)·2 − p`: each coordinate beyond ±L is mirrored back at
   that face of the cube (L is the fold limit). Only with Sphere fold (main or detail): with r = |p|, R the outer and
   m the inner radius, `p ← k·p` where k = R²/max(r², m²) if r < R, else k = 1 (inside R space is
   turned inside out; inside m it is only scaled). Box fold, sphere fold, scale and offset is the
   Mandelbox's loop (Tom Lowe, 2010); here the offset is the fixed −(s−1)·c, the "Julia" kind.
4. Post-transform: `p ← R₂·p + t₂` (by default nothing: no turn, no shift).
5. Scale away from the active iteration's centre **cᵢ**: `p ← sᵢ·p − (sᵢ−1)·cᵢ`, with sᵢ ≥ 1,
   multiplying the running scale product `stretch` by sᵢ. At s = 1 nothing shrinks and the
   centre does nothing: the shifts alone spread copies of the base shape around.
6. Only with **Menger fold** (main or detail, step 59): with `span = (sᵢ − 1)·cᵢ.z` (skipped if 0),
   `dir = sign(span)`, and `m = mengerOffset · span` (`mengerOffset ∈ [0, 1]`, default `0.5`):

       p.z ← −m + dir · |p.z + m|

   (or the C² cubic fillet across `z = −m` when `foldSmoothness > 0`). On an unrotated octahedral
   Menger sponge (`s = 3, c = (1, 1, 1), mengerOffset = 0.5`), where the next iteration applies
   `abs(p.z)`, this is identical to Knighty's `Menger3` (`if (p.z < −m) p.z += 2m`), while staying
   a continuous 1-Lipschitz isometry under arbitrary rotations, non-octahedral mirrors, smooth
   creases, and 4D slices. For `mengerOffset ∈ [0, 1]`, the reflected branch satisfies
   `|p_new| ≥ sᵢ|p| − (sᵢ − 1)|cᵢ|`, so the hard Menger Z-mirror adds zero bounding-ball growth.

With the three axis planes, Mid-fold → Repeat all (`foldsTwice`) and s = 1 this is exactly the folded megastructure's loop
(`abs(p) − a`, `abs(p) − b`, rotations growing with i).

Code: `iterate()` in `Shaders/DistanceEstimate.h`; settings in `Model/Fractal.swift`.

Points near the centre keep getting folded back in. Points away from it get pushed further out.
The points that stay bounded are the fractal.

## The distance estimate

Folds and rotations don't change distances, and a shift moves every point alike. Only scaling distorts
them, by exactly s per iteration. After n iterations, measure the folded point against the base shape
(a box by default, see "Base shapes") and undo the stretch:

    d = baseShapeDistance(p) / ∏ sᵢ   (equal to baseShapeDistance(p) / sⁿ when scale is uniform)

This is a safe lower bound on the distance to the surface. That's why KIFS is cheap and stable
compared with the Mandelbulb or Mandelbox, which need a running derivative.

The box fold and mirror-form Menger Z-fold are mirrors too, so they change nothing here. The **sphere fold** is not: it stretches
space by k, the same in every direction but different from point to point. So the stretch is kept per
point, the "running derivative" (Buddhi's, as Syntopia's part VI explains it): start at 1, multiply by
sᵢ every iteration and by k at every sphere fold, and divide by that instead of ∏ sᵢ:

    d = baseShapeDistance(p) / ((∏ sᵢ) · k₁ · k₂ · …) × 0.9   (the 0.9 only while the sphere fold is on in main or detail, inner radius below outer)

This is an approximation, not a bound: the stretch at one point says nothing exact about the stretch
next to it. `SafeDistanceTests` measured it on random shapes; the 0.9 trims most of the overshoot
([Shape](features/shape.md), Known limits).

**Post-iteration cutout** (step 54). When `cutout.kind` is on, `distanceEstimate()` intersects the
finished fractal distance d with a unit-gradient cutting volume in fractal space (`applyCutout()`):

- **Slice** (flat cutting plane with unit normal **n** and signed offset w, keeping `p·n ≤ w`):
  `d ← max(d, p·n − w)`. On the exposed cross-section face (`p·n = w`), the gradient points along `+n`.
- **Sphere** (spherical cavity of radius r around **c**, keeping `|p − c| ≥ r`):
  `d ← max(d, r − |p − c|)` (skipped when r ≤ 0). Inside the scooped bowl wall (`|p − c| = r`), the
  gradient points inward toward **c** (outward from the remaining solid).

Because both cut functions are exact signed distances (`|∇cut| = 1`), `max(d, cut)` is always a safe
lower bound on the true distance to the cut solid (`SafeDistanceTests.randomCutoutsNeverOvershoot`)
and never enlarges the bounding ball (`BoundingBallTests.cutoutsStayInsideTheBoundingBall`).

**4D KIFS slice** (step 55). When `slice4D.isEnabled` is on (`iterate4D()` in `DistanceEstimate.h`),
a 3D sample point **p** enters the 4D fractal through an orthogonal 4×4 slice rotation
`R₄ = R_zw · R_yw · R_xw` at signed offset `w₀ = sliceW`:

    p₄ = R₄ · (pₓ, p_y, p_z, w₀)

In each iteration, after the 3D pre-transform and 3D mirror planes sort `p.xyz` into the symmetry
wedge, **Unfold** rotates `(p·u, w)` in the 2D plane spanned by `(u, 0)` and `(0, 1)` where
`u = normalize(c)` (falling back to `(0, 0, 1)` near the origin), then re-folds `p.xyz` through the
3D planes. Two 4D mirror hyperplanes follow: `w ≥ 0` (normal `(0, 0, 0, 1)`) and
`(p·u − w)/√2 ≥ 0` (unit normal `(u, −1)/√2`), then re-folding `p.xyz`; when Smoothness
`k > 0`, both use the same strictly contractive C² cubic fillet. Box fold (`clamp(p₄, −L, L)·2 − p₄`),
sphere fold (`r² = |p₄|²`), and scaling `p₄ ← s·p₄ − (s − 1)·(c, c_w)` all run in 4D. After the last
iteration, `extrude4D()` extrudes the 3D base-shape distance `d₃` along `[−a, a]` in `w`:

    q = (d₃, |w| − a),   d₄ = |max(q, 0)| + min(max(qₓ, q_y), 0)

For a box of half-side `a`, `d₄` is the exact 4D hypercube SDF; for any unit-gradient `d₃`,
`|∇d₄| ≤ 1` everywhere. Because every 4D rotation and mirror is an exact 4D isometry and moving
along a 3D ray changes `p₄` at unit speed, the 3D distance to the sliced surface is always at least
the 4D distance estimate (`SafeDistanceTests.random4DSlicesNeverOvershoot`).

## Base shapes

After the last iteration p is measured against the base shape (`baseShapeDistance()`); a is the size,
h the thickness, r the rounding (taken from the inside, so the outline doesn't grow):

| Shape | Distance | Reach ρ (bounding) |
|---|---|---|
| Box, rounded | `box(p, a−r) − r` | 1.8·a |
| Bevelled box | `max(box(p, a), (max(|x|+|y|, |y|+|z|, |z|+|x|) − (2a−k))/√2)` | 1.8·a |
| Cylinder (along y) | `d = (|p.xz| − (a−r), |y| − (h−r))`, `min(max(d), 0) + |max(d, 0)| − r` | 1.04·√(a² + h²) |
| Ring (in x/z) | `|(|p.xz| − a, y)| − h` | 1.04·(a + h) |
| Slab | `box(p, (a, h, a) − r) − r` | 1.04·√(2a² + h²) |

**Morph** (step 12b): between two shapes the distance is `(1 − t)·d₁ + t·d₂`. Each dᵢ changes no faster
than the point moves (it is "1-Lipschitz"), so neither does their weighted average: it is a safe estimate
of its own solid, which melts from one shape into the other as t goes 0 → 1. Where both are positive so
is the blend, so the solid lies inside the two shapes together: the reach is the larger ρ.

The bevelled box is the cube cut by 12 edge planes, each taking k (the Rounding setting, at most a) off both faces. The distance to an
intersection of solids is at most the largest of their distances (exact inside), so `max` is safe.
The **cut** removes a cylinder of radius c along an axis: `max(d, c − |p across the axis|)`, safe for
the same reason. Example: a cylinder of radius 1.4, thickness 0.14 with a cut of 1.3 is a ring band.

## Space warps & infinite spatial mirroring

Code: `Model/SpaceWarp.swift`, `applyRepeat()`, `applyTwistBend()`, `twistBendStretch()`,
`isUnbounded()`, and `distanceEstimate()` in `Shaders/DistanceEstimate.h`, `placedMaxMarchDistance()`
in `Shaders/Placement.h`, and `intersectBounds()` in `Shaders/Marcher.h` (step 60).
Applied in fractal space before `iterate()` / `iterate4D()` in three stages:

1. **Infinite spatial repetition** along active axes `x, y, z` with spacing `s`:
   - **Mirror (triangle-wave):** `u = (x + s/2)/(2s)`, `f = u − ⌊u⌋`, `x' = (1 − |2f − 1| − 1/2)·s`.
     Exact identity on `[−s/2, +s/2]`, C⁰ continuous across cell walls, `|dx'/dx| = 1` everywhere
     (1-Lipschitz even for overlapping tiles).
   - **Tile (periodic mod):** `x' = x − s·⌊(x + s/2)/s⌋` onto `[−s/2, +s/2)`.
2. **Global Twist & Bend** along primary axis `a` with transverse plane `(u, v)`:
   - Twist rotates `(u, v)` by `θ = kₜ·a`; Bend rotates `(u, a)` by `φ = k_b·a`. Both preserve `|p|`
     and are C∞ smooth everywhere. On a ball of radius `r`, Twist's exact largest singular value is
     `Lₜ(r) = (|kₜ|r + √(4 + (kₜr)²)) / 2`, and Bend's operator norm is bounded by
     `L_b(r) = 1 + |k_b|r`. Dividing `d > 0` by `Lₜ(r_eff)·L_b(r_eff)` with
     `r_eff = |p| + d` (or `min(|p| + d, max(|p|, B))` without sphere inversion) guarantees no
     overshoot.
3. **Off-center Sphere Inversion** around center **c** and radius `R`:
   - `p' = c + R²·(p − c) / |p − c|²`, with `r = |p − c|`. For `d' = d_fractal(p') > 0`, the exact
     conformal chord identity yields the strict lower bound `d ≥ r²·d' / (R² + r·d')`. Because the
     unwarped fractal fits inside `|x'| ≤ B`, every inverted point satisfies
     `|x − c| ≥ r_min = R² / (B + |c|)`, giving the additional hole-ball bound `d ≥ r_min − r` and
     eliminating singularities near **c**.

## The bounding ball

The marcher only looks inside a ball of radius R around the shape's middle: the origin in the fractal's own space (Placement moves the ball and scales it by its size). Rotations, origin folds, and the hard Menger Z-mirror (`mengerOffset ∈ [0, 1]`) keep the bound's inequality; a fold plane at negative offset d < 0 can pull a point closer to the origin by at most 2|d| per fold pass (a positive offset only ever pushes points outward);
the shifts in one iteration move it by at most T = |t₁| + |t_m| (Mid-fold only) + |t₂| + 2√3·L (Box
fold only in 3D, or 4·L in 4D: it pulls each coordinate in by at most 2L) + (passes × (∑ 2·max(0, −dⱼ) + planes × k/3 when Smoothness k > 0), multiplied by the worst-case fold calls per iteration: 1 or 2 in 3D, 3 or 4 in 4D, where Split planes runs each plane once so it uses 1 in 3D / 3 in 4D, plus 2k/3 for the two 4D mirrors and k/3 for a smoothed Menger Z-mirror when Smoothness k > 0); the sphere fold only ever pushes points outward, so
it adds nothing; scaling gives
|s·q − (s−1)c| ≥ s|q| − (s−1)|c| (using `|(c, c_w)|` and 4D base-shape reach `√(ρ₃² + (1.04·a)²)` in 4D, where `|p₄(0)| = √(|p|² + w₀²) ≥ |p|` guarantees the 3D ball contains every 3D slice). So one iteration takes radius r to at least s(r − T) − (s−1)|c|.

- **Hybrid Schedule on (step 59):** runs the exact backward induction over `i = n − 1` down to `0`
  with each iteration's own `(sᵢ, |cᵢ|, Tᵢ)`: `rₙ = ρ`, `rᵢ = (rᵢ₊₁ + (sᵢ − 1)|cᵢ|)/sᵢ + Tᵢ`, and
  `R = max(ρ, 1.03·r₀)`.
- **Uniform schedule, s ≥ 1.1:** that exceeds r whenever r > |c| + T·s/(s−1), so `R = max(ρ, 1.03·(|c| + T·s/(s−1)))`.
  The default shape: 1.03 · √3 ≈ 1.78; the reference shape: exactly 1.8. Unchanged since step 4, so
  the reference images are too.
- **Uniform schedule, s < 1.1:** that formula blows up as s → 1. Run the bound backwards over the n iterations instead:
  a point that ends within ρ started within r₀, with `rₙ = ρ`, `r_{k−1} = (r_k + (s−1)|c|)/s + T`,
  and `R = 1.03·r₀`. At s = 1 this is ρ + n·T. Example: the Megastructure preset (T ≈ 5.8, n = 4,
  slab ρ ≈ 1.29) gets R ≈ 25.
- **Space warps (step 60):** Global Twist and Bend preserve `|p|` and leave `R` unchanged. Bounded
  off-center sphere inversion (`|c| > B + 0.05` and `1.03·(|c| + R²/(|c| − B)) ≤ maxMarchDistance`)
  uses `1.03·(|c| + R²/(|c| − B))`. Infinite repetition and interior/large sphere inversions set
  `isUnbounded()`, marching `t ∈ [0, placement.size · maxMarchDistance]` while keeping the finite
  unwarped radius `B` for Glow scaling.

`BoundingBallTests` checks both on the GPU, for every shape.

## The camera

Code: `Model/OrbitCamera.swift` (CPU, Double), `generateRay()` in `Shaders/CameraRay.h` (GPU, float).
Right-handed, +y up. Angles in degrees.

**Position from the orbit.** The camera stores target **c**, distance r, yaw ψ, pitch θ. The direction
from target to camera is

    o = (cos θ · sin ψ,  sin θ,  cos θ · cos ψ)        position = c + r·o

So yaw 0, pitch 0 sits on +z; yaw 90° on +x; pitch is clamped to ±89°.

**The camera's axes.**

    forward = −o
    right   = normalize(forward × (0, 1, 0))
    up      = right × forward

`right` would be zero looking straight up or down; the pitch clamp prevents that.

**One ray per pixel.** For pixel (i, j) of a W×H image, with h = tan(fov/2) and aspect a = W/H:

    x = ((i + 0.5)/W · 2 − 1) · a · h
    y = −((j + 0.5)/H · 2 − 1) · h        (rows count down, up is up)
    direction = normalize(forward + x·right + y·up)

Example: the centre pixel gives x = y = 0, so its ray is `forward`. (i + 0.5) is sample 0's
point, the pixel centre; later samples use a random point inside the pixel (anti-aliasing), and
the denoised preview one shared jitter per frame.

**One pixel's angle.** `pixelAngle = 2h / H` radians. At distance t a pixel is `pixelAngle · t` wide;
it sets the hit tolerance, the normal's offset and the line widths in the Distance
Estimate view.

**Controls.** Dolly multiplies r by `exp(−scroll × speed)`, so in-then-out returns to the same distance.
Zooming in heads for the surface under the pointer while zooming out backs straight away from the
target, so the target can end up elsewhere. Pan moves
**c** along right/up by (drag ÷ window height) × the visible height at the target, `2r·h`, so the scene
tracks the cursor. Field of view also multiplies. Details and why: `docs/features/camera.md`.

## Depth of field

Code: `Model/Lens.swift`, `generateRay()` and `lensOffset()` in `Shaders/CameraRay.h`.

A thin lens sends every ray from one pixel through one point: where the pinhole ray meets the
**plane of focus**, perpendicular to `forward` at distance F. With the unnormalized pinhole
direction d = forward + x·right + y·up (its forward part is 1):

    inFocus   = camera + F·d
    origin    = camera + R·(u·right + v·up)      (u, v) uniform in the unit disc
    direction = normalize(inFocus − origin)

`(u, v)` is mapped from a 2D Owen-scrambled Sobol sample in `[0, 1)²` via Shirley–Chiu concentric
disc mapping (`concentricDisc()` in `Shaders/Random.h`), which preserves area like polar mapping
while keeping 2D low-discrepancy strata contiguous without pinching at the center.
Points on the focus plane land in one spot whatever `(u, v)` is: sharp. A point at distance D spreads
over a disc about 2·R·|1/D − 1/F| radians wide.

**Relative settings**, so a picture looks the same at any zoom:

    F = focus × camera distance          (focus 1: the orbit target is sharp)
    R = aperture × F                     (blur angle far behind the plane → 2 × aperture)

Example: default camera (distance 5.6), focus 0.5, aperture 1 %: F = 2.8, R = 0.028. The far
background spreads over 0.02 rad, about 47 pixels in a 1800-pixel-tall window at 42°.

**Rules that keep pictures stable:**
- Aperture 0 draws no lens random numbers, so the image is bit-for-bit the pinhole one.
- The lens point is the pixel's own random stream (after the sub-pixel point): renders repeat.
- Debug views always use the lens centre (sharp). The shaded view uses a random lens point from
  sample 0, so the denoiser's guide images (written by sample 0) blur like the colour does.

## Sphere tracing

Step along each camera ray by d until `d < ε·t`, where t is the distance travelled and ε is about
one pixel's angular size. That keeps detail pixel-sharp at every depth. The surface normal is the
gradient of d, from finite differences.

## Menger example (Metal)

```metal
float de(float3 p) {
    const float s = 3.0;
    for (int i = 0; i < 12; i++) {
        p = abs(p);                           // 3 axis folds
        if (p.x < p.y) p.xy = p.yx;           // diagonal folds
        if (p.x < p.z) p.xz = p.zx;
        if (p.y < p.z) p.yz = p.zy;
        p = s * p - (s - 1.0) * float3(1.0);  // scale about corner
        if (p.z < -0.5 * (s - 1.0)) p.z += s - 1.0;  // Menger-specific: cuts the holes
    }
    return (length(p) - 1.5) * pow(s, -12.0);
}
```

## Colour

The surface colour (`surfaceColour()` in `PathTracer.h`) is three layers (or the gradient below in
place of the first two):

1. **Trap banding.** The orbit trap is the smallest |p|² the point reached while iterating. Mapped
   to 0…1 as `log(1 + trap) · 0.11` (the reference's scale), it blends `dark` → `light`.
2. **Fold colour.** While iterating, each plane j keeps a weighted count of the iterations in which
   it actually mirrored the point (the point was behind it: p·n < 0). Iteration i counts falloff^i,
   falloff = 2^(2·detail − 1), so detail 0 lets the first, biggest folds decide (falloff ½: big
   patches) and detail 1 the last (falloff 2: fine veins). The plane with the largest count gives
   its colour at `foldBlend = 0`; a tie goes to the first plane. Above 0, planes that mirrored the
   point share weights proportional to `exp((reflections[j] / most − 1) / (0.35 · foldBlend))`,
   softening competing seams while suppressing weak distant planes. Example: a point behind the x
   plane only, after one iteration, takes plane 1's colour. The colour is scaled by the banding's brightness over the
   banding's middle (Rec. 709 luminance), so the terraces still read through, then laid over the
   banding by `foldAmount`.
3. **Slope.** `top` is blended in by `slopeAmount · smoothstep(cos a, cos 0.3a, n.y)`, where a is
   the slope angle from straight up (60° gives the reference's 0.5 → 0.95).

The formula hands this over as a trap value and a weight per palette colour (`ColourSources`),
so another formula could fill the same slots from its own history.

**Gradient** (steps 13b, 50, `gradientColour()`; the Coloring switch). Replaces layers 1 and 2:
- The formula reports three structural drivers in `ColourSources`:
  - **Orbit** (default): the average of |p| over the iterations, iteration i weighted ½^i
    (`orbitFalloff`), so the first, biggest copies set broad bands and later ones add ripples.
  - **Cavity**: `log(1 + trap) · 0.85` from the orbit trap, placing deep cavities near 0 and outer
    tips toward 1.
  - **Creases**: `1 − exp(−20 · min_i(1.5^i · min_j |p · n_j − d_j|))`, measuring distance to the
    nearest fold plane right after each iteration's folds sort `p` into the symmetry wedge (0 on
    every symmetry seam, tapering on deeper iterations and rising toward 1 on open faces).
  During a crossfade between different sources, `gradientSourceWeights` mixes their evaluated
  outputs smoothly.
- **Emissive surface light** (step 50): each plane color and gradient stop carries an emission
  brightness (`0…100`, default `0`). Emitted radiance (`stop colour × emission`, masked by top
  color) is added as `throughput · emission` after camera-ray fog and on every path bounce, casting
  real indirect bounce light onto surrounding surfaces while keeping non-emissive scenes untouched
  (`hasEmission == 0`).
- The active gradient driver (Orbit, Cavity, or Creases) is read at the hit point **moved onto the
  surface** (`onSurface()` in `Marcher.h`: three steps of the distance estimate against the
  normal). The march stops up to a pixel short, and each iteration multiplies that gap by the scale
  (×190 000 after 12 at scale 2.75), so read at the plain hit point the last iterations measured
  the pixel size and colours changed with the render size.
- u = driver · repeat + offset. Each whole unit of u loops through the n colours and back to the
  first: x = fract(u) · n, colour i to i+1 (mod n) eased by smoothstep. Example: 4 colours,
  u = 0.375 → x = 1.5, halfway between colours 2 and 3.
- Blended in **Oklab** (Ottosson 2020), a space where equal steps look equal: teal to magenta stays
  bright halfway instead of passing through grey. The CPU sends the colours in Oklab; the shader only
  converts back. `Material.gradientColour(at:)` is the same ramp on the CPU (preview strip, tests).
- `gradientAmount` crossfades the two colourings (only between 0 and 1 during a blend). Measured:
  no cost (default 15.3 ms per sample with or without, 15.4 before; no function constant).
  `onSurface()` adds about 1 ms per sample (7–10%) with Gradient on; Planes doesn't run it.

Colour sliders work in hue, saturation and brightness of the screen (sRGB-encoded) colour
(standard HSV; `HSBColour`), so equal steps look equal; the model stores linear light. Defaults are
written as screen colours and converted (`ScreenColour.linear`): screen 0.70 is linear 0.45. Writing
screen numbers straight into linear fields made the pre-13a defaults pastel. Albedos mostly 0.2–0.6:
light reflected n times scales as albedo^n, so at 0.86 crevices filled with light.

## Path tracing, briefly

- **Low-discrepancy sampling (`Shaders/Random.h`):** instead of independent white noise, each
  pixel draws from hash-based Owen-scrambled Sobol-Burley sequences (Burley 2020) keyed solely on
  pixel, sample index, and fixed dimension slots (camera `subpixel` and `lens`, plus 10 per-bounce
  slots: coat, gloss, light selection, up to 4 direct-light disc/bulb slots, diffuse bounce, lobe
  choice, Russian Roulette). Every power-of-2 sample prefix (including `VideoRender`'s
  `65536`-aligned frame offsets) forms an exact `(0, 2)` net, cutting DOF, soft-shadow, and bounce
  variance without lookup tables.
- Start rays at the camera. At each hit, bounce in a cosine-weighted direction (Malley's method:
  `concentricDisc()` lifted onto the hemisphere) and multiply the path's throughput by the surface
  colour. (A surface with a shine: "A surface with a shine", below.)
- **Next event estimation:** on bounces 0–1, aim a shadow ray straight at the sun and each active
  extra light so direct lighting and 1st-bounce GI stay noise-free and SIMD-coherent. From
  `bounce ≥ 2` onward on multi-light scenes, cull back-facing lights and out-of-beam point
  headlights locally, sample one eligible light with a defensive 80 % power-weighted + 20 % uniform
  PDF, and divide its contribution by that PDF.
- **Russian Roulette:** once 3 non-mirror-ground bounces complete (`pathDepth ≥ 3`), dim paths are
  retired with survival probability `p = clamp(max3(throughput), 0.05, 1.0)` and surviving paths
  divide `throughput` by `p`. White surfaces have `p = 1` (never terminated or scaled), and
  `max3(throughput / p) ≤ 1` always.
- **A sun with a size:** each shadow ray aims at a random point in the sun's disc (uniform over the
  cone: cos θ uniform between cos θmax and 1). One sample's shadow is hard; the average has soft
  edges exactly as wide as the sun looks.
- **Why the bounce just multiplies by the albedo:** a matte surface reflects albedo/π of the incoming
  light per direction, weighted by cos θ. Picking bounce directions with probability cos θ/π cancels
  both, so the path's carried light (`throughput`) is multiplied by the albedo and nothing else.
- **No double counting:** the sun arrives only through the shadow rays. Bounce rays that escape see
  the sky without the sun's halo (camera rays do see the halo).
- Average many samples per pixel (a running sum in 32-bit float, divided on display). Reset whenever
  anything but the post settings changes (turning the glow on or off, its strength to or from 0, or its size, does reset). Tone mapping comes after averaging: the average of tone-mapped samples isn't
  the tone-mapped average.
- **Furnace test:** albedo 1 in a sky of 1 must give exactly 1 everywhere; more means light is
  created, less that it leaks.

## A surface with a shine

Code: `Shaders/Gloss.h` (step 30a). n is the normal, v the direction to the viewer, l to the light,
h a facet's normal (for a highlight, halfway between v and l). r is Roughness, m is Metal, c the
surface colour.

- **Facets:** GGX: D(h) = α² / (π · ((n·h)²(α² − 1) + 1)²). Picking a facet, Λ and G use
  α = max(r², 0.001); a light's highlight (D and V below) uses α = max(r², 0.03, α_g, 0.4 · b) (α_g: next bullet; without Glitter smoothing it is α), where b is how
  blurred the path already is: 0 from the camera, 1 once it has made a matte bounce, otherwise
  the largest α_g of its mirror bounces.
- **Glitter smoothing** (step 31c), on the fractal only, not the ground:
  α_g = √(min(α² + 4 s² · bend, 1)), where s is the slider and bend measures how much the
  surface bends within the pixel. Take the sum g of four distance readings at the corners of
  a tetrahedron of size ε (one pixel), as for the normal; on a flat face |g| = 4 ε. With
  L = min(|g| / (4 ε), 1), bend = max((1 − L) / max(L, 0.05) − 0.001 − 2·10⁻⁷ (1 + |p|) / ε, 0):
  Toksvig's measure of how widely normals are spread, from the length of an averaged normal,
  less what rounding alone can make of a flat face (the last term matters only in the
  deepest zooms). At s = 0, and on the ground, α_g = α.
- **Fresnel** (Schlick): F(F₀, cos) = F₀ + (1 − F₀)(1 − cos)⁵. A non-metal mirrors
  F_n = s · F(0.04, v·h), where s fades the shine out near chalk: s = 1 − smoothstep(0.7, 1, r).
  A metal mirrors F(c, v·h). Metal blends the two materials: mirrored share
  S = (1 − m) · F_n + m · F(c, v·h); into the matte layer goes T = (1 − m)(1 − F_n) · c.
- **Shadowing** (Smith, height-correlated): Λ(cos) = (√(1 + α²(1 − cos²)/cos²) − 1) / 2. Of the
  facets the viewer sees, the mirrored ray leaves by the share
  G = (1 + Λ(n·v)) / (1 + Λ(n·v) + Λ(n·l)), or 0 if it points into the surface.
- **One sample:** pick h among the facets visible from v (Dupuy and Benyoub's spherical-cap
  method), mirror v about it to get l. Then
  mirrored = G · S, and evenly scattered = T + (1 − G) · S · C: the part of the mirrored light
  that can't leave goes on bouncing between facets and is then sent out evenly. C is what is
  left of it: C = (T̄ + S̄ · e) / (1 − S̄ · (1 − e)), where S̄ and T̄ are S and T with Fresnel
  averaged over all angles (F̄(F₀) = F₀ + (1 − F₀)/21) and e is the average chance of getting
  out per bounce, e = 1 − 0.592665 r³ / (1 − 1.47034 r + 1.47196 r²) (Kulla and Conty's fit of
  GGX's average albedo, r = √α). Each bounce is mirrored (S̄), then out (e) or on to the next;
  or taken into the matte layer (T̄), which is a way out. For white (c = 1), S + T = 1 and
  S̄ + T̄ = 1, so C = 1 and mirrored + evenly scattered = 1 exactly.
- **The bounce** goes to l with chance max(mirrored) / (max(mirrored) + max(even)), else in a
  cosine-weighted direction; the path's light is multiplied by that share over its chance.
- **A light from l** adds light × (n·l) × (π · D · S · V + even), where
  V = ½ / ((n·l)√((n·v)²(1 − α²) + α²) + (n·v)√((n·l)²(1 − α²) + α²)) is the shadowing with the
  mirror facet's 1 / (4 (n·l)(n·v)) folded in, and S is taken at this light's h. The π is there
  because the lights' values are "what a matte white surface facing the light shows".

- **A clear coat** (step 32), on the fractal only. k is Coat, r_c Coat roughness, α_c its α
  (with the same floors and widening as above). First the colour below is darkened:
  c′ = c · (1 − k + k (1 − i) / (1 − c i)), with i the share of light sent back down by the
  coat's top: i = mix(0.6, mix(0.09, 0.6, r), m). 0.6 = 1 − (1 − 0.09) / 1.5² for light
  leaving every way under a layer of index 1.5 (0.09: its Fresnel reflection averaged over
  all angles); 0.09 for a polished metal. Then one sample picks a coat facet h_c as above
  and the coat takes P = G_c · k · F(0.04, v·h_c). The bounce goes off that facet with
  chance P and the path's light unchanged, else off the surface below with the weights
  above. A light from l adds light × (n·l) × (π · D_c · k · F(0.04, v·h) · V_c + (1 − P) · B),
  where B is what the surface below shows of that light (c′ if matte, else the bracket of
  the rule above). For white, c′ = 1 and P + (1 − P) = 1.

`GlossTests` checks that the bounce and the light rule give the same total for a white sky,
bare and under a coat.

## Post

Code: `Shaders/Present.metal`, `Model/Post.swift`, `Model/Grade.swift`. Runs on the finished
average (raw blended with denoised), so it never changes the samples and re-runs freely.

**Chromatic aberration.** Red is read from (1 + c) times as far from the centre, so red's image is
drawn slightly smaller than green's, blue's slightly larger: read red at 0.5 + d·(1 + c), blue at 0.5 + d·(1 − c), d = uv − 0.5. Example: c = 0.0015 on
a 2880-pixel-wide window moves red ~2 pixels at the left and right edges, nothing at the centre.

**Exposure** multiplies light by 2^EV before anything else. Default +1.2 EV with AgX (step 17b; step 13a had +2 EV);
before that +0.14 EV = ×1.1 with ACES, the reference's, which older files without post settings keep.

**Glow** (step 25b, `glowAlong` in `Shaders/Marcher.h`) is gathered by the samples, coloured here.
While a camera ray marches, each step of length d (the distance to the shape) adds x·e^(−x²),
x = d / s, s = Size × the bounding ball's radius: sphere tracing's own steps as the stretches of
∫ e^(−(d/s)²) dt / s, stopping at the surface or the ground. The per-pixel sum sits in the
accumulation's alpha; present adds Strength × Color × (alpha ÷ samples) to the light after
exposure. A ray grazing an edge takes many small steps near the shape and gathers a lot; one
meeting a face head-on jumps there in one long step (large x) and gathers almost nothing. Measured
in sizes, so a shape twice as big with a glow twice as big gathers the same. The Gaussian replaced
e^(−x), whose slow tail made the bounding ball's edge show as a circle (option sheet, step 25b).

**Vignette** multiplies light by v^k, v = 0.45 + 0.55·(16·u(1−u)·w(1−w))^0.2 (the reference shader's
falloff: 1 in the middle, 0.45 in the corners), k = the Vignette setting. It's applied before the
tone curve, as a lens dims light, so bright corners still roll off softly.

**Tone curves** squeeze light 0…∞ into 0…1. At mid-grey 0.18 × 1.1:

| Curve | Formula | 0.2 → |
|---|---|---|
| ACES (Narkowicz) | x(2.51x + 0.03) / (x(2.43x + 0.59) + 0.14), clipped | 0.30 |
| AgX (Sobotka, Wrensch's fit) | inset matrix → log₂ over −12.5…+4 EV → 6th-order S-curve → outset → ^2.2 | 0.23 |
| Filmic (Hable) | f(2x)/f(11.2), f(x) = (x(0.15x + 0.05) + 0.004)/(x(0.15x + 0.5) + 0.06) − 0.0667 | 0.14 |
| Reinhard | x / (1 + x) per channel | 0.17 |
| None | clip at 1 | 0.2 |

ACES saturates hard (everything above ~7 is white); AgX also desaturates bright colours towards
white instead of clipping one channel; Reinhard never reaches white.

**Final-render outputs** (`PresentUniforms.output`): the picture in linear light (8-bit PNG, the
GPU encodes sRGB); the picture sRGB-encoded by the shader (16-bit PNG, a texture that doesn't
encode); or, for OpenEXR, the light just before the tone curve (after exposure, glow, vignette and
chromatic aberration), unclipped.

**Grade** works on screen values s (sRGB-encoded, 0…1), where equal steps look equal:
s′ = (gain · (s + lift · (1 − s)))^(1/gamma), per channel. Lift raises black to `lift` and leaves
white; gain scales; gamma > 1 lifts midtones. Channel settings combine with All: lifts add,
gammas and gains multiply.

**Grain** adds n · amount to s, the same for all channels, from a fixed seed: no clock, so the
pattern is identical in every frame and every offscreen render. Grain size g = max(1, height / 1800)
pixels, so grain looks the same at any picture size.
- g = 1: n = h(pixel) − ½, with h = a hash of the pixel's x and y / 2³² (one value per pixel; `grainAt`).
- g > 1: random values sit on a grid g pixels apart, offset so g = 1 lands on the pixels:
  p = (pixel + ½)/g − ½. With f = smoothstep(fract(p)) and the four corner weights w,
  n = Σ wᵢ (h(cornerᵢ) − ½) / |w|. A weighted sum of independent values has spread
  |w| × one value's, so dividing by |w| keeps the spread equal everywhere: no grid pattern in
  strength, and no change when g passes 1.

**HDR stretch** (window, and the HDR HEIC at H = 4). With headroom H (how many times white the screen can show now,
capped at 4) and m = the brightest channel in linear light: t = clamp((m − 0.5)/0.5), and all
channels are scaled by (m + (H − 1)·t⁴)/m. At m ≤ 0.5 nothing changes; at m = 1, white becomes
H× white. t⁴ starts flat, so there's no visible kink, and scaling all channels together keeps hue.

## Guide images

What the denoiser is told about each pixel's first hit (`Shaders/Guides.h`). The projection must
match the matrices it gets (`CameraUniforms+OrbitCamera.swift`); `GuideImageTests` checks both.

- **Image position** of a point p: from = p − camera, ahead = from·forward,
  ndc = (from·right ÷ aspect, from·up) ÷ (ahead · tan(fov/2)); texture coordinates
  (ndc.x/2 + ½, ½ − ndc.y/2), y downwards. The inverse of `generateRay`. The sky is a direction
  (no camera position subtracted), so it moves only when the camera turns.
- **Depth**, reversed with no far plane: near ÷ ahead, near = camera distance × 10⁻³. 1 at the near
  plane, 0 at infinity (the sky). Matrix: view = rows (right, up, −forward) with −R·position;
  clip = (f/aspect·x, f·y, near, −z), f = 1/tan(fov/2), so z/w = near ÷ ahead.
- **Motion**, in input pixels: last frame's image position minus this frame's, both from the same
  point through unjittered cameras (so no jitter in it). An object moving right by 10 pixels has
  motion −10. MetalFX motion scale 1. A point not in front of last frame's camera gets 0.
- **Jitter** (preview only): every pixel's ray goes through the same Halton (2, 3) point j in the
  pixel; MetalFX gets jitterOffset = ½ − j (opposite sign to ours, measured).
- **Normal**: world space, unit length, signed format. The sky gets −direction.
- **Albedo**: the surface colour × (1 − Metal) (a metal's colour goes to the specular guide); the
  sky gets its own colour.
- **Specular**: the shine's head-on colour (4 % fading out above Roughness 0.7 for a non-metal,
  the colour for a metal), 0 for matte. **Roughness**: the surface's, 1 for matte. Fog fades all
  three towards fog with no shine.

## The key design rule

The only fractal-specific code is the distance estimate. Everything else (marching, lighting, lens, post)
only asks "how far am I from the surface?" Keeping that boundary clean lets new formula families slot in
without touching the renderer.
