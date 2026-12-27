// The guide images: noise-free facts about what each pixel's camera ray hit first, which
// the MetalFX denoiser uses to tell noise from detail (Renderer/Denoiser.swift).
//
//   depth    how far away, as reversed depth: 1 at the near plane, 0 at infinity (the sky)
//   motion   where this point was on screen last frame, as a shift in 0…1 image units
//   normal   which way the surface faces, in world space, −1…1
//   albedo   the surface's own colour, without light (for a metal: none, it has only a shine)
//   specular the colour of the surface's mirror reflection seen head on; none for a matte surface
//   roughness 1 for matte down to 0 for polished
//
// Like the marcher, this knows nothing about the formula: it takes the first hit's point,
// normal and colour as the path tracer found them. The projection here must match the
// matrices Renderer gives the denoiser (CameraUniforms+OrbitCamera.swift); docs/math.md,
// "Guide images", has the conventions.

#ifndef Guides_h
#define Guides_h

#include <metal_stdlib>
#include "SharedTypes.h"
using namespace metal;

// What the path tracer saw at the camera ray's first surface (radiance() fills it).
struct FirstHit {
    bool hitSurface;  // false: the ray left for the sky (or the camera is inside)
    float3 position;
    float3 normal;
    float3 albedo;    // for the sky: the sky's own colour, which is what a pixel there shows
    float gloss;      // 1: a surface with a shine (Gloss.h), the ground's included; 0: the sky, matte;
                      // a coat over a matte surface: its strength (step 32)
    float roughness;  // the surface's, 0…1 (1 where there is no shine)
    float metal;      // Fog fades all three towards "no shine", as it fades the colour to its own.
    float2 driver;    // the gradient driver's raw value and the gradient's share of the colour
                      // (surfaceColour() in PathTracer.h); (0, 0) on the sky and the ground
    float mask;       // how much of the Material Mask's accent is here, 0…1 (surfaceColour() too);
                      // −1 on the ground (read only where hitSurface)
    float maskValue;  // the raw value of the mask's pattern here, which the band selects along
                      // (surfaceColour() too; the mask's band bar reads it, step 70e-2); 0 with
                      // the mask off
};

// Where a point (w = 1) or a direction (w = 0, a point infinitely far away) lands in the
// camera's image: 0…1 across, 0…1 down, as texture coordinates count. The inverse of
// generateRay() in CameraRay.h.
static float2 imagePosition(float3 v, float w, constant CameraUniforms& camera)
{
    float3 fromCamera = v - w * camera.position;
    float ahead = dot(fromCamera, camera.forward);
    float denom = ahead * camera.tanHalfFieldOfView;
    if (abs(denom) < 1e-20) return float2(0.5);
    float2 ndc = float2(dot(fromCamera, camera.right) / camera.aspect, dot(fromCamera, camera.up)) / denom;
    return float2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
}

// Reversed depth with no far plane: near ÷ distance ahead of the camera. Standard for
// denoisers and upscalers (MetalFX's default, `depthReversed`), and it keeps float precision
// where it's needed, close up. The sky is 0. Not clamped at 1, so a surface inside the near
// plane still matches the projection matrix MetalFX is given.
static inline float reversedDepth(FirstHit hit, constant CameraUniforms& camera)
{
    if (!hit.hitSurface) return 0.0;
    float ahead = dot(hit.position - camera.position, camera.forward);
    return camera.near / max(ahead, 1e-30);
}

// The point's shift on screen from last frame to this one, reversed: last frame's image
// position minus this one's. Both come from the same point projected through the unjittered
// cameras, so the frame's jitter isn't in it (what MetalFX expects). The sky moves only with
// the camera's turning, so it's projected as a direction.
// A point that was beside or behind last frame's camera (after dollying out through the
// shape, or turning more than 90° in one frame) has no position in that image: projecting it
// would divide by zero or flip. It gets no motion, which the denoiser treats as new content
// once it finds the colours don't match.
static inline float2 motion(FirstHit hit, float3 rayDirection, constant CameraUniforms& camera,
                     constant CameraUniforms& previousCamera)
{
    float3 v = hit.hitSurface ? hit.position : rayDirection;
    float w = hit.hitSurface ? 1.0 : 0.0;
    float aheadBefore = dot(v - w * previousCamera.position, previousCamera.forward);
    float aheadNow = dot(v - w * camera.position, camera.forward);
    float minimumAhead = hit.hitSurface ? previousCamera.near : 0.01;  // a direction: cos of the angle
    if (aheadBefore < minimumAhead || aheadNow < 1e-6) return 0.0;
    return imagePosition(v, w, previousCamera) - imagePosition(v, w, camera);
}

#endif
