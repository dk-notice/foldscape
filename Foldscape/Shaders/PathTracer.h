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

// How far below the horizon (in the direction's y) the sky has fully taken its Below colour
// (step 85): about 6°. Short, so that at amount 1 next to no light comes from underneath; a
// weaker shadow is a lower amount (chosen on sheets against 0.35 and 0.8: owner, 2027-01-01).
#define SkyBelowFade 0.1

// The sky seen in a direction: a fade from the horizon colour to the zenith colour, halfway
// at the horizon, all horizon colour from about 56° below it, all zenith from about 56° above.
// Below the horizon it is then taken towards `skyBelow` by that colour's amount (step 85),
// so less light comes from underneath; at amount 0 those lines don't run.
// Camera rays (`cameraRay == true`, including camera-ray fog) use `backgroundHorizon` /
// `backgroundZenith` instead when `separateBackground` is on, and also see a halo around the sun
// (its size and strength are settings since step 25a). That backdrop can be a pool of light
// (step 85, `backgroundRadial`): the zenith colour at its middle, behind the shape, falling
// off to the horizon colour, half way at `1 / backgroundPool.w` (a Gaussian in the tangent of
// the angle, so it is round and keeps its size anywhere in the picture). Bounce rays
// (`cameraRay == false`) always
// see the illumination sky and never see the halo: they get the sun's light through next event
// estimation, and seeing it again in the sky would count it twice.
static float3 sky(float3 direction, constant LightingUniforms& lighting, bool cameraRay)
{
    bool backdrop = cameraRay && lighting.separateBackground != 0u;
    float3 horizon = backdrop ? lighting.backgroundHorizon : lighting.skyHorizon;
    float3 zenith = backdrop ? lighting.backgroundZenith : lighting.skyZenith;
    float up = saturate(direction.y * 0.6 + 0.5);
    if (backdrop && lighting.backgroundRadial > 0.0) {
        float along = dot(direction, lighting.backgroundPool.xyz);
        float pool = 0.0;
        if (along > 1e-4) {
            float reach = sqrt(max(1.0 - along * along, 0.0)) / along * lighting.backgroundPool.w;
            pool = exp2(-min(reach * reach, 60.0));
        }
        up = mix(up, pool, lighting.backgroundRadial);
    }
    float3 colour = mix(horizon, zenith, up);
    if (!backdrop && lighting.skyBelow.w > 0.0 && direction.y < 0.0) {
        colour = mix(colour, lighting.skyBelow.xyz,
                     lighting.skyBelow.w * smoothstep(0.0, SkyBelowFade, -direction.y));
    }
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

// Shapes normalized segment progress `t` (0…1) by segment `midpoint` (0.05…0.95) and transition
// `curve` (Smooth, Linear, or Step). Matches `GradientRamp.shape(_:midpoint:curve:)` on the CPU.
static float shapeGradientFactor(float t, float midpoint, GradientCurve curve)
{
    const float clampedT = saturate(t);
    const float m = clamp(midpoint, 0.05, 0.95);
    if (curve == GradientCurveStep) {
        return clampedT < m ? 0.0 : 1.0;
    }
    float b;
    if (clampedT <= 0.0) {
        b = 0.0;
    } else if (clampedT >= 1.0) {
        b = 1.0;
    } else if (abs(m - 0.5) < 1e-5) {
        b = clampedT;
    } else {
        b = pow(clampedT, log(0.5) / log(m));
    }
    if (curve == GradientCurveLinear) {
        return b;
    }
    return b * b * (3.0 - 2.0 * b);
}

// Samples the gradient ramp at scalar `driver`: in Wrap mode (`gradientClamp == 0`), loops
// seamlessly via `u = driver · repeat + offset`; in Clamp mode (`gradientClamp != 0`), remaps
// `[gradientMin, gradientMax]` to 0…1 across the stops without looping back to stop 0.
// When `gradientIsUniform != 0`, runs the exact original evenly spaced smoothstep path so existing
// scenes and presets stay bit-identical. Model/GradientRamp.swift is the same ramp on the CPU.
static float3 gradientSample(float driver, constant MaterialUniforms& material,
                             thread float3& emission)
{
    const int count = clamp(material.gradientCount, 2, MaxGradientColours);
    int i, j;
    float f;
    if (material.gradientIsUniform != 0u) {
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
    } else if (material.gradientClamp != 0u) {
        const float span = material.gradientMax - material.gradientMin;
        const float w = (abs(span) < 1e-4)
            ? (driver >= material.gradientMin ? 1.0 : 0.0)
            : saturate((driver - material.gradientMin) / span);
        const float firstPos = material.gradientPosition[0];
        const float lastPos = material.gradientPosition[count - 1];
        if (w <= firstPos) {
            i = 0; j = 0; f = 0.0;
        } else if (w >= lastPos) {
            i = count - 1; j = count - 1; f = 0.0;
        } else {
            int k = 0;
            for (int idx = 0; idx < count - 1; idx++) {
                if (material.gradientPosition[idx] <= w) k = idx;
            }
            i = k;
            j = k + 1;
            const float segSpan = material.gradientPosition[j] - material.gradientPosition[i];
            const float t = segSpan > 1e-6 ? saturate((w - material.gradientPosition[i]) / segSpan) : 1.0;
            f = shapeGradientFactor(t, material.gradientMidpoint[i], material.gradientCurve);
        }
    } else {
        const float u = fract(driver * material.gradientRepeat + material.gradientOffset);
        const float firstPos = material.gradientPosition[0];
        const float lastPos = material.gradientPosition[count - 1];
        if (u < firstPos || u >= lastPos) {
            i = count - 1;
            j = 0;
            const float segSpan = (firstPos + 1.0) - lastPos;
            const float offset = u < firstPos ? (u + 1.0 - lastPos) : (u - lastPos);
            const float t = segSpan > 1e-6 ? saturate(offset / segSpan) : 0.0;
            f = shapeGradientFactor(t, material.gradientMidpoint[count - 1], material.gradientCurve);
        } else {
            int k = 0;
            for (int idx = 0; idx < count - 1; idx++) {
                if (material.gradientPosition[idx] <= u) k = idx;
            }
            i = k;
            j = k + 1;
            const float segSpan = material.gradientPosition[j] - material.gradientPosition[i];
            const float t = segSpan > 1e-6 ? saturate((u - material.gradientPosition[i]) / segSpan) : 1.0;
            f = shapeGradientFactor(t, material.gradientMidpoint[i], material.gradientCurve);
        }
    }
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
                            thread float3& emission)
{
    const float t = material.gradientSourceMix;
    if (t <= 0.0) return gradientSample(driverA, material, emission);
    if (t >= 1.0) return gradientSample(driverB, material, emission);
    float3 eA = 0.0, eB = 0.0;
    const float3 cA = gradientSample(driverA, material, eA);
    const float3 cB = gradientSample(driverB, material, eB);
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

// Analytic 3D lattice value noise returning (value, d/dx, d/dy, d/dz) for micro-surface bump (step 66b).
static float4 valueNoise3DGrad(float3 p)
{
    const float3 i = floor(p);
    const float3 f = p - i;
    const float3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    const float3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
    const float a = hash31(i + float3(0, 0, 0));
    const float b = hash31(i + float3(1, 0, 0));
    const float c = hash31(i + float3(0, 1, 0));
    const float d = hash31(i + float3(1, 1, 0));
    const float e = hash31(i + float3(0, 0, 1));
    const float g = hash31(i + float3(1, 0, 1));
    const float h = hash31(i + float3(0, 1, 1));
    const float k = hash31(i + float3(1, 1, 1));
    const float k0 = a;
    const float k1 = b - a;
    const float k2 = c - a;
    const float k3 = e - a;
    const float k4 = a - b - c + d;
    const float k5 = a - c - e + h;
    const float k6 = a - b - e + g;
    const float k7 = -a + b + c - d + e - g - h + k;
    const float val = k0 + k1 * u.x + k2 * u.y + k3 * u.z
                    + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x
                    + k7 * u.x * u.y * u.z;
    const float3 grad = du * float3(
        k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z,
        k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x,
        k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y);
    return float4(val, grad);
}

// 3D jittered hash in [0.15, 0.85]^3 for smooth cellular coral pores.
static float3 hash33(float3 p)
{
    float3 q = float3(
        hash31(p + float3(0.0, 0.0, 0.0)),
        hash31(p + float3(17.1, 31.7, 11.3)),
        hash31(p + float3(43.3, 7.9, 23.5)));
    return 0.15 + 0.7 * q;
}

// Smooth cellular pit gradient in fractal space (3x3x3 Worley neighborhood): rounded pores like
// travertine, bone, or coral without cell-boundary clipping.
static float3 worleyPoreGrad(float3 p)
{
    const float3 cell = floor(p);
    const float3 local = p - cell;
    float minDist2 = 10.0;
    float3 bestDelta = 0.0;
    for (int z = -1; z <= 1; z++) {
        for (int y = -1; y <= 1; y++) {
            for (int x = -1; x <= 1; x++) {
                float3 offset = float3(float(x), float(y), float(z));
                float3 center = offset + hash33(cell + offset);
                float3 delta = local - center;
                float d2 = dot(delta, delta);
                if (d2 < minDist2) {
                    minDist2 = d2;
                    bestDelta = delta;
                }
            }
        }
    }
    float dist = sqrt(max(minDist2, 1e-6));
    // Smooth crater profile: rises from bottom of pore (dist = 0.12) to rim (dist = 0.52).
    const float r0 = 0.12, r1 = 0.52;
    if (dist <= r0 || dist >= r1) return 0.0;
    float t = (dist - r0) / (r1 - r0);
    float dProfile = 6.0 * t * (1.0 - t) / (r1 - r0);
    return (bestDelta / dist) * dProfile;
}

// Procedural micro-surface bump (step 66b): perturbs only the shading normal after a ray hits,
// with zero ray-marching overshoot. Fades out smoothly when the pixel footprint approaches the
// feature size so distant views stay clean and glitter-free.
//
// In two parts since the Material Mask (step 70e-1), whose band has an amount of its own:
// microBumpSlope() is the pattern, the costly part, and doesn't depend on the amount;
// bumpedNormal() tilts the normal by it. So the amount can be chosen after surfaceColour() has
// found the mask's weight, without working the pattern out twice.
//
// The pattern's slope along the surface (`slope`) and the pattern's own strength (`gain`).
// False where the pattern is too fine for the pixel: no bump.
static bool microBumpSlope(float3 pSurf, float3 geomNormal, float tolerance,
                           constant FractalUniforms& fractal, constant MaterialUniforms& material,
                           thread float3& slope, thread float& bumpGain)
{
    const float size = max(material.bumpSize, 0.005);
    const float fractalPixel = tolerance / max(fractal.placement.size, 1e-6);
    const float baseFade = 1.0 - smoothstep(0.25, 1.0, fractalPixel / size);
    if (baseFade <= 0.0) return false;

    const float3 q = toFractalSpace(pSurf, fractal);
    float3 gradF = 0.0;
    float gain = 0.35;

    switch (material.bumpPattern) {
        case BumpPatternGrain: {
            float freq = 1.0 / size;
            float amp = 1.0;
            for (int k = 0; k < 3; k++) {
                float octFade = 1.0 - smoothstep(0.25, 1.0, fractalPixel * freq);
                if (octFade <= 0.0) break;
                float4 n = valueNoise3DGrad(q * freq + float(k) * float3(11.3, 27.1, 41.7));
                gradF += (amp * octFade) * n.yzw;
                freq *= 2.07;
                amp *= 0.55;
            }
            gain = 0.45;
            break;
        }
        case BumpPatternPores: {
            gradF = worleyPoreGrad(q / size) * baseFade;
            gain = 0.30;
            break;
        }
        case BumpPatternStrata: {
            const float invSize = 1.0 / size;
            float4 warp = valueNoise3DGrad(q * (0.4 * invSize));
            float phase = 2.0 * M_PI_F * (q.y * invSize + 0.55 * warp.x);
            float dWave = (cos(phase) + 0.7 * cos(2.0 * phase)) * baseFade;
            float3 dPhase = float3(0.0, 1.0, 0.0) + 0.22 * warp.yzw;
            gradF = dWave * dPhase;
            gain = 0.28;
            break;
        }
        case BumpPatternGrooves: {
            const float h = clamp(size * 0.25, 0.001, 0.02);
            const float s = h * 0.57735027;
            const float o0 = colourSources(q, fractal, false).orbit;
            const float o1 = colourSources(q + float3( s, -s, -s), fractal, false).orbit;
            const float o2 = colourSources(q + float3(-s, -s,  s), fractal, false).orbit;
            const float o3 = colourSources(q + float3(-s,  s, -s), fractal, false).orbit;
            const float o4 = colourSources(q + float3( s,  s,  s), fractal, false).orbit;
            const float3 dOrbit = (float3( 1, -1, -1) * o1 + float3(-1, -1,  1) * o2
                                 + float3(-1,  1, -1) * o3 + float3( 1,  1,  1) * o4) / (4.0 * s);
            const float phase = 2.0 * M_PI_F * o0 / max(size * 2.0, 0.02);
            // A fixed strength, as the other patterns have: Size sets the spacing and Amount
            // alone the depth. It was `size * 1.5` until step 70-2b, which made a fine groove
            // six times fainter than one at Size 0.5; 0.75 is what Size 0.5 gave.
            gradF = cos(phase) * dOrbit * (baseFade * 0.75);
            gain = 0.40;
            break;
        }
    }

    // Rotate fractal-space gradient into world space (placement.toFractal = R^T / size; its transpose is R / size).
    const float3 worldGrad = transpose(fractal.placement.toFractal) * (gradF * fractal.placement.size);
    const float3 tangentGrad = worldGrad - dot(worldGrad, geomNormal) * geomNormal;
    const float tangentLen = length(tangentGrad);
    const float maxSlope = 1.6;
    slope = tangentLen > maxSlope ? tangentGrad * (maxSlope / tangentLen) : tangentGrad;
    bumpGain = gain;
    return true;
}

// The shading normal tilted by `amount` of a micro-bump pattern (microBumpSlope()).
static float3 bumpedNormal(float3 geomNormal, float3 slope, float amount, float gain, float3 viewDir)
{
    float3 bumped = normalize(geomNormal - (amount * gain) * slope);
    // Keep the perturbed normal facing the viewer and well inside the geometric hemisphere.
    float nv = dot(bumped, viewDir);
    if (nv < 0.05) {
        bumped = normalize(mix(geomNormal, bumped, saturate((nv + 0.2) / 0.25)));
    }
    return bumped;
}

// The whole surface's Micro-bump, for a reader that doesn't run surfaceColour() (the Normals
// debug view): the base amount everywhere, without the Material Mask's.
static float3 microBumpNormal(float3 pSurf, float3 geomNormal, float3 viewDir, float tolerance,
                              constant FractalUniforms& fractal, constant MaterialUniforms& material)
{
    float3 slope;
    float gain;
    if (!microBumpSlope(pSurf, geomNormal, tolerance, fractal, material, slope, gain)) return geomNormal;
    return bumpedNormal(geomNormal, slope, material.bump, gain, viewDir);
}

// Fast 2-probe DE thickness backlighting for thin-edge translucency (jade, wax, coral; step 66b).
// Probes `placedDistance` at 0.35× and 1.0× `translucencyDepth` along the inward-bent light
// direction: thick cores give d ≈ -step (thinness → 0), thin edges exit the far wall (thinness → 1).
static float3 translucencyLight(float3 p, float3 geomNormal, float3 towards, float3 viewDir,
                                constant FractalUniforms& fractal, constant MaterialUniforms& material,
                                float through, float3 lightPower)
{
    const float depth = max(material.translucencyDepth, 0.01) * max(fractal.placement.size, 1e-4);
    const float ndl = dot(geomNormal, towards);
    // Keep the probe direction strictly inside the geometric surface even for front-lit grazing
    // rays so thick walls never sample open air outside the shape and emit false backlight glow.
    const float3 probeDir = normalize(towards - (max(ndl, 0.0) + 0.35) * geomNormal);
    const float step1 = 0.35 * depth;
    const float step2 = depth;
    const float d1 = placedDistance(p + step1 * probeDir, fractal);
    const float d2 = placedDistance(p + step2 * probeDir, fractal);
    const float solid1 = saturate(-d1 / step1);
    const float solid2 = saturate(-d2 / step2);
    const float open = 1.0 - (0.45 * solid1 + 0.55 * solid2);
    const float thinness = open * open * open;
    if (thinness <= 1e-4) return 0.0;
    const float3 halfBack = normalize(towards + 0.45 * geomNormal);
    const float forward = pow(saturate(dot(viewDir, -halfBack)), 3.0);
    const float backMask = saturate(0.5 - 0.5 * dot(geomNormal, towards));
    const float scatter = 0.4 * thinness * (0.15 + 0.85 * forward) * backMask;
    return through * material.translucency * material.translucencyColour * scatter * lightPower;
}

// Resolution-independent object-space SDF mean curvature via a 4-tap regular tetrahedron
// Laplacian in fractal space (`sum(d(q + h·e_i)) - 4·d(q)`): independent of pixel-width normals
// and residual marching distance, mapping concave crevices → 0, flat faces → 0.5, convex edges → 1.
static float surfaceCurvature(float3 pSurf, constant FractalUniforms& fractal)
{
    const float3 q = toFractalSpace(pSurf, fractal);
    const float h = clamp(unwarpedBoundingRadius(fractal) * 0.015, 0.005, 0.045);
    const float s = h * 0.57735027;
    // A loop, so the kernel holds one copy of the distance function here instead of five
    // (compile time, step 67c-1). The sum below is written out as before.
    const float3 taps[5] = { float3(0.0), float3( s, -s, -s), float3(-s, -s,  s),
                             float3(-s,  s, -s), float3( s,  s,  s) };
    float d[5];
    for (uint i = 0; i < 5; i++) {
        d[i] = distanceEstimate(q + taps[i], fractal);
    }
    const float d0 = d[0];
    const float sum = d[1] + d[2] + d[3] + d[4] - 4.0 * d0;
    const float c = sum / h;
    return saturate(0.5 + 0.5 * (c / (abs(c) + 0.55)));
}

static bool driverNeedsFormula(GradientDriver driver)
{
    return driver == GradientDriverOrbit
        || driver == GradientDriverCavity
        || driver == GradientDriverCrease;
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

// How much of the Material Mask's accent a point takes, 0…1, from its source's value there
// (step 70e-1; Model/MaterialMask.weight(at:) is the same arithmetic). Inside the band it is
// all accent; `maskFeather` fades both edges inward in a straight line, as a material driver's
// ramp does, so a scene saved with drivers gives the same picture as a mask.
static float maskWeight(constant MaterialUniforms& material, float value)
{
    if (material.maskFeather < 1e-4) {
        return (value >= material.maskLow && value <= material.maskHigh) ? 1.0 : 0.0;
    }
    return saturate(min((value - material.maskLow) / material.maskFeather,
                        (material.maskHigh - value) / material.maskFeather));
}

static inline void accumulateDriverNeeds(MaterialDriverUniforms driver,
                                         thread bool& needsFormula, thread bool& needsCrease)
{
    if (driver.enabled == 0u) return;
    needsFormula = needsFormula || driverNeedsFormula(driver.source);
    needsCrease = needsCrease || driver.source == GradientDriverCrease;
}

static inline float evaluateMaterialDriver(MaterialDriverUniforms driver,
                                           GradientDriver sourceA, float cachedA,
                                           thread const ColourSources& sources, float3 pSurf,
                                           float3 normal, float3 viewDir, constant FractalUniforms& fractal)
{
    const float value = (driver.source == sourceA)
        ? cachedA
        : evaluateDriver(driver.source, sources, pSurf, normal, viewDir, fractal);
    return sampleMaterialDriver(driver, value);
}

// The surface's reflectance, 0…1 per channel: the Oklab gradient, then the top colour on surfaces
// facing up, fading in between slopeStart and slopeFull, then the Material Mask's accent (step
// 70e-1), any decoupled material drivers (a driven value ignores the mask) and Cut Face override
// (step 64b).
// `geomNormal` is the way the surface itself faces at p, `normal` the one the light sees
// (Micro-bump's tilt included).
// `finish` comes in as the whole surface's (roughness, metal); `coatAmount` as `material.coat`.
// `emission` goes out as this point's emitted radiance (0 when non-emissive).
// `gradientDriver` goes out as what the gradient ramp editor reads back (step 70b-2, the driver
// image): the raw value of the gradient's driver here, before Wrap or Clamp (during a blend
// between two drivers, the one that counts for more), and the share of the colour that is the
// gradient's own, 0…1: less under Upward Tint, a tinted mask and on a cut face with a colour of
// its own.
// `mask` goes out as how much of the Material Mask's accent is here, 0…1 (0 with the mask off),
// and `maskValue` as the raw value of the mask's pattern the weight was found from (step 70e-2,
// the band bar's histogram and eyedropper; 0 with the mask off).
static float3 surfaceColour(float3 p, float3 geomNormal, float3 normal, float3 viewDir, float tolerance,
                            constant FractalUniforms& fractal, constant MaterialUniforms& material,
                            thread float2& finish, thread float& coatAmount, thread float3& emission,
                            thread float2& gradientDriver, thread float& mask, thread float& maskValue)
{
    const bool hasDrivers = material.hasMaterialDrivers != 0u;
    const bool hasMask = hasDrivers && material.maskEnabled != 0u;
    emission = 0.0;
    mask = 0.0;
    maskValue = 0.0;
    // The gradient and material drivers need the point on the surface itself (onSurface()).
    // Measured from the plain hit point they followed the pixel size: small renders came out in
    // different colours from large ones. Found along the surface's own normal, not Micro-bump's
    // tilted one (up to about 55° off at Amount 2), which lands on another part of the surface:
    // the bump moved the Orbit, Cavity and Creases colours until 2026-12-31 (GradientSizeTests).
    // `normal`, the tilted one, is for what reads the way the surface faces: Rim and Upward Tint.
    const float3 pSurf = onSurface(p, geomNormal, fractal);
    const bool hasMix = material.gradientSourceMix > 0.0 && material.gradientSourceB != material.gradientSourceA;
    bool needsFormula = driverNeedsFormula(material.gradientSourceA)
        || (hasMix && driverNeedsFormula(material.gradientSourceB));
    bool needsCrease = material.gradientSourceA == GradientDriverCrease
        || (hasMix && material.gradientSourceB == GradientDriverCrease);
    if (hasDrivers) {
        accumulateDriverNeeds(material.roughnessDriver, needsFormula, needsCrease);
        accumulateDriverNeeds(material.metalDriver, needsFormula, needsCrease);
        accumulateDriverNeeds(material.coatDriver, needsFormula, needsCrease);
        accumulateDriverNeeds(material.emissionDriver, needsFormula, needsCrease);
        if (hasMask) {
            needsFormula = needsFormula || driverNeedsFormula(material.maskSource);
            needsCrease = needsCrease || material.maskSource == GradientDriverCrease;
        }
    }
    ColourSources sources = {};
    if (needsFormula) {
        sources = placedColourSources(pSurf, fractal, needsCrease);
    }
    const float driverA = evaluateDriver(material.gradientSourceA, sources, pSurf, normal, viewDir, fractal);
    const float driverB = hasMix
        ? evaluateDriver(material.gradientSourceB, sources, pSurf, normal, viewDir, fractal)
        : driverA;
    float3 colour = gradientBlend(driverA, driverB, material, emission);

    float slope = smoothstep(material.slopeStart, material.slopeFull, normal.y);
    if (material.hasEmission != 0) emission = mix(emission, float3(0.0), material.slopeAmount * slope);
    colour = mix(colour, material.top, material.slopeAmount * slope);
    gradientDriver = float2(hasMix && material.gradientSourceMix >= 0.5 ? driverB : driverA,
                            1.0 - material.slopeAmount * slope);

    if (hasMask) {
        const float value = (material.maskSource == material.gradientSourceA)
            ? driverA
            : evaluateDriver(material.maskSource, sources, pSurf, normal, viewDir, fractal);
        mask = maskWeight(material, value);
        maskValue = value;
        finish.x = saturate(mix(finish.x, material.maskRoughness, mask));
        finish.y = saturate(mix(finish.y, material.maskMetal, mask));
        coatAmount = saturate(mix(coatAmount, material.maskCoat, mask));
        if (material.maskTintAmount > 0.0) {
            const float share = mask * material.maskTintAmount;
            colour = mix(colour, material.maskTint, share);
            gradientDriver.y *= 1.0 - share;
        }
    }
    if (hasDrivers) {
        if (material.roughnessDriver.enabled != 0u) {
            finish.x = saturate(evaluateMaterialDriver(material.roughnessDriver,
                                                       material.gradientSourceA, driverA,
                                                       sources, pSurf, normal, viewDir, fractal));
        }
        if (material.metalDriver.enabled != 0u) {
            finish.y = saturate(evaluateMaterialDriver(material.metalDriver,
                                                       material.gradientSourceA, driverA,
                                                       sources, pSurf, normal, viewDir, fractal));
        }
        if (material.coatDriver.enabled != 0u) {
            coatAmount = saturate(evaluateMaterialDriver(material.coatDriver,
                                                         material.gradientSourceA, driverA,
                                                         sources, pSurf, normal, viewDir, fractal));
        }
        if (material.emissionDriver.enabled != 0u && material.hasEmission != 0) {
            const float strength = max(evaluateMaterialDriver(material.emissionDriver,
                                                              material.gradientSourceA, driverA,
                                                              sources, pSurf, normal, viewDir, fractal), 0.0);
            if (strength > 0.0) emission += material.emissionDriverColour * strength;
        }
    }

    if (material.cutFaceEnabled != 0u && material.cutFaceAmount > 0.0
        && placedIsCutoutFace(p, fractal, tolerance)) {
        const float w = saturate(material.cutFaceAmount);
        const float3 cutAlbedo = mix(colour, material.cutFaceColour, material.cutFaceColourAmount);
        colour = mix(colour, cutAlbedo, w);
        gradientDriver.y *= 1.0 - w * material.cutFaceColourAmount;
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

// Unified shadow-ray march for far lights (`shadowDistance >= noGround`) and local/headlight
// point or bulb lights (`shadowDistance < noGround`), keeping a single inlined `march()` call so a
// SIMD group sampling different lights in parallel never serializes two separate march loops.
static bool shadowUnoccluded(float3 origin, float3 towards, float shadowDistance,
                             constant FractalUniforms& fractal, constant GroundUniforms& ground,
                             float tolerance, thread RandomStream& random)
{
    if (groundBlocks(origin, towards, shadowDistance, ground, random)) return false;
    bool isPoint = shadowDistance < noGround;
    March marched = march(Ray{origin, towards}, fractal, 0.0, tolerance, maxBounceSteps,
                          isPoint ? shadowDistance : 1e30);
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

// How much of a local light or headlight's brightness reaches a point whose squared distance
// from it is `distance2`: 1 at the light's reference distance, inverse square from there,
// raised to Falloff: 1 keeps inverse square, 0 doesn't fade with distance.
// It stops getting brighter at the bulb's surface, as a round lamp does: a point inside the
// bulb gets what its surface gives (step 78-2; a tenth of the reference distance until then,
// whatever the bulb's size). A point bulb has no surface, and a tiny one next to none: the
// limit is never nearer than a hundredth of the reference distance (10,000 times the
// brightness), because nothing else caps a sample and a wall touching the bulb would
// speckle the picture.
// Fog (`inFog`) keeps the old limit, a tenth of the reference distance: a wall is rarely
// that near a light, but fog is everywhere, on every camera ray that starts at a headlight
// or passes a bulb, and the haze a point light adds grows as one over the limit (ten times
// brighter at a hundredth, half of it from rare samples carrying 10,000 times: speckles).
static inline float lightNearness(constant ExtraLightUniforms& extra, float distance2, bool inFog)
{
    float reference2 = extra.referenceDistance * extra.referenceDistance;
    float nearest = inFog ? 0.1 * extra.referenceDistance
                          : max(extra.bulbRadius, 0.01 * extra.referenceDistance);
    float nearness = reference2 / max(distance2, nearest * nearest);
    if (extra.falloff != 1.0) nearness = pow(nearness, extra.falloff);
    return nearness;
}

// Conservative unshadowed local weight for an extra light (directional, local, or headlight) at
// surface point `p` / shadow-ray start `origin`. Returns 0 only when no point on the light can contribute.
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
    float beam = 1.0;
    if (extra.beamCosOuter >= -1.0) {
        beam = saturate((dot(-fromSurface, extra.axis) / max(sqrt(distSurface2), 1e-20) - extra.beamCosOuter)
                        / max(extra.beamCosInner - extra.beamCosOuter, 1e-5));
        beam = beam * beam * (3.0 - 2.0 * beam);
        if (extra.bulbRadius <= 0.0 && beam <= 0.0) return 0.0;
    }
    float nearness = lightNearness(extra, distSurface2, false);
    if (extra.bulbRadius <= 0.0) {
        float facing = ndo / max(length(offset), 1e-20);
        return power * facing * beam * nearness;
    }
    float dist = max(length(offset), 1e-4);
    float cosEst = clamp((ndo + 0.5 * extra.bulbRadius) / dist, 0.05, 1.0);
    // Keep a small floor on beam estimate for finite bulbs so a bulb straddling the cone edge is never culled.
    return power * cosEst * max(beam, 0.05) * nearness;
}

// Where one sample of an extra light is, seen from a point, and how much of its brightness
// arrives there before anything shadows it.
struct LightReach {
    float3 towards;        // unit direction from the shadow ray's start to the sampled point of the light
    float shadowDistance;  // how far the shadow ray goes: to a local light or headlight; `noGround` for a directional one
    float strength;        // the share of `extra.light` that arrives: fall-off with distance times the beam's edge
};

// The one place that works out where an extra light is and how much of it arrives (step 77):
// the surface (`evaluateLight()`), a subsurface walk's exit (`sssExitDirectLight()`) and the fog
// (`volumetricFogLight()`) all ask here, so a new kind of light or a change to the fall-off is
// written once. `p` is the lit point (fall-off and beam are measured from it), `origin` the
// shadow ray's start (`p` lifted off the surface; `p` itself in fog, which says so with `inFog`
// for the fall-off's limit). False when nothing can
// arrive: the sample is outside the light's beam.
// `extraLightWeight()` is not a caller on purpose: it estimates a whole bulb for picking a
// light, and must not be zero because one sample falls outside the beam.
static inline bool extraLightReach(constant ExtraLightUniforms& extra, float3 p, float3 origin,
                                   float2 lightSample, bool inFog, thread LightReach& reach)
{
    if (extra.kind == LightKindDirectional) {
        reach.towards = towardsLight(extra.direction, extra.cosRadius, lightSample);
        reach.shadowDistance = noGround;
        reach.strength = 1.0;
        return true;
    }
    float3 position = extra.direction;
    if (extra.bulbRadius > 0.0) {
        // The bulb, a local light's or a carried headlight's, is sampled as the disc it shows
        // to `p`: perpendicular to (center - p), via concentricDisc() to keep 2D Owen-Sobol
        // stratification. Never wider than 0.9 of the way to its middle, so a point inside the
        // bulb is lit from the side it faces, and no sample is behind the center or, close to
        // a wall, inside it. (A headlight's whole ball was sampled until step 78-2, which
        // darkened a surface nearer than the bulb's radius: its far side and the part behind
        // the surface were counted.)
        float3 toCenter = position - p;
        float centerDist = length(toCenter);
        if (centerDist > 1e-6) {
            float3 u, v;
            perpendiculars(toCenter / centerDist, u, v);
            float2 disc = concentricDisc(lightSample);
            float effectiveRadius = min(extra.bulbRadius, 0.9 * centerDist);
            position += effectiveRadius * (disc.x * u + disc.y * v);
        }
    }
    float beam = 1.0;
    // A headlight's beam or a local light's (step 81-1). An all-round light's cosines are below
    // any cosine: the factor would be 1, so it is skipped.
    if (extra.beamCosOuter >= -1.0) {
        float3 fromLitPoint = position - p;
        beam = saturate((dot(-fromLitPoint, extra.axis) / max(length(fromLitPoint), 1e-20) - extra.beamCosOuter)
                        / max(extra.beamCosInner - extra.beamCosOuter, 1e-5));
        beam = beam * beam * (3.0 - 2.0 * beam);
        if (beam <= 0.0) return false;
    }
    float3 offset = position - origin;
    float distance = length(offset);
    reach.towards = offset / max(distance, 1e-20);
    reach.shadowDistance = distance;
    float3 fromSurface = position - p;
    float nearness = lightNearness(extra, dot(fromSurface, fromSurface), inFog);
    reach.strength = beam * nearness;
    return true;
}

// Evaluates one direct light (slot 0 = sun, slots 1..lightCount = extra lights) using the unified
// shadow march, scaled by `invPdf` for unbiased stochastic selection.
static float3 evaluateLight(uint slot, constant LightingUniforms& lighting, float3 p, float3 origin,
                            float3 geomNormal, float3 normal, float3 viewDir,
                            constant FractalUniforms& fractal, constant MaterialUniforms& material,
                            float tolerance, float2 lightSample, thread RandomStream& random,
                            bool onGround, bool coated, bool sheenActive, bool glossy,
                            float3 albedo, Gloss gloss, Gloss coat, float through, float baseThrough,
                            float invPdf, float transShare, float glassLightAlpha, float sssShare)
{
    float3 towards;
    float3 lightPower;
    float shadowDistance = noGround;
    const bool hasTranslucency = !onGround && material.translucency > 0.0;
    if (slot == 0u) {
        towards = towardsLight(lighting.sunDirection, lighting.sunCosRadius, lightSample);
        lightPower = lighting.sunLight * invPdf;
    } else {
        constant ExtraLightUniforms& extra = lighting.lights[slot - 1u];
        LightReach reach;
        if (!extraLightReach(extra, p, origin, lightSample, false, reach)) return 0.0;
        towards = reach.towards;
        shadowDistance = reach.shadowDistance;
        lightPower = extra.light * (reach.strength * invPdf);
    }
    float3 total = 0.0;
    if (hasTranslucency) {
        // Not from a light the ground hides (a sun below it lit thin edges until 2026-12-24).
        // The shape's own thick parts are not asked: translucencyLight() probes only the wall.
        float passed = groundLetsBy(origin, towards, shadowDistance, lighting.ground);
        if (passed > 0.0) {
            total += passed * translucencyLight(p, geomNormal, towards, viewDir, fractal, material, through, lightPower);
        }
    }
    float facing = dot(normal, towards);
    if (facing <= 0.0) return total;
    if (!shadowUnoccluded(origin, towards, shadowDistance, fractal, lighting.ground, tolerance, random)) return total;
    float3 arriving = lightPower * facing;
    if (transShare > 0.0 || sssShare > 0.0) {
        float3 opaque = glossy ? (reflected(gloss, towards) - sssShare * gloss.matte) : (albedo * (1.0 - sssShare));
        float3 below = (1.0 - transShare) * opaque;
        if (transShare > 0.0) {
            below += transShare * dielectricReflected(normal, viewDir, towards, glassLightAlpha, material.ior);
        }
        float3 surface = baseThrough * below;
        if (sheenActive) {
            surface += through * sheenReflected(normal, viewDir, towards, material.sheen,
                                                material.sheenRoughness, material.sheenColour);
        }
        if (coated) surface += reflected(coat, towards);
        return total + surface * arriving;
    }
    if (coated || sheenActive) {
        float3 below = glossy ? reflected(gloss, towards) : albedo;
        float3 surface = baseThrough * below;
        if (sheenActive) {
            surface += through * sheenReflected(normal, viewDir, towards, material.sheen,
                                                material.sheenRoughness, material.sheenColour);
        }
        if (coated) surface += reflected(coat, towards);
        return total + surface * arriving;
    }
    if (glossy) return total + reflected(gloss, towards) * arriving;
    return total + albedo * arriving;
}

// Uniform random direction on the unit sphere for isotropic volumetric SSS scattering (step 67b).
static float3 uniformSphereDirection(float2 u)
{
    float z = 1.0 - 2.0 * u.x;
    float s = sqrt(max(1.0 - z * z, 0.0));
    float phi = 2.0 * M_PI_F * u.y;
    return float3(s * cos(phi), s * sin(phi), z);
}

// A direction scattered away from `forward` by the Henyey–Greenstein rule (step 89), for
// light inside a solid that mostly keeps going: `g` is the mean cosine of the turn, above 0
// (at 0 the callers keep uniformSphereDirection(), and the pictures from before the step).
// The usual inverse of the rule's cumulative distribution (Pharr, Jakob & Humphreys,
// "Physically Based Rendering", 11.3.1; Blender Cycles' random-walk subsurface samples the same).
static float3 henyeyGreensteinDirection(float3 forward, float g, float2 u)
{
    float s = (1.0 - g * g) / (1.0 - g + 2.0 * g * u.x);
    // Below a small g the quotient is two numbers near 1 subtracted and divided by 2g, mostly
    // rounding error (a blend from 0 passes through such values): even scattering there.
    float cosTheta = g < 1e-3 ? 2.0 * u.x - 1.0 : clamp((1.0 + g * g - s * s) / (2.0 * g), -1.0, 1.0);
    float sinTheta = sqrt(max(1.0 - cosTheta * cosTheta, 0.0));
    float phi = 2.0 * M_PI_F * u.y;
    float3 a, b;
    perpendiculars(forward, a, b);
    return normalize(sinTheta * (cos(phi) * a + sin(phi) * b) + cosTheta * forward);
}

// How a subsurface walk leaves the solid with Directionality g (step 89). A walk that was
// heading out squarely keeps near its heading with the chance `keep` × (heading · normal),
// and otherwise leaves as matte light round the normal, as every walk does at g = 0.
// `keep` is g on the camera's own ray and less on a path that has already been spread
// (g × (1 − the path's blur), subsurfaceRandomWalk()): after a matte bounce the exit is
// matte, or a small bright light seen by such a path would speckle, as a sharp highlight
// does (the rule Gloss.lightAlpha keeps for the shine). Without
// this (and the straight way in, subsurfaceRandomWalk()) Directionality changed nothing
// that could be seen: a walk that forgets its direction at both ends lets the same light
// through a slab whichever way it scatters inside (measured, step 89).
// The kept heading is spread by a Henyey–Greenstein lobe of sharpness subsurfaceExitLobe(g),
// and what falls on the wrong side of the surface is mirrored back, so no light is lost.
// The chance hangs on the heading and the normal only, never on the direction drawn, so
// sssExitShare() below is exactly π × the chance of each direction sssExitDirection()
// draws: a light and the sky are taken in the same proportion (`SubsurfaceExitTests`).
// The two ends and the lobe's sharpness are from a second reader's review of the first
// trial (Gemini, 2027-01-01), which lost the mirrored light and dipped at middle values.
static float subsurfaceExitLobe(float g)
{
    return 0.5 + (4.0 / 9.0) * g;
}

// The direction a walk heading `heading` leaves in, through a surface of normal `normal`.
static float3 sssExitDirection(float3 normal, float3 heading, float g, float keep, thread RandomStream& random)
{
    float2 u = random.next2();
    if (random.next() >= keep * saturate(dot(heading, normal))) return cosineDirection(normal, u);
    float3 d = henyeyGreensteinDirection(heading, subsurfaceExitLobe(g), u);
    float side = dot(d, normal);
    if (side < 0.0) d -= 2.0 * side * normal;
    return d;
}

// How much of a light in the direction `towards` that exit takes, in place of the matte
// exit's `facing` (= normal · towards, above 0): the same two shares, the lobe counted
// towards the light and towards its mirror image in the surface.
static float sssExitShare(float facing, float3 normal, float3 heading, float3 towards, float g, float keep)
{
    float across = dot(heading, normal);
    float kept = keep * saturate(across);
    float along = dot(heading, towards);
    float lobe = subsurfaceExitLobe(g);
    return (1.0 - kept) * facing
        + kept * (henyeyGreenstein(along, lobe) + henyeyGreenstein(along - 2.0 * facing * across, lobe));
}

// Direct light gathered at the exit point of a volumetric SSS random walk: a matte exit at
// Directionality 0, sssExitShare() with it (throughput already carries the volume's scatter
// albedo).
static float3 sssExitDirectLight(float3 p, float3 origin, float3 normal, float3 heading, float g, float keep,
                                 constant FractalUniforms& fractal, constant LightingUniforms& lighting,
                                 float tolerance, thread RandomStream& random)
{
    float3 total = 0.0;
    if (any(lighting.sunLight > 0.0)) {
        float3 sunward = towardsLight(lighting.sunDirection, lighting.sunCosRadius, random.next2());
        float facing = dot(normal, sunward);
        if (facing > 0.0 && reachesSky(Ray{origin, sunward}, fractal, lighting.ground, tolerance, random)) {
            total += lighting.sunLight * (g > 0.0 ? sssExitShare(facing, normal, heading, sunward, g, keep) : facing);
        }
    }
    uint lightCount = min(lighting.lightCount, uint(MaxExtraLights));
    for (uint i = 0u; i < lightCount; i++) {
        constant ExtraLightUniforms& extra = lighting.lights[i];
        if (all(extra.light <= 0.0)) continue;
        LightReach reach;
        if (!extraLightReach(extra, p, origin, random.next2(), false, reach)) continue;
        float facing = dot(normal, reach.towards);
        if (facing > 0.0 && shadowUnoccluded(origin, reach.towards, reach.shadowDistance, fractal, lighting.ground, tolerance, random)) {
            total += extra.light * reach.strength * (g > 0.0 ? sssExitShare(facing, normal, heading, reach.towards, g, keep) : facing);
        }
    }
    return total;
}

// The most scatters one subsurface walk makes before its light is given up as lost, at
// Directionality 0; a walk with it takes 1 / (1 − g) times as many, since its steps are that
// much shorter (subsurfaceRandomWalk()).
#define SubsurfaceWalkSteps 24u

// Multi-bounce volumetric subsurface random walk inside the solid SDF (step 67b).
// Returns true if the ray exited the solid (updating `ray`, `throughput`, and adding exit direct
// light to `light`), or false if the walk was absorbed inside. `blurBefore` is the path's
// blur when it met the surface (0 for the camera's ray): Directionality's exit is sharp only
// as far as the path still was (sssExitDirection()).
static bool subsurfaceRandomWalk(float3 p, float3 geomNormal, float tolerance, float blurBefore,
                                 constant FractalUniforms& fractal, constant LightingUniforms& lighting,
                                 constant MaterialUniforms& material, thread RandomStream& random,
                                 thread Ray& ray, thread float3& throughput, thread float3& light)
{
    float mfp = max(material.subsurfaceDepth * max(fractal.placement.size, 1e-4), 1e-4);
    const float3 entryTint = sqrt(saturate(material.subsurfaceColour));
    float3 scatterAlbedo = sssSingleScatterAlbedo(entryTint);
    // Directionality (step 89): each scatter turns the light only a little, so by itself it
    // would reach 1 / (1 − g) times deeper and come out paler than the same Depth and Color
    // without it. The steps are made that much shorter and each absorbs that much less
    // (the similarity relation for the step, with the absorption along a path kept exactly),
    // so a thick part looks as it did and a thin one lets more straight through.
    const float g = material.subsurfaceAnisotropy;
    const float keep = g * (1.0 - saturate(blurBefore));
    uint maxWalk = SubsurfaceWalkSteps;
    if (g > 0.0) {
        mfp *= 1.0 - g;
        scatterAlbedo = 1.0 - (1.0 - scatterAlbedo) * (1.0 - g);
        maxWalk = uint(float(SubsurfaceWalkSteps) / (1.0 - g));
    }
    throughput *= entryTint;
    float3 walkP = p - 4.0 * tolerance * geomNormal;
    // The way in: at g = 0 matte round the inward normal; with Directionality the ray goes
    // straight on with the chance g × how squarely it met the surface.
    float3 walkDir = cosineDirection(-geomNormal, random.next2());
    if (g > 0.0 && random.next() < g * saturate(dot(ray.direction, -geomNormal))) walkDir = ray.direction;
    for (uint walk = 0u; walk < maxWalk; walk++) {
        float tStep = -log(max(random.next(), 1e-6)) * mfp;
        March wm = march(Ray{walkP, walkDir}, fractal, 0.0, tolerance, 64u, tStep, 0.0, 4.0 * tolerance, -1.0);
        if (wm.end == MarchEnd::startedInside || wm.end == MarchEnd::hitSurface || wm.end == MarchEnd::ranOutOfSteps) {
            float3 exitP = (wm.end == MarchEnd::startedInside) ? walkP : (walkP + wm.t * walkDir);
            float3 exitNormal = surfaceNormal(exitP, fractal, tolerance);
            float3 exitOrigin = exitP + 4.0 * tolerance * exitNormal;
            light += throughput * sssExitDirectLight(exitP, exitOrigin, exitNormal, walkDir, g, keep, fractal, lighting, tolerance, random);
            ray = Ray{exitOrigin, g > 0.0 ? sssExitDirection(exitNormal, walkDir, g, keep, random)
                                          : cosineDirection(exitNormal, random.next2())};
            return true;
        }
        // Only scatter inside if the march actually reached `tStep`; if `leftBounds` stopped
        // earlier (escaped the bounding ball), don't teleport outside the solid.
        if (wm.t < tStep) return false;
        walkP = walkP + tStep * walkDir;
        throughput *= scatterAlbedo;
        walkDir = g > 0.0 ? henyeyGreensteinDirection(walkDir, g, random.next2())
                          : uniformSphereDirection(random.next2());
        if (walk >= 3u) {
            float maxT = max3(throughput.x, throughput.y, throughput.z);
            if (maxT <= 0.0) return false;
            if (maxT < 1.0) {
                float survive = max(maxT, 0.05);
                if (random.next() >= survive) return false;
                throughput /= survive;
            }
        }
    }
    return false;
}

// Volumetric single-scattering along a camera ray segment [0, tMax] (step 67a).
// Samples one stratified scatter point `p` via exact optical-depth inversion (`Fog.h`) and
// evaluates direct light from the sun and active extra lights with Henyey–Greenstein phase
// and fractal/ground shadowing (`shadowUnoccluded`). Skipped when `fog.scatter <= 0`.
static float3 volumetricFogLight(Ray ray, float tMax, constant FractalUniforms& fractal,
                                 constant LightingUniforms& lighting, float pixelAngle,
                                 thread RandomStream& random)
{
    float tScatter, weight;
    if (!sampleCameraFogDistance(ray.origin, ray.direction, tMax, lighting.fog,
                                 random.sample1D(DimFogDistance), tScatter, weight)) {
        return 0.0;
    }
    float3 p = ray.origin + tScatter * ray.direction;
    float tolerance = normalOffset(tScatter, p, pixelAngle);
    float g = lighting.fog.anisotropy;
    float3 scattered = 0.0;
    uint lightSlot = 0u;

    if (any(lighting.sunLight > 0.0)) {
        float3 sunward = towardsLight(lighting.sunDirection, lighting.sunCosRadius,
                                      random.sample2D(DimFogLight0 + lightSlot));
        lightSlot += 1u;
        if (reachesSky(Ray{p, sunward}, fractal, lighting.ground, tolerance, random)) {
            float phase = henyeyGreenstein(dot(ray.direction, sunward), g);
            scattered += lighting.sunLight * phase;
        }
    }

    uint lightCount = min(lighting.lightCount, uint(MaxExtraLights));
    for (uint i = 0u; i < lightCount; i++) {
        constant ExtraLightUniforms& extra = lighting.lights[i];
        if (all(extra.light <= 0.0)) continue;
        float2 lightSample = random.sample2D(DimFogLight0 + lightSlot);
        lightSlot += 1u;

        LightReach reach;
        if (!extraLightReach(extra, p, p, lightSample, true, reach)) continue;
        // Fog between the scatter point and a light that has a place dims it; a directional
        // light has no distance to dim it over.
        float clearance = extra.kind == LightKindDirectional
            ? 1.0 : fogClearance(p, reach.towards, reach.shadowDistance, lighting.fog);
        if (shadowUnoccluded(p, reach.towards, reach.shadowDistance, fractal, lighting.ground, tolerance, random)) {
            float phase = henyeyGreenstein(dot(ray.direction, reach.towards), g);
            scattered += extra.light * (reach.strength * clearance) * phase;
        }
    }

    return weight * scattered;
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
                       bool firstHitOnly)
{
    firstHit = FirstHit{false, ray.origin, -ray.direction, insideColour, 0.0, 1.0, 0.0, float2(0.0)};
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
    const bool hasVolume = material.transmission > 0.0 || material.subsurface > 0.0;
    bool insideVolume = false;
    float3 volumeTint = 1.0;
    // The glass's roughness where the path went in (the driver's or Cut Face's value there),
    // carried like the tint: the way out used the Roughness slider instead until 2026-12-24,
    // so glass polished by its driver had frosted exits.
    float volumeAlpha = smallestAlpha;
    // The camera's ray on a ground partly there: the share of it, and the sky behind it.
    float groundShare = 1.0;
    float3 behindGround = 0.0;
    for (uint bounce = 0; bounce < bounces; bounce++) {
        if (hasVolume && insideVolume) {
            float tScatter = 1e30;
            if (material.subsurface > 0.0) {
                float mfp = max(material.subsurfaceDepth * max(fractal.placement.size, 1e-4), 1e-4);
                tScatter = -log(max(random.next(), 1e-6)) * (mfp / max(material.subsurface, 1e-4));
            }
            March insideMarch = march(ray, fractal, pixelAngle, tolerance, maxBounceSteps,
                                      tScatter, 0.0, 4.0 * tolerance, -1.0);
            if (insideMarch.end == MarchEnd::startedInside) {
                // Lift-off stepped cleanly through a razor-thin wall: continue outside in air.
                insideVolume = false;
                if (bounces < 2u * uint(MaxBounces)) bounces += 1u;
                continue;
            }
            if (insideMarch.end == MarchEnd::leftBounds) {
                if (material.subsurface > 0.0 && tScatter < 1e29 && insideMarch.t >= tScatter) {
                    // Scattered inside cloudy crystal / opal before reaching a wall.
                    float depthWorld = max(material.absorptionDepth * max(fractal.placement.size, 1e-4), 1e-4);
                    float3 sigmaA = -log(sqrt(max(volumeTint, float3(0.002)))) / depthWorld;
                    throughput *= exp(-sigmaA * tScatter) * sssSingleScatterAlbedo(material.subsurfaceColour);
                    // Directionality here is the haze's own (step 89), with nothing made up
                    // for it: each scatter is one of the path's bounces, which shorter steps
                    // would use up.
                    float g = material.subsurfaceAnisotropy;
                    float3 scattered = g > 0.0 ? henyeyGreensteinDirection(ray.direction, g, random.next2())
                                               : uniformSphereDirection(random.next2());
                    ray = Ray{ray.origin + tScatter * ray.direction, scattered};
                    blur = 1.0;
                    if (bounces < 2u * uint(MaxBounces)) bounces += 1u;
                    float maxT = max3(throughput.x, throughput.y, throughput.z);
                    if (maxT <= 0.0) break;
                    if (bounce >= 3u && maxT < 1.0) {
                        float survive = max(maxT, 0.05);
                        if (random.next() >= survive) break;
                        throughput /= survive;
                    }
                    continue;
                }
            }
            float tIn = insideMarch.t;
            float depthWorld = max(material.absorptionDepth * max(fractal.placement.size, 1e-4), 1e-4);
            float3 sigmaA = -log(sqrt(max(volumeTint, float3(0.002)))) / depthWorld;
            throughput *= exp(-sigmaA * tIn);
            if (insideMarch.end == MarchEnd::leftBounds) {
                // The solid had no far side within reach (Max Distance, in an endless shape): the
                // sky shows through as much glass as the ray crossed, absorbed just above like
                // any other stretch of glass. Clear glass absorbs nothing and shows the sky as
                // before; tinted glass showed it untinted until 2026-12-31.
                insideVolume = false;
                light += throughput * sky(ray.direction, lighting, false);
                break;
            }
            float3 pIn = ray.origin + tIn * ray.direction;
            float3 outNormal = surfaceNormal(pIn, fractal, tolerance);
            float3 inNormal = -outNormal;
            float3 viewIn = -ray.direction;
            float aboveIn = dot(inNormal, viewIn);
            if (aboveIn < 0.001) viewIn = normalize(viewIn + (0.001 - aboveIn) * inNormal);
            float glassAlpha = volumeAlpha;
            uint dimIn = DimBounceBase + bounce * DimPerBounce;
            float3 facetH = sampleGGXFacet(inNormal, viewIn, glassAlpha, random.sample2D(dimIn + DimGlossFacet));
            float etaExit = max(material.ior, 1.0);
            float fresnelExit = dielectricFresnel(dot(viewIn, facetH), etaExit);
            float uExit = random.sample1D(dimIn + DimLobeChoice);
            float3 nextDir;
            bool reflectsInside = uExit < fresnelExit;
            if (!reflectsInside) {
                nextDir = refract(-viewIn, facetH, etaExit);
                if (dot(nextDir, nextDir) < 0.5) reflectsInside = true;
            }
            if (reflectsInside) {
                nextDir = reflect(-viewIn, facetH);
                float intoIn = dot(nextDir, inNormal);
                if (intoIn < 0.001) nextDir = normalize(nextDir + (0.001 - intoIn) * inNormal);
                else nextDir = normalize(nextDir);
                ray = Ray{pIn - 4.0 * tolerance * outNormal, nextDir};
                insideVolume = true;
            } else {
                nextDir = normalize(nextDir);
                if (dot(nextDir, outNormal) < 0.001) {
                    nextDir = normalize(nextDir + (0.001 - dot(nextDir, outNormal)) * outNormal);
                }
                ray = Ray{pIn + 4.0 * tolerance * outNormal, nextDir};
                insideVolume = false;
            }
            blur = max(blur, glassAlpha);
            if (bounces < 2u * uint(MaxBounces)) bounces += 1u;
            if (bounce + 1u < bounces && bounce >= 3u) {
                float maxT = max3(throughput.x, throughput.y, throughput.z);
                if (maxT <= 0.0) break;
                if (maxT < 1.0) {
                    float survive = max(maxT, 0.05);
                    if (random.sample1D(dimIn + DimRoulette) >= survive) break;
                    throughput /= survive;
                }
            }
            continue;
        }
        if (bounce > 0) {
            float bounceCone = fromShinyGround ? pixelAngle : max(pixelAngle, 0.012 * blur);
            float bounceMaxCone = fromShinyGround ? 1e30 : 4.0 * tolerance;
            marched = march(ray, fractal, bounceCone, tolerance, maxBounceSteps,
                            1e30, 0.0, bounceMaxCone);
        }
        if (marched.end == MarchEnd::startedInside) {
            // Tone mapped with the rest of the picture, so a little brighter than in the debug views.
            if (bounce == 0) return insideColour;
            break;  // a bounce ray started in a crack: no light found on this path
        }
        // The ground (step 24), if it is nearer than the shape.
        float tShape = marched.end == MarchEnd::leftBounds ? noGround : marched.t;
        float tGround;
        if (bounce == 0 && marched.end == MarchEnd::leftBounds
            && !(lighting.fog.density > 0.0 && lighting.fog.scatter > 0.0)) {
            // The camera's ray with no shape behind the ground: what shows through a ground
            // only partly there (groundThere()) is the sky, a formula. So the ray meets the
            // ground every time and the two are mixed by the share, instead of one sample in
            // so many passing through: what the ground reflects then gets every sample,
            // where a half-faded mirror's reflection got half of them and was grainy
            // (step 86; the split picture fog makes below, from a second opinion by Gemini
            // and ChatGPT). A whole ground takes none of these lines' numbers.
            tGround = groundHit(ray.origin, ray.direction, lighting.ground);
            if (tGround < noGround) {
                float there = groundThere(ray.origin, ray.direction, tGround, lighting.ground);
                if (there <= 0.0) {
                    tGround = noGround;
                } else if (there < 1.0) {
                    groundShare = there;
                    behindGround = sky(ray.direction, lighting, true);
                }
            }
        } else {
            // A shape behind it, or light shafts along the ray (their length hangs on where
            // the ray ends): the ray passes or not, by the pixel's stratified samples.
            tGround = groundDistance(ray.origin, ray.direction, lighting.ground, random, bounce == 0);
        }
        bool onGround = tGround < tShape;
        if (!onGround && marched.end == MarchEnd::leftBounds) {
            float3 skyLight = sky(ray.direction, lighting, bounce == 0);
            if (bounce == 0) {
                firstHit.albedo = skyLight;
                if (!firstHitOnly && lighting.fog.density > 0.0 && lighting.fog.scatter > 0.0) {
                    // The length is the fog's own, counted from where it starts (step 87).
                    float fogSkyMax = min(max(8.0 / max(lighting.fog.density, 1e-4), 100.0), 2000.0);
                    if (lighting.fog.start > 0.0) fogSkyMax += lighting.fog.start;
                    light += volumetricFogLight(ray, fogSkyMax, fractal, lighting, pixelAngle, random);
                }
            }
            light += throughput * skyLight;
            break;
        }

        float t = onGround ? tGround : marched.t;
        float3 p = ray.origin + t * ray.direction;
        if (bounce == 0) tolerance = normalOffset(t, p, pixelAngle);
        else if (fromShinyGround && !onGround) tolerance = normalOffset(pathDistance + t, p, pixelAngle);
        float3 geomNormal = groundNormal;
        float precomputedBend = 0.0;
        if (!onGround) {
            float3 gradient = surfaceGradient(p, fractal, tolerance);
            geomNormal = normalFromGradient(gradient);
            if (!firstHitOnly && material.glitterSpread > 0.0) {
                precomputedBend = bendFromGradient(p, gradient, tolerance);
            }
        }
        float3 normal = geomNormal;
        // Micro-bump: the base amount, or (maskBumps) an amount of its own in the Material
        // Mask's band, known only once surfaceColour() has found the mask's weight here.
        const bool maskBumps = !onGround && material.maskSetsBump != 0u;
        const bool bumped = !onGround && (material.bump > 0.0 || maskBumps);
        float3 bumpSlope = 0.0;
        float bumpGain = 0.0;
        bool hasBumpSlope = false;
        if (bumped) {
            float3 pBump = onSurface(p, geomNormal, fractal);
            hasBumpSlope = microBumpSlope(pBump, geomNormal, tolerance, fractal, material, bumpSlope, bumpGain);
            if (hasBumpSlope && material.bump > 0.0) {
                normal = bumpedNormal(geomNormal, bumpSlope, material.bump, bumpGain, -ray.direction);
            }
        }
        float2 finish = float2(material.roughness, material.metal);
        float coatAmount = material.coat;
        float3 emission = 0.0;
        float2 gradientDriver = 0.0;
        float maskAmount = 0.0;
        float maskValue = 0.0;
        float3 albedo = onGround ? lighting.ground.colour : surfaceColour(p, geomNormal, normal, -ray.direction, tolerance, fractal, material, finish, coatAmount, emission, gradientDriver, maskAmount, maskValue);
        // The colour above was found with the base amount's normal (Rim and Upward Tint read
        // it); the light below sees the band's own.
        if (maskBumps && hasBumpSlope) {
            const float amount = mix(material.bump, material.maskBump, maskAmount);
            normal = amount > 0.0 ? bumpedNormal(geomNormal, bumpSlope, amount, bumpGain, -ray.direction) : geomNormal;
        }
        // The shine (Gloss.h): the fractal's own, or the ground's (step 30b).
        bool glossy = onGround ? lighting.ground.mode == GroundModeShiny : hasGloss(material);
        float roughness = onGround ? lighting.ground.roughness : material.roughness;
        float metal = onGround ? lighting.ground.metal : material.metal;
        // Material drivers or Cut Face override: use this point's own finish.
        if (!onGround && (material.hasMaterialDrivers != 0u || material.cutFaceEnabled != 0u)) {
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
            firstHit.driver = gradientDriver;
            firstHit.mask = onGround ? -1.0 : maskAmount;
            firstHit.maskValue = maskValue;
            if (!onGround && material.transmission > 0.0) {
                firstHit.gloss = max(firstHit.gloss, (1.0 - metal) * material.transmission);
                firstHit.roughness = min(firstHit.roughness, roughness);
            }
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
        // the sky. It begins `fog.start` along the ray (step 87). Bounce and shadow rays pass clear: picture fog, not a lit medium (Fog.h).
        if (bounce == 0 && lighting.fog.density > 0.0) {
            float clearance = cameraFogClearance(ray.origin, ray.direction, t, lighting.fog);
            float3 fogColour = sky(ray.direction, lighting, true);
            // A colour of the fog's own (step 87), by its amount; at 0 these lines don't run.
            if (lighting.fogTint.w > 0.0) {
                fogColour = mix(fogColour, lighting.fogTint.xyz, lighting.fogTint.w);
            }
            light += (1.0 - clearance) * fogColour;
            throughput *= clearance;
            firstHit.albedo = mix(fogColour, albedo, clearance);
            // What the fog hides shows as flat fog, whatever the surface behind is made of.
            firstHit.gloss *= clearance;
            firstHit.metal *= clearance;
            firstHit.roughness = mix(1.0, firstHit.roughness, clearance);
        }
        // A ground partly there (above): the denoiser's guides and the one-look views get the
        // mix too, and count the ground as a surface where it is at least half there, as
        // groundSeen() does.
        if (bounce == 0 && groundShare < 1.0) {
            firstHit.albedo = mix(behindGround, firstHit.albedo, groundShare);
            firstHit.gloss *= groundShare;
            firstHit.metal *= groundShare;
            firstHit.roughness = mix(1.0, firstHit.roughness, groundShare);
            if (groundShare < 0.5) {
                firstHit.hitSurface = false;
                firstHit.position = ray.origin;
                firstHit.normal = -ray.direction;
            }
        }
        // DebugViewAlbedo, DebugViewMotion and DebugViewMask only read `firstHit`: skip emission,
        // shadow rays, glossy shading, and further bounces without duplicating the bounce-0 hit logic.
        if (firstHitOnly) return 0.0;
        // Volumetric light shafts on the camera ray (step 67a): skipped when scatter == 0 so
        // existing picture-fog renders stay bit-identical.
        if (bounce == 0 && lighting.fog.density > 0.0 && lighting.fog.scatter > 0.0) {
            light += volumetricFogLight(ray, t, fractal, lighting, pixelAngle, random);
        }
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
            // Lift off along the geometric normal when micro-bump is active so shadow and bounce
            // rays never self-intersect into the surface. Without bump, `geomNormal == normal`.
            origin = p + 4.0 * tolerance * (bumped ? geomNormal : normal);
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
        // Glass takes the non-metal's part of the surface: Glass × (1 − Metal) of the light
        // below the coat and the sheen (`transShare`, further down). What it leaves is the
        // metal, whole, and the non-metal's part Glass didn't take, so that rest is more of a
        // metal than the surface is: Metal over what is left. At Metal 0.5, Glass 1 that is a
        // full metal: half glass and half metal. Blending the rest by Metal itself counted
        // Metal twice (half glass, a quarter metal, a quarter plain non-metal; fixed
        // 2027-01-01). Without Glass or without Metal nothing here runs, so those pictures
        // keep every bit. Lights and bounces both read `gloss`, so they share the split.
        float metalBelowGlass = metal;
        if (!onGround && metal > 0.0 && material.transmission > 0.0) {
            // Metal over (metal + the non-metal Glass left): written so that the divisor is at
            // least `metal`, never 0, and Glass 1 gives exactly 1.
            metalBelowGlass = metal / (metal + (1.0 - metal) * (1.0 - material.transmission));
        }
        if (glossy) {
            gloss = glossAt(normal, -ray.direction, albedo, roughness, metalBelowGlass,
                            random.sample2D(dimBase + DimGlossFacet));
            spread = gloss.alpha;
            if (widening > 0.0) spread = sqrt(min(gloss.alpha * gloss.alpha + widening, 1.0));
            gloss.lightAlpha = max(max(gloss.lightAlpha, spread), highlightAlphaAfterMatte * blur);
        }
        // What the coat's facet let through to the surface below (1 without a coat).
        float through = coated ? 1.0 - coat.mirrored.x : 1.0;
        // Velvet / mineral sheen (step 66b): splits the remaining light below the coat so a white
        // surface still returns exactly 1.0 on every sample (`FurnaceTests`).
        bool sheenActive = !onGround && material.sheen > 0.0;
        float sheenWeight = sheenActive ? sheenShare(normal, -ray.direction, material.sheen, material.sheenRoughness) : 0.0;
        float baseThrough = sheenActive ? through * (1.0 - sheenWeight) : through;
        float3 viewDir = -ray.direction;
        float transShare = (!onGround && hasVolume) ? (1.0 - metal) * material.transmission : 0.0;
        // Subsurface takes the non-metal's part of the light that isn't mirrored (Gloss.h).
        // Without Metal that is all of it, so the part is worked out only where there is Metal.
        float sssShare = 0.0;
        if (!onGround && material.subsurface > 0.0) {
            sssShare = metal > 0.0 ? material.subsurface * nonMetalPartOfUnmirrored(gloss) : material.subsurface;
        }
        float glassAlpha = max(roughness * roughness, smallestAlpha);
        float glassSpread = (widening > 0.0) ? sqrt(min(glassAlpha * glassAlpha + widening, 1.0)) : glassAlpha;
        float glassLightAlpha = max(max(max(glassAlpha, smallestLightAlpha), glassSpread), highlightAlphaAfterMatte * blur);

        uint lightCount = min(lighting.lightCount, uint(MaxExtraLights));
        if (lightCount == 0u) {
            // Single-light fast path: keeps compile-time constant tMax in reachesSky() with zero
            // extra registers or light-list overhead for 1-light scenes.
            if (any(lighting.sunLight > 0.0)) {
                float3 sunward = towardsLight(lighting.sunDirection, lighting.sunCosRadius,
                                              random.sample2D(dimBase + DimLightSample0));
                if (!onGround && material.translucency > 0.0) {
                    float passed = groundLetsBy(origin, sunward, noGround, lighting.ground);  // as in evaluateLight()
                    if (passed > 0.0) {
                        light += throughput * passed * translucencyLight(p, geomNormal, sunward, viewDir,
                                                                         fractal, material, through, lighting.sunLight);
                    }
                }
                float facing = dot(normal, sunward);
                if (facing > 0.0 && reachesSky(Ray{origin, sunward}, fractal, lighting.ground, tolerance, random)) {
                    if (transShare > 0.0 || sssShare > 0.0) {
                        float3 opaque = glossy ? (reflected(gloss, sunward) - sssShare * gloss.matte) : (albedo * (1.0 - sssShare));
                        float3 below = (1.0 - transShare) * opaque;
                        if (transShare > 0.0) {
                            below += transShare * dielectricReflected(normal, viewDir, sunward, glassLightAlpha, material.ior);
                        }
                        float3 surface = baseThrough * below;
                        if (sheenActive) {
                            surface += through * sheenReflected(normal, viewDir, sunward, material.sheen,
                                                                material.sheenRoughness, material.sheenColour);
                        }
                        if (coated) surface += reflected(coat, sunward);
                        light += throughput * surface * lighting.sunLight * facing;
                    } else if (coated || sheenActive) {
                        float3 below = glossy ? reflected(gloss, sunward) : albedo;
                        float3 surface = baseThrough * below;
                        if (sheenActive) {
                            surface += through * sheenReflected(normal, viewDir, sunward, material.sheen,
                                                                material.sheenRoughness, material.sheenColour);
                        }
                        if (coated) surface += reflected(coat, sunward);
                        light += throughput * surface * lighting.sunLight * facing;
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
                light += throughput * evaluateLight(0u, lighting, p, origin, geomNormal, normal, viewDir,
                                                    fractal, material, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0 + lightSlot), random,
                                                    onGround, coated, sheenActive, glossy,
                                                    albedo, gloss, coat, through, baseThrough, 1.0,
                                                    transShare, glassLightAlpha, sssShare);
                lightSlot += 1u;
            }
            for (uint i = 0u; i < lightCount; i++) {
                if (all(lighting.lights[i].light <= 0.0)) continue;
                light += throughput * evaluateLight(i + 1u, lighting, p, origin, geomNormal, normal, viewDir,
                                                    fractal, material, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0 + lightSlot), random,
                                                    onGround, coated, sheenActive, glossy,
                                                    albedo, gloss, coat, through, baseThrough, 1.0,
                                                    transShare, glassLightAlpha, sssShare);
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
            // A translucent surface also takes light from behind (translucencyLight()), so there a
            // light behind it stays in the pick, at a small weight. Dropped, everything seen
            // through translucent glass lost its backlight once the scene had an extra light
            // (a pass through glass is two bounces; fixed 2026-12-24). Any weight above 0 is
            // unbiased; without translucency this is 0 and nothing changes.
            float backlight = onGround ? 0.0 : 0.1 * material.translucency;
            float sunW = directionalLightWeight(lighting.sunLight, lighting.sunDirection, lighting.sunCosRadius, normal);
            if (backlight > 0.0) sunW = max(sunW, backlight * max3(lighting.sunLight.x, lighting.sunLight.y, lighting.sunLight.z));
            if (sunW > 0.0) {
                slots[eligible] = 0u;
                weights[eligible] = sunW;
                totalWeight += sunW;
                eligible += 1u;
            }
            for (uint i = 0u; i < lightCount; i++) {
                float w = extraLightWeight(lighting.lights[i], p, origin, normal);
                if (backlight > 0.0) {
                    float3 power = lighting.lights[i].light;
                    w = max(w, backlight * max3(power.x, power.y, power.z));
                }
                if (w > 0.0) {
                    slots[eligible] = i + 1u;
                    weights[eligible] = w;
                    totalWeight += w;
                    eligible += 1u;
                }
            }
            if (eligible == 1u) {
                light += throughput * evaluateLight(slots[0], lighting, p, origin, geomNormal, normal, viewDir,
                                                    fractal, material, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0), random,
                                                    onGround, coated, sheenActive, glossy,
                                                    albedo, gloss, coat, through, baseThrough, 1.0,
                                                    transShare, glassLightAlpha, sssShare);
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
                light += throughput * evaluateLight(slots[picked], lighting, p, origin, geomNormal, normal, viewDir,
                                                    fractal, material, tolerance,
                                                    random.sample2D(dimBase + DimLightSample0), random,
                                                    onGround, coated, sheenActive, glossy,
                                                    albedo, gloss, coat, through, baseThrough, 1.0 / pickedPdf,
                                                    transShare, glassLightAlpha, sssShare);
            }
        }

        // Off the coat's facet, or the velvet/mineral sheen layer, as often as each layer's share
        // of the light: each chosen layer carries on whole (multiplied by its colour for sheen),
        // and the base surface below carries on whole otherwise, so no layer adds energy.
        bool countedBounce = true;
        bool exitedSSS = false;
        float lobeChoice = (coated || glossy || sheenActive || transShare > 0.0 || sssShare > 0.0)
            ? random.sample1D(dimBase + DimLobeChoice) : 0.0;
        float coatProb = coated ? coat.mirrored.x : 0.0;
        float sheenProb = sheenActive ? (through * sheenWeight) : 0.0;
        float glassProb = transShare > 0.0 ? (baseThrough * transShare) : 0.0;
        if (coated && lobeChoice < coatProb) {
            blur = max(blur, coatSpread);
            ray = Ray{origin, coat.mirrorDirection};
        } else if (sheenActive && lobeChoice < coatProb + sheenProb) {
            throughput *= material.sheenColour;
            blur = 1.0;
            ray = Ray{origin, cosineDirection(normal, random.sample2D(dimBase + DimDiffuseDir))};
        } else if (transShare > 0.0 && lobeChoice < coatProb + sheenProb + glassProb) {
            // Dielectric glass / crystal interface (step 67b): Fresnel reflection or Snell refraction
            // into the interior SDF marcher. Lift grazing views above `geomNormal` so reflection
            // never points back into the solid.
            float3 viewEnter = viewDir;
            float aboveEnter = dot(geomNormal, viewEnter);
            if (aboveEnter < 0.001) viewEnter = normalize(viewEnter + (0.001 - aboveEnter) * geomNormal);
            float3 facetH = sampleGGXFacet(normal, viewEnter, glassAlpha, random.sample2D(dimBase + DimGlossFacet));
            float etaEnter = 1.0 / max(material.ior, 1.0);
            float fresnelEnter = dielectricFresnel(dot(viewEnter, facetH), etaEnter);
            float glassChoice = min(max((lobeChoice - coatProb - sheenProb) / max(glassProb, 1e-6), 0.0), 0.99999994f);
            if (glassChoice < fresnelEnter) {
                float3 reflDir = reflect(-viewEnter, facetH);
                float aboveRefl = dot(reflDir, geomNormal);
                if (aboveRefl < 0.001) reflDir = normalize(reflDir + (0.001 - aboveRefl) * geomNormal);
                else reflDir = normalize(reflDir);
                blur = max(blur, glassSpread);
                ray = Ray{origin, reflDir};
            } else {
                float3 refrDir = refract(-viewEnter, facetH, etaEnter);
                if (dot(refrDir, refrDir) < 0.5) {
                    float3 reflDir = reflect(-viewEnter, facetH);
                    float aboveRefl = dot(reflDir, geomNormal);
                    if (aboveRefl < 0.001) reflDir = normalize(reflDir + (0.001 - aboveRefl) * geomNormal);
                    else reflDir = normalize(reflDir);
                    blur = max(blur, glassSpread);
                    ray = Ray{origin, reflDir};
                } else {
                    refrDir = normalize(refrDir);
                    if (dot(refrDir, -geomNormal) < 0.001) {
                        refrDir = normalize(refrDir + (0.001 - dot(refrDir, -geomNormal)) * (-geomNormal));
                    }
                    ray = Ray{p - 4.0 * tolerance * geomNormal, refrDir};
                    volumeTint = albedo;
                    volumeAlpha = glassAlpha;
                    insideVolume = true;
                    blur = max(blur, glassSpread);
                    if (bounces < 2u * uint(MaxBounces)) {
                        bounces += 1u;
                        countedBounce = false;
                    }
                }
            }
        } else if (glossy) {
            // Rescale the conditional 1D choice to [0, 1) when coat/sheen/glass were not taken so
            // glossy bounces stay stratified on a single 1D Sobol dimension.
            float usedProb = coatProb + sheenProb + glassProb;
            float glossChoice = usedProb > 0.0
                ? min(max((lobeChoice - usedProb) / max(1.0 - usedProb, 1e-6), 0.0), 0.99999994f)
                : lobeChoice;
            if (sssShare > 0.0) {
                // Glossy + volumetric SSS: split specular reflection (`gloss.mirrored`) from the
                // transmitted diffuse/SSS share directly so SSS probability and color are completely
                // independent of dark/colored surface `albedo` while keeping white energy exact.
                float mirrorProb = saturate(max3(gloss.mirrored.x, gloss.mirrored.y, gloss.mirrored.z));
                if (mirrorProb > 0.0 && glossChoice < mirrorProb) {
                    throughput *= gloss.mirrored / mirrorProb;
                    blur = max(blur, spread);
                    ray = Ray{origin, gloss.mirrorDirection};
                } else if (random.next() < sssShare) {
                    float blurBefore = blur;
                    blur = 1.0;
                    if (!subsurfaceRandomWalk(p, geomNormal, tolerance, blurBefore, fractal, lighting, material, random, ray, throughput, light)) {
                        break;
                    }
                    exitedSSS = true;
                } else {
                    float rem = max(1.0 - mirrorProb, 1e-6);
                    throughput *= min(gloss.matte / rem, float3(1.0));
                    blur = 1.0;
                    ray = Ray{origin, cosineDirection(normal, random.sample2D(dimBase + DimDiffuseDir))};
                }
            } else {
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
            }
        } else {
            if (sssShare > 0.0 && random.next() < sssShare) {
                float blurBefore = blur;
                blur = 1.0;
                if (!subsurfaceRandomWalk(p, geomNormal, tolerance, blurBefore, fractal, lighting, material, random, ray, throughput, light)) {
                    break;
                }
                exitedSSS = true;
            } else {
                throughput *= albedo;
                blur = 1.0;
                ray = Ray{origin, cosineDirection(normal, random.sample2D(dimBase + DimDiffuseDir))};
            }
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
        // Off a tilted ripple or micro-bump a bounce can leave below the geometric surface. Turn
        // it back into the geometric hemisphere with no light lost or gained, so it never plunges
        // straight into the solid.
        if (rippled && ray.direction.y < 0.0) ray.direction.y = -ray.direction.y;
        if (bumped && !insideVolume && !exitedSSS) {
            float into = dot(ray.direction, geomNormal);
            if (into < 0.001) ray.direction = normalize(ray.direction - (into - 0.001) * 2.0 * geomNormal);
        }
    }
    if (groundShare < 1.0) return (1.0 - groundShare) * behindGround + groundShare * light;
    return light;
}

#endif
