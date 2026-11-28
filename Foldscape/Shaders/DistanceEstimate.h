// The formula: the only shader code that knows which shape is being drawn.
//
// Everything else (marcher, normals, shading) only asks "how far is the nearest surface
// from this point?" and "how big a ball around the origin holds the whole shape?".
// Step 2 replaces this file's contents with the KIFS formula; nothing else should change.

#ifndef DistanceEstimate_h
#define DistanceEstimate_h

#include <metal_stdlib>
using namespace metal;

// Radius of a ball centred on the origin that contains the whole shape. Rays that miss
// it are sky without marching; rays that hit it are only marched while inside it.
// A little larger than the shape, so marching starts a short step away from the surface.
constant float boundingRadius = 1.1;

// Step 1b: a unit sphere at the origin. Its exact distance is |p| − 1: positive
// outside, zero on the surface, negative inside.
static inline float distanceEstimate(float3 p)
{
    return length(p) - 1.0;
}

#endif
