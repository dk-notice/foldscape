// Test-only kernel: evaluates DistanceEstimate.h's smoothFold() directly so SmoothFoldingTests
// can verify its C² cubic fillet against the exact mathematical properties on the CPU.
// Compiled into the test bundle's own library, not the app's.

#include "../Foldscape/Shaders/DistanceEstimate.h"

kernel void smoothFoldCheck(constant float4& plane [[buffer(0)]],
                            constant float& smoothness [[buffer(1)]],
                            constant float4* points [[buffer(2)]],
                            device float4* folded [[buffer(3)]],
                            uint index [[thread_position_in_grid]])
{
    const float3 p = points[index].xyz;
    const float3 n = plane.xyz;
    const float d = dot(p, n) - plane.w;
    folded[index] = float4(smoothFold(p, n, d, smoothness), 0.0);
}
