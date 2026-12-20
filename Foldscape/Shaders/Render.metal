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
// full precision for millions of samples. The alpha channel sums the glow (step 25b), which
// the present pass colours, so its strength and colour never restart the picture.
static void accumulate(texture2d<float, access::read_write> accumulation, uint2 pixel,
                       float3 colour, float glow, uint sampleIndex)
{
    float4 sample = float4(colour, glow);
    accumulation.write(sampleIndex == 0 ? sample : accumulation.read(pixel) + sample, pixel);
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
                         uint2 inTile [[thread_position_in_grid]])
{
    // dispatchThreads never runs threads past the tile's edge, and tiles lie inside the
    // image, so no bounds check.
    uint2 pixel = inTile + frame.tileOrigin;
    RandomStream random(pixel, frame.sampleIndex + frame.randomOffset);
    float2 subpixel = subpixelOffset(frame, random);
    float2 lens = lensOffset(frame, camera, random);
    Ray ray = generateRay(pixel, subpixel, lens, frame.resolution, camera);
    float pixelAngle = 2.0 * camera.tanHalfFieldOfView / float(frame.resolution.y);
    if (frame.detailHeight > 0.0) {
        pixelAngle = 2.0 * camera.tanHalfFieldOfView / max(float(frame.resolution.y), frame.detailHeight);
    }

    float3 colour;
    float glow = 0.0;
    if (frame.debugView == DebugViewDistance) {
        colour = distanceView(ray, camera, fractal, pixelAngle);
    } else {
        // Glow in the shaded picture only, in world units, and not through the ground.
        float glowSize = frame.debugView == DebugViewShaded ? frame.glowSize * placedBoundingRadius(fractal) : 0.0;
        float glowEnd = glowSize > 0.0 ? groundSeen(ray.origin, ray.direction, lighting.ground) : 0.0;
        March marched = march(ray, fractal, pixelAngle, 0.0, maxSteps, glowSize, glowEnd);
        glow = marched.glow;
        switch (frame.debugView) {
            case DebugViewNormals: colour = normalsView(ray, marched, fractal, lighting.ground, pixelAngle); break;
            case DebugViewSteps:   colour = stepsView(marched); break;
            case DebugViewDepth:   colour = depthView(ray, marched, camera, lighting.ground); break;
            case DebugViewFocusProbe: colour = focusProbe(ray, marched, lighting.ground); break;
            default: {
                FirstHit hit;
                colour = radiance(ray, marched, fractal, lighting, material, pixelAngle, random, hit,
                                  frame.debugView != DebugViewShaded);
                if (frame.debugView == DebugViewAlbedo) colour = hit.albedo;
                if (frame.debugView == DebugViewMotion) colour = motionView(motion(hit, ray.direction, camera, previousCamera), frame.resolution);
                if (frame.writesGuides) {
                    writeGuides(pixel, frame.resolution, hit, ray, camera, previousCamera, depthGuide, motionGuide, normalGuide, albedoGuide,
                                specularGuide, roughnessGuide);
                }
                break;
            }
        }
    }
    accumulate(accumulation, pixel, colour, glow, frame.sampleIndex);
}
