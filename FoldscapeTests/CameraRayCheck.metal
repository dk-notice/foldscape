// Test-only kernel: runs generateRay() (CameraRay.h) for a grid of pixels × lens points and
// writes where each ray crosses the plane of focus, so LensTests can check that every lens
// ray of a pixel meets the pinhole ray there. Compiled into the test bundle's own library.

#include "../Foldscape/Shaders/CameraRay.h"

// Lens points in the unit disc; the first is the centre (the pinhole ray).
constant float2 lensPoints[] = {
    float2(0, 0), float2(1, 0), float2(0, -1), float2(-0.7071, 0.7071),
    float2(0.3, 0.4), float2(-0.5, -0.5), float2(0.9, 0.1), float2(0, 0.999),
};

// x: which pixel (spread over the image), y: which lens point. Writes the crossing point
// (xyz) and how far the ray's start is from the camera (w).
kernel void cameraRayCheck(constant CameraUniforms& camera [[buffer(0)]],
                           constant uint2& resolution [[buffer(1)]],
                           device float4* crossings [[buffer(2)]],
                           uint2 index [[thread_position_in_grid]],
                           uint2 grid [[threads_per_grid]])
{
    uint2 pixel = uint2((index.x * 7919u) % resolution.x, (index.x * 104729u) % resolution.y);
    Ray ray = generateRay(pixel, float2(0.5), lensPoints[index.y], resolution, camera);
    float ahead = dot(ray.origin - camera.position, camera.forward);
    float t = (camera.focusDistance - ahead) / dot(ray.direction, camera.forward);
    crossings[index.y * grid.x + index.x] = float4(ray.origin + t * ray.direction,
                                                   length(ray.origin - camera.position));
}
