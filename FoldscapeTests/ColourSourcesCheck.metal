// Test-only kernel: evaluates colourSources() at given points, so ColourSourcesTests can
// check which palette colour the fold history picks. Compiled into the test bundle's library.

#include "../Foldscape/Shaders/DistanceEstimate.h"

// One thread per point: writes its MaxPaletteColours weights, then its trap value.
kernel void colourSourcesCheck(constant FractalUniforms& fractal [[buffer(0)]],
                               constant float4* points [[buffer(1)]],
                               constant float& falloff [[buffer(2)]],
                               device float* output [[buffer(3)]],
                               uint index [[thread_position_in_grid]])
{
    ColourSources sources = colourSources(points[index].xyz, fractal, falloff);
    device float* out = output + index * (MaxPaletteColours + 1);
    for (uint j = 0; j < MaxPaletteColours; j++) out[j] = sources.weights[j];
    out[MaxPaletteColours] = sources.trap;
}
