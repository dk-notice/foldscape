// The formula: the only shader code that knows which shape is being drawn.
//
// Everything else (marcher, normals, shading) only asks "how far is the nearest surface
// from this point?" and "how big a ball around the origin holds the whole shape?".

#ifndef DistanceEstimate_h
#define DistanceEstimate_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// How many times the folds are applied: each one adds a level of detail. A function
// constant, so the loop below has a fixed length the compiler can unroll.
constant uint iterations [[function_constant(FunctionConstantIterations)]];

// Radius of a ball centred on the origin that contains the whole shape. Rays that miss
// it are sky without marching; rays that hit it are only marched while inside it.
// The Menger sponge fills the cube ±1, whose corners are √3 ≈ 1.732 out.
constant float boundingRadius = 1.8;

// Exact distance to an axis-aligned box with half-size b (Inigo Quilez, "distance functions").
static inline float boxDistance(float3 p, float3 b)
{
    float3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// The Menger sponge as a KIFS (Knighty's folding version, fractalforums.com).
// Each iteration folds the point into the wedge x ≥ y ≥ z ≥ 0, then scales by 3 about the
// corner (1, 1, 1). In that wedge the kept sub-cubes are the corner and the edge cube; the z
// shift maps the edge cube onto the corner one. The 7 dropped sub-cubes (face centres and the
// middle) are the holes. Folds are mirror images and don't change distances; the scaling
// stretches them by exactly 3 per iteration, so dividing by 3ⁿ gives a safe distance.
static inline float distanceEstimate(float3 p)
{
    float scale = 1.0;
    for (uint i = 0; i < iterations; i++) {
        p = abs(p);                      // 3 axis folds
        if (p.x < p.y) p.xy = p.yx;      // 3 diagonal folds: sort so x ≥ y ≥ z
        if (p.x < p.z) p.xz = p.zx;
        if (p.y < p.z) p.yz = p.zy;
        p = 3.0 * p - 2.0;
        if (p.z < -1.0) p.z += 2.0;
        scale *= 3.0;
    }
    return boxDistance(p, float3(1.0)) / scale;
}

#endif
