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

// How many fold planes each iteration uses: a function constant so the fold loop has a fixed
// length the compiler can unroll; the renderer keeps one pipeline per combination.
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
// Whether the per-iteration hybrid fold & scale schedule is on (step 59). Despite the name it also
// gates the two mid-fold options of the same step, which have nothing to do with the schedule:
// `midFoldSplit` (the plane list split around the mid-fold transform) and `midFoldRotation`.
// The pipeline turns it on for the schedule, or for either mid-fold option while the planes fold
// twice (`Fractal.usesSchedule`). Unset counts as off.
constant bool hasScheduleValue [[function_constant(FunctionConstantSchedule)]];
constant bool hasSchedule = is_function_constant_defined(hasScheduleValue) && hasScheduleValue;
// Whether pre-iteration space warps or infinite spatial repetition are on (step 60). Unset counts as off.
constant bool hasSpaceWarpValue [[function_constant(FunctionConstantSpaceWarp)]];
constant bool hasSpaceWarp = is_function_constant_defined(hasSpaceWarpValue) && hasSpaceWarpValue;

// Conservative bounding-ball radii and unboundedness, precomputed once per frame on the CPU
// (`Model/Fractal.swift` → `FractalUniforms`) so the GPU never recomputes the bound per ray or
// per Space Warp step and CPU/GPU bounds stay identical by construction.
static inline float unwarpedBoundingRadius(constant FractalUniforms& fractal)
{
    return fractal.unwarpedBoundingRadius;
}

static inline bool isUnbounded(constant FractalUniforms& fractal)
{
    return hasSpaceWarp && fractal.isUnbounded != 0;
}

static inline float boundingRadius(constant FractalUniforms& fractal)
{
    return fractal.boundingRadius;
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
    float planeTrap;
    uint trapIteration;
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
    history.planeTrap = 1e9;
    history.trapIteration = 0u;
    for (uint j = 0; j < MaxFoldPlanes; j++) history.reflections[j] = 0.0;
    const uint iterCount = min(fractal.iterations, uint(MaxIterations));
    for (uint i = 0; i < iterCount; i++) {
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
        const float r2 = dot(p, p);
        if (r2 < history.trap) {
            history.trap = r2;
            history.trapIteration = i;
        }
        history.planeTrap = min(history.planeTrap, min(abs(p.x), min(abs(p.y), abs(p.z))));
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
    history.planeTrap = 1e9;
    history.trapIteration = 0u;
    for (uint j = 0; j < MaxFoldPlanes; j++) history.reflections[j] = 0.0;
    const uint iterCount = min(fractal.iterations, uint(MaxIterations));
    for (uint i = 0; i < iterCount; i++) {
        const bool useDetail = hasSchedule && fractal.scheduleEnabled != 0 && i >= fractal.scheduleStart;
        const bool useDetailPlanes = useDetail && fractal.schedulePlaneCount > 0;
        const bool useSplitMidFold = hasSchedule && !useDetailPlanes && extendedStack && fractal.foldsTwice != 0 && fractal.midFoldSplit > 0;
        p = fractal.preRotations[extendedStack ? i : 0] * p + fractal.preShift;
        if (useDetailPlanes) {
            foldThroughDetailPlanes(p, fractal, weight, history);
        } else if (useSplitMidFold) {
            const uint split = min(fractal.midFoldSplit, foldPlaneCount);
            foldThroughPlaneRange(p, fractal, 0, split, weight, history);
            if (trackCrease) updatePlaneCreaseRange(p, fractal, 0, split, creaseWeight, history);
            p = applyMidFoldTransform(p, fractal);
            foldThroughPlaneRange(p, fractal, split, foldPlaneCount, weight, history);
            if (trackCrease) updatePlaneCreaseRange(p, fractal, split, foldPlaneCount, creaseWeight, history);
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
        if (r2 < history.trap) {
            history.trap = r2;
            history.trapIteration = i;
        }
        history.planeTrap = min(history.planeTrap, min(abs(p.x), min(abs(p.y), abs(p.z))));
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

// Signed distance to the Cutout surface alone (<= 0 inside the kept region, 0 on the cut face).
static inline float cutoutDistance(float3 p, constant FractalUniforms& fractal)
{
    if (fractal.cutoutKind == CutoutSlice) {
        return dot(p, fractal.cutoutPlane.xyz) - fractal.cutoutPlane.w;
    }
    if (fractal.cutoutSphere.w <= 0.0) return -1e30;
    return fractal.cutoutSphere.w - length(p - fractal.cutoutSphere.xyz);
}

// Post-iteration cutout in fractal space (step 54): intersects the finished fractal with a
// half-space (Slice: dot(p, n) <= offset) or the exterior of a sphere (Sphere: |p - c| >= r).
// Both cut distances have unit gradient (exact SDFs), so max(d, cut) never overshoots.
static inline float applyCutout(float3 p, float d, constant FractalUniforms& fractal)
{
    return max(d, cutoutDistance(p, fractal));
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

// Compile-time check so non-SpaceWarp pipelines skip step clamping with zero overhead.
static inline bool formulaNeedsStepClamp()
{
    return hasSpaceWarp;
}

// Maximum safe step length along one tiled axis `(px, dx)` with cell spacing `s`.
// Steps stop at the active cell boundary plus a small float-safe crossing margin (~4 ULPs) so
// rays enter the adjacent cell immediately without stalling on float32 rounding at grazing angles
// and without jumping blindly into the new cell at large spacings.
static inline float tileAxisLimit(float px, float dx, float s)
{
    const float adx = abs(dx);
    if (adx <= 1e-7) return 1e30;
    const float local = px - s * floor((px + 0.5 * s) / s);
    const float toWall = max(dx > 0.0 ? (0.5 * s - local) : (0.5 * s + local), 0.0);
    const float epsX = max(5e-7 * (1.0 + abs(px) + 0.5 * s), 1e-5);
    return (toWall + epsX) / adx;
}

// Maximum safe step length along fractal-space ray `(p, dir)` (unit `dir` in fractal space).
// Returns `1e30` unless `SpaceWarpRepeatTile` is active, where periodic modulo has a jump
// discontinuity across cell seams: clamping any step that would cross a cell boundary ensures
// asymmetric tiled fractals never march straight through an adjacent cell's surface.
static inline float maxSafeStep(float3 p, float3 dir, constant FractalUniforms& fractal)
{
    if (!hasSpaceWarp || fractal.warpRepeatMode != SpaceWarpRepeatTile || fractal.warpRepeatAxes == 0) {
        return 1e30;
    }
    float limit = 1e30;
    const float3 spacing = max(fractal.warpRepeatSpacing, float3(0.01));
    if ((fractal.warpRepeatAxes & 1u) != 0) limit = min(limit, tileAxisLimit(p.x, dir.x, spacing.x));
    if ((fractal.warpRepeatAxes & 2u) != 0) limit = min(limit, tileAxisLimit(p.y, dir.y, spacing.y));
    if ((fractal.warpRepeatAxes & 4u) != 0) limit = min(limit, tileAxisLimit(p.z, dir.z, spacing.z));
    return limit;
}

// True in Tile mode, where a ray needs a step for every cell wall it crosses (maxSafeStep), so one
// can run out of steps in open air. Compiles to false in pipelines without a Space Warp.
static inline bool stepsStopAtCellWalls(constant FractalUniforms& fractal)
{
    return hasSpaceWarp && fractal.warpRepeatMode == SpaceWarpRepeatTile && fractal.warpRepeatAxes != 0;
}

// How far from its cell's centre a repeated copy can reach; 1e30 when nothing bounds it. Twist and
// Bend keep |p|. An inversion about c takes the ball of radius b around the origin to points within
// R² / (|c| − b) of c, as long as c is outside that ball (as in Fractal.isUnbounded, Swift).
static inline float copyReach(constant FractalUniforms& fractal)
{
    const float b = unwarpedBoundingRadius(fractal);
    if (fractal.warpInversionEnabled == 0) return b;
    const float c = length(fractal.warpInversionSphere.xyz);
    if (c <= b + 0.05) return 1e30;
    const float invR = max(fractal.warpInversionSphere.w, 1e-4);
    return c + invR * invR / (c - b);
}

// Tile mode: narrows [tEnter, tExit] along the fractal-space ray `(p, dir)` (unit `dir`) to the part
// where copies can be, and returns false if there is none. Copies fill the repeated axes but reach
// only copyReach() along the others: a slab when two axes repeat, a cylinder when one does. Outside
// it the ray would otherwise stop at every cell wall with nothing near, and spend all its steps on
// open sky. Both solids are |p + t·dir| ≤ reach over the unrepeated axes alone. `margin` widens it.
static inline bool clipToCopies(float3 p, float3 dir, constant FractalUniforms& fractal, float margin,
                                thread float& tEnter, thread float& tExit)
{
    if (!stepsStopAtCellWalls(fractal)) return true;
    const uint axes = fractal.warpRepeatAxes;
    const float3 unrepeated = float3((axes & 1u) == 0 ? 1.0 : 0.0, (axes & 2u) == 0 ? 1.0 : 0.0,
                                     (axes & 4u) == 0 ? 1.0 : 0.0);
    float reach = copyReach(fractal);
    if (reach > 1e9 || (axes & 7u) == 7u) return true;
    reach = reach * 1.001 + 1e-4 + margin;  // a little over, so rounding never clips a surface
    p *= unrepeated;
    dir *= unrepeated;
    const float speed2 = dot(dir, dir);
    if (speed2 < 1e-14) return dot(p, p) <= reach * reach;  // along the slab: in it all the way, or never
    const float tClosest = -dot(p, dir) / speed2;
    const float3 closest = p + tClosest * dir;
    const float half2 = reach * reach - dot(closest, closest);
    if (half2 <= 0.0) return false;
    const float halfChord = sqrt(half2 / speed2);
    tEnter = max(tEnter, tClosest - halfChord);
    tExit = min(tExit, tClosest + halfChord);
    return tEnter < tExit;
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

// The fractal's distance at p before any warp or Cutout: the 3D loop, or the 4D one while a 4D
// slice is on. The fold history isn't wanted here, and the compiler drops its arithmetic.
static inline float evaluateDistance(float3 p, constant FractalUniforms& fractal)
{
    FoldHistory unused;
    return (hasSlice4D && fractal.sliceParams4D.w != 0.0)
        ? iterate4D<false>(p, fractal, 1.0, unused)
        : iterate<false>(p, fractal, 1.0, unused);
}

// How far the nearest fractal surface is from p, before any post-iteration Cutout.
static inline float distanceEstimateCore(float3 p, constant FractalUniforms& fractal)
{
    float d;
    // Keep the warps and their order in step with colourSources(), or the right shape gets the
    // wrong colours (ColourSourcesTests).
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
                const float dRaw = evaluateDistance(pInv, fractal);
                if (dRaw > 0.0) {
                    // Exact conformal lower bound for sphere inversion: r²·d' / (R² + r·d').
                    d = (r2 * dRaw) / (invR2 + r * dRaw);
                    if (r < rMin) d = max(d, rMin - r);
                } else {
                    d = (r2 / invR2) * dRaw;
                }
            }
        } else {
            d = evaluateDistance(q, fractal);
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
        d = evaluateDistance(p, fractal);
    }
    return d;
}

// How far the nearest surface is from p (never more than the true distance).
static inline float distanceEstimate(float3 p, constant FractalUniforms& fractal)
{
    float d = distanceEstimateCore(p, fractal);
    if (hasCutout && fractal.cutoutKind != CutoutOff) {
        d = applyCutout(p, d, fractal);
    }
    return d;
}

// True when `p` (in fractal space) lies on the exposed Cutout cross-section (`dCutout > dFractal`).
// Compiles away when `hasCutout` is false, and rejects exterior hits with a single distance check.
static inline bool isCutoutFace(float3 p, constant FractalUniforms& fractal, float tolerance)
{
    if (!hasCutout || fractal.cutoutKind == CutoutOff) return false;
    const float dCut = cutoutDistance(p, fractal);
    if (dCut < -max(4.0 * tolerance, 1e-4)) return false;
    return dCut > distanceEstimateCore(p, fractal);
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
    float planeTrap;
    float iteration;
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
    // Keep in step with distanceEstimateCore(): the same warps in the same order (ColourSourcesTests).
    // Written out twice so the marcher's hot path stays as it was timed.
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

    const uint iterCount = min(fractal.iterations, uint(MaxIterations));
    ColourSources sources;
    sources.trap = saturate(log(1.0 + history.trap) * 0.11);  // the reference's log scale
    sources.orbit = history.orbit;
    sources.cavity = log(1.0 + history.trap) * 0.85;
    sources.crease = (trackCrease && foldPlaneCount > 0) ? (1.0 - exp(-20.0 * history.crease)) : 0.0;
    sources.planeTrap = 1.0 - exp(-min(14.0 * history.planeTrap, 60.0));
    sources.iteration = iterCount > 1u ? float(history.trapIteration) / float(iterCount - 1u) : 0.0;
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
