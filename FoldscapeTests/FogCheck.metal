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

// Evaluates sampleFogDistance() and its resulting optical depth for a given u in [0, 1).
// Writes float4(tScatter, weight, opticalDepth(tScatter), opticalDepth(tMax)).
kernel void fogSampleCheck(constant FogUniforms& fog [[buffer(0)]],
                           constant FogCheckRay& ray [[buffer(1)]],
                           constant float& u [[buffer(2)]],
                           device float4* out [[buffer(3)]],
                           uint index [[thread_position_in_grid]])
{
    float tScatter = -1.0, weight = 0.0;
    bool ok = sampleFogDistance(ray.origin.xyz, ray.direction.xyz, ray.direction.w, fog, u, tScatter, weight);
    float tauAt = ok ? fogOpticalDepth(ray.origin.xyz, ray.direction.xyz, tScatter, fog) : -1.0;
    float tauMax = fogOpticalDepth(ray.origin.xyz, ray.direction.xyz, ray.direction.w, fog);
    out[index] = float4(tScatter, weight, tauAt, tauMax);
}

// Evaluates sampleCameraFogDistance() (step 87), whose fog begins `fog.start` along the ray.
// Writes float4(tScatter, weight, the optical depth from the start to tScatter, and from the
// start to tMax); a ray that scatters nothing writes weight 0 and depth −1.
kernel void cameraFogSampleCheck(constant FogUniforms& fog [[buffer(0)]],
                                 constant FogCheckRay& ray [[buffer(1)]],
                                 constant float& u [[buffer(2)]],
                                 device float4* out [[buffer(3)]],
                                 uint index [[thread_position_in_grid]])
{
    float tScatter = -1.0, weight = 0.0;
    bool ok = sampleCameraFogDistance(ray.origin.xyz, ray.direction.xyz, ray.direction.w, fog, u, tScatter, weight);
    float3 started = ray.origin.xyz + fog.start * ray.direction.xyz;
    float tauAt = ok ? fogOpticalDepth(started, ray.direction.xyz, tScatter - fog.start, fog) : -1.0;
    float tauMax = fogOpticalDepth(started, ray.direction.xyz, max(ray.direction.w - fog.start, 0.0), fog);
    out[index] = float4(tScatter, ok ? weight : 0.0, tauAt, tauMax);
}
