// Distance fog (step 25a): how much of a surface `t` along a camera ray still shows through.
//
// The fog is `density` thick at the ground's height and thins exponentially above it,
// density · exp(−falloff · (y − height)): with falloff 0 it is even everywhere. Light crossing
// it keeps exp(−optical depth), the integral of the density along the ray, which for this
// height profile has a closed form (Inigo Quilez, "Better fog", iquilezles.org, 2010):
//     depth = density(origin) · t · (1 − e^(−k)) / k,   k = falloff · direction.y · t
// which tends to density(origin) · t as k → 0 (a level ray, or even fog). The integral is the same
// from either end, so it is worked out from the lower one, where the fog is thickest:
//     depth = density(lower end) · t · (1 − e^(−|k|)) / |k|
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
    float atOrigin = fog.falloff * (origin.y - fog.height);
    float k = fog.falloff * direction.y * t;
    // The density at the ray's lower, thicker end times the share left after thinning over |k|.
    // Measured from the upper end instead, a ray going down would multiply a density near 0 by a
    // huge growth, and the exponents' caps would lose the fog (hug × height over 60).
    // Capped exponents: fast maths may not handle infinities, and past e^-60 nothing shows anyway.
    float atThickest = fog.density * exp(min(-min(atOrigin, atOrigin + k), 60.0));
    float thinning = abs(k);
    float stretch = thinning > 1e-4 ? (1.0 - exp(-min(thinning, 60.0))) / thinning : 1.0;
    return exp(-min(atThickest * stretch * t, 60.0));
}

#endif
