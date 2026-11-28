// The main kernel: one GPU thread per pixel, one sample per pass, reading top to bottom
// like the algorithm: generate ray → march → path trace (PathTracer.h) → accumulate.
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
#include "PathTracer.h"
#include "DebugViews.h"
using namespace metal;

// A pinhole camera. The image is a rectangle one unit in front of the camera, spanning
// ±tan(fov/2) vertically and ±aspect·tan(fov/2) horizontally; each pixel's ray goes from
// the camera through a point inside that pixel on the rectangle. `subpixel` is that point,
// 0…1 across the pixel (0.5, 0.5 is its centre).
static Ray generateRay(uint2 pixel, float2 subpixel, uint2 resolution, constant CameraUniforms& camera)
{
    // ndc runs −1…1 across the image.
    float2 ndc = (float2(pixel) + subpixel) / float2(resolution) * 2.0 - 1.0;
    ndc.y = -ndc.y;  // texture rows count downwards; the camera's up is upwards
    float aspect = float(resolution.x) / float(resolution.y);
    float2 offset = ndc * camera.tanHalfFieldOfView * float2(aspect, 1.0);

    Ray ray;
    ray.origin = camera.position;
    ray.direction = normalize(camera.forward + offset.x * camera.right + offset.y * camera.up);
    return ray;
}

// Adds this sample to the pixel's running sum. The first sample after a reset overwrites
// whatever an earlier scene left there. A sum (not a running average) in 32-bit float keeps
// full precision for millions of samples; the alpha channel is unused.
static void accumulate(texture2d<float, access::read_write> accumulation, uint2 pixel,
                       float3 colour, uint sampleIndex)
{
    float3 sum = sampleIndex == 0 ? colour : accumulation.read(pixel).rgb + colour;
    accumulation.write(float4(sum, 1.0), pixel);
}

// Where inside the pixel this sample's ray goes. The first sample after a reset aims at the
// centre, so a one-sample image (every debug view, the Normals reference image) is exactly
// the unjittered one. Later samples spread uniformly over the pixel, so the average
// smooths edges: each pixel ends up as the mean of what it covers (anti-aliasing).
static float2 subpixelOffset(uint sampleIndex, thread RandomStream& random)
{
    return sampleIndex == 0 ? float2(0.5) : random.next2();
}

kernel void renderSample(texture2d<float, access::read_write> accumulation [[texture(0)]],
                         constant FrameUniforms& frame [[buffer(0)]],
                         constant CameraUniforms& camera [[buffer(1)]],
                         constant FractalUniforms& fractal [[buffer(2)]],
                         constant LightingUniforms& lighting [[buffer(3)]],
                         constant MaterialUniforms& material [[buffer(4)]],
                         uint2 pixel [[thread_position_in_grid]])
{
    // dispatchThreads never runs threads past the image's edge, so no bounds check.
    RandomStream random(pixel, frame.sampleIndex);
    Ray ray = generateRay(pixel, subpixelOffset(frame.sampleIndex, random), frame.resolution, camera);
    float pixelAngle = 2.0 * camera.tanHalfFieldOfView / float(frame.resolution.y);

    float3 colour;
    if (frame.debugView == DebugViewDistance) {
        colour = distanceView(ray, camera, fractal, pixelAngle);
    } else {
        March marched = march(ray, fractal, pixelAngle, 0.0, maxSteps);
        switch (frame.debugView) {
            case DebugViewNormals: colour = normalsView(ray, marched, fractal, pixelAngle); break;
            case DebugViewSteps:   colour = stepsView(marched); break;
            case DebugViewDepth:   colour = depthView(marched, camera); break;
            default:               colour = radiance(ray, marched, fractal, lighting, material, pixelAngle, random); break;
        }
    }
    accumulate(accumulation, pixel, colour, frame.sampleIndex);
}
