// Test-only kernel: how a subsurface walk leaves the solid with Directionality
// (sssExitDirection() and sssExitShare() in PathTracer.h), so SubsurfaceExitTests can check
// that a light and the sky are taken in the same proportion.
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/PathTracer.h"

// One thread per case: a walk's heading (xyz) and Directionality (w), leaving through a
// surface whose normal is +z, on the camera's own ray or (every other case) a path half spread. Writes two values per case:
//   [0]: sssExitShare() / π summed over the outer hemisphere (x), and that sum weighted by
//        the direction's z (y) and by its x (z);
//   [1]: the mean z (x) and mean x (y) of the directions sssExitDirection() draws.
kernel void subsurfaceExitCheck(constant float4* cases [[buffer(0)]],
                                device float4* written [[buffer(1)]],
                                uint index [[thread_position_in_grid]])
{
    const float3 normal = float3(0.0, 0.0, 1.0);
    const float3 heading = normalize(cases[index].xyz);
    const float g = cases[index].w;
    // Odd cases as on a path already half spread, where the heading is kept half as often.
    const float keep = (index % 2u == 1u) ? 0.5 * g : g;

    // A grid even in the angle from the normal, so a sharp lobe near it is still resolved.
    const uint rings = 512u, spokes = 512u;
    float total = 0.0, totalZ = 0.0, totalX = 0.0;
    for (uint ring = 0u; ring < rings; ring++) {
        float theta = (float(ring) + 0.5) / float(rings) * 0.5 * M_PI_F;
        float solidAngle = sin(theta) * (0.5 * M_PI_F / float(rings)) * (2.0 * M_PI_F / float(spokes));
        for (uint spoke = 0u; spoke < spokes; spoke++) {
            float phi = (float(spoke) + 0.5) / float(spokes) * 2.0 * M_PI_F;
            float3 towards = float3(sin(theta) * cos(phi), sin(theta) * sin(phi), cos(theta));
            float share = sssExitShare(towards.z, normal, heading, towards, g, keep) * solidAngle / M_PI_F;
            total += share;
            totalZ += share * towards.z;
            totalX += share * towards.x;
        }
    }
    written[2 * index] = float4(total, totalZ, totalX, 0.0);

    const uint draws = 65536u;
    RandomStream random(uint2(index, 89u), 0u);
    float meanZ = 0.0, meanX = 0.0;
    for (uint draw = 0u; draw < draws; draw++) {
        float3 d = sssExitDirection(normal, heading, g, keep, random);
        meanZ += d.z;
        meanX += d.x;
    }
    written[2 * index + 1] = float4(meanZ / float(draws), meanX / float(draws), 0.0, 0.0);
}
