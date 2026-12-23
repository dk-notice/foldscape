// The camera ray for one pixel and one sample: through a point inside the pixel, and,
// with a lens, from a point on the lens (thin-lens depth of field, docs/math.md
// "Depth of field"). Knows nothing about the scene.
//
// Both points come from the pixel's own random stream (Random.h), so a render with the
// same settings and sample count repeats exactly, lens or not.

#ifndef CameraRay_h
#define CameraRay_h

#include <metal_stdlib>
#include "SharedTypes.h"
#include "Random.h"
#include "Marcher.h"
using namespace metal;

// Where inside the pixel this sample's ray goes. For the denoiser, the frame's one shift
// (FrameUniforms.jitter). Otherwise the first sample after a reset aims at the centre, so a
// one-sample image (every debug view, the Normals reference image) is exactly the
// unjittered one, and later samples spread uniformly over the pixel, so the average
// smooths edges: each pixel ends up as the mean of what it covers (anti-aliasing).
static inline float2 subpixelOffset(constant FrameUniforms& frame, thread RandomStream& random)
{
    if (frame.jitter.x >= 0.0) return frame.jitter;
    return frame.sampleIndex == 0 ? float2(0.5) : random.sample2D(DimSubpixel);
}

// Where on the lens this sample's ray starts, in the unit disc (scaled by the lens radius
// in generateRay). Debug views always look through the centre: they show the shape itself,
// sharp. The shaded view uses a lens sample from the very first sample, unlike the
// pixel's centre-first rule: the denoiser's guide images come from sample 0, and guides
// through the lens centre are sharp where the colour is blurred, so the denoiser
// re-sharpens the blur (measured, step 8; docs/features/lens-and-post.md). Concentric disc
// mapping keeps 2D Owen-Sobol strata contiguous over the aperture for faster DOF convergence.
static inline float2 lensOffset(constant FrameUniforms& frame, constant CameraUniforms& camera,
                         thread RandomStream& random)
{
    if (camera.lensRadius <= 0.0 || frame.debugView != DebugViewShaded) return 0.0;
    float2 u = random.sample2D(DimLens);
    if (camera.bokehBlades < 5u) return concentricDisc(u);
    // Uniform area sampling of a regular N-gon of circumradius 1, rotated by bokehRotation.
    float n = float(camera.bokehBlades);
    float sector = min(floor(u.x * n), n - 1.0);
    float a = fract(u.x * n);
    float b = u.y;
    if (a + b > 1.0) {
        a = 1.0 - a;
        b = 1.0 - b;
    }
    float stepAngle = (2.0 * M_PI_F) / n;
    float theta0 = camera.bokehRotation + sector * stepAngle;
    float theta1 = theta0 + stepAngle;
    return a * float2(cos(theta0), sin(theta0)) + b * float2(cos(theta1), sin(theta1));
}

// The image is a rectangle one unit in front of the camera, spanning ±tan(fov/2) vertically
// and ±aspect·tan(fov/2) horizontally. The pinhole ray goes from the camera through the
// point `subpixel` (0…1 across the pixel; 0.5, 0.5 is its centre) on that rectangle.
// A thin lens bends every ray from the pixel through one point: where the pinhole ray meets
// the plane of focus. So the ray starts at `lens` (the unit disc, × lensRadius, across the
// lens's right and up) and aims at that point: things on the focus plane stay sharp,
// everything nearer or farther spreads over a disc. (Pharr, Jakob & Humphreys, "Physically
// Based Rendering", 5.2.3.) A lens point at the centre is exactly the pinhole ray.
static Ray generateRay(uint2 pixel, float2 subpixel, float2 lens, uint2 resolution,
                       constant CameraUniforms& camera)
{
    // ndc runs −1…1 across the image.
    float2 ndc = (float2(pixel) + subpixel) / float2(resolution) * 2.0 - 1.0;
    ndc.y = -ndc.y;  // texture rows count downwards; the camera's up is upwards
    float aspect = float(resolution.x) / float(resolution.y);
    float2 offset = ndc * camera.tanHalfFieldOfView * float2(aspect, 1.0);

    Ray ray;
    ray.origin = camera.position;
    // Not normalized yet: its component along `forward` is 1, so the focus plane (at
    // focusDistance along forward) is focusDistance times this vector away.
    float3 throughImage = camera.forward + offset.x * camera.right + offset.y * camera.up;
    ray.direction = normalize(throughImage);
    if (all(lens == 0.0)) return ray;

    float3 inFocus = camera.position + camera.focusDistance * throughImage;
    ray.origin = camera.position + camera.lensRadius * (lens.x * camera.right + lens.y * camera.up);
    ray.direction = normalize(inFocus - ray.origin);
    return ray;
}

#endif
