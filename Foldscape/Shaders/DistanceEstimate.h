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

// How many times the folds are applied: each one adds a level of detail. A function
// constant, so the loop below has a fixed length the compiler can unroll.
constant uint iterations [[function_constant(FunctionConstantIterations)]];

// Radius of a ball centred on the origin that contains the whole shape. Rays that miss
// it are sky without marching; rays that hit it are only marched while inside it.
// Why the shape fits: undoing one iteration (unscale about the centre c, then unrotate and
// unfold, which keep distances from the origin) takes a point at radius r to at most
// (r + (s − 1)|c|) / s. Starting from the final box (radius √3), repeating that never
// passes max(√3, |c|). The 3% margin keeps the estimate on the ball clearly positive.
// At the default settings this is 1.8 (|c| ≈ 1.746), the radius measured in step 2, where
// the shape reaches about 1.74 and the estimate on the ball is at least 0.057.
static inline float boundingRadius(constant FractalUniforms& fractal)
{
    return max(1.8, 1.03 * length(fractal.centre));
}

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

// Rotate a 2D vector anticlockwise by the angle whose (cosine, sine) is cs.
static inline float2 rotate(float2 v, float2 cs)
{
    return float2(cs.x * v.x - cs.y * v.y, cs.y * v.x + cs.x * v.y);
}

// A Menger-style KIFS: the map() in reference/shadertoy/kifs_preview.glsl, minus its slow
// drift over time. Each iteration folds the point into one wedge of the cube's symmetry
// (3 axis folds and 3 diagonal folds, as in the Menger sponge), rotates it slightly, then
// scales about an off-centre point (by default 2 about (1, 1.08, 0.94)). The small
// rotations and the uneven centre are what turn a plain box pattern into the organic,
// terraced look of the target. The settings arrive in FractalUniforms.
// Folds and rotations don't change distances; the scaling stretches them by exactly the
// scale s per iteration, so dividing the box distance by sⁿ gives a safe distance estimate.
//
// Also records the orbit trap: the smallest |p|² the point reached while iterating, a
// record of its fold history that the shading turns into colour variation.
static inline float iterate(float3 p, constant FractalUniforms& fractal, thread float& trap)
{
    const float scale = fractal.scale;
    const float3 diagonal1 = float3(M_SQRT1_2_F, -M_SQRT1_2_F, 0.0);
    const float3 diagonal2 = float3(M_SQRT1_2_F, 0.0, -M_SQRT1_2_F);
    const float3 diagonal3 = float3(0.0, M_SQRT1_2_F, -M_SQRT1_2_F);

    float stretch = 1.0;
    trap = 1e9;
    for (uint i = 0; i < iterations; i++) {
        p = abs(p);                      // 3 axis folds
        p = fold(p, diagonal1);          // 3 diagonal folds
        p = fold(p, diagonal2);
        p = fold(p, diagonal3);
        p.xy = rotate(p.xy, fractal.rotationAboutZ); // the rotation ("post-transform")
        p.yz = rotate(p.yz, fractal.rotationAboutX);
        p = scale * p - (scale - 1.0) * fractal.centre;
        stretch *= scale;
        trap = min(trap, dot(p, p));
    }
    return boxDistance(p, float3(1.0)) / stretch;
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
