// Test-only kernel: evaluates Owen-scrambled Sobol-Burley (`Random.h`) and `concentricDisc()`
// on the GPU so SamplingTests can verify exact (0, 2)-net stratification, [0, 1) bounds,
// dimension decorrelation, and video-aligned offset preservation. Compiled into the test bundle.

#include "../Foldscape/Shaders/Random.h"

// params = (pixel.x, pixel.y, sampleOffset, dim); dispatchThreads runs exact count threads.
kernel void sobolNetCheck(constant uint4& params [[buffer(0)]],
                          device float4* output [[buffer(1)]],
                          uint i [[thread_position_in_grid]])
{
    RandomStream stream(params.xy, params.z + i);
    float2 s2 = stream.sample2D(params.w);
    float2 disc = concentricDisc(s2);
    output[i] = float4(s2.x, s2.y, disc.x, disc.y);
}
