// Test-only kernel: evaluates colourSources() at given points, so ColourSourcesTests can
// check orbit, cavity, crease, and Space Warp colour/shape parity. Compiled into the test bundle's library.

#include "../Foldscape/Shaders/DistanceEstimate.h"

// One thread per point: writes orbit, cavity, crease and the distance estimate there.
kernel void colourSourcesCheck(constant FractalUniforms& fractal [[buffer(0)]],
                               constant float4* points [[buffer(1)]],
                               device float* output [[buffer(2)]],
                               uint index [[thread_position_in_grid]])
{
    ColourSources sources = colourSources(points[index].xyz, fractal, true);
    device float* out = output + index * 4;
    out[0] = sources.orbit;
    out[1] = sources.cavity;
    out[2] = sources.crease;
    out[3] = distanceEstimate(points[index].xyz, fractal);
}
