// The main kernel: one GPU thread per pixel, one sample per pass, reading top to bottom
// like the algorithm: generate ray (CameraRay.h) → march → path trace (PathTracer.h) → accumulate.
// The debug views (DebugViews.h) replace the path tracer with a picture of what the marcher did.
//
// Each pass adds one sample to a running sum per pixel (the accumulation image);
// Present.metal divides by the count and puts the average on screen. Colours here are
// linear light (proportional to physical brightness), which is what lighting maths and
// averaging need.

#include <metal_stdlib>
#include "SharedTypes.h"
#include "DistanceEstimate.h"
#include "Random.h"
#include "Marcher.h"
#include "CameraRay.h"
#include "PathTracer.h"
#include "Guides.h"
#include "DebugViews.h"
using namespace metal;

// Adds this sample to the pixel's running sum. The first sample after a reset overwrites
// whatever an earlier scene left there. A sum (not a running average) in 32-bit float keeps
// full precision for millions of samples.
static void accumulate(texture2d<float, access::read_write> accumulation, uint2 pixel,
                       float3 colour, float depth, uint sampleIndex)
{
    float4 sample = float4(colour, depth);
    accumulation.write(sampleIndex == 0 ? sample : accumulation.read(pixel) + sample, pixel);
}

// Adaptive export accumulation (step 62): updates the running sum and Welford's online M2
// variance across RGB so `evaluateAdaptiveBlocks` can freeze converged 8×8 blocks without
// float32 cancellation.
static void accumulateAdaptive(texture2d<float, access::read_write> accumulation,
                               texture2d<float, access::read_write> adaptiveVariance,
                               uint2 pixel, float3 colour, float depth, uint sampleIndex)
{
    float4 sampleVal = float4(colour, depth);
    if (sampleIndex == 0u) {
        accumulation.write(sampleVal, pixel);
        adaptiveVariance.write(float4(0.0), pixel);
        return;
    }
    float4 prevSum = accumulation.read(pixel);
    float4 newSum = prevSum + sampleVal;
    accumulation.write(newSum, pixel);
    float n = float(sampleIndex);
    float3 oldMean = prevSum.rgb / n;
    float3 newMean = newSum.rgb / (n + 1.0);
    float3 d1 = colour - oldMean;
    float3 d2 = colour - newMean;
    float m2Delta = (d1.r * d2.r + d1.g * d2.g + d1.b * d2.b) * (1.0 / 3.0);
    float prevM2 = adaptiveVariance.read(pixel).x;
    adaptiveVariance.write(float4(prevM2 + max(m2Delta, 0.0), 0.0, 0.0, 0.0), pixel);
}

// The denoiser's guide images for this pixel (Guides.h). The sky gets the camera-facing
// "normal" −direction, so every pixel has a unit normal. Motion is written in pixels (what
// MetalFX reads with a motion scale of 1). A surface with a shine splits its colour as Gloss.h
// does: a metal's goes to the mirror reflection, a non-metal's stays matte under a 4 % shine.
static void writeGuides(uint2 pixel, uint2 resolution, FirstHit hit, Ray ray, constant CameraUniforms& camera,
                        constant CameraUniforms& previousCamera,
                        texture2d<float, access::write> depth, texture2d<float, access::write> motionImage,
                        texture2d<float, access::write> normal, texture2d<float, access::write> albedo,
                        texture2d<float, access::write> specular, texture2d<float, access::write> roughness)
{
    depth.write(float4(reversedDepth(hit, camera)), pixel);
    motionImage.write(float4(motion(hit, ray.direction, camera, previousCamera) * float2(resolution), 0.0, 0.0), pixel);
    normal.write(float4(hit.normal, 0.0), pixel);
    albedo.write(float4(hit.albedo * (1.0 - hit.metal), 1.0), pixel);
    float nonMetal = nonMetalReflectance * (1.0 - smoothstep(shineFadeStart, 1.0, hit.roughness));  // fades as in Gloss.h
    specular.write(float4(hit.gloss * mix(float3(nonMetal), hit.albedo, hit.metal), 1.0), pixel);
    roughness.write(float4(hit.roughness), pixel);
}

// The gradient driver image for this pixel (gradientDriverAt() in PathTracer.h): the driver's
// raw value and the gradient's share of the colour where the camera ray's first hit is the
// fractal; (0, 0) on the sky, the ground and from inside the shape. The path tracer doesn't say
// whether its first hit was the ground, so that is read from the distance: the fractal's hit is
// where the march stopped.
static void writeDriver(uint2 pixel, FirstHit hit, Ray ray, March marched, float pixelAngle,
                        constant FractalUniforms& fractal, constant MaterialUniforms& material,
                        texture2d<float, access::write> driverImage)
{
    float2 value = 0.0;
    if (hit.hitSurface && marched.end != MarchEnd::leftBounds && marched.end != MarchEnd::startedInside) {
        float t = dot(hit.position - ray.origin, ray.direction);
        if (abs(t - marched.t) <= 1e-4 * max(marched.t, 1.0)) {
            float tolerance = normalOffset(marched.t, hit.position, pixelAngle);
            value = gradientDriverAt(hit.position, hit.normal, -ray.direction, tolerance, fractal, material);
        }
    }
    driverImage.write(float4(value, 0.0, 0.0), pixel);
}

// What the surface probe reads back (DebugViewFocusProbe): the distance along the ray to the
// surface or the ground, or a negative code. Running out of steps counts as a hit, as everywhere
// else. Frame Shape and Get Out measure the shape alone: they send a scene with the ground off.
static float3 focusProbe(Ray ray, March marched, constant GroundUniforms& ground)
{
    float tGround = groundBeforeShape(ray, marched, ground);
    if (tGround < noGround) return float3(tGround);
    switch (marched.end) {
        case MarchEnd::leftBounds:    return float3(-1.0);
        case MarchEnd::startedInside: return float3(-2.0);
        default:                      return float3(marched.t);
    }
}

static inline float3 beamPinholeDir(float2 p, float2 res, float2 scale, constant CameraUniforms& camera)
{
    float2 ndc = (p / res) * 2.0 - 1.0;
    ndc.y = -ndc.y;
    return normalize(camera.forward + (ndc.x * scale.x) * camera.right + (ndc.y * scale.y) * camera.up);
}

// Conservative coarse beam prepass (Step 61a): one thread per `beamBlockSize × beamBlockSize`
// pixel block marches a pinhole cone wide enough to enclose every subpixel ray inside the block.
// Each step advances only while the empty sphere around the beam centre strictly encloses the
// whole cone cross-section (`|(t + step)·dir_any − t·dir| ≤ t·beamSin + step < d`), so full-res
// primary rays can start at `max(tEnter, tBeam)` without bias or missed silhouettes. Guaranteed
// misses write `1e30` so empty sky blocks skip primary marching altogether.
kernel void beamPrepass(texture2d<float, access::write> beamDepth [[texture(0)]],
                        constant FrameUniforms& frame [[buffer(0)]],
                        constant CameraUniforms& camera [[buffer(1)]],
                        constant FractalUniforms& fractal [[buffer(2)]],
                        uint2 block [[thread_position_in_grid]])
{
    const float blockSize = float(frame.beamBlockSize);
    const float2 res = float2(frame.resolution);
    const float2 centerPixel = (float2(block) + 0.5) * blockSize;
    const float2 minPixel = float2(block) * blockSize;
    const float2 maxPixel = min(minPixel + blockSize, res);

    const float aspect = res.x / res.y;
    const float2 scale = camera.tanHalfFieldOfView * float2(aspect, 1.0);
    const float pixelAngle = 2.0 * camera.tanHalfFieldOfView / res.y;

    const float3 dir = beamPinholeDir(centerPixel, res, scale, camera);
    const float3 d00 = beamPinholeDir(minPixel, res, scale, camera);
    const float3 d10 = beamPinholeDir(float2(maxPixel.x, minPixel.y), res, scale, camera);
    const float3 d01 = beamPinholeDir(float2(minPixel.x, maxPixel.y), res, scale, camera);
    const float3 d11 = beamPinholeDir(maxPixel, res, scale, camera);
    // Exact upper bound on `|dir_any − dir|` over every subpixel ray in the block, plus a 2-pixel
    // tolerance margin so every full-res ray starts strictly outside `surfaceTolerance()` (never
    // clipping sub-pixel filaments or landing inside the hit shell along block borders).
    const float beamSin = max(max(length(d00 - dir), length(d10 - dir)),
                              max(length(d01 - dir), length(d11 - dir)));
    const float beamCos = sqrt(max(1.0 - beamSin * beamSin, 0.0));
    const float guardAngle = beamSin + 2.0 * pixelAngle;
    const float invStepDenom = 1.0 / (1.0 + guardAngle);

    const bool unbounded = isUnbounded(fractal);
    const float3 centre = fractal.placement.position;
    const float radius = placedBoundingRadius(fractal);
    float t = 0.0;
    float tExit;
    if (unbounded) {
        tExit = placedMaxMarchDistance(fractal);
        if (tExit <= 0.0) {
            beamDepth.write(float4(1e30), block);
            return;
        }
    } else {
        const float3 toCentre = centre - camera.position;
        const float dist = length(toCentre);
        const float proj = dot(toCentre, dir);
        const float perp = length(toCentre - proj * dir);
        if (dist > radius) {
            // Exact cone-sphere miss test: sphere strictly behind cone or outside cone flank.
            if (proj * beamCos + perp * beamSin < -radius || perp * beamCos - proj * beamSin > radius) {
                beamDepth.write(float4(1e30), block);
                return;
            }
            t = max(dist - radius, 0.0);
        }
        tExit = dist + radius;
    }

    // If the camera starts inside or right on the surface, let full-res pixels evaluate t = 0
    // directly so `MarchEnd::startedInside` triggers identically.
    const float startMargin = max(1e-4, 2e-7 * (1.0 + length(camera.position)));
    if (t == 0.0 && placedDistance(camera.position, fractal) <= startMargin) {
        beamDepth.write(float4(0.0), block);
        return;
    }

    const uint maxBeamSteps = 64;
    for (uint step = 0; step < maxBeamSteps; step++) {
        const float3 p = camera.position + t * dir;
        const float guardRadius = t * guardAngle;
        const float minMargin = max(1e-4, 2e-7 * (1.0 + length(p)));
        if (!unbounded) {
            const float dBall = length(p - centre) - radius;
            if (dBall > guardRadius + minMargin) {
                t += (dBall - guardRadius) * invStepDenom * 0.99;
                if (t > tExit) {
                    beamDepth.write(float4(1e30), block);
                    return;
                }
                continue;
            }
        }
        // `placedDistance` is globally conservative inside the cone here (Mirror repeat is 1-Lipschitz).
        const float d = placedDistance(p, fractal);
        if (d <= guardRadius + minMargin) break;
        const float safeStep = (d - guardRadius) * invStepDenom;
        if (safeStep <= minMargin) break;
        t += safeStep * 0.99;
        if (t > tExit) {
            beamDepth.write(float4(1e30), block);
            return;
        }
    }
    beamDepth.write(float4(t), block);
}

kernel void renderSample(texture2d<float, access::read_write> accumulation [[texture(0)]],
                         constant FrameUniforms& frame [[buffer(0)]],
                         constant CameraUniforms& camera [[buffer(1)]],
                         constant FractalUniforms& fractal [[buffer(2)]],
                         constant LightingUniforms& lighting [[buffer(3)]],
                         constant MaterialUniforms& material [[buffer(4)]],
                         constant CameraUniforms& previousCamera [[buffer(5)]],
                         texture2d<float, access::write> depthGuide [[texture(1)]],
                         texture2d<float, access::write> motionGuide [[texture(2)]],
                         texture2d<float, access::write> normalGuide [[texture(3)]],
                         texture2d<float, access::write> albedoGuide [[texture(4)]],
                         texture2d<float, access::write> specularGuide [[texture(5)]],
                         texture2d<float, access::write> roughnessGuide [[texture(6)]],
                         texture2d<float, access::read> beamDepth [[texture(7)]],
                         texture2d<float, access::read_write> adaptiveVariance [[texture(8)]],
                         texture2d<uint, access::read> adaptiveBlockCounts [[texture(9)]],
                         texture2d<float, access::write> driverImage [[texture(10)]],
                         uint2 inTile [[thread_position_in_grid]])
{
    // dispatchThreads never runs threads past the tile's edge, and tiles lie inside the
    // image, so no bounds check.
    uint2 pixel = inTile + frame.tileOrigin;
    if (frame.adaptiveBlockSize > 0u) {
        if (adaptiveBlockCounts.read(pixel / frame.adaptiveBlockSize).x != 0u) {
            return;
        }
    }
    RandomStream random(pixel, frame.sampleIndex + frame.randomOffset);
    float2 subpixel = subpixelOffset(frame, random);
    float2 lens = lensOffset(frame, camera, random);
    Ray ray = generateRay(pixel, subpixel, lens, frame.resolution, camera);
    float pixelAngle = 2.0 * camera.tanHalfFieldOfView / float(frame.resolution.y);
    if (frame.detailHeight > 0.0) {
        pixelAngle = 2.0 * camera.tanHalfFieldOfView / max(float(frame.resolution.y), frame.detailHeight);
    }

    float3 colour;
    float depth = 0.0;
    if (frame.debugView == DebugViewDistance) {
        colour = distanceView(ray, camera, fractal, pixelAngle);
    } else {
        float tMin = frame.beamBlockSize > 0 ? beamDepth.read(pixel / frame.beamBlockSize).x : 0.0;
        March marched = march(ray, fractal, pixelAngle, 0.0, maxSteps, 1e30, tMin);
        switch (frame.debugView) {
            case DebugViewNormals: colour = normalsView(ray, marched, fractal, lighting.ground, material, pixelAngle); break;
            case DebugViewSteps:   colour = stepsView(marched); break;
            case DebugViewDepth:   colour = depthView(ray, marched, camera, lighting.ground); break;
            case DebugViewFocusProbe: colour = focusProbe(ray, marched, lighting.ground); break;
            default: {
                FirstHit hit;
                colour = radiance(ray, marched, fractal, lighting, material, pixelAngle, random, hit,
                                  frame.debugView != DebugViewShaded);
                if (frame.debugView == DebugViewShaded) {
                    if (hit.hitSurface) {
                        float ahead = max(dot(hit.position - camera.position, camera.forward), 0.0);
                        depth = min(ahead / max(camera.targetDistance, 1e-6), 8.0);
                    } else {
                        depth = 8.0;
                    }
                }
                if (frame.debugView == DebugViewAlbedo) colour = hit.albedo;
                if (frame.debugView == DebugViewMotion) colour = motionView(motion(hit, ray.direction, camera, previousCamera), frame.resolution);
                if (frame.writesGuides) {
                    writeGuides(pixel, frame.resolution, hit, ray, camera, previousCamera, depthGuide, motionGuide, normalGuide, albedoGuide,
                                specularGuide, roughnessGuide);
                }
                if (frame.writesDriver != 0u) {
                    writeDriver(pixel, hit, ray, marched, pixelAngle, fractal, material, driverImage);
                }
                break;
            }
        }
    }
    if (frame.adaptiveBlockSize > 0u) {
        accumulateAdaptive(accumulation, adaptiveVariance, pixel, colour, depth, frame.sampleIndex);
    } else {
        accumulate(accumulation, pixel, colour, depth, frame.sampleIndex);
    }
}
