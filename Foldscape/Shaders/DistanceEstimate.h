// The formula: the only shader code that knows which shape is being drawn.
//
// Everything else (marcher, normals, shading) only asks "how far is the nearest surface
// from this point?", "how big a ball around the origin holds the whole shape?" and, for
// colour, "what was this point's orbit trap?".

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

// Radius of a ball centred on the origin that contains the whole shape. Rays that miss
// it are sky without marching; rays that hit it are only marched while inside it.
//
// Why the shape fits. Folds and rotations keep a point's distance from the origin; each shift
// t moves it by at most |t|; scaling by s about c gives |s·q − (s − 1)c| ≥ s|q| − (s − 1)|c|.
// So with T = |t_pre| + |t_post|, one iteration takes radius r to at least
//     s(r − T) − (s − 1)|c|,
// which is more than r whenever r > R = |c| + T·s/(s − 1). A point outside both R and the
// final box's corner radius √3·size therefore moves outward every iteration, and ends outside
// the box: it isn't part of the shape. The margin (1.8 for √3 ≈ 1.73, 3% on R) keeps the
// estimate on the ball clearly positive.
// At the default settings (no shifts, |c| ≈ 1.746, size 1) this is exactly 1.8, the radius
// measured in step 2.
static inline float boundingRadius(constant FractalUniforms& fractal)
{
    const float s = fractal.scale;
    const float shift = length(fractal.preTransform.translation) + length(fractal.postTransform.translation);
    const float spread = length(fractal.centre) + shift * s / max(s - 1.0, 1e-3);
    return max(1.8 * fractal.shapeSize, 1.03 * spread);
}

// Exact distance to an axis-aligned box with half-size b (Inigo Quilez, "distance functions").
static inline float boxDistance(float3 p, float3 b)
{
    float3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Mirror p to the side the plane's unit normal n faces (plane through the origin).
// docs/math.md, "A fold". With n = (1, 0, 0) this is exactly p.x = abs(p.x).
static inline float3 fold(float3 p, float3 n)
{
    return p - 2.0 * min(0.0, dot(p, n)) * n;
}

static inline float3 transform(float3 p, constant FractalTransformUniforms& t)
{
    return t.rotation * p + t.translation;
}

// A KIFS with an editable fold stack: the map() in reference/shadertoy/kifs_preview.glsl,
// minus its slow drift over time, with its fixed folds and twist made settings. Each
// iteration: pre-transform, fold through each plane in turn (by default the reference's
// three axis and three diagonal folds, one wedge of the cube's symmetry), post-transform
// (by default the reference's small twist), then scale about an off-centre point. The small
// rotations and the uneven centre are what turn a plain box pattern into the organic,
// terraced look of the target.
// Folds and rotations don't change distances, and shifts move every point alike; only the
// scaling stretches distances, by exactly the scale s per iteration, so dividing the box
// distance by sⁿ gives a safe distance estimate.
//
// Also records the orbit trap: the smallest |p|² the point reached while iterating, a
// record of its fold history that the shading turns into colour variation.
static inline float iterate(float3 p, constant FractalUniforms& fractal, thread float& trap)
{
    const float scale = fractal.scale;

    float stretch = 1.0;
    trap = 1e9;
    for (uint i = 0; i < iterations; i++) {
        p = transform(p, fractal.preTransform);
        for (uint j = 0; j < foldPlaneCount; j++) {
            p = fold(p, fractal.planes[j]);
        }
        p = transform(p, fractal.postTransform);
        p = scale * p - (scale - 1.0) * fractal.centre;
        stretch *= scale;
        trap = min(trap, dot(p, p));
    }
    return boxDistance(p, float3(fractal.shapeSize)) / stretch;
}

// How far the nearest surface is from p (never more than the true distance).
// The compiler drops the trap arithmetic here, since nothing reads it.
static inline float distanceEstimate(float3 p, constant FractalUniforms& fractal)
{
    float unused;
    return iterate(p, fractal, unused);
}

// The orbit trap at p, mapped to 0…1 for colouring (the reference's log scale).
static inline float orbitTrap(float3 p, constant FractalUniforms& fractal)
{
    float trap;
    iterate(p, fractal, trap);
    return saturate(log(1.0 + trap) * 0.11);
}

#endif
