// Structs shared by the CPU (Swift) and the GPU (Metal).
//
// Every struct passed between them is defined here, once. Swift sees this file through
// the bridging header; Metal shaders #include it directly. Defining a struct twice invites
// the classic bug where both sides disagree about its layout and the GPU reads garbage.

#ifndef SharedTypes_h
#define SharedTypes_h

#include <simd/simd.h>

// Per-frame values the renderer hands to the shader.
typedef struct {
    simd_uint2 resolution;  // size of the output image, in pixels (not points)
    float time;             // seconds since the renderer started
} FrameUniforms;

// The camera, reduced to what generating a ray needs. The CPU keeps the camera in
// Double (OrbitCamera); this float copy is made fresh each frame by the renderer.
// Each pixel's ray starts at `position` and points along
//   forward + x · right + y · up,  with x, y scaled by tanHalfFieldOfView (and aspect for x).
typedef struct {
    simd_float3 position;
    simd_float3 forward;     // unit vectors, mutually perpendicular
    simd_float3 right;
    simd_float3 up;
    float tanHalfFieldOfView;  // tan(vertical field of view / 2)
} CameraUniforms;

#endif
