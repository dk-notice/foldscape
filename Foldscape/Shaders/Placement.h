// The fractal placed in the world (step 23c): its position, turn and size. Everything that
// measures the shape from world points (marcher, normals, colours, the distance view) goes
// through here, so DistanceEstimate.h keeps working in the fractal's own space and the formula
// never knows the shape was moved.
//
// A turn and a shift keep distances; a size s stretches them by s. So with the world point taken
// into the fractal's space, q = Rᵀ(p − position) / s, the world distance is s × the distance at q,
// and the bounding ball moves to position with s times the radius.

#ifndef Placement_h
#define Placement_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
using namespace metal;

static inline float3 toFractalSpace(float3 p, constant FractalUniforms& fractal)
{
    return fractal.placement.toFractal * (p - fractal.placement.position);
}

static inline float placedDistance(float3 p, constant FractalUniforms& fractal)
{
    return fractal.placement.size * distanceEstimate(toFractalSpace(p, fractal), fractal);
}

static inline float placedBoundingRadius(constant FractalUniforms& fractal)
{
    return fractal.placement.size * boundingRadius(fractal);
}

static inline float placedMaxMarchDistance(constant FractalUniforms& fractal)
{
    return fractal.placement.size * fractal.warpParams.z;
}

// Colours are read in the fractal's own space, so they stay on the shape as it turns.
static inline ColourSources placedColourSources(float3 p, constant FractalUniforms& fractal,
                                                bool trackCrease = false)
{
    return colourSources(toFractalSpace(p, fractal), fractal, trackCrease);
}

// True when world hit point `p` lies on the exposed Cutout cross-section (step 64b).
static inline bool placedIsCutoutFace(float3 p, constant FractalUniforms& fractal, float worldTolerance)
{
    return isCutoutFace(toFractalSpace(p, fractal), fractal, worldTolerance / max(fractal.placement.size, 1e-6));
}

#endif
