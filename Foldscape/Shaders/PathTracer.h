// The path tracer: how much light reaches the camera along one ray, found by following the
// ray from surface to surface. A port of radiance() in reference/shadertoy/kifs_pt_bufferA.glsl.
//
// Like the marcher, it knows nothing about the formula: it only calls distanceEstimate()
// (through march(), surfaceGradient() and onSurface()) and colourSources() (for colour), both through Placement.h.

#ifndef PathTracer_h
#define PathTracer_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
#include "Marcher.h"
#include "Random.h"
#include "Guides.h"
#include "Ground.h"
#include "Fog.h"
#include "Gloss.h"
using namespace metal;

// The sky seen in a direction: a fade from the horizon colour to the zenith colour, halfway
// at the horizon, all horizon colour from about 56° below it, all zenith from about 56° above.
// Camera rays (`cameraRay == true`, including camera-ray fog) use `backgroundHorizon` /
// `backgroundZenith` instead when `separateBackground` is on, and also see a halo around the sun
// (its size and strength are settings since step 25a). Bounce rays (`cameraRay == false`) always
// see the illumination sky and never see the halo: they get the sun's light through next event
// estimation, and seeing it again in the sky would count it twice.
static float3 sky(float3 direction, constant LightingUniforms& lighting, bool cameraRay)
{
    float3 horizon = (cameraRay && lighting.separateBackground != 0u) ? lighting.backgroundHorizon : lighting.skyHorizon;
    float3 zenith = (cameraRay && lighting.separateBackground != 0u) ? lighting.backgroundZenith : lighting.skyZenith;
    float3 colour = mix(horizon, zenith, saturate(direction.y * 0.6 + 0.5));
    if (cameraRay && lighting.haloStrength > 0.0) {
        colour += lighting.sunLight * lighting.haloStrength
                * pow(max(dot(direction, lighting.sunDirection), 0.0), lighting.haloPower);
    }
    return colour;
}

// A direction in the hemisphere around n, distributed in proportion to cos θ (Malley's method:
// concentric disc lifted onto the hemisphere). Preserves 2D Owen-Sobol stratification cleanly
// across bounces without pinching at the normal.
static float3 cosineDirection(float3 n, float2 sample)
{
    float3 u, v;
    perpendiculars(n, u, v);
    float2 d = concentricDisc(sample);
    float z = sqrt(max(1.0 - dot(d, d), 0.0));
    return d.x * u + d.y * v + z * n;
}

// A direction picked uniformly within a far light's disc (a cone of cos radius `cosRadius`
// around its centre `w`), so shadows get soft edges as wide as the light looks from the surface.
// On a sphere the cap within angle θmax has uniform cos θ between cos θmax and 1.
static float3 towardsLight(float3 w, float cosRadius, float2 r)
{
    float3 u, v;
    perpendiculars(w, u, v);
    float cosTheta = 1.0 - r.x * (1.0 - cosRadius);
    float sinTheta = sqrt(max(1.0 - cosTheta * cosTheta, 0.0));
    float angle = 2.0 * M_PI_F * r.y;
    return normalize(sinTheta * (cos(angle) * u + sin(angle) * v) + cosTheta * w);
}

// Relative brightness, for keeping the trap banding under the palette colour (Rec. 709 weights).
static float luminance(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

// Banding with the fold colours over it (steps 6–7, Model/Material):
//   1. trap banding: dark to light with the orbit trap (the reference's sandstone albedo())
//   2. palette: the colours the formula's weights pick, laid over by foldAmount. Scaled by the
//      banding's brightness relative to its middle, so the terraces still read through.
// With per-colour finishes (step 33b) `finish` (roughness, metal) is laid over the same way: the
// banding's is the whole surface's, the palette colour's its own. Untouched otherwise.
static float3 foldColour(thread const ColourSources& sources, constant MaterialUniforms& material,
                         thread float2& finish, thread float3& emission)
{
    float3 colour = mix(material.dark, material.light, sources.trap);

    float3 paletteColour = 0.0;
    float total = 0.0;
    for (uint j = 0; j < MaxPaletteColours; j++) {
        paletteColour += sources.weights[j] * material.palette[j];
        total += sources.weights[j];
    }
    if (total > 0.0) {
        float middle = luminance(mix(material.dark, material.light, 0.5));
        float shade = middle > 1e-4 ? luminance(colour) / middle : 1.0;
        colour = mix(colour, saturate(paletteColour * shade), material.foldAmount);
    }
    if (material.finishPerColour != 0 && total > 0.0) {
        float2 paletteFinish = 0.0;
        for (uint j = 0; j < MaxPaletteColours; j++) paletteFinish += sources.weights[j] * material.paletteFinish[j];
        finish = mix(finish, paletteFinish / total, material.foldAmount);
    }
    if (material.hasEmission != 0 && total > 0.0) {
        float3 paletteEmit = 0.0;
        for (uint j = 0; j < MaxPaletteColours; j++) {
            paletteEmit += sources.weights[j] * material.palette[j] * material.paletteEmission[j];
        }
        emission = (paletteEmit / total) * material.foldAmount;
    }
    return colour;
}

// Back from Oklab (Björn Ottosson, 2020) to linear sRGB. The CPU sends the gradient's colours
// already in Oklab (MaterialUniforms+Material.swift), so blends there keep their brightness and
// saturation; Model/Oklab.swift has both directions.
static float3 linearFromOklab(float3 c)
{
    float l = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z;
    float m = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z;
    float s = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z;
    l = l * l * l; m = m * m * m; s = s * s * s;
    return float3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                 -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                 -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}

// The gradient (step 13b): a looping ramp through the gradient's colours, laid along the
// formula's orbit value so the bands follow the form. u = orbit · repeat + offset; each whole
// unit of u runs colour 1 → 2 → … → last → back to 1, so repeats join without a seam, and each
// step eases in and out (smoothstep). Model/GradientRamp.swift is the same on the CPU.
// With per-colour finishes (step 33b) `finish` is eased between the same two stops.
// Samples the gradient ramp at scalar `driver`: in Wrap mode (`gradientClamp == 0`), loops
// seamlessly via `u = driver · repeat + offset`; in Clamp mode (`gradientClamp != 0`), remaps
// `[gradientMin, gradientMax]` to 0…1 across the stops without looping back to stop 0.
// Model/GradientRamp.swift is the same colour ramp on the CPU.
static float3 gradientSample(float driver, constant MaterialUniforms& material,
                             thread float2& finish, thread float3& emission)
{
    const int count = clamp(material.gradientCount, 2, MaxGradientColours);
    int i, j;
    float f;
    if (material.gradientClamp != 0u) {
        const float span = material.gradientMax - material.gradientMin;
        const float w = (abs(span) < 1e-4)
            ? (driver >= material.gradientMin ? 1.0 : 0.0)
            : saturate((driver - material.gradientMin) / span);
        const float x = w * float(count - 1);
        i = min(int(x), count - 2);
        j = i + 1;
        f = smoothstep(0.0, 1.0, saturate(x - float(i)));
    } else {
        const float u = driver * material.gradientRepeat + material.gradientOffset;
        const float x = fract(u) * float(count);
        i = min(int(x), count - 1);
        j = (i + 1) % count;
        f = smoothstep(0.0, 1.0, x - float(i));
    }
    if (material.finishPerColour != 0) finish = mix(material.gradientFinish[i], material.gradientFinish[j], f);
    if (material.hasEmission != 0) {
        const float eI = material.gradientEmission[i];
        const float eJ = material.gradientEmission[j];
        if (eI > 0.0 || eJ > 0.0) {
            const float3 cI = eI > 0.0 ? saturate(linearFromOklab(material.gradient[i])) * eI : float3(0.0);
            const float3 cJ = eJ > 0.0 ? saturate(linearFromOklab(material.gradient[j])) * eJ : float3(0.0);
            emission = mix(cI, cJ, f);
        }
    }
    return saturate(linearFromOklab(mix(material.gradient[i], material.gradient[j], f)));
}

// Evaluates one or two gradient drivers and crossfades smoothly during a Mixer or Timeline blend.
static float3 gradientBlend(float driverA, float driverB, constant MaterialUniforms& material,
                            thread float2& finish, thread float3& emission)
{
    const float t = material.gradientSourceMix;
    if (t <= 0.0) return gradientSample(driverA, material, finish, emission);
    if (t >= 1.0) return gradientSample(driverB, material, finish, emission);
    float2 fA = finish, fB = finish;
    float3 eA = 0.0, eB = 0.0;
    const float3 cA = gradientSample(driverA, material, fA, eA);
    const float3 cB = gradientSample(driverB, material, fB, eB);
    if (material.finishPerColour != 0) finish = mix(fA, fB, t);
    if (material.hasEmission != 0) emission = mix(eA, eB, t);
    return mix(cA, cB, t);
}

// Fast, deterministic 3D lattice value noise in [0, 1] for procedural Strata and Veining drivers.
static float hash31(float3 p)
{
    p = fract(p * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

static float valueNoise3D(float3 p)
{
    const float3 i = floor(p);
    float3 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    const float n000 = hash31(i + float3(0, 0, 0));
    const float n100 = hash31(i + float3(1, 0, 0));
    const float n010 = hash31(i + float3(0, 1, 0));
    const float n110 = hash31(i + float3(1, 1, 0));
    const float n001 = hash31(i + float3(0, 0, 1));
    const float n101 = hash31(i + float3(1, 0, 1));
    const float n011 = hash31(i + float3(0, 1, 1));
    const float n111 = hash31(i + float3(1, 1, 1));
    const float nx00 = mix(n000, n100, f.x);
    const float nx10 = mix(n010, n110, f.x);
    const float nx01 = mix(n001, n101, f.x);
    const float nx11 = mix(n011, n111, f.x);
    const float nxy0 = mix(nx00, nx10, f.y);
    const float nxy1 = mix(nx01, nx11, f.y);
    return mix(nxy0, nxy1, f.z);
}

static float fbm3D(float3 p)
{
    float value = 0.0;
    float amp = 0.5;
    for (int k = 0; k < 4; k++) {
        value += amp * valueNoise3D(p);
        p = p * 2.03 + float3(13.7, 29.1, 47.3);
        amp *= 0.5;
    }
    return value;
}

// Resolution-independent object-space SDF mean curvature via a 4-tap regular tetrahedron
// Laplacian in fractal space (`sum(d(q + h·e_i)) - 4·d(q)`): independent of pixel-width normals
// and residual marching distance, mapping concave crevices → 0, flat faces → 0.5, convex edges → 1.
static float surfaceCurvature(float3 pSurf, constant FractalUniforms& fractal)
{
    const float3 q = toFractalSpace(pSurf, fractal);
    const float h = clamp(unwarpedBoundingRadius(fractal) * 0.015, 0.005, 0.045);
    const float s = h * 0.57735027;
    const float d0 = distanceEstimate(q, fractal);
    const float sum = distanceEstimate(q + float3( s, -s, -s), fractal)
                    + distanceEstimate(q + float3(-s, -s,  s), fractal)
                    + distanceEstimate(q + float3(-s,  s, -s), fractal)
                    + distanceEstimate(q + float3( s,  s,  s), fractal)
                    - 4.0 * d0;
    const float c = sum / h;
    return saturate(0.5 + 0.5 * (c / (abs(c) + 0.55)));
}

static bool driverNeedsFormula(GradientDriver driver)
{
    return driver == GradientDriverOrbit
        || driver == GradientDriverCavity
        || driver == GradientDriverCrease
        || driver == GradientDriverPlaneTrap
        || driver == GradientDriverIteration;
}

static float evaluateDriver(GradientDriver driver, thread const ColourSources& sources,
                            float3 pSurf, float3 normal, float3 viewDir,
                            constant FractalUniforms& fractal)
{
    switch (driver) {
        case GradientDriverOrbit:     return sources.orbit;
        case GradientDriverCavity:    return sources.cavity;
        case GradientDriverCrease:    return sources.crease;
        case GradientDriverCurvature: return surfaceCurvature(pSurf, fractal);
        case GradientDriverRim:       return saturate(1.0 - abs(dot(normal, viewDir)));
        case GradientDriverStrata: {
            const float3 q = toFractalSpace(pSurf, fractal);
            const float rBound = max(unwarpedBoundingRadius(fractal), 0.5);
            const float warp = 0.14 * valueNoise3D(q * 2.5) + 0.05 * valueNoise3D(q * 6.0);
            return (q.y / (2.0 * rBound) + 0.5) + warp;
        }
        case GradientDriverRadial: {
            const float3 q = toFractalSpace(pSurf, fractal);
            return length(q) / max(unwarpedBoundingRadius(fractal), 0.5);
        }
        case GradientDriverPlaneTrap: return sources.planeTrap;
        case GradientDriverIteration: return sources.iteration;
        case GradientDriverVeining: {
            const float3 q = toFractalSpace(pSurf, fractal);
            const float3 w = float3(
                fbm3D(q * 2.5),
                fbm3D(q * 2.5 + float3(5.2, 1.3, 2.8)),
                fbm3D(q * 2.5 + float3(1.7, 9.2, 4.1)));
            return saturate(fbm3D(q * 3.5 + 1.8 * w));
        }
    }
}

// Remaps a scalar structural driver through `[rangeMin, rangeMax]` (clamped, supporting inversion
// when `rangeMax < rangeMin`) onto `[low, high]` for a decoupled material channel (step 64b).
static float sampleMaterialDriver(MaterialDriverUniforms driver, float value)
{
    const float span = driver.rangeMax - driver.rangeMin;
    const float w = (abs(span) < 1e-4)
        ? (value >= driver.rangeMin ? 1.0 : 0.0)
        : saturate((value - driver.rangeMin) / span);
    return mix(driver.low, driver.high, w);
}

// A channel's value with its driver laid over the point's own (per-colour or whole-surface) by the
// driver's `amount`. At 1, always except mid-blend, exactly the driven value.
static inline float overlaidDriver(float own, float driven, float amount)
{
    return amount < 1.0 ? mix(own, driven, amount) : driven;
}

static inline void accumulateDriverNeeds(MaterialDriverUniforms driver,
                                         thread bool& needsFormula, thread bool& needsCrease)
{
    if (driver.enabled == 0u) return;
    needsFormula = needsFormula || driverNeedsFormula(driver.source);
    needsCrease = needsCrease || driver.source == GradientDriverCrease;
}

static inline float evaluateMaterialDriver(MaterialDriverUniforms driver,
                                           bool hasCachedA, GradientDriver sourceA, float cachedA,
                                           thread const ColourSources& sources, float3 pSurf,
                                           float3 normal, float3 viewDir, constant FractalUniforms& fractal)
{
    const float value = (hasCachedA && driver.source == sourceA)
        ? cachedA
        : evaluateDriver(driver.source, sources, pSurf, normal, viewDir, fractal);
    return sampleMaterialDriver(driver, value);
}

// The surface's reflectance, 0…1 per channel: the fold colours or the gradient (crossfaded by
// gradientAmount, which is only between 0 and 1 during a blend), then the top colour on surfaces
// facing up, fading in between slopeStart and slopeFull, then any decoupled material drivers and
// Cut Face override (step 64b).
// `finish` comes in as the whole surface's (roughness, metal); `coatAmount` as `material.coat`.
// `emission` goes out as this point's emitted radiance (0 when non-emissive).
static float3 surfaceColour(float3 p, float3 normal, float3 viewDir, float tolerance,
                            constant FractalUniforms& fractal, constant MaterialUniforms& material,
                            thread float2& finish, thread float& coatAmount, thread float3& emission)
{
    const float amount = material.gradientAmount;
    const float2 surfaceFinish = finish;
    const bool hasDrivers = material.hasMaterialDrivers != 0u;
    emission = 0.0;
    float3 colour = amount < 1.0 ? foldColour(placedColourSources(p, fractal, material.foldFalloff, material.foldBlend, false), material, finish, emission) : 0.0;
    float3 pSurf = p;
    ColourSources sources = {};
    float cachedDriverA = 0.0;
    bool hasCachedDriverA = false;
    if (amount > 0.0 || hasDrivers) {
        // The gradient and material drivers, unlike the fold colour, need the point on the surface
        // itself (onSurface()). Measured from the plain hit point they followed the pixel size:
        // small renders came out in different colours from large ones.
        pSurf = onSurface(p, normal, fractal);
        const bool hasMix = amount > 0.0 && material.gradientSourceMix > 0.0 && material.gradientSourceB != material.gradientSourceA;
        bool needsFormula = (amount > 0.0 && (driverNeedsFormula(material.gradientSourceA)
                                              || (hasMix && driverNeedsFormula(material.gradientSourceB))));
        bool needsCrease = (amount > 0.0 && (material.gradientSourceA == GradientDriverCrease
                                             || (hasMix && material.gradientSourceB == GradientDriverCrease)));
        if (hasDrivers) {
            accumulateDriverNeeds(material.roughnessDriver, needsFormula, needsCrease);
            accumulateDriverNeeds(material.metalDriver, needsFormula, needsCrease);
            accumulateDriverNeeds(material.coatDriver, needsFormula, needsCrease);
            accumulateDriverNeeds(material.emissionDriver, needsFormula, needsCrease);
        }
        if (needsFormula) {
            sources = placedColourSources(pSurf, fractal, material.foldFalloff, material.foldBlend, needsCrease);
        }
        if (amount > 0.0) {
            const float driverA = evaluateDriver(material.gradientSourceA, sources, pSurf, normal, viewDir, fractal);
            cachedDriverA = driverA;
            hasCachedDriverA = true;
            const float driverB = hasMix
                ? evaluateDriver(material.gradientSourceB, sources, pSurf, normal, viewDir, fractal)
                : driverA;
            float2 foldFinish = finish, gradientFinish = surfaceFinish;
            float3 foldEmit = emission, gradientEmit = 0.0;
            colour = mix(colour, gradientBlend(driverA, driverB, material, gradientFinish, gradientEmit), amount);
            if (material.finishPerColour != 0) finish = mix(foldFinish, gradientFinish, amount);
            if (material.hasEmission != 0) emission = mix(foldEmit, gradientEmit, amount);
        }
    }

    float slope = smoothstep(material.slopeStart, material.slopeFull, normal.y);
    if (material.finishPerColour != 0) finish = mix(finish, material.topFinish, material.slopeAmount * slope);
    if (material.hasEmission != 0) emission = mix(emission, float3(0.0), material.slopeAmount * slope);
    colour = mix(colour, material.top, material.slopeAmount * slope);

    if (hasDrivers) {
        if (material.roughnessDriver.enabled != 0u) {
            const float driven = saturate(evaluateMaterialDriver(material.roughnessDriver, hasCachedDriverA,
                                                                 material.gradientSourceA, cachedDriverA,
                                                                 sources, pSurf, normal, viewDir, fractal));
            finish.x = overlaidDriver(finish.x, driven, material.roughnessDriver.amount);
        }
        if (material.metalDriver.enabled != 0u) {
            const float driven = saturate(evaluateMaterialDriver(material.metalDriver, hasCachedDriverA,
                                                                 material.gradientSourceA, cachedDriverA,
                                                                 sources, pSurf, normal, viewDir, fractal));
            finish.y = overlaidDriver(finish.y, driven, material.metalDriver.amount);
        }
        if (material.coatDriver.enabled != 0u) {
            const float driven = saturate(evaluateMaterialDriver(material.coatDriver, hasCachedDriverA,
                                                                 material.gradientSourceA, cachedDriverA,
                                                                 sources, pSurf, normal, viewDir, fractal));
            coatAmount = overlaidDriver(coatAmount, driven, material.coatDriver.amount);
        }
        if (material.emissionDriver.enabled != 0u && material.hasEmission != 0) {
            const float strength = max(evaluateMaterialDriver(material.emissionDriver, hasCachedDriverA,
                                                              material.gradientSourceA, cachedDriverA,
                                                              sources, pSurf, normal, viewDir, fractal), 0.0);
            if (strength > 0.0) emission += material.emissionDriverColour * (strength * material.emissionDriver.amount);
        }
    }

    if (material.cutFaceEnabled != 0u && material.cutFaceAmount > 0.0
        && placedIsCutoutFace(p, fractal, tolerance)) {
        const float w = saturate(material.cutFaceAmount);
        const float3 cutAlbedo = mix(colour, material.cutFaceColour, material.cutFaceColourAmount);
        colour = mix(colour, cutAlbedo, w);
        finish = mix(finish, float2(material.cutFaceRoughness, material.cutFaceMetal), w);
        coatAmount = mix(coatAmount, material.cutFaceCoat, w);
        if (material.hasEmission != 0) {
            const float3 cutEmit = cutAlbedo * material.cutFaceEmission;
            emission = mix(emission, cutEmit, w);
        }
    }
    return colour;
}

// A shadow ray: does anything (the ground, or the shape before it leaves the bounding ball)
// block the way from `origin` to the sky? Hard-edged, but each sample aims at a different
// point on the sun, so the average is soft.
static bool reachesSky(Ray ray, constant FractalUniforms& fractal, constant GroundUniforms& ground,
                       float tolerance, thread RandomStream& random)
{
    if (groundBlocks(ray.origin, ray.direction, noGround, ground, random)) return false;
    return march(ray, fractal, 0.0, tolerance, maxBounceSteps).end == MarchEnd::leftBounds;
}

// Unified shadow-ray march for both far lights (`shadowDistance >= noGround`) and point/bulb
// headlights (`shadowDistance < noGround`), keeping a single inlined `march()` call so a SIMD
// group sampling different lights in parallel never serializes two separate march loops.
static bool shadowUnoccluded(float3 origin, float3 towards, float shadowDistance,
                             constant FractalUniforms& fractal, constant GroundUniforms& ground,
                             float tolerance, thread RandomStream& random)
{
    if (groundBlocks(origin, towards, shadowDistance, ground, random)) return false;
    bool isPoint = shadowDistance < noGround;
    March marched = march(Ray{origin, towards}, fractal, 0.0, tolerance, maxBounceSteps,
                          0.0, 0.0, isPoint ? shadowDistance : 1e30);
    if (marched.end == MarchEnd::leftBounds) return true;
    if (!isPoint || marched.end == MarchEnd::startedInside) return false;
    return marched.t >= shadowDistance;
}

// Conservative unshadowed local weight for a directional light at hit point normal `normal`.
// Returns 0 only when the entire angular disc lies strictly behind the tangent plane (zero
// possible contribution), guaranteeing unbiased culling.
static float directionalLightWeight(float3 lightColour, float3 dir, float cosRadius, float3 normal)
{
    float power = max3(lightColour.x, lightColour.y, lightColour.z);
    if (power <= 0.0) return 0.0;
    float sinRadius = sqrt(max(1.0 - cosRadius * cosRadius, 0.0));
    float ndl = dot(normal, dir);
    if (ndl <= -sinRadius - 1e-4) return 0.0;
    float cosEst = clamp(ndl + 0.5 * sinRadius, 0.05, 1.0);
    return power * cosEst;
}

// Conservative unshadowed local weight for an extra light (directional or headlight) at surface
// point `p` / shadow-ray start `origin`. Returns 0 only when no point on the light can contribute.
static float extraLightWeight(constant ExtraLightUniforms& extra, float3 p, float3 origin, float3 normal)
{
    if (extra.kind == LightKindDirectional) {
        return directionalLightWeight(extra.light, extra.direction, extra.cosRadius, normal);
    }
    float power = max3(extra.light.x, extra.light.y, extra.light.z);
    if (power <= 0.0) return 0.0;
    float3 offset = extra.direction - origin;
    float ndo = dot(normal, offset);
    if (extra.bulbRadius <= 0.0) {
        if (ndo <= 0.0) return 0.0;
    } else if (ndo <= -extra.bulbRadius - 1e-4) {
        return 0.0;
    }
    float3 fromSurface = extra.direction - p;
    float distSurface2 = dot(fromSurface, fromSurface);
    float beam = saturate((dot(-fromSurface, extra.axis) / max(sqrt(distSurface2), 1e-20) - extra.beamCosOuter)
                          / max(extra.beamCosInner - extra.beamCosOuter, 1e-5));
    beam = beam * beam * (3.0 - 2.0 * beam);
    if (extra.bulbRadius <= 0.0 && beam <= 0.0) return 0.0;
    float reference2 = extra.referenceDistance * extra.referenceDistance;
    float nearness = reference2 / max(distSurface2, 0.01 * reference2);
    if (extra.falloff != 1.0) nearness = pow(nearness, extra.falloff);
    if (extra.bulbRadius <= 0.0) {
        float facing = ndo / max(length(offset), 1e-20);
        return power * facing * beam * nearness;
    }
    float dist = max(length(offset), 1e-4);
    float cosEst = clamp((ndo + 0.5 * extra.bulbRadius) / dist, 0.05, 1.0);
    // Keep a small floor on beam estimate for finite bulbs so a bulb straddling the cone edge is never culled.
    return power * cosEst * max(beam, 0.05) * nearness;
}

// Evaluates one direct light (slot 0 = sun, slots 1..lightCount = extra lights) using the unified
// shadow march, scaled by `invPdf` for unbiased stochastic selection.
static float3 evaluateLight(uint slot, constant LightingUniforms& lighting, float3 p, float3 origin, float3 normal,
                            constant FractalUniforms& fractal, float tolerance, float2 lightSample,
                            thread RandomStream& random, bool coated, bool glossy, float3 albedo,
                            Gloss gloss, Gloss coat, float through, float invPdf)
{
    float3 towards;
    float3 arriving;
    float shadowDistance = noGround;
    if (slot == 0u) {
        towards = towardsLight(lighting.sunDirection, lighting.sunCosRadius, lightSample);
        float facing = dot(normal, towards);
        if (facing <= 0.0) return 0.0;
        arriving = lighting.sunLight * (facing * invPdf);
    } else {
        constant ExtraLightUniforms& extra = lighting.lights[slot - 1u];
        if (extra.kind == LightKindDirectional) {
            towards = towardsLight(extra.direction, extra.cosRadius, lightSample);
            float facing = dot(normal, towards);
            if (facing <= 0.0) return 0.0;
            arriving = extra.light * (facing * invPdf);
        } else {
            float3 position = extra.direction;
            if (extra.bulbRadius > 0.0) {
                float z = 1.0 - 2.0 * lightSample.x, s = sqrt(max(1.0 - z * z, 0.0)), angle = 2.0 * M_PI_F * lightSample.y;
                position += extra.bulbRadius * float3(s * cos(angle), s * sin(angle), z);
            }
            float3 offset = position - origin;
            float distance = length(offset);
            towards = offset / max(distance, 1e-20);
            float facing = dot(normal, towards);
            if (facing <= 0.0) return 0.0;
            float3 fromSurface = position - p;
            float beam = saturate((dot(-fromSurface, extra.axis) / max(length(fromSurface), 1e-20) - extra.beamCosOuter)
                                  / max(extra.beamCosInner - extra.beamCosOuter, 1e-5));
            beam = beam * beam * (3.0 - 2.0 * beam);
            if (beam <= 0.0) return 0.0;
            float reference2 = extra.referenceDistance * extra.referenceDistance;
            float nearness = reference2 / max(dot(fromSurface, fromSurface), 0.01 * reference2);
            if (extra.falloff != 1.0) nearness = pow(nearness, extra.falloff);
            shadowDistance = distance;
            arriving = extra.light * (facing * beam * nearness * invPdf);
        }
    }
    if (!shadowUnoccluded(origin, towards, shadowDistance, fractal, lighting.ground, tolerance, random)) return 0.0;
    if (coated) {
        float3 below = glossy ? reflected(gloss, towards) : albedo;
        return (reflected(coat, towards) + through * below) * arriving;
    }
    if (glossy) return reflected(gloss, towards) * arriving;
    return albedo * arriving;
}

// The light arriving at the camera along `ray`, whose first march (`marched`) the kernel has
// already done. At each surface the path meets:
//   1. Next event estimation: aim a shadow ray at a random point on the sun and, if nothing
//      blocks it, add the sun's light, by Lambert's cosine law. Without this, rays would
//      almost never hit a small sun by chance and the image would stay speckled.
//   2. Bounce in a random cosine-weighted direction. The matte surface's reflection (albedo/π)
//      and that direction's probability (cos θ/π) cancel the cos θ and π, so the light the
//      path carries is simply multiplied by the albedo (`throughput`).
// A surface with a shine (step 30a, Gloss.h) does both its own way: the light it adds includes
// the highlight, and the bounce is off a mirror facet or out of the matte layer; the ground can
// have one too (step 30b). A matte surface and a matte ground keep the lines they had, so their
// pictures keep every bit.
// A path ends when it escapes to the sky or after `lighting.bounces` surfaces (mirror bounces
// off the ground not counted). Every path is an unbiased estimate of the light (for that many
// bounces); averaging many gives the picture.
// `firstHit` reports the first surface (or the sky) for the denoiser's guide images.
static inline float3 radiance(Ray ray, March marched, constant FractalUniforms& fractal,
                       constant LightingUniforms& lighting, constant MaterialUniforms& material,
                       float pixelAngle, thread RandomStream& random, thread FirstHit& firstHit,
                       bool firstHitOnly = false)
{
    firstHit = FirstHit{false, ray.origin, -ray.direction, insideColour, 0.0, 1.0, 0.0};
    float3 light = 0.0;
    float3 throughput = 1.0;  // the share of light leaving the current surface that reaches the camera
    float tolerance = 0.0;    // the camera ray's hit width (updated by optical distance after a shiny ground)
    float pathDistance = 0.0; // optical distance travelled before leaving a shiny ground hit
    bool fromShinyGround = false;  // bounce leaving a shiny ground marches with the pixel cone
    // How blurred the path is so far, as a facet spread α: 0 from the camera, 1 once it has
    // made a matte bounce, otherwise the largest spread of its mirror bounces (their α, widened
    // by Glitter smoothing where the surface bends within the pixel). Lights' highlights met
    // later are at least that wide (Gloss.h, highlightAlphaAfterMatte), and rough/diffuse bounce
    // rays widen their march cone proportionally to `blur` (keeping sharp mirror bounces sharp).
    float blur = 0.0;
    uint bounces = min(lighting.bounces, uint(MaxBounces));
    uint pathDepth = 0u;  // non-mirror-ground bounces completed (for Russian Roulette)
    for (uint bounce = 0; bounce < bounces; bounce++) {
        if (bounce > 0) {
            float bounceCone = fromShinyGround ? pixelAngle : max(pixelAngle, 0.012 * blur);
            float bounceMaxCone = fromShinyGround ? 1e30 : 4.0 * tolerance;
            marched = march(ray, fractal, bounceCone, tolerance, maxBounceSteps,
                            0.0, 0.0, 1e30, 0.0, bounceMaxCone);
        }
        if (marched.end == MarchEnd::startedInside) {
            // Tone mapped with the rest of the picture, so a little brighter than in the debug views.
            if (bounce == 0) return insideColour;
            break;  // a bounce ray started in a crack: no light found on this path
        }
        // The ground (step 24), if it is nearer than the shape.
        float tShape = marched.end == MarchEnd::leftBounds ? noGround : marched.t;
        float tGround = groundDistance(ray.origin, ray.direction, lighting.ground, random);
        bool onGround = tGround < tShape;
        if (!onGround && marched.end == MarchEnd::leftBounds) {
            float3 skyLight = sky(ray.direction, lighting, bounce == 0);
            if (bounce == 0) firstHit.albedo = skyLight;
            light += throughput * skyLight;
            break;
        }

        float t = onGround ? tGround : marched.t;
        float3 p = ray.origin + t * ray.direction;
        if (bounce == 0) tolerance = normalOffset(t, p, pixelAngle);
        else if (fromShinyGround && !onGround) tolerance = normalOffset(pathDistance + t, p, pixelAngle);
        float3 normal = groundNormal;
        float precomputedBend = 0.0;
        if (!onGround) {
            float3 gradient = surfaceGradient(p, fractal, tolerance);
            normal = normalFromGradient(gradient);
            if (!firstHitOnly && material.glitterSpread > 0.0) {
                precomputedBend = bendFromGradient(p, gradient, tolerance);
            }
        }
        float2 finish = float2(material.roughness, material.metal);
        float coatAmount = material.coat;
        float3 emission = 0.0;
        float3 albedo = onGround ? lighting.ground.colour : surfaceColour(p, normal, -ray.direction, tolerance, fractal, material, finish, coatAmount, emission);
        // The shine (Gloss.h): the fractal's own, or the ground's (step 30b).
        bool glossy = onGround ? lighting.ground.mode == GroundModeShiny : hasGloss(material);
        float roughness = onGround ? lighting.ground.roughness : material.roughness;
        float metal = onGround ? lighting.ground.metal : material.metal;
        // Per-colour finishes, material drivers, or Cut Face override: use this point's own finish.
        if (!onGround && (material.finishPerColour != 0 || material.hasMaterialDrivers != 0u || material.cutFaceEnabled != 0u)) {
            roughness = finish.x;
            metal = finish.y;
            glossy = roughness < 1.0 || metal > 0.0;
        }
        // Ripples (step 30c) tilt the way the ground faces; the plane itself stays flat. A flat
        // ground skips this, so its pictures keep every bit.
        bool rippled = onGround && hasRipples(lighting.ground);
        if (rippled) {
            // The pixel's width here: the camera ray's own, or wider after a bounce.
            float width = bounce == 0 ? tolerance : tolerance + pixelAngle * t;
            float roughening;
            normal = rippledNormal(p, ray.direction, width, lighting.ground, roughening);
            // Not past where a non-metal's shine starts to fade out (Gloss.h): that fade is
            // for the Roughness slider's last stretch, and rough water still reflects.
            if (glossy) roughness = max(roughness, min(roughened(roughness, roughening), shineFadeStart));
        }
        // A clear coat (step 32, Gloss.h), on the fractal only. Without one nothing here runs,
        // so those pictures keep every bit.
        bool coated = !onGround && coatAmount > 0.0;
        if (coated) albedo = underCoat(albedo, roughness, metal, coatAmount);
        if (bounce == 0) {
            firstHit = FirstHit{true, p, normal, albedo, glossy ? 1.0 : 0.0, glossy ? roughness : 1.0,
                                glossy ? metal : 0.0};
            if (coated) {
                // The denoiser is told of the coat's shine where it is the sharper one. A dull
                // coat is written no rougher than where a bare non-metal's shine starts to fade
                // (Render.metal, writeGuides()): a coat doesn't fade, and would be written as none.
                firstHit.gloss = max(firstHit.gloss, coatAmount);
                float coatRoughness = min(material.coatRoughness, shineFadeStart);
                firstHit.roughness = mix(firstHit.roughness, min(firstHit.roughness, coatRoughness), coatAmount);
            }
        }
        // Fog (step 25a) on the camera ray only: what it hides of this surface, and of all the light
        // that comes from it, is the sky in that direction (halo included), so far things melt into
        // the sky. Bounce and shadow rays pass clear: picture fog, not a lit medium (Fog.h).
        if (bounce == 0 && lighting.fog.density > 0.0) {
            float clearance = fogClearance(ray.origin, ray.direction, t, lighting.fog);
            float3 fogColour = sky(ray.direction, lighting, true);
            light += (1.0 - clearance) * fogColour;
            throughput *= clearance;
            firstHit.albedo = mix(fogColour, albedo, clearance);
            // What the fog hides shows as flat fog, whatever the surface behind is made of.
            firstHit.gloss *= clearance;
            firstHit.metal *= clearance;
            firstHit.roughness = mix(1.0, firstHit.roughness, clearance);
        }
        // DebugViewAlbedo and DebugViewMotion only read `firstHit`: skip emission, shadow rays,
        // glossy shading, and further bounces without duplicating the bounce-0 hit logic.
        if (firstHitOnly) return 0.0;
        // Emissive surfaces (step 50): added after camera-ray fog (so mist hides distant glow)
        // and on every bounce, so glowing crevices cast real bounce light and reflections onto
        // surrounding surfaces. Skipped completely when hasEmission == 0.
        if (material.hasEmission != 0 && lighting.emissiveMultiplier > 0.0 && any(emission > 0.0)) {
            light += throughput * (emission * lighting.emissiveMultiplier);
        }
        // Start the next rays a few tolerances off the surface, so they don't hit it at once.
        // A shiny ground is an exact plane: cap its lift so distant hits don't shift reflections
        // into midair, and widen its reflected march by the pixel cone. Matte paths keep their
        // exact original statements (`state.md`).
        bool shinyGround = onGround && glossy;
        float3 origin;
        if (shinyGround) {
            origin = p + max(1e-5 * (1.0 + length(p)), min(4.0 * tolerance, 1e-3 * (1.0 + length(p)))) * normal;
            pathDistance += t;
        } else {
            origin = p + 4.0 * tolerance * normal;
        }
        fromShinyGround = shinyGround;
        Gloss gloss, coat;
        float spread = 0.0, coatSpread = 0.0;
        // Glitter smoothing (step 31c): where the surface bends within the pixel, the pixel
        // sees facets tilted every way, as a rougher surface's are. Counted as that much more
        // spread (added to α², as the ripples too small to see are: Ground.h). Only for
        // lights' highlights and for `blur`; the bounce keeps the surface's own sharpness.
        float widening = 0.0;
        if ((glossy || coated) && !onGround && material.glitterSpread > 0.0) {
            widening = material.glitterSpread * precomputedBend;
        }
        uint dimBase = DimBounceBase + bounce * DimPerBounce;
        if (coated) {
            // The coat first: its facet takes its share, the surface below gets the rest.
            coat = coatAt(normal, -ray.direction, coatAmount, material.coatRoughness,
                          random.sample2D(dimBase + DimCoatFacet));
            coatSpread = coat.alpha;
            if (widening > 0.0) coatSpread = sqrt(min(coat.alpha * coat.alpha + widening, 1.0));
            coat.lightAlpha = max(max(coat.lightAlpha, coatSpread), highlightAlphaAfterMatte * blur);
        }
        if (glossy) {
            gloss = glossAt(normal, -ray.direction, albedo, roughness, metal,
                            random.sample2D(dimBase + DimGlossFacet));
            spread = gloss.alpha;
            if (widening > 0.0) spread = sqrt(min(gloss.alpha * gloss.alpha + widening, 1.0));
            gloss.lightAlpha = max(max(gloss.lightAlpha, spread), highlightAlphaAfterMatte * blur);
        }
        // What the coat's facet let through to the surface below (1 without a coat).
        float through = coated ? 1.0 - coat.mirrored.x : 1.0;

        uint lightCount = min(lighting.lightCount, uint(MaxExtraLights));
        if (lightCount == 0u) {
            // Single-light fast path: keeps compile-time constant tMax in reachesSky() with zero
            // extra registers or light-list overhead for 1-light scenes.
            if (any(lighting.sunLight > 0.0)) {
                float3 sunward = towardsLight(lighting.sunDirection, lighting.sunCosRadius,
                                              random.sample2D(dimBase + DimLightSample0));
                float facing = dot(normal, sunward);
                if (facing > 0.0 && reachesSky(Ray{origin, sunward}, fractal, lighting.ground, tolerance, random)) {
                    if (coated) {
                        float3 below = glossy ? reflected(gloss, sunward) : albedo;
                        light += throughput * (reflected(coat, sunward) + through * below) * lighting.sunLight * facing;
                    }
                    else if (glossy) light += throughput * reflected(gloss, sunward) * lighting.sunLight * facing;
                    else light += throughput * albedo * lighting.sunLight * facing;
                }
            }
        } else if (bounce < 2u) {
            // Primary hit and 1st indirect bounce with multiple lights: evaluate active lights in
            // uniform order so SIMD groups march coherent shadow rays with zero selection noise on
            // direct lighting and 1st-bounce GI.
            uint lightSlot = 0u;
            if (any(lighting.sunLight > 0.0)) {
                light += throughput * evaluateLight(0u, lighting, p, origin, normal, fractal, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0 + lightSlot), random,
                                                    coated, glossy, albedo, gloss, coat, through, 1.0);
                lightSlot += 1u;
            }
            for (uint i = 0u; i < lightCount; i++) {
                if (all(lighting.lights[i].light <= 0.0)) continue;
                light += throughput * evaluateLight(i + 1u, lighting, p, origin, normal, fractal, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0 + lightSlot), random,
                                                    coated, glossy, albedo, gloss, coat, through, 1.0);
                lightSlot += 1u;
            }
        } else {
            // Deeper indirect bounces (bounce >= 2) with multiple lights: cull back-facing and
            // out-of-beam lights locally, then pick one eligible light with a defensive 80/20
            // power-weighted PDF (single unified shadow march, zero SIMD branch split).
            uint slots[1 + MaxExtraLights];
            float weights[1 + MaxExtraLights];
            uint eligible = 0u;
            float totalWeight = 0.0;
            float sunW = directionalLightWeight(lighting.sunLight, lighting.sunDirection, lighting.sunCosRadius, normal);
            if (sunW > 0.0) {
                slots[eligible] = 0u;
                weights[eligible] = sunW;
                totalWeight += sunW;
                eligible += 1u;
            }
            for (uint i = 0u; i < lightCount; i++) {
                float w = extraLightWeight(lighting.lights[i], p, origin, normal);
                if (w > 0.0) {
                    slots[eligible] = i + 1u;
                    weights[eligible] = w;
                    totalWeight += w;
                    eligible += 1u;
                }
            }
            if (eligible == 1u) {
                light += throughput * evaluateLight(slots[0], lighting, p, origin, normal, fractal, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0), random,
                                                    coated, glossy, albedo, gloss, coat, through, 1.0);
            } else if (eligible >= 2u) {
                float u = random.sample1D(dimBase + DimLightPick);
                float uniformShare = 0.2 / float(eligible);
                float invTotal = 0.8 / totalWeight;
                float cumulative = 0.0;
                uint picked = 0u;
                float pickedPdf = 1.0;
                for (uint k = 0u; k < eligible; k++) {
                    float pdf = weights[k] * invTotal + uniformShare;
                    cumulative += pdf;
                    if (u < cumulative || k + 1u == eligible) {
                        picked = k;
                        pickedPdf = pdf;
                        break;
                    }
                }
                light += throughput * evaluateLight(slots[picked], lighting, p, origin, normal, fractal, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0), random,
                                                    coated, glossy, albedo, gloss, coat, through, 1.0 / pickedPdf);
            }
        }

        // Off the coat's facet, as often as its share of the light: the path's light is then
        // carried on whole, and whole to the surface below otherwise (the two chances are the
        // two shares, so neither needs a weight).
        bool countedBounce = true;
        float lobeChoice = (coated || glossy) ? random.sample1D(dimBase + DimLobeChoice) : 0.0;
        if (coated && lobeChoice < coat.mirrored.x) {
            blur = max(blur, coatSpread);
            ray = Ray{origin, coat.mirrorDirection};
        } else if (glossy) {
            // Rescale the conditional 1D choice to [0, 1) when the coat branch was not taken so
            // coated glossy bounces stay stratified on a single 1D Sobol dimension.
            float glossChoice = coated ? min(max((lobeChoice - coat.mirrored.x) / max(1.0 - coat.mirrored.x, 1e-6), 0.0), 0.99999994f) : lobeChoice;
            float3 carried;
            bool offMirror;
            float3 direction = glossBounce(gloss, cosineDirection(normal, random.sample2D(dimBase + DimDiffuseDir)),
                                           glossChoice, carried, offMirror);
            if (all(carried <= 0.0)) break;
            throughput *= carried;
            // A mirror bounce off the ground doesn't use up one of the path's bounces (step 30b):
            // what shows in the ground then gets as many bounces of light as the same thing seen
            // directly. Counted, the reflection got one bounce of light fewer than the shape
            // beside it and looked too dark. The ray leaves upwards, so the next hit is the shape or the
            // sky, never the ground again: a path grows by at most as many rays as it had.
            if (onGround && offMirror && bounces < 2 * MaxBounces) {
                bounces += 1;
                countedBounce = false;
            }
            blur = offMirror ? max(blur, spread) : 1.0;
            ray = Ray{origin, direction};
        } else {
            throughput *= albedo;
            blur = 1.0;
            ray = Ray{origin, cosineDirection(normal, random.sample2D(dimBase + DimDiffuseDir))};
        }
        if (countedBounce) pathDepth += 1u;
        // Unbiased Russian Roulette: retire dim deep paths while dividing survivors by their
        // survival probability `p = clamp(max3(throughput), 0.05, 1.0)`. White paths have p = 1
        // and never terminate or scale, so FurnaceTests stay exact.
        if (bounce + 1u < bounces && pathDepth >= 3u) {
            float maxThroughput = max3(throughput.x, throughput.y, throughput.z);
            if (maxThroughput <= 0.0) break;
            if (maxThroughput < 1.0) {
                float survive = max(maxThroughput, 0.05);
                if (random.sample1D(dimBase + DimRoulette) >= survive) break;
                throughput /= survive;
            }
        }
        // Off a tilted ripple a ray can leave downwards, into the flat plane. On real water it
        // would meet the next wave and be sent up again: turn it up here, with no light lost
        // or gained. (Left alone it would meet the ground again at once.)
        if (rippled && ray.direction.y < 0.0) ray.direction.y = -ray.direction.y;
    }
    return light;
}

#endif
