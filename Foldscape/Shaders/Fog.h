// Distance fog (step 25a): how much of a surface `t` along a camera ray still shows through.
//
// The fog is `density` thick at the ground's height and thins exponentially above it,
// density · exp(−falloff · (y − height)): with falloff 0 it is even everywhere. Light crossing
// it keeps exp(−optical depth), the integral of the density along the ray, which for this
// height profile has a closed form (Inigo Quilez, "Better fog", iquilezles.org, 2010):
//     depth = density(origin) · t · (1 − e^(−k)) / k,   k = falloff · direction.y · t
// which tends to density(origin) · t as k → 0 (a level ray, or even fog).
//
// What the fog hides is replaced by the sky in that direction (PathTracer.h), so far surfaces
// melt into the sky and an endless ground meets it at the horizon without a seam.

#ifndef Fog_h
#define Fog_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// The share of the light from `t` along the ray that reaches its origin, 0…1.
static float fogClearance(float3 origin, float3 direction, float t, constant FogUniforms& fog)
{
    // Capped exponents: fast maths may not handle infinities, and past e^-60 nothing shows anyway.
    float atOrigin = fog.density * exp(min(-fog.falloff * (origin.y - fog.height), 60.0));
    float k = fog.falloff * direction.y * t;
    float stretch = abs(k) > 1e-4 ? (1.0 - exp(min(-k, 60.0))) / k : 1.0;
    return exp(-min(atOrigin * t * stretch, 60.0));
}

#endif
