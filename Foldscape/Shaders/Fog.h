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
// melt into the sky and an endless ground meets it at the horizon without a seam; or by the
// fog's own tint, by its amount (step 87). On a camera ray the fog may begin some way along
// it (`cameraFogClearance()`, `sampleCameraFogDistance()`).

#ifndef Fog_h
#define Fog_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// Optical depth ∫₀ᵗ density(p(s)) ds along the ray, capped at 60 to stay finite under fast math.
static float fogOpticalDepth(float3 origin, float3 direction, float t, constant FogUniforms& fog)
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
    return min(atThickest * stretch * t, 60.0);
}

// The share of the light from `t` along the ray that reaches its origin, 0…1.
static float fogClearance(float3 origin, float3 direction, float t, constant FogUniforms& fog)
{
    return exp(-fogOpticalDepth(origin, direction, t, fog));
}

// The same for a camera ray, whose fog begins `fog.start` along it (step 87): nothing nearer is
// hidden, and the rest is the fog from that point on, which moving the origin there gives
// (`fogOpticalDepth()` holds from any origin). Only camera rays ask here: the fog between a
// scatter point and a light is counted the whole way (`volumetricFogLight()`). At start 0 the
// old call runs alone, so earlier pictures keep every bit.
static float cameraFogClearance(float3 origin, float3 direction, float t, constant FogUniforms& fog)
{
    if (fog.start <= 0.0) return fogClearance(origin, direction, t, fog);
    if (t <= fog.start) return 1.0;
    return fogClearance(origin + fog.start * direction, direction, t - fog.start, fog);
}

// Henyey–Greenstein phase function, multiplied by π to match Foldscape's irradiance/π light
// convention (where a matte surface facing a light of `sunLight` reflects `albedo * sunLight`).
// Isotropic (g = 0) returns 0.25; higher g concentrates forward-scattered god rays.
static float henyeyGreenstein(float cosTheta, float g)
{
    float g2 = g * g;
    float denom = max(1.0 + g2 - 2.0 * g * cosTheta, 1e-4);
    return (1.0 - g2) / (4.0 * denom * sqrt(denom));
}

// Importance-samples one scatter distance `tScatter` in [0, tMax] proportional to
// σ(t) · exp(−τ(t)), returning false when the segment has negligible optical depth (step 67a).
// Because the PDF is σ(t) · exp(−τ(t)) / (1 − T(tMax)), the Monte Carlo weight
// σ_s(t) · T(t) / pdf(t) cancels identically to `fog.scatter * (1 − T(tMax))`.
static bool sampleFogDistance(float3 origin, float3 direction, float tMax,
                              constant FogUniforms& fog, float u,
                              thread float& tScatter, thread float& weight)
{
    if (tMax <= 0.0 || fog.density <= 0.0 || fog.scatter <= 0.0) return false;
    float tauMax = fogOpticalDepth(origin, direction, tMax, fog);
    float oneMinusT = 1.0 - exp(-tauMax);
    if (oneMinusT <= 1e-6) return false;

    float uClamped = clamp(u, 0.0, 0.99999994f);
    float tauTarget = min(-log(max(1.0 - uClamped * oneMinusT, 1e-20)), tauMax);

    float atOrigin = fog.falloff * (origin.y - fog.height);
    float k = fog.falloff * direction.y * tMax;
    float thinning = abs(k);

    if (thinning <= 1e-4) {
        // Uniform fog or nearly horizontal ray: τ(t) = σ₀ · t (use σ₀ directly so rays whose
        // uncapped optical depth exceeds 60 still place tScatter at τ(tScatter) == tauTarget).
        float sigma0 = fog.density * exp(min(-atOrigin, 60.0));
        tScatter = clamp(tauTarget / max(sigma0, 1e-20), 0.0, tMax);
    } else if (k > 0.0) {
        // Ray going upward: thickest at t = 0, so sigma0 never underflows.
        float a = fog.falloff * direction.y;
        float sigma0 = fog.density * exp(min(-atOrigin, 60.0));
        float arg = max(1.0 - (a * tauTarget) / max(sigma0, 1e-20), 1e-20);
        tScatter = clamp(-log(arg) / a, 0.0, tMax);
    } else {
        // Ray going downward: τ(t) = (σ₀ / b)(e^(b·t) − 1). Split at atOrigin = 20 so exp(atOrigin)
        // never overflows even from far above thick ground-hugging fog.
        float b = -fog.falloff * direction.y;
        float ratio = (b * tauTarget) / max(fog.density, 1e-20);
        float bt = atOrigin > 20.0
            ? atOrigin + log(max(ratio + exp(-min(atOrigin, 60.0)), 1e-20))
            : log(1.0 + ratio * exp(atOrigin));
        tScatter = clamp(bt / b, 0.0, tMax);
    }
    weight = fog.scatter * oneMinusT;
    return true;
}

// The same along a camera ray whose fog begins `fog.start` along it (step 87): the scatter
// point is drawn from [start, tMax], the stretch that has fog, and `tScatter` counts from the
// ray's origin as before.
static bool sampleCameraFogDistance(float3 origin, float3 direction, float tMax,
                                    constant FogUniforms& fog, float u,
                                    thread float& tScatter, thread float& weight)
{
    if (fog.start <= 0.0) return sampleFogDistance(origin, direction, tMax, fog, u, tScatter, weight);
    if (tMax <= fog.start) return false;
    if (!sampleFogDistance(origin + fog.start * direction, direction, tMax - fog.start, fog, u,
                           tScatter, weight)) {
        return false;
    }
    tScatter += fog.start;
    return true;
}

#endif
