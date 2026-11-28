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
// Measured by sampling: the shape reaches about 1.74 from the origin at any iteration count,
// and the distance estimate on a ball of radius 1.8 is at least 0.057, so no ray starts inside.
constant float boundingRadius = 1.8;

// Exact distance to an axis-aligned box with half-size b (Inigo Quilez, "distance functions").
static inline float boxDistance(float3 p, float3 b)
{
    float3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

// Mirror p to the side the plane's unit normal n faces (plane through the origin).
// docs/math.md, "A fold".
static inline float3 fold(float3 p, float3 n)
{
    return p - 2.0 * min(0.0, dot(p, n)) * n;
}

// Rotate a 2D vector anticlockwise by the angle whose cosine and sine are c and s.
static inline float2 rotate(float2 v, float c, float s)
{
    return float2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// A Menger-style KIFS: the map() in reference/shadertoy/kifs_preview.glsl, minus its slow
// drift over time. Each iteration folds the point into one wedge of the cube's symmetry
// (3 axis folds and 3 diagonal folds, as in the Menger sponge), rotates it slightly, then
// scales by 2 about an off-centre point. The small rotations and the uneven centre are
// what turn a plain box pattern into the organic, terraced look of the target.
// Folds and rotations don't change distances; the scaling stretches them by exactly 2
// per iteration, so dividing the box distance by 2ⁿ gives a safe distance estimate.
static inline float distanceEstimate(float3 p)
{
    constexpr float scale = 2.0;
    const float3 centre = float3(1.0, 1.08, 0.94);
    const float3 diagonal1 = float3(M_SQRT1_2_F, -M_SQRT1_2_F, 0.0);
    const float3 diagonal2 = float3(M_SQRT1_2_F, 0.0, -M_SQRT1_2_F);
    const float3 diagonal3 = float3(0.0, M_SQRT1_2_F, -M_SQRT1_2_F);
    // Rotation angles 0.20 and 0.12 radians (about 11° and 7°), as in the reference.
    const float cos1 = cos(0.20), sin1 = sin(0.20);
    const float cos2 = cos(0.12), sin2 = sin(0.12);

    float stretch = 1.0;
    for (uint i = 0; i < iterations; i++) {
        p = abs(p);                      // 3 axis folds
        p = fold(p, diagonal1);          // 3 diagonal folds
        p = fold(p, diagonal2);
        p = fold(p, diagonal3);
        p.xy = rotate(p.xy, cos1, sin1); // the rotation ("post-transform")
        p.yz = rotate(p.yz, cos2, sin2);
        p = scale * p - (scale - 1.0) * centre;
        stretch *= scale;
    }
    return boxDistance(p, float3(1.0)) / stretch;
}

#endif
