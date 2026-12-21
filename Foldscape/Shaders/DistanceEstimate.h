// The formula: the only shader code that knows which shape is being drawn.
//
// Everything else (marcher, normals, shading) only asks "how far is the nearest surface
// from this point?", "how big a ball around the origin holds the whole shape?" and, for
// colour, "what should colour this point?" (colourSources(): trap banding, palette weights and the gradient's orbit value).

#ifndef DistanceEstimate_h
#define DistanceEstimate_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// How many times the iteration is applied: each one adds a level of detail. And how many
// fold planes each iteration uses. Function constants, so both loops below have fixed
// lengths the compiler can unroll; the renderer keeps one pipeline per combination.
constant uint iterations [[function_constant(FunctionConstantIterations)]];
constant uint foldPlaneCount [[function_constant(FunctionConstantFoldPlaneCount)]];
// Whether the folds may repeat (FractalUniforms.foldPasses above 1). A function constant
// because even an unused repeat loop made 1-pass shapes 6–19% slower (step 11a; docs/features/shape.md); with
// it off the code is exactly the single pass. Unset counts as off (the test kernels).
constant bool foldsRepeatValue [[function_constant(FunctionConstantFoldsRepeat)]];
constant bool foldsRepeat = is_function_constant_defined(foldsRepeatValue) && foldsRepeatValue;
// Whether the megastructure options are in use: a base shape other than the plain box, a
// rotation step, the second fold, a shape morph (Fractal.usesExtendedStack). A function constant because,
// left in for every shape, their code made the default scene 25% slower (step 11b; docs/features/shape.md).
// With it off the iteration is exactly step 11a's. Unset counts as off.
constant bool extendedStackValue [[function_constant(FunctionConstantExtendedStack)]];
constant bool extendedStack = is_function_constant_defined(extendedStackValue) && extendedStackValue;
// Whether the box or sphere fold is on (step 47a). A function constant of its own because, under
// extendedStack, their code made the Megastructure 28% slower with both off (6.35 → 8.13 ms per
// sample). With it off the iteration is exactly the one before. Unset counts as off.
constant bool boxAndSphereFoldsValue [[function_constant(FunctionConstantBoxAndSphereFolds)]];
constant bool boxAndSphereFolds = is_function_constant_defined(boxAndSphereFoldsValue) && boxAndSphereFoldsValue;
// Whether smooth folding is on (step 53). A function constant so foldSmoothness == 0 compiles
// to the exact pre-step-53 foldOnce() code with zero slowdown and bit-identical renders. Unset counts as off.
constant bool smoothFoldsValue [[function_constant(FunctionConstantSmoothFolds)]];
constant bool smoothFolds = is_function_constant_defined(smoothFoldsValue) && smoothFoldsValue;
// Whether a post-iteration cutout is on (step 54). A function constant because keeping `p` live
// across `iterate()` for an unused uniform branch cost Megastructure 5.6–7.5% (6.84 → 7.35 ms/sample).
// With it off, `distanceEstimate()` compiles identically to pre-step-54 code. Unset counts as off.
constant bool hasCutoutValue [[function_constant(FunctionConstantCutout)]];
constant bool hasCutout = is_function_constant_defined(hasCutoutValue) && hasCutoutValue;
// Whether 4D KIFS iteration and slicing are on (step 55). A function constant because leaving the
// 4D path compiled behind a uniform branch slowed Megastructure by 5.2–5.6% (6.84–6.90 → 7.22–7.26 ms/sample).
// With it off, `boundingRadius()`, `distanceEstimate()`, and `colourSources()` compile identically to pre-step-55 3D code. Unset counts as off.
constant bool hasSlice4DValue [[function_constant(FunctionConstantSlice4D)]];
constant bool hasSlice4D = is_function_constant_defined(hasSlice4DValue) && hasSlice4DValue;
// Whether the conditional-Z Menger fold is on (step 59). Unset counts as off.
constant bool hasMengerFoldValue [[function_constant(FunctionConstantMengerFold)]];
constant bool hasMengerFold = is_function_constant_defined(hasMengerFoldValue) && hasMengerFoldValue;
// Whether the per-iteration hybrid fold & scale schedule is on (step 59). Unset counts as off.
constant bool hasScheduleValue [[function_constant(FunctionConstantSchedule)]];
constant bool hasSchedule = is_function_constant_defined(hasScheduleValue) && hasScheduleValue;
// Whether pre-iteration space warps or infinite spatial repetition are on (step 60). Unset counts as off.
constant bool hasSpaceWarpValue [[function_constant(FunctionConstantSpaceWarp)]];
constant bool hasSpaceWarp = is_function_constant_defined(hasSpaceWarpValue) && hasSpaceWarpValue;

// How far the base shape reaches from the origin, with a margin. Rounding and the cut only
// take material away, so they never make it bigger. The box keeps step 2's 1.8 (√3 + 4%).
static inline float baseShapeReach(constant BaseShapeUniforms& shape)
{
    const float a = shape.size, h = shape.thickness;
    switch (shape.kind) {
        case BaseShapeBox:
        case BaseShapeBevelledBox: return 1.8 * a;
        case BaseShapeCylinder:    return 1.04 * sqrt(a * a + h * h);
        case BaseShapeRing:        return 1.04 * (a + h);
        case BaseShapeSlab:        return 1.04 * sqrt(2.0 * a * a + h * h);
    }
    return 1.8 * a;
}

// Radius of a ball centred on the origin that contains the whole shape. Rays that miss
// it are sky without marching; rays that hit it are only marched while inside it.
//
// Why the shape fits. Folds and rotations keep a point's distance from the origin; each shift
// t moves it by at most |t|; scaling by s about c gives |s·q − (s − 1)c| ≥ s|q| − (s − 1)|c|.
// So with T = the total length of the shifts in one iteration, one iteration takes radius r
// to at least
//     s(r − T) − (s − 1)|c|.
// Scale 1.1 and up (all scales before step 11b): that is more than r whenever
// r > R = |c| + T·s/(s − 1). A point outside both R and the base shape's reach ρ therefore
// moves outward every iteration and ends outside the shape. The 3% on R keeps the estimate on
// the ball clearly positive. For the reference shape (the six planes the project started
// from: no shifts, |c| ≈ 1.746, box of size 1) this is exactly 1.8, the radius measured in step 2.
// Below 1.1 R grows without limit (it divides by s − 1), so run the bound backwards over the
// actual iterations instead: a point that ends within ρ started within r₀, where
//     rₙ = ρ,  r_{k−1} = (r_k + (s − 1)|c|)/s + T.
// At scale 1 that is ρ + n·T: n iterations of shifts can carry a point at most n·T.
// (It is also valid above 1.1 and never larger, but switching there would move the default
// scene's ball and with it the reference images.)
// Keep `Fractal.unwarpedEstimatedBoundingRadius` in `Model/Fractal.swift` in step if this bound changes.
static inline float unwarpedBoundingRadius(constant FractalUniforms& fractal)
{
    const bool is4D = hasSlice4D && fractal.sliceParams4D.w != 0.0;
    const float s = fractal.scale;
    float reach = extendedStack ? baseShapeReach(fractal.shape) : 1.8 * fractal.shape.size;
    if (is4D) {
        const float wReach = 1.04 * fractal.shape.size;
        reach = sqrt(reach * reach + wReach * wReach);
    }
    // A morph's solid lies inside the two shapes together: where both distances are positive,
    // so is any blend of them.
    if (extendedStack && fractal.morphAmount > 0.0) {
        float morphReach = baseShapeReach(fractal.morphShape);
        if (is4D) {
            const float wMorph = 1.04 * fractal.morphShape.size;
            morphReach = sqrt(morphReach * morphReach + wMorph * wMorph);
        }
        reach = max(reach, morphReach);
    }
    const float commonShift = length(fractal.preShift) + length(fractal.postTransform.translation);
    float shift = commonShift;
    const bool hasMidFold = extendedStack && fractal.foldsTwice != 0;
    const bool repeatsAll = hasMidFold && (!hasSchedule || fractal.midFoldSplit == 0);
    if (hasMidFold) shift += length(fractal.shiftBetweenFolds);
    // A fold plane at signed distance d < 0 from the origin can pull a point closer to the
    // origin by at most 2|d| per fold pass (a positive offset only ever pushes points outward).
    // Smooth folding adds at most k/3 per plane per pass (smoothFold() below). At offset 0 and
    // smoothness 0 this adds nothing, keeping the bounding ball bit-identical.
    float foldShift = 0.0;
    for (uint j = 0; j < foldPlaneCount; j++) {
        foldShift += 2.0 * max(0.0, -fractal.planes[j].w);
    }
    if (smoothFolds && fractal.foldSmoothness > 0.0) {
        foldShift += float(foldPlaneCount) * (fractal.foldSmoothness * (1.0 / 3.0));
    }
    if (foldShift > 0.0) {
        const float passes = foldsRepeat ? float(fractal.foldPasses) : 1.0;
        const float foldCalls = is4D ? (repeatsAll ? 4.0 : 3.0) : (repeatsAll ? 2.0 : 1.0);
        shift += foldShift * passes * foldCalls;
    }
    if (is4D && smoothFolds && fractal.foldSmoothness > 0.0) {
        // The two 4D mirrors (w >= 0 and p·u >= w) each add at most k/3 when smooth folding is on.
        shift += 2.0 * (fractal.foldSmoothness * (1.0 / 3.0));
    }
    if (hasMengerFold && fractal.mengerFold != 0 && smoothFolds && fractal.foldSmoothness > 0.0) {
        shift += fractal.foldSmoothness * (1.0 / 3.0);
    }
    // The box fold pulls each coordinate in by at most twice the limit (boxFold() below), so it
    // counts as a shift of up to 2√3 × limit in 3D (4 × limit in 4D). The sphere fold only ever
    // pushes points outward, which can't bring a far point back, so it needs nothing here.
    if (boxAndSphereFolds && fractal.boxFold != 0) {
        shift += (is4D ? 4.0 : 2.0 * 1.7320508) * fractal.boxFoldLimit;
    }
    const float c = is4D ? length(float4(fractal.centre, fractal.foldAxis4D.w)) : length(fractal.centre);
    if (hasSchedule && fractal.scheduleEnabled != 0) {
        float detailShift = commonShift;
        if (fractal.schedulePlaneCount == 0) {
            if (hasMidFold) detailShift += length(fractal.shiftBetweenFolds);
            if (foldShift > 0.0) {
                const float passes = foldsRepeat ? float(fractal.foldPasses) : 1.0;
                const float foldCalls = is4D ? (repeatsAll ? 4.0 : 3.0) : (repeatsAll ? 2.0 : 1.0);
                detailShift += foldShift * passes * foldCalls;
            }
        } else if (smoothFolds && fractal.foldSmoothness > 0.0) {
            const float detailFoldCalls = is4D ? 3.0 : 1.0;
            detailShift += float(fractal.schedulePlaneCount) * (fractal.foldSmoothness * (1.0 / 3.0))
                * float(fractal.scheduleFoldPasses) * detailFoldCalls;
        }
        if (is4D && smoothFolds && fractal.foldSmoothness > 0.0) {
            detailShift += 2.0 * (fractal.foldSmoothness * (1.0 / 3.0));
        }
        if (hasMengerFold && fractal.scheduleMengerFold != 0 && smoothFolds && fractal.foldSmoothness > 0.0) {
            detailShift += fractal.foldSmoothness * (1.0 / 3.0);
        }
        if (boxAndSphereFolds && fractal.scheduleBoxFold != 0) {
            detailShift += (is4D ? 4.0 : 2.0 * 1.7320508) * fractal.boxFoldLimit;
        }
        const float cDetail = is4D
            ? length(float4(fractal.scheduleCentre, fractal.foldAxis4D.w))
            : length(fractal.scheduleCentre);
        const float sDetail = fractal.scheduleScale;
        float r = reach;
        for (int i = int(iterations) - 1; i >= 0; i--) {
            const bool useDetail = uint(i) >= fractal.scheduleStart;
            const float si = useDetail ? sDetail : s;
            const float ci = useDetail ? cDetail : c;
            const float ti = useDetail ? detailShift : shift;
            r = (r + (si - 1.0) * ci) / si + ti;
        }
        return max(reach, 1.03 * r);
    }
    if (s >= 1.1) {
        const float spread = c + shift * s / (s - 1.0);
        return max(reach, 1.03 * spread);
    }
    float r = reach;
    for (uint i = 0; i < iterations; i++) r = (r + (s - 1.0) * c) / s + shift;
    return 1.03 * r;
}

// True when the warped shape has no tight finite bounding sphere (infinite repetition along at
// least one axis, or an off-center sphere inversion whose center sits inside or near the unwarped
// bounding ball so its inverted reach exceeds maxMarchDistance).
static inline bool isUnbounded(constant FractalUniforms& fractal)
{
    if (!hasSpaceWarp) return false;
    if (fractal.warpRepeatMode != SpaceWarpRepeatOff && fractal.warpRepeatAxes != 0) return true;
    if (fractal.warpInversionEnabled != 0) {
        const float b = unwarpedBoundingRadius(fractal);
        const float cLen = length(fractal.warpInversionSphere.xyz);
        if (cLen <= b + 0.05) return true;
        const float invR = max(fractal.warpInversionSphere.w, 1e-4);
        const float invBound = 1.03 * (cLen + (invR * invR) / (cLen - b));
        if (invBound > fractal.warpParams.z) return true;
    }
    return false;
}

// Bounding-ball radius of the fractal (including bounded off-center sphere inversion; returns the
// finite single-cell radius when unbounded so Glow and sampling helpers stay well-scaled).
// Keep `Fractal.estimatedBoundingRadius` in `Model/Fractal.swift` in step if this bound changes.
static inline float boundingRadius(constant FractalUniforms& fractal)
{
    const float b = unwarpedBoundingRadius(fractal);
    if (!hasSpaceWarp) return b;
    if (fractal.warpRepeatMode != SpaceWarpRepeatOff && fractal.warpRepeatAxes != 0) return b;
    if (fractal.warpInversionEnabled != 0) {
        const float cLen = length(fractal.warpInversionSphere.xyz);
        if (cLen > b + 0.05) {
            const float invR = max(fractal.warpInversionSphere.w, 1e-4);
            const float invBound = 1.03 * (cLen + (invR * invR) / (cLen - b));
            if (invBound <= fractal.warpParams.z) return invBound;
        }
    }
    return b;
}

// Exact distance to an axis-aligned box with half-size b (Inigo Quilez, "distance functions").
static inline float boxDistance(float3 p, float3 b)
{
    float3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// A box with its edges rounded by r: the box shrunk by r, then everything within r of it.
// The outside stays where the plain box's was. r = 0 is exactly boxDistance.
static inline float roundedBoxDistance(float3 p, float3 b, float r)
{
    r = min(r, min(b.x, min(b.y, b.z)));
    return boxDistance(p, b - r) - r;
}

// A cube of half-side a with its 12 edges cut off flat: the cube intersected with the planes
// |x| + |y| = 2a − k (and the y/z, z/x pairs), which take k off each face along every edge.
// The distance to an intersection of solids is at most the largest of their distances, and
// exactly that inside, so this is a safe estimate (docs/math.md, "Base shapes").
static inline float bevelledBoxDistance(float3 p, float a, float k)
{
    k = min(k, a);
    const float3 q = abs(p);
    const float edge = 2.0 * a - k;
    const float cuts = max(q.x + q.y, max(q.y + q.z, q.z + q.x)) - edge;
    return max(boxDistance(p, float3(a)), cuts * M_SQRT1_2_F);
}

// A cylinder along y of radius a and half-height h, its rim rounded by r (Quilez).
static inline float cylinderDistance(float3 p, float a, float h, float r)
{
    r = min(r, min(a, h));
    const float2 d = float2(length(p.xz), abs(p.y)) - float2(a - r, h - r);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - r;
}

// A ring in the x/z plane: the points within tube radius h of a circle of radius a.
static inline float ringDistance(float3 p, float a, float h)
{
    return length(float2(length(p.xz) - a, p.y)) - h;
}

// The folded point measured against the base shape, then the cut: a solid minus a cylinder
// is max(solid, −cylinder), again never more than the true distance. Only used with the
// extendedStack constant on (the switch alone cost the default scene 6%).
static inline float baseShapeDistance(float3 p, constant BaseShapeUniforms& shape)
{
    const float a = shape.size, h = shape.thickness, r = shape.rounding;
    float d;
    switch (shape.kind) {
        case BaseShapeBox:         d = roundedBoxDistance(p, float3(a), r); break;
        case BaseShapeBevelledBox: d = bevelledBoxDistance(p, a, r); break;
        case BaseShapeCylinder:    d = cylinderDistance(p, a, h, r); break;
        case BaseShapeRing:        d = ringDistance(p, a, h); break;
        case BaseShapeSlab:        d = roundedBoxDistance(p, float3(a, h, a), r); break;
    }
    if (shape.cutRadius > 0.0) {
        const float2 across = shape.cutAxis == 0 ? p.yz : (shape.cutAxis == 1 ? p.zx : p.xy);
        d = max(d, shape.cutRadius - length(across));
    }
    return d;
}

// Mirror p to the side the plane's unit normal n faces, across dot(p, n) = offset.
// docs/math.md, "A fold". With n = (1, 0, 0) and offset = 0 this is exactly p.x = abs(p.x).
static inline float3 fold(float3 p, float3 n, float offset)
{
    return p - 2.0 * min(0.0, dot(p, n) - offset) * n;
}

// C² compact smooth mirror fold (step 53): replaces |d| with |d| + (k/3)·(1 − |d|/k)³ inside
// |d| < k, and exact |d| outside. Slope and curvature stay continuous at d = 0 and |d| = k
// (smooth specular highlights on shiny surfaces), |dd'/dd| = 1 − (1 − |d|/k)² ≤ 1 everywhere
// (strictly contractive, so the distance estimate never overshoots), and d ≥ k leaves p
// untouched so multi-pass early exit stays exact and continuous.
static inline float3 smoothFold(float3 p, float3 n, float d, float k)
{
    const float u = max(1.0 - abs(d) / k, 0.0);
    const float fillet = (k * (1.0 / 3.0)) * u * u * u;
    return p + (fillet - 2.0 * min(0.0, d)) * n;
}

// The box fold (Tom Lowe's Mandelbox, 2010; Syntopia, "Distance Estimated 3D Fractals VI"):
// mirror every coordinate beyond ±limit back inside, as if the cube of half-side `limit` had
// mirrors for faces. A coordinate in [limit, 3·limit] lands in [−limit, limit]; beyond that it
// moves in by 2·limit; inside it stays. Each piece is a mirror, so distances don't change.
static inline float3 boxFold(float3 p, float limit)
{
    return clamp(p, -limit, limit) * 2.0 - p;
}

// The sphere fold (same sources): inside the outer radius R, turn space inside out about it,
// p → p·R²/|p|²; inside the inner radius m, scale by the constant R²/m² instead, so the middle
// doesn't blow up. Outside R nothing changes. Either way a point only moves outward. It
// stretches space by the same factor k in every direction (an inversion keeps angles), so
// multiplying `stretch` by k keeps the distance estimate in step: Buddhi's running derivative.
// The tiny floor keeps an inner radius of 0 from dividing by zero at the very centre.
static inline float3 sphereFold(float3 p, thread float& stretch, float inner, float outer)
{
    const float r2 = dot(p, p), outer2 = outer * outer;
    if (r2 >= outer2) return p;
    const float k = outer2 / max(r2, max(inner * inner, 1e-12));
    stretch *= k;
    return p * k;
}

// Conditional-Z Menger fold (Knighty's Menger3, step 59): mirror-reflects the post-scale `z`
// coordinate across `-m` where `m = offset · (scale − 1) · cz`. On canonical octahedral Menger
// sponges (offset = 0.5, next iteration applies `abs(z)`), this is identical to Knighty's
// `if (z < -m) z += 2m`, while remaining continuous and 1-Lipschitz under arbitrary rotations,
// custom mirror planes, smooth folding, and 4D slicing, with zero bounding-ball growth for
// `offset ∈ [0, 1]`.
static inline float mengerFoldZ(float z, float scale, float cz, float offset, float smoothness)
{
    const float span = (scale - 1.0) * cz;
    if (span == 0.0) return z;
    const float dir = span > 0.0 ? 1.0 : -1.0;
    const float m = offset * span;
    if (smoothFolds && smoothness > 0.0) {
        const float d = (z + m) * dir;
        if (d < smoothness) {
            const float u = max(1.0 - abs(d) / smoothness, 0.0);
            const float fillet = (smoothness * (1.0 / 3.0)) * u * u * u;
            return z + (fillet - 2.0 * min(0.0, d)) * dir;
        }
        return z;
    }
    return -m + dir * abs(z + m);
}

// How much of the estimate is safe to step while the sphere fold is on (iterate(), below).
constant float sphereFoldStepShare = 0.9;

// What the formula records about a point while iterating, for colour.
//   trap         the smallest |p|² the point reached (the orbit trap)
//   reflections  per fold plane: the weighted count of iterations in which that plane
//                actually mirrored the point (it was on the plane's back side). Iteration i
//                counts falloff^i, so falloff < 1 favours the first, biggest folds.
//   orbit        the average of |p| over the iterations, iteration i weighted orbitFalloff^i
//                (step 13b). Unlike the trap (a minimum, which sits on one value over whole
//                surfaces) it changes smoothly everywhere, at every scale of the shape.
//   crease       smallest iteration-weighted distance from p to any symmetry fold plane after
//                folding (step 50): 0 right on a symmetry seam, positive on open facets.
struct FoldHistory {
    float trap;
    float orbit;
    float crease;
    float reflections[MaxFoldPlanes];
};

// How much each iteration counts in the orbit average relative to the one before. ½ lets the
// first, biggest copies set the broad bands and later ones add finer ripples over them. Chosen
// from renders (step 13b); weighting later iterations more made the colour noisy, then flat.
constant float orbitFalloff = 0.5;

// One pass through the planes, in order. True if any plane moved p (mirrored it, or smoothed it
// inside |d| < foldSmoothness). When foldSmoothness == 0 this takes the exact original fold() path.
static inline bool foldOnce(thread float3& p, constant FractalUniforms& fractal, float weight,
                            thread FoldHistory& history)
{
    bool moved = false;
    if (smoothFolds) {
        const float smoothness = fractal.foldSmoothness;
        if (smoothness > 0.0) {
            for (uint j = 0; j < foldPlaneCount; j++) {
                const float4 plane = fractal.planes[j];
                const float d = dot(p, plane.xyz) - plane.w;
                if (d < 0.0) {
                    history.reflections[j] += weight;
                }
                if (d < smoothness) {
                    p = smoothFold(p, plane.xyz, d, smoothness);
                    moved = true;
                }
            }
            return moved;
        }
    }
    for (uint j = 0; j < foldPlaneCount; j++) {
        const float4 plane = fractal.planes[j];
        if (dot(p, plane.xyz) - plane.w < 0.0) {
            history.reflections[j] += weight;
            moved = true;
        }
        p = fold(p, plane.xyz, plane.w);
    }
    return moved;
}

// One iteration's folds: through the planes, then again, up to foldPasses times, until a
// pass mirrors nothing (a further pass couldn't change anything then). With symmetric
// planes this sorts p into one wedge of the symmetry (docs/math.md, "Symmetry"): one pass
// does it for the octahedral and tetrahedral lists, icosahedral needs up to 5.
// Stopping early made 5 icosahedral passes about 20% faster than always running 5.
static inline void foldThroughPlanes(thread float3& p, constant FractalUniforms& fractal, float weight,
                                     thread FoldHistory& history)
{
    const bool mirrored = foldOnce(p, fractal, weight, history);
    if (!foldsRepeat || !mirrored) return;
    for (uint pass = 1; pass < MaxFoldPasses; pass++) {
        if (pass >= fractal.foldPasses || !foldOnce(p, fractal, weight, history)) break;
    }
}

// One pass through a contiguous subset `start ..< end` of the main mirror planes, used when
// interleaved mid-fold transforms split the plane list (`midFoldSplit > 0`, step 59).
static inline bool foldRangeOnce(thread float3& p, constant FractalUniforms& fractal, uint start, uint end,
                                 float weight, thread FoldHistory& history)
{
    bool moved = false;
    if (smoothFolds) {
        const float smoothness = fractal.foldSmoothness;
        if (smoothness > 0.0) {
            for (uint j = start; j < end; j++) {
                const float4 plane = fractal.planes[j];
                const float d = dot(p, plane.xyz) - plane.w;
                if (d < 0.0) {
                    history.reflections[j] += weight;
                }
                if (d < smoothness) {
                    p = smoothFold(p, plane.xyz, d, smoothness);
                    moved = true;
                }
            }
            return moved;
        }
    }
    for (uint j = start; j < end; j++) {
        const float4 plane = fractal.planes[j];
        if (dot(p, plane.xyz) - plane.w < 0.0) {
            history.reflections[j] += weight;
            moved = true;
        }
        p = fold(p, plane.xyz, plane.w);
    }
    return moved;
}

static inline void foldThroughPlaneRange(thread float3& p, constant FractalUniforms& fractal, uint start, uint end,
                                         float weight, thread FoldHistory& history)
{
    const bool mirrored = foldRangeOnce(p, fractal, start, end, weight, history);
    if (!foldsRepeat || !mirrored) return;
    for (uint pass = 1; pass < MaxFoldPasses; pass++) {
        if (pass >= fractal.foldPasses || !foldRangeOnce(p, fractal, start, end, weight, history)) break;
    }
}

// One pass through the hybrid schedule's detail symmetry planes (`schedulePlanes[0..<count]`, step 59).
// Reflection weights wrap modulo `foldPlaneCount` so every detail plane feeds an active palette slot.
static inline bool foldDetailOnce(thread float3& p, constant FractalUniforms& fractal, float weight,
                                  thread FoldHistory& history)
{
    const uint count = min(fractal.schedulePlaneCount, uint(MaxFoldPlanes));
    bool moved = false;
    if (smoothFolds) {
        const float smoothness = fractal.foldSmoothness;
        if (smoothness > 0.0) {
            for (uint j = 0; j < count; j++) {
                const float4 plane = fractal.schedulePlanes[j];
                const float d = dot(p, plane.xyz) - plane.w;
                if (d < 0.0 && foldPlaneCount > 0) {
                    history.reflections[j % foldPlaneCount] += weight;
                }
                if (d < smoothness) {
                    p = smoothFold(p, plane.xyz, d, smoothness);
                    moved = true;
                }
            }
            return moved;
        }
    }
    for (uint j = 0; j < count; j++) {
        const float4 plane = fractal.schedulePlanes[j];
        if (dot(p, plane.xyz) - plane.w < 0.0) {
            if (foldPlaneCount > 0) history.reflections[j % foldPlaneCount] += weight;
            moved = true;
        }
        p = fold(p, plane.xyz, plane.w);
    }
    return moved;
}

static inline void foldThroughDetailPlanes(thread float3& p, constant FractalUniforms& fractal, float weight,
                                           thread FoldHistory& history)
{
    const bool mirrored = foldDetailOnce(p, fractal, weight, history);
    if (!mirrored || fractal.scheduleFoldPasses <= 1) return;
    for (uint pass = 1; pass < MaxFoldPasses; pass++) {
        if (pass >= fractal.scheduleFoldPasses || !foldDetailOnce(p, fractal, weight, history)) break;
    }
}

static inline float3 applyMidFoldTransform(float3 p, constant FractalUniforms& fractal)
{
    if (hasSchedule && fractal.hasMidFoldRotation != 0) p = fractal.midFoldRotation * p;
    return p + fractal.shiftBetweenFolds;
}

static inline void updatePlaneCreaseRange(float3 p, constant FractalUniforms& fractal, uint start, uint end,
                                          float creaseWeight, thread FoldHistory& history)
{
    for (uint j = start; j < end; j++) {
        const float4 plane = fractal.planes[j];
        history.crease = min(history.crease, abs(dot(p, plane.xyz) - plane.w) * creaseWeight);
    }
}

static inline void updateDetailCrease(float3 p, constant FractalUniforms& fractal,
                                      float creaseWeight, thread FoldHistory& history)
{
    const uint count = min(fractal.schedulePlaneCount, uint(MaxFoldPlanes));
    for (uint j = 0; j < count; j++) {
        const float4 plane = fractal.schedulePlanes[j];
        history.crease = min(history.crease, abs(dot(p, plane.xyz) - plane.w) * creaseWeight);
    }
}

// A KIFS with an editable fold stack: the map() in reference/shadertoy/kifs_preview.glsl,
// minus its slow drift over time, with its fixed folds and twist made settings. Each
// iteration: pre-transform, fold through each plane in turn (by default the reference's
// three axis and three diagonal folds, one wedge of the cube's symmetry), post-transform
// (by default the reference's small twist), then scale about an off-centre point. The small
// rotations and the uneven centre are what turn a plain box pattern into the organic,
// terraced look of the target.
// The same loop is the folded megastructure (https://www.shadertoy.com/view/M3SGWK,
// fractal_position()): scale 1, a pre-rotation that grows each iteration, the three axis
// folds twice with a shift after each, and a slab or ring as the base shape.
// Folds and rotations don't change distances, and shifts move every point alike; only the
// scaling stretches distances, by exactly the scale s per iteration, so dividing the base
// shape's distance by sⁿ gives a safe distance estimate. The sphere fold (step 47a) stretches
// too, by a factor that depends on the point, so `stretch` is kept per point: sⁿ without it.
//
// Also fills in the fold history. distanceEstimate() ignores it, and the compiler drops
// that arithmetic there.
// Keep in step with iterate4D() below: any fold, transform, or per-iteration schedule change
// must be mirrored in both loops (kept separate rather than merged because a uniform 4D branch
// inside the loop cost 5.2–5.6% in step 55; don't merge without a timing run).
template <bool trackCrease>
static inline float iterate(float3 p, constant FractalUniforms& fractal, float falloff,
                            thread FoldHistory& history)
{
    const float scale = fractal.scale;

    float stretch = 1.0;
    float weight = 1.0;
    float orbitWeight = 1.0, orbitWeights = 0.0;
    float creaseWeight = 1.0;
    history.trap = 1e9;
    history.orbit = 0.0;
    history.crease = 1e9;
    for (uint j = 0; j < MaxFoldPlanes; j++) history.reflections[j] = 0.0;
    for (uint i = 0; i < iterations; i++) {
        const bool useDetail = hasSchedule && fractal.scheduleEnabled != 0 && i >= fractal.scheduleStart;
        const bool useDetailPlanes = useDetail && fractal.schedulePlaneCount > 0;
        // Without the options every pre-rotation is the same, and reading only the first lets
        // the compiler load it once (reading one per iteration cost 5%).
        p = fractal.preRotations[extendedStack ? i : 0] * p + fractal.preShift;
        if (useDetailPlanes) {
            foldThroughDetailPlanes(p, fractal, weight, history);
            if (trackCrease) updateDetailCrease(p, fractal, creaseWeight, history);
        } else if (hasSchedule && extendedStack && fractal.foldsTwice != 0 && fractal.midFoldSplit > 0) {
            const uint split = min(fractal.midFoldSplit, foldPlaneCount);
            foldThroughPlaneRange(p, fractal, 0, split, weight, history);
            if (trackCrease) updatePlaneCreaseRange(p, fractal, 0, split, creaseWeight, history);
            p = applyMidFoldTransform(p, fractal);
            foldThroughPlaneRange(p, fractal, split, foldPlaneCount, weight, history);
            if (trackCrease) updatePlaneCreaseRange(p, fractal, split, foldPlaneCount, creaseWeight, history);
        } else {
            foldThroughPlanes(p, fractal, weight, history);
            if (trackCrease) updatePlaneCreaseRange(p, fractal, 0, foldPlaneCount, creaseWeight, history);
            if (extendedStack && fractal.foldsTwice != 0) {
                p = applyMidFoldTransform(p, fractal);
                foldThroughPlanes(p, fractal, weight, history);
                if (trackCrease) updatePlaneCreaseRange(p, fractal, 0, foldPlaneCount, creaseWeight, history);
            }
        }
        const bool doBox = boxAndSphereFolds && (useDetail ? fractal.scheduleBoxFold != 0 : fractal.boxFold != 0);
        const bool doSphere = boxAndSphereFolds && (useDetail ? fractal.scheduleSphereFold != 0 : fractal.sphereFold != 0);
        if (doBox) p = boxFold(p, fractal.boxFoldLimit);
        if (doSphere) p = sphereFold(p, stretch, fractal.sphereInnerRadius, fractal.sphereOuterRadius);
        p = fractal.postTransform.rotation * p + fractal.postTransform.translation;
        const float iterScale = useDetail ? fractal.scheduleScale : scale;
        const float3 iterCentre = useDetail ? fractal.scheduleCentre : fractal.centre;
        p = iterScale * p - (iterScale - 1.0) * iterCentre;
        if (hasMengerFold && (useDetail ? fractal.scheduleMengerFold != 0 : fractal.mengerFold != 0)) {
            p.z = mengerFoldZ(p.z, iterScale, iterCentre.z, fractal.mengerOffset,
                              smoothFolds ? fractal.foldSmoothness : 0.0);
        }
        stretch *= iterScale;
        weight *= falloff;
        history.trap = min(history.trap, dot(p, p));
        history.orbit += orbitWeight * length(p);
        orbitWeights += orbitWeight;
        orbitWeight *= orbitFalloff;
        if (trackCrease) creaseWeight *= 1.5;
        // With the sphere fold on, a tiny inner radius can grow `stretch` by up to 1.6e13 per
        // iteration, overflowing float32 into +INF (false hits or NaN in d / stretch). Bail out
        // while both `stretch` and |p|² still have headroom for another iteration.
        if ((boxAndSphereFolds || hasSpaceWarp) && (stretch > 1e20 || dot(p, p) > 1e18)) break;
    }
    history.orbit /= max(orbitWeights, 1e-6);
    float d;
    if (extendedStack) {
        d = baseShapeDistance(p, fractal.shape);
        // A morph between two shapes (step 12b) blends their distances. Each one never changes
        // faster than the point moves, so neither does a weighted average of them: it is still
        // a safe estimate, of a solid that melts from the first shape into the second.
        if (fractal.morphAmount > 0.0) d = mix(d, baseShapeDistance(p, fractal.morphShape), fractal.morphAmount);
    } else {
        d = boxDistance(p, float3(fractal.shape.size));
    }
    // The sphere fold's running derivative is the standard approximation, not a bound: on random
    // shapes a point inside the shape sometimes lies nearer than the estimate (SafeDistanceTests,
    // step 47a). Stepping only part of the way trims most of that. Only while the fold can do
    // anything: with the inner radius at the outer one (both 0 as a mix fades it in) k is 1.
    const bool anySphere = fractal.sphereFold != 0
        || (hasSchedule && fractal.scheduleEnabled != 0 && fractal.scheduleSphereFold != 0);
    if (boxAndSphereFolds && anySphere && fractal.sphereInnerRadius < fractal.sphereOuterRadius)
        d *= sphereFoldStepShare;
    return d / stretch;
}

// Extrudes any 3D unit-gradient base-shape distance along the 4th axis [-halfExtent, +halfExtent]
// (step 55). For a plain box of half-side `a`, this is the exact 4D hypercube SDF; for any other
// base shape it is the exact 1-Lipschitz 4D prism SDF (|∇d| <= 1 everywhere).
static inline float extrude4D(float d3, float w, float halfExtent)
{
    const float2 q = float2(d3, abs(w) - halfExtent);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

// 4D KIFS iteration (step 55): lifts the 3D slice point (p, sliceW) through the 4D slice rotation,
// folds through the 3D planes plus the two 4D mirrors (w >= 0 and p·u >= w, with optional symmetric
// (u, w) unfold rotation before the 4D mirrors), scales about (centre, centreW), and measures the
// 4D extruded base shape. Every rotation and reflection is a 4D isometry, so the 3D slice distance
// never overshoots (|∇d| <= 1).
// Keep in step with iterate() above (kept separate for shader speed; see comment on iterate()).
template <bool trackCrease>
static inline float iterate4D(float3 p3, constant FractalUniforms& fractal, float falloff,
                              thread FoldHistory& history)
{
    const float scale = fractal.scale;
    const float4 start4 = fractal.sliceRotation4D * float4(p3, fractal.sliceParams4D.x);
    float3 p = start4.xyz;
    float w = start4.w;
    const float3 u = fractal.foldAxis4D.xyz;
    const float centreW = fractal.foldAxis4D.w;
    const float cosA = fractal.sliceParams4D.y;
    const float sinA = fractal.sliceParams4D.z;
    const bool hasFoldRot = (sinA != 0.0 || cosA != 1.0);

    float stretch = 1.0;
    float weight = 1.0;
    float orbitWeight = 1.0, orbitWeights = 0.0;
    float creaseWeight = 1.0;
    history.trap = 1e9;
    history.orbit = 0.0;
    history.crease = 1e9;
    for (uint j = 0; j < MaxFoldPlanes; j++) history.reflections[j] = 0.0;
    for (uint i = 0; i < iterations; i++) {
        const bool useDetail = hasSchedule && fractal.scheduleEnabled != 0 && i >= fractal.scheduleStart;
        const bool useDetailPlanes = useDetail && fractal.schedulePlaneCount > 0;
        const bool useSplitMidFold = hasSchedule && !useDetailPlanes && extendedStack && fractal.foldsTwice != 0 && fractal.midFoldSplit > 0;
        p = fractal.preRotations[extendedStack ? i : 0] * p + fractal.preShift;
        if (useDetailPlanes) {
            foldThroughDetailPlanes(p, fractal, weight, history);
        } else if (useSplitMidFold) {
            const uint split = min(fractal.midFoldSplit, foldPlaneCount);
            foldThroughPlaneRange(p, fractal, 0, split, weight, history);
            p = applyMidFoldTransform(p, fractal);
            foldThroughPlaneRange(p, fractal, split, foldPlaneCount, weight, history);
        } else {
            foldThroughPlanes(p, fractal, weight, history);
        }
        if (hasFoldRot) {
            const float pu = dot(p, u);
            const float puRot = pu * cosA - w * sinA;
            const float wRot = pu * sinA + w * cosA;
            p += (puRot - pu) * u;
            w = wRot;
        }
        // Unconditional so smooth folds (which aren't idempotent) never jump at foldAngle = 0°/360°.
        if (useDetailPlanes) {
            foldThroughDetailPlanes(p, fractal, weight, history);
        } else {
            foldThroughPlanes(p, fractal, weight, history);
        }
        if (smoothFolds && fractal.foldSmoothness > 0.0) {
            const float smoothness = fractal.foldSmoothness;
            if (w < smoothness) {
                const float uf = max(1.0 - abs(w) / smoothness, 0.0);
                w += (smoothness * (1.0 / 3.0)) * uf * uf * uf - 2.0 * min(0.0, w);
            }
            const float d4 = (dot(p, u) - w) * M_SQRT1_2_F;
            if (d4 < smoothness) {
                const float uf = max(1.0 - abs(d4) / smoothness, 0.0);
                const float s4 = ((smoothness * (1.0 / 3.0)) * uf * uf * uf - 2.0 * min(0.0, d4)) * M_SQRT1_2_F;
                p += s4 * u;
                w -= s4;
            }
        } else {
            w = abs(w);
            const float diff = dot(p, u) - w;
            if (diff < 0.0) {
                p -= diff * u;
                w += diff;
            }
        }
        // Unconditional so smooth folds never jump across d4 = smoothness (nor under-passed hard folds across diff = 0).
        if (useDetailPlanes) {
            foldThroughDetailPlanes(p, fractal, weight, history);
            if (trackCrease) updateDetailCrease(p, fractal, creaseWeight, history);
        } else {
            foldThroughPlanes(p, fractal, weight, history);
            if (trackCrease) updatePlaneCreaseRange(p, fractal, 0, foldPlaneCount, creaseWeight, history);
            if (extendedStack && fractal.foldsTwice != 0 && (!hasSchedule || fractal.midFoldSplit == 0)) {
                p = applyMidFoldTransform(p, fractal);
                foldThroughPlanes(p, fractal, weight, history);
                if (trackCrease) updatePlaneCreaseRange(p, fractal, 0, foldPlaneCount, creaseWeight, history);
            }
        }
        const bool doBox = boxAndSphereFolds && (useDetail ? fractal.scheduleBoxFold != 0 : fractal.boxFold != 0);
        const bool doSphere = boxAndSphereFolds && (useDetail ? fractal.scheduleSphereFold != 0 : fractal.sphereFold != 0);
        if (doBox) {
            const float limit = fractal.boxFoldLimit;
            p = clamp(p, -limit, limit) * 2.0 - p;
            w = clamp(w, -limit, limit) * 2.0 - w;
        }
        if (doSphere) {
            const float r2 = dot(p, p) + w * w;
            const float outer2 = fractal.sphereOuterRadius * fractal.sphereOuterRadius;
            if (r2 < outer2) {
                const float inner = fractal.sphereInnerRadius;
                const float k = outer2 / max(r2, max(inner * inner, 1e-12));
                stretch *= k;
                p *= k;
                w *= k;
            }
        }
        p = fractal.postTransform.rotation * p + fractal.postTransform.translation;
        const float iterScale = useDetail ? fractal.scheduleScale : scale;
        const float3 iterCentre = useDetail ? fractal.scheduleCentre : fractal.centre;
        p = iterScale * p - (iterScale - 1.0) * iterCentre;
        w = iterScale * w - (iterScale - 1.0) * centreW;
        if (hasMengerFold && (useDetail ? fractal.scheduleMengerFold != 0 : fractal.mengerFold != 0)) {
            p.z = mengerFoldZ(p.z, iterScale, iterCentre.z, fractal.mengerOffset,
                              smoothFolds ? fractal.foldSmoothness : 0.0);
        }
        stretch *= iterScale;
        weight *= falloff;
        const float r2 = dot(p, p) + w * w;
        history.trap = min(history.trap, r2);
        history.orbit += orbitWeight * sqrt(r2);
        orbitWeights += orbitWeight;
        orbitWeight *= orbitFalloff;
        if (trackCrease) creaseWeight *= 1.5;
        if ((boxAndSphereFolds || hasSpaceWarp) && (stretch > 1e20 || r2 > 1e18)) break;
    }
    history.orbit /= max(orbitWeights, 1e-6);
    float d;
    if (extendedStack) {
        d = extrude4D(baseShapeDistance(p, fractal.shape), w, fractal.shape.size);
        if (fractal.morphAmount > 0.0) {
            const float dMorph = extrude4D(baseShapeDistance(p, fractal.morphShape), w, fractal.morphShape.size);
            d = mix(d, dMorph, fractal.morphAmount);
        }
    } else {
        d = extrude4D(boxDistance(p, float3(fractal.shape.size)), w, fractal.shape.size);
    }
    const bool anySphere = fractal.sphereFold != 0
        || (hasSchedule && fractal.scheduleEnabled != 0 && fractal.scheduleSphereFold != 0);
    if (boxAndSphereFolds && anySphere && fractal.sphereInnerRadius < fractal.sphereOuterRadius)
        d *= sphereFoldStepShare;
    return d / stretch;
}

// Post-iteration cutout in fractal space (step 54): intersects the finished fractal with a
// half-space (Slice: dot(p, n) <= offset) or the exterior of a sphere (Sphere: |p - c| >= r).
// Both cut distances have unit gradient (exact SDFs), so max(d, cut) never overshoots.
static inline float applyCutout(float3 p, float d, constant FractalUniforms& fractal)
{
    if (fractal.cutoutKind == CutoutSlice) {
        const float cut = dot(p, fractal.cutoutPlane.xyz) - fractal.cutoutPlane.w;
        return max(d, cut);
    }
    if (fractal.cutoutSphere.w <= 0.0) return d;
    const float cut = fractal.cutoutSphere.w - length(p - fractal.cutoutSphere.xyz);
    return max(d, cut);
}

// Pre-iteration infinite spatial repetition along one axis (step 60):
// - Mirror: seamless triangle-wave fold onto [-s/2, +s/2] (exact identity on central cell,
//   1-Lipschitz at any spacing even when cells overlap).
// - Tile: periodic modulo onto [-s/2, +s/2) (identical non-mirrored copies).
static inline float repeatCoordinate(float x, float spacing, SpaceWarpRepeatMode mode)
{
    const float s = max(spacing, 0.01);
    if (mode == SpaceWarpRepeatMirror) {
        const float u = (x + 0.5 * s) / (2.0 * s);
        const float f = u - floor(u);
        const float tri = 1.0 - abs(2.0 * f - 1.0);
        return (tri - 0.5) * s;
    }
    return x - s * floor((x + 0.5 * s) / s);
}

static inline float3 applyRepeat(float3 p, constant FractalUniforms& fractal)
{
    if (fractal.warpRepeatMode == SpaceWarpRepeatOff || fractal.warpRepeatAxes == 0) return p;
    if ((fractal.warpRepeatAxes & 1u) != 0) {
        p.x = repeatCoordinate(p.x, fractal.warpRepeatSpacing.x, fractal.warpRepeatMode);
    }
    if ((fractal.warpRepeatAxes & 2u) != 0) {
        p.y = repeatCoordinate(p.y, fractal.warpRepeatSpacing.y, fractal.warpRepeatMode);
    }
    if ((fractal.warpRepeatAxes & 4u) != 0) {
        p.z = repeatCoordinate(p.z, fractal.warpRepeatSpacing.z, fractal.warpRepeatMode);
    }
    return p;
}

// Global Twist & Bend pre-fold warps (step 60): both are 2D rotations driven by the primary axis,
// so both are C∞ smooth everywhere and preserve |p| exactly (no bounding-ball growth).
static inline float3 applyTwistBend(float3 p, constant FractalUniforms& fractal)
{
    const float twist = fractal.warpParams.x;
    const float bend = fractal.warpParams.y;
    if (twist == 0.0 && bend == 0.0) return p;
    float a, u, v;
    if (fractal.warpAxis == 0) {
        a = p.x; u = p.y; v = p.z;
    } else if (fractal.warpAxis == 2) {
        a = p.z; u = p.x; v = p.y;
    } else {
        a = p.y; u = p.x; v = p.z;
    }
    if (twist != 0.0) {
        const float angle = twist * a;
        const float c = cos(angle), s = sin(angle);
        const float nu = c * u - s * v;
        const float nv = s * u + c * v;
        u = nu; v = nv;
    }
    if (bend != 0.0) {
        const float angle = bend * a;
        const float c = cos(angle), s = sin(angle);
        const float nu = c * u - s * a;
        const float na = s * u + c * a;
        u = nu; a = na;
    }
    if (fractal.warpAxis == 0) return float3(a, u, v);
    if (fractal.warpAxis == 2) return float3(u, v, a);
    return float3(u, a, v);
}

// Conservative upper bound on the local Jacobian operator norm of Twist followed by Bend on a ball
// of radius `r`: Twist's exact largest singular value is (a + sqrt(4 + a²)) / 2 where a = |kt|·r,
// and Bend's operator norm is at most 1 + |kb|·r.
static inline float twistBendStretch(float r, constant FractalUniforms& fractal)
{
    float stretch = 1.0;
    const float kt = abs(fractal.warpParams.x);
    if (kt > 0.0) {
        const float at = kt * r;
        stretch *= 0.5 * (at + sqrt(4.0 + at * at));
    }
    const float kb = abs(fractal.warpParams.y);
    if (kb > 0.0) {
        stretch *= 1.0 + kb * r;
    }
    return stretch;
}

// How far the nearest surface is from p (never more than the true distance).
static inline float distanceEstimate(float3 p, constant FractalUniforms& fractal)
{
    FoldHistory unused;
    float d;
    if (hasSpaceWarp) {
        float3 q = applyRepeat(p, fractal);
        const float rPreWarp = length(q);
        const bool hasTwistOrBend = fractal.warpParams.x != 0.0 || fractal.warpParams.y != 0.0;
        if (hasTwistOrBend) q = applyTwistBend(q, fractal);
        if (fractal.warpInversionEnabled != 0) {
            const float3 invCenter = fractal.warpInversionSphere.xyz;
            const float invR = max(fractal.warpInversionSphere.w, 1e-4);
            const float invR2 = invR * invR;
            const float3 delta = q - invCenter;
            const float r2 = dot(delta, delta);
            const float r = sqrt(r2);
            const float b = unwarpedBoundingRadius(fractal);
            // Every unwarped fractal point satisfies |x' - c| <= b + |c|, so every inverted point
            // lies outside the empty hole ball |x - c| < R² / (b + |c|).
            const float rMin = invR2 / (b + length(invCenter));
            if (r < 0.25 * rMin || r2 < 1e-10) {
                d = max(rMin - r, 0.0);
            } else {
                const float3 pInv = invCenter + delta * (invR2 / r2);
                const float dRaw = (hasSlice4D && fractal.sliceParams4D.w != 0.0)
                    ? iterate4D<false>(pInv, fractal, 1.0, unused)
                    : iterate<false>(pInv, fractal, 1.0, unused);
                if (dRaw > 0.0) {
                    // Exact conformal lower bound for sphere inversion: r²·d' / (R² + r·d').
                    d = (r2 * dRaw) / (invR2 + r * dRaw);
                    if (r < rMin) d = max(d, rMin - r);
                } else {
                    d = (r2 / invR2) * dRaw;
                }
            }
        } else {
            d = (hasSlice4D && fractal.sliceParams4D.w != 0.0)
                ? iterate4D<false>(q, fractal, 1.0, unused)
                : iterate<false>(q, fractal, 1.0, unused);
        }
        if (hasTwistOrBend) {
            float rEff = rPreWarp;
            if (d > 0.0) {
                if (fractal.warpInversionEnabled != 0) {
                    rEff = rPreWarp + d;
                } else {
                    const float b = unwarpedBoundingRadius(fractal);
                    rEff = min(rPreWarp + d, max(rPreWarp, b));
                }
            }
            d /= twistBendStretch(rEff, fractal);
        }
    } else {
        d = (hasSlice4D && fractal.sliceParams4D.w != 0.0)
            ? iterate4D<false>(p, fractal, 1.0, unused)
            : iterate<false>(p, fractal, 1.0, unused);
    }
    if (hasCutout && fractal.cutoutKind != CutoutOff) {
        d = applyCutout(p, d, fractal);
    }
    return d;
}

// What the shading needs to colour a point, in a form that doesn't depend on the formula:
// a 0…1 value for the trap banding, how much of each palette colour to use (summing
// to 1, or all 0 for none), and structural gradient drivers: orbit average, cavity-to-tip
// (`cavity`), and crease / symmetry-seam proximity (`crease`). The path tracer mixes the
// material's colours with these and never learns what a fold plane is.
struct ColourSources {
    float trap;
    float orbit;
    float cavity;
    float crease;
    float weights[MaxPaletteColours];
};

static_assert(MaxFoldPlanes <= MaxPaletteColours, "one palette colour per fold plane");

// The palette weight goes all to the plane that mirrored the point most (by weighted count) when
// `foldBlend == 0`, so each surface patch takes one plane's colour and the patches have crisp
// edges. Above 0, competing planes near the winner blend smoothly without weak planes muddying
// the colour.
static inline ColourSources colourSources(float3 p, constant FractalUniforms& fractal,
                                          float falloff, float foldBlend = 0.0, bool trackCrease = true)
{
    float3 q = p;
    if (hasSpaceWarp) {
        q = applyRepeat(q, fractal);
        if (fractal.warpParams.x != 0.0 || fractal.warpParams.y != 0.0) q = applyTwistBend(q, fractal);
        if (fractal.warpInversionEnabled != 0) {
            const float3 invCenter = fractal.warpInversionSphere.xyz;
            const float invR = max(fractal.warpInversionSphere.w, 1e-4);
            const float3 delta = q - invCenter;
            const float r2 = max(dot(delta, delta), 1e-10);
            q = invCenter + delta * ((invR * invR) / r2);
        }
    }
    FoldHistory history;
    if (hasSlice4D && fractal.sliceParams4D.w != 0.0) {
        if (trackCrease) iterate4D<true>(q, fractal, falloff, history);
        else iterate4D<false>(q, fractal, falloff, history);
    } else {
        if (trackCrease) iterate<true>(q, fractal, falloff, history);
        else iterate<false>(q, fractal, falloff, history);
    }

    ColourSources sources;
    sources.trap = saturate(log(1.0 + history.trap) * 0.11);  // the reference's log scale
    sources.orbit = history.orbit;
    sources.cavity = log(1.0 + history.trap) * 0.85;
    sources.crease = (trackCrease && foldPlaneCount > 0) ? (1.0 - exp(-20.0 * history.crease)) : 0.0;
    for (uint j = 0; j < MaxPaletteColours; j++) sources.weights[j] = 0.0;

    int strongest = -1;  // stays −1 for a point no plane ever mirrored: no palette colour
    float most = 0.0;
    for (uint j = 0; j < foldPlaneCount; j++) {
        if (history.reflections[j] > most) { most = history.reflections[j]; strongest = int(j); }
    }
    if (strongest >= 0) {
        if (foldBlend <= 0.0) {
            sources.weights[strongest] = 1.0;
        } else {
            const float spread = max(0.35 * foldBlend, 1e-5);
            float sum = 0.0;
            for (uint j = 0; j < foldPlaneCount; j++) {
                if (history.reflections[j] > 0.0) {
                    // Numerator <= 0 (exact 0 at strongest), preventing fast-math +inf / NaN for tiny foldBlend.
                    float w = exp((history.reflections[j] - most) / (most * spread));
                    sources.weights[j] = w;
                    sum += w;
                }
            }
            if (sum > 0.0) {
                for (uint j = 0; j < foldPlaneCount; j++) sources.weights[j] /= sum;
            }
        }
    }
    return sources;
}

#endif
