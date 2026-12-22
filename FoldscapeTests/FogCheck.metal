// Test-only kernel: evaluates fogClearance() (Fog.h) for given rays, so FogClearanceTests can
// compare it with a numeric integral. Compiled into the test bundle's own library.

#include "../Foldscape/Shaders/Fog.h"

struct FogCheckRay {
    float4 origin;     // xyz
    float4 direction;  // xyz: unit length, w: the distance along the ray
};

kernel void fogClearanceCheck(constant FogUniforms& fog [[buffer(0)]],
                              constant FogCheckRay& ray [[buffer(1)]],
                              device float* clearance [[buffer(2)]],
                              uint index [[thread_position_in_grid]])
{
    clearance[index] = fogClearance(ray.origin.xyz, ray.direction.xyz, ray.direction.w, fog);
}
