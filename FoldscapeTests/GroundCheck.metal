// Test-only kernel: how much of the ground a ray meets (Ground.h), so GroundEdgeFadeTests can
// compare the three functions that must agree on a disc's faded rim with sums worked out by
// hand. Compiled into the test bundle's own library.

#include "../Foldscape/Shaders/Ground.h"

struct GroundCheckRay {
    float4 origin;     // xyz
    float4 direction;  // xyz: unit length
};

// Writes float4(groundThere() or −1 for a miss, groundLetsBy() with no limit on the distance,
// 1 if groundSeen() meets the ground, the share of 4096 groundDistance() tries that met it).
kernel void groundEdgeCheck(constant GroundUniforms& ground [[buffer(0)]],
                            const device GroundCheckRay* rays [[buffer(1)]],
                            device float4* out [[buffer(2)]],
                            uint index [[thread_position_in_grid]])
{
    float3 origin = rays[index].origin.xyz, direction = rays[index].direction.xyz;
    float t = groundHit(origin, direction, ground);
    float there = t < noGround ? groundThere(origin, direction, t, ground) : -1.0;
    float letsBy = groundLetsBy(origin, direction, noGround, ground);
    float seen = groundSeen(origin, direction, ground) < noGround ? 1.0 : 0.0;
    const uint tries = 4096u;
    uint met = 0u;
    for (uint i = 0u; i < tries; i++) {
        RandomStream random(uint2(index, i), 0u);
        if (groundDistance(origin, direction, ground, random) < noGround) met++;
    }
    out[index] = float4(there, letsBy, seen, float(met) / float(tries));
}

// The camera's ray where it can't be mixed with the sky (groundDistance()'s `fromCamera`): the
// share of one pixel's first 32 samples that meet the ground.
kernel void groundCameraRayCheck(constant GroundUniforms& ground [[buffer(0)]],
                                 const device GroundCheckRay* rays [[buffer(1)]],
                                 device float* out [[buffer(2)]],
                                 uint index [[thread_position_in_grid]])
{
    float3 origin = rays[index].origin.xyz, direction = rays[index].direction.xyz;
    const uint samples = 32u;
    uint met = 0u;
    for (uint i = 0u; i < samples; i++) {
        RandomStream random(uint2(index, 7u), i);
        if (groundDistance(origin, direction, ground, random, true) < noGround) met++;
    }
    out[index] = float(met) / float(samples);
}
